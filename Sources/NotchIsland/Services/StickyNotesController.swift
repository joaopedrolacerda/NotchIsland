import AppKit
import Foundation
import NotchIslandCore
import Observation

@MainActor
@Observable
final class StickyNotesController {
    private var board: StickyNotesBoard
    private let storageURL: URL

    var newNoteText: String = ""
    var selectedColor: StickyColor = .yellow
    var onFloatingStateChanged: (() -> Void)?

    var orderedItems: [StickyNoteItem] {
        board.orderedItems
    }

    var activeCount: Int {
        board.activeCount
    }

    var completedCount: Int {
        board.completedCount
    }

    init(storageURL: URL? = nil) {
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
            self.storageURL = appSupport
                .appendingPathComponent("NotchIsland", isDirectory: true)
                .appendingPathComponent("stickies.json")
        }
        self.board = Self.loadBoard(from: self.storageURL)
    }

    func note(id: UUID) -> StickyNoteItem? {
        board.note(id: id)
    }

    @discardableResult
    func addFromComposer() -> StickyNoteItem? {
        guard let created = board.add(text: newNoteText, color: selectedColor) else {
            return nil
        }
        newNoteText = ""
        save()
        return created
    }

    func updateText(id: UUID, text: String) {
        guard board.note(id: id)?.text != text else { return }
        board.updateText(id: id, text: text)
        save()
    }

    func toggleCompleted(id: UUID) {
        board.toggleCompleted(id: id)
        save()
    }

    func togglePinned(id: UUID) {
        board.togglePinned(id: id)
        save()
    }

    func setColor(id: UUID, color: StickyColor) {
        board.setColor(id: id, color: color)
        save()
    }

    func toggleFloating(id: UUID) {
        guard let item = board.note(id: id) else { return }
        setFloating(id: id, isFloating: !item.isFloating)
    }

    func setFloating(id: UUID, isFloating: Bool) {
        board.setFloating(id: id, isFloating: isFloating)
        save()
        onFloatingStateChanged?()
    }

    func updateFloatingPosition(id: UUID, x: Double, y: Double) {
        guard let item = board.note(id: id) else { return }
        if item.windowX == x && item.windowY == y {
            return
        }
        board.updatePosition(id: id, x: x, y: y)
        save()
    }

    func delete(id: UUID) {
        let wasFloating = board.note(id: id)?.isFloating == true
        board.delete(id: id)
        save()
        if wasFloating {
            onFloatingStateChanged?()
        }
    }

    func clearCompleted() {
        let hadFloatingCompleted = board.items.contains { $0.isCompleted && $0.isFloating }
        let removed = board.clearCompleted()
        if removed > 0 {
            save()
            if hadFloatingCompleted {
                onFloatingStateChanged?()
            }
        }
    }

    func copyToClipboard(_ note: StickyNoteItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(note.text, forType: .string)
    }

    private func save() {
        do {
            let folder = storageURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let data = try board.encodeJSON()
            try data.write(to: storageURL, options: [.atomic])
        } catch {
            // Keep running smoothly if disk persistence fails transiently.
        }
    }

    private static func loadBoard(from url: URL) -> StickyNotesBoard {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? StickyNotesBoard.decodeJSON(data) else {
            return StickyNotesBoard()
        }
        return decoded
    }
}
