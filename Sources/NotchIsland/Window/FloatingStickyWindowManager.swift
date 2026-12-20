import AppKit
import NotchIslandCore
import SwiftUI

final class FloatingStickyPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isMovableByWindowBackground = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
    }

    override var canBecomeKey: Bool {
        true
    }

    override var canBecomeMain: Bool {
        false
    }
}

@MainActor
final class FloatingStickyWindowManager {
    private static let defaultSize = CGSize(width: 210, height: 175)

    private let controller: StickyNotesController
    private var panels: [UUID: FloatingStickyPanel] = [:]
    private var moveObservers: [UUID: NSObjectProtocol] = [:]

    init(controller: StickyNotesController) {
        self.controller = controller
    }

    func syncWindows() {
        let floatingItems = controller.orderedItems.filter { $0.isFloating }
        let floatingIDs = Set(floatingItems.map(\.id))

        // Close panels no longer floating or deleted
        for id in Array(panels.keys) where !floatingIDs.contains(id) {
            closePanel(id: id)
        }

        // Open panels for newly floating notes
        var cascadeOffset = 0
        for item in floatingItems where panels[item.id] == nil {
            openPanel(for: item, cascadeIndex: cascadeOffset)
            cascadeOffset += 1
        }
    }

    func focusWindow(id: UUID) {
        guard let panel = panels[id] else { return }
        NSApplication.shared.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func tearDown() {
        for id in Array(panels.keys) {
            closePanel(id: id)
        }
    }

    private func openPanel(for item: StickyNoteItem, cascadeIndex: Int) {
        let origin = resolveOrigin(for: item, cascadeIndex: cascadeIndex)
        let rect = NSRect(origin: origin, size: Self.defaultSize)
        let panel = FloatingStickyPanel(contentRect: rect)

        let rootView = FloatingStickyView(
            noteID: item.id,
            controller: controller,
            onRequestFocus: { [weak self] in
                self?.focusWindow(id: item.id)
            }
        )
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView

        panels[item.id] = panel

        let noteID = item.id
        moveObservers[noteID] = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: panel,
            queue: .main
        ) { [weak self, weak panel] _ in
            Task { @MainActor in
                guard let self, let panel else { return }
                let frameOrigin = panel.frame.origin
                self.controller.updateFloatingPosition(
                    id: noteID,
                    x: Double(frameOrigin.x),
                    y: Double(frameOrigin.y)
                )
            }
        }

        panel.orderFrontRegardless()
    }

    private func closePanel(id: UUID) {
        if let observer = moveObservers.removeValue(forKey: id) {
            NotificationCenter.default.removeObserver(observer)
        }
        if let panel = panels.removeValue(forKey: id) {
            panel.orderOut(nil)
            panel.close()
        }
    }

    private func resolveOrigin(for item: StickyNoteItem, cascadeIndex: Int) -> CGPoint {
        if let x = item.windowX, let y = item.windowY {
            return CGPoint(x: x, y: y)
        }
        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let step = CGFloat((panels.count + cascadeIndex) % 6) * 24.0
        let x = visible.maxX - Self.defaultSize.width - 24.0 - step
        let y = visible.maxY - Self.defaultSize.height - 24.0 - step
        return CGPoint(x: x, y: y)
    }
}
