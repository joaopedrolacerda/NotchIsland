import AppKit
import NotchIslandCore
import SwiftUI

@MainActor
final class NotchWindowController {
    private let viewModel: NotchViewModel
    private let panel: NotchPanel
    private var selectedScreenID: CGDirectDisplayID?

    private var globalMouseMoveMonitor: Any?
    private var localMouseMoveMonitor: Any?
    private var globalMouseDownMonitor: Any?
    private var localMouseDownMonitor: Any?

    private var expandTask: Task<Void, Never>?
    private var collapseTask: Task<Void, Never>?
    private var isPointerInside = false

    init(viewModel: NotchViewModel) {
        self.viewModel = viewModel
        let initialFrame = NSRect(origin: .zero, size: NotchScreenMetrics.defaultPanelSize)
        self.panel = NotchPanel(contentRect: initialFrame)

        let hostingView = NSHostingView(rootView: NotchRootView(viewModel: viewModel))
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView

        viewModel.onRequestKeyFocus = { [weak self] in
            self?.focusPanelForTyping()
        }
    }

    private func focusPanelForTyping() {
        panel.ignoresMouseEvents = false
        NSApplication.shared.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func show() {
        applyMetricsAndPosition(for: resolvePreferredScreen())
        panel.orderFrontRegardless()
        installEventMonitors()
        updateHitTesting(for: NSEvent.mouseLocation)
    }

    func tearDown() {
        expandTask?.cancel()
        collapseTask?.cancel()
        removeEventMonitors()
        panel.orderOut(nil)
    }

    func handleScreenParametersChanged() {
        applyMetricsAndPosition(for: resolvePreferredScreen())
    }

    func availableScreens() -> [(id: CGDirectDisplayID, name: String, hasNotch: Bool)] {
        NSScreen.screens.compactMap { screen in
            guard let id = displayID(for: screen) else { return nil }
            let hasNotch = screenHasHardwareNotch(screen)
            let suffix = hasNotch ? " (Notch)" : ""
            return (id: id, name: "\(screen.localizedName)\(suffix)", hasNotch: hasNotch)
        }
    }

    func currentScreenID() -> CGDirectDisplayID? {
        if let selectedScreenID,
           NSScreen.screens.contains(where: { displayID(for: $0) == selectedScreenID }) {
            return selectedScreenID
        }
        return resolvePreferredScreen().flatMap(displayID(for:))
    }

    func selectScreen(displayID targetID: CGDirectDisplayID) {
        selectedScreenID = targetID
        applyMetricsAndPosition(for: resolvePreferredScreen())
    }

    private func resolvePreferredScreen() -> NSScreen? {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return nil }

        if let selectedScreenID,
           let match = screens.first(where: { displayID(for: $0) == selectedScreenID }) {
            return match
        }

        if let notched = screens.first(where: { screenHasHardwareNotch($0) }) {
            return notched
        }

        return NSScreen.main ?? screens.first
    }

    private func screenHasHardwareNotch(_ screen: NSScreen) -> Bool {
        screen.auxiliaryTopLeftArea != nil &&
            screen.auxiliaryTopRightArea != nil &&
            screen.safeAreaInsets.top > 0
    }

    private func displayID(for screen: NSScreen) -> CGDirectDisplayID? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let number = screen.deviceDescription[key] as? NSNumber else { return nil }
        return CGDirectDisplayID(number.uint32Value)
    }

    private func applyMetricsAndPosition(for screen: NSScreen?) {
        guard let screen else { return }
        let metrics = NotchScreenMetrics(
            screenFrame: screen.frame,
            safeAreaTop: screen.safeAreaInsets.top,
            auxLeftWidth: screen.auxiliaryTopLeftArea?.width,
            auxRightWidth: screen.auxiliaryTopRightArea?.width
        )
        viewModel.metrics = metrics
        let frame = metrics.panelFrame(maxExpandedSize: NotchScreenMetrics.defaultPanelSize)
        panel.setFrame(frame, display: true)
    }

    private func installEventMonitors() {
        removeEventMonitors()

        globalMouseMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            Task { @MainActor in
                self?.handleMouseMoved()
            }
        }
        localMouseMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            Task { @MainActor in
                self?.handleMouseMoved()
            }
            return event
        }

        globalMouseDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.handleMouseDown(isLocal: false)
            }
        }
        localMouseDownMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.handleMouseDown(isLocal: true)
            }
            return event
        }
    }

    private func removeEventMonitors() {
        if let globalMouseMoveMonitor {
            NSEvent.removeMonitor(globalMouseMoveMonitor)
            self.globalMouseMoveMonitor = nil
        }
        if let localMouseMoveMonitor {
            NSEvent.removeMonitor(localMouseMoveMonitor)
            self.localMouseMoveMonitor = nil
        }
        if let globalMouseDownMonitor {
            NSEvent.removeMonitor(globalMouseDownMonitor)
            self.globalMouseDownMonitor = nil
        }
        if let localMouseDownMonitor {
            NSEvent.removeMonitor(localMouseDownMonitor)
            self.localMouseDownMonitor = nil
        }
    }

    private func handleMouseMoved() {
        let point = NSEvent.mouseLocation
        let hit = updateHitTesting(for: point)

        if hit && !isPointerInside {
            isPointerInside = true
            collapseTask?.cancel()
            collapseTask = nil
            if !viewModel.isExpanded {
                scheduleExpand()
            }
        } else if !hit && isPointerInside {
            isPointerInside = false
            expandTask?.cancel()
            expandTask = nil
            if viewModel.isExpanded && !viewModel.isPinned && !viewModel.isEditingText {
                scheduleCollapse()
            }
        } else if hit && viewModel.isExpanded {
            collapseTask?.cancel()
            collapseTask = nil
        }
    }

    private func handleMouseDown(isLocal: Bool) {
        let point = NSEvent.mouseLocation
        let inside = isPointInsideActiveRect(point, margin: 4)

        if inside {
            expandTask?.cancel()
            collapseTask?.cancel()
            if !viewModel.isExpanded {
                viewModel.expand()
                panel.ignoresMouseEvents = false
            }
            if viewModel.selectedTab == .notes || viewModel.selectedTab == .stickies {
                panel.makeKeyAndOrderFront(nil)
            }
        } else if !isLocal && viewModel.isExpanded && !viewModel.isPinned {
            expandTask?.cancel()
            collapseTask?.cancel()
            viewModel.isEditingText = false
            viewModel.collapse()
            panel.ignoresMouseEvents = true
        }
    }

    @discardableResult
    private func updateHitTesting(for point: CGPoint) -> Bool {
        let margin: CGFloat = viewModel.isExpanded ? 10 : 6
        let inside = isPointInsideActiveRect(point, margin: margin)
        let shouldIgnore = !inside
        if panel.ignoresMouseEvents != shouldIgnore {
            panel.ignoresMouseEvents = shouldIgnore
        }
        return inside
    }

    private func isPointInsideActiveRect(_ point: CGPoint, margin: CGFloat) -> Bool {
        let rect = viewModel.metrics.activeRectInScreen(state: viewModel.displayState)
        return NotchScreenMetrics.containsMouse(point, in: rect, margin: margin)
    }

    private func scheduleExpand() {
        expandTask?.cancel()
        expandTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(140))
            guard let self, !Task.isCancelled, self.isPointerInside else { return }
            self.viewModel.expand()
            self.updateHitTesting(for: NSEvent.mouseLocation)
        }
    }

    private func scheduleCollapse() {
        collapseTask?.cancel()
        collapseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(260))
            guard let self, !Task.isCancelled, !self.isPointerInside, !self.viewModel.isPinned, !self.viewModel.isEditingText else { return }
            self.viewModel.collapse()
            self.updateHitTesting(for: NSEvent.mouseLocation)
        }
    }
}
