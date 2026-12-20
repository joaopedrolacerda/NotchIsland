import Foundation
import Testing
@testable import NotchIslandCore

@Suite("StickyNotesBoard")
struct StickyNotesTests {
    @Test("Trims text and ignores empty or whitespace-only notes")
    func addValidation() {
        var board = StickyNotesBoard()
        #expect(board.add(text: "   ", color: .yellow) == nil)
        #expect(board.add(text: "\n\t", color: .pink) == nil)
        #expect(board.items.isEmpty)

        let added = board.add(text: "  Comprar café  ", color: .green)
        #expect(added != nil)
        #expect(added?.text == "Comprar café")
        #expect(added?.color == .green)
        #expect(board.activeCount == 1)
        #expect(board.completedCount == 0)
    }

    @Test("Orders pinned incomplete first, then newest incomplete, then completed")
    func orderingRules() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        var board = StickyNotesBoard()

        let oldNote = board.add(text: "Antigo", color: .yellow, now: base)!
        let pinnedNote = board.add(text: "Fixado", color: .pink, now: base.addingTimeInterval(10))!
        let completedNote = board.add(text: "Feito", color: .blue, now: base.addingTimeInterval(20))!
        let newestNote = board.add(text: "Novo", color: .purple, now: base.addingTimeInterval(30))!

        board.togglePinned(id: pinnedNote.id)
        board.toggleCompleted(id: completedNote.id)
        board.togglePinned(id: completedNote.id) // completed stays at bottom even if pinned

        let orderedIDs = board.orderedItems.map(\.id)
        #expect(orderedIDs == [pinnedNote.id, newestNote.id, oldNote.id, completedNote.id])
        #expect(board.activeCount == 3)
        #expect(board.completedCount == 1)
    }

    @Test("Supports edit, color, floating, position, delete, and clearCompleted")
    func mutations() {
        var board = StickyNotesBoard()
        let first = board.add(text: "Primeiro", color: .yellow)!
        let second = board.add(text: "Segundo", color: .blue)!

        board.updateText(id: first.id, text: "Atualizado")
        board.setColor(id: first.id, color: .purple)
        board.setFloating(id: first.id, isFloating: true)
        board.updatePosition(id: first.id, x: 420.5, y: 610.0)

        let updatedFirst = board.note(id: first.id)
        #expect(updatedFirst?.text == "Atualizado")
        #expect(updatedFirst?.color == .purple)
        #expect(updatedFirst?.isFloating == true)
        #expect(updatedFirst?.windowX == 420.5)
        #expect(updatedFirst?.windowY == 610.0)

        board.toggleCompleted(id: second.id)
        let cleared = board.clearCompleted()
        #expect(cleared == 1)
        #expect(board.items.count == 1)

        board.delete(id: first.id)
        #expect(board.items.isEmpty)
    }

    @Test("Round-trips full board through JSON encoding and decoding")
    func jsonRoundTrip() throws {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        var board = StickyNotesBoard()
        let item = board.add(text: "Post-it flutuante", color: .green, now: base)!
        board.togglePinned(id: item.id, now: base)
        board.setFloating(id: item.id, isFloating: true, now: base)
        board.updatePosition(id: item.id, x: 1024, y: 700)

        let data = try board.encodeJSON()
        let decoded = try StickyNotesBoard.decodeJSON(data)

        #expect(decoded == board)
        #expect(decoded.note(id: item.id)?.windowX == 1024)
        #expect(decoded.note(id: item.id)?.windowY == 700)
        #expect(decoded.note(id: item.id)?.isFloating == true)
        #expect(decoded.note(id: item.id)?.isPinned == true)
        #expect(decoded.note(id: item.id)?.color == .green)
    }
}
