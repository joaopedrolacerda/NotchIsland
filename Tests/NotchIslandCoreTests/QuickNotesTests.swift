import Foundation
import Testing
@testable import NotchIslandCore

@Suite("QuickNotesParser")
struct QuickNotesTests {
    @Test("Builds escaped Apple Notes HTML from multi-line text")
    func makeHTMLFromPlainText() {
        let input = "  Reunião <Design> & Produto\n\nRevisar \"roadmap\" com 'time'  "
        let result = QuickNotesParser.makeAppleNotesHTML(from: input)

        #expect(result != nil)
        #expect(result?.title == "Reunião <Design> & Produto")
        #expect(
            result?.htmlBody ==
                "<div><b>Reunião &lt;Design&gt; &amp; Produto</b></div>" +
                "<div><br></div>" +
                "<div>Revisar &quot;roadmap&quot; com &#39;time&#39;</div>"
        )
    }

    @Test("Returns nil for empty or whitespace-only drafts")
    func emptyDraftReturnsNil() {
        #expect(QuickNotesParser.makeAppleNotesHTML(from: "") == nil)
        #expect(QuickNotesParser.makeAppleNotesHTML(from: "   \n\t  ") == nil)
        #expect(QuickNotesParser.makeAppendHTML(from: "   \n ") == nil)
    }

    @Test("Builds HTML fragment for appending draft to existing note")
    func makeAppendHTML() {
        let fragment = QuickNotesParser.makeAppendHTML(from: "Linha 1\n\n<tag> & ok")
        #expect(
            fragment ==
                "<div><br></div><div>Linha 1</div><div><br></div><div>&lt;tag&gt; &amp; ok</div>"
        )
    }

    @Test("Strips HTML tags, styles, entities, and truncates long previews")
    func stripHTMLPreview() {
        let html = """
        <style>body { color: red; }</style>
        <div><b>Título</b></div>
        <div>Primeira&nbsp;linha &amp; segunda &lt;parte&gt;</div>
        <script>console.log('ignore');</script>
        """
        let preview = QuickNotesParser.stripHTMLToPreview(html, maxLength: 140)
        #expect(preview == "Título Primeira linha & segunda <parte>")

        let truncated = QuickNotesParser.stripHTMLToPreview("<div>1234567890</div>", maxLength: 6)
        #expect(truncated == "12345…")
    }

    @Test("Parses record/field-separated Apple Notes output with locale-independent dates")
    func parseAppleNotesList() {
        let rec = QuickNotesParser.recordSeparator
        let fld = QuickNotesParser.fieldSeparator
        let raw = [
            "id-1\(fld)Lista de compras\(fld)Notas Rápidas\(fld)2026-12-19 18:30\(fld)<div>Lista de compras</div><div>Café e pão</div>",
            "id-2\(fld)Ideias\(fld)Notas\(fld)invalid-date\(fld)Pensar no próximo feature",
            "malformed-record",
            "id-1\(fld)Duplicada\(fld)Notas\(fld)2026-12-19 18:31\(fld)Ignorar",
            ""
        ].joined(separator: rec)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current

        let items = QuickNotesParser.parseAppleNotesListOutput(raw, calendar: calendar)
        #expect(items.count == 2)

        #expect(items[0].id == "id-1")
        #expect(items[0].title == "Lista de compras")
        #expect(items[0].folderName == "Notas Rápidas")
        #expect(items[0].bodyPreview == "Café e pão")
        #expect(items[0].isFromAppleNotes == true)
        #expect(items[0].modifiedAt != nil)
        if let date = items[0].modifiedAt {
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            #expect(comps.year == 2026)
            #expect(comps.month == 12)
            #expect(comps.day == 19)
            #expect(comps.hour == 18)
            #expect(comps.minute == 30)
        }

        #expect(items[1].id == "id-2")
        #expect(items[1].title == "Ideias")
        #expect(items[1].bodyPreview == "Pensar no próximo feature")
        #expect(items[1].modifiedAt == nil)
    }
}
