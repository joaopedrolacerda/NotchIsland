import Foundation

public struct QuickNoteItem: Identifiable, Sendable, Equatable, Codable {
    public let id: String
    public let title: String
    public let bodyPreview: String
    public let modifiedAt: Date?
    public let folderName: String
    public let isFromAppleNotes: Bool

    public init(
        id: String,
        title: String,
        bodyPreview: String,
        modifiedAt: Date? = nil,
        folderName: String = "Notas",
        isFromAppleNotes: Bool = true
    ) {
        self.id = id
        self.title = title
        self.bodyPreview = bodyPreview
        self.modifiedAt = modifiedAt
        self.folderName = folderName
        self.isFromAppleNotes = isFromAppleNotes
    }
}

public enum QuickNotesParser {
    public static let recordSeparator = "\u{1E}"
    public static let fieldSeparator = "\u{1F}"

    public static func makeAppleNotesHTML(from plainText: String) -> (title: String, htmlBody: String)? {
        let trimmed = plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = trimmed
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

        guard let firstNonEmptyIndex = lines.firstIndex(where: {
            !$0.trimmingCharacters(in: .whitespaces).isEmpty
        }) else {
            return nil
        }

        let title = lines[firstNonEmptyIndex].trimmingCharacters(in: .whitespaces)
        var htmlLines: [String] = []
        htmlLines.append("<div><b>\(escapeHTML(title))</b></div>")

        for index in lines.indices where index > firstNonEmptyIndex {
            let line = lines[index]
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                htmlLines.append("<div><br></div>")
            } else {
                htmlLines.append("<div>\(escapeHTML(line))</div>")
            }
        }

        return (title: title, htmlBody: htmlLines.joined())
    }

    public static func makeAppendHTML(from plainText: String) -> String? {
        let trimmed = plainText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let normalized = trimmed
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

        var htmlLines: [String] = ["<div><br></div>"]
        for line in lines {
            if line.trimmingCharacters(in: .whitespaces).isEmpty {
                htmlLines.append("<div><br></div>")
            } else {
                htmlLines.append("<div>\(escapeHTML(line))</div>")
            }
        }
        return htmlLines.joined()
    }

    public static func stripHTMLToPreview(_ html: String, maxLength: Int = 140) -> String {
        guard !html.isEmpty else { return "" }

        var cleaned = html
        // Remove style and script blocks including their contents
        cleaned = cleaned.replacingOccurrences(
            of: "<(style|script)[^>]*>[\\s\\S]*?</\\1>",
            with: " ",
            options: [.regularExpression, .caseInsensitive]
        )
        // Treat common block breaks as spaces/newlines before stripping tags
        cleaned = cleaned.replacingOccurrences(
            of: "<br\\s*/?>|</(div|p|li|h[1-6])>",
            with: " ",
            options: [.regularExpression, .caseInsensitive]
        )
        // Remove all remaining HTML tags
        cleaned = cleaned.replacingOccurrences(
            of: "<[^>]+>",
            with: "",
            options: .regularExpression
        )

        cleaned = decodeHTMLEntities(cleaned)
        cleaned = cleaned
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")

        guard maxLength > 0, cleaned.count > maxLength else {
            return cleaned
        }

        let endIndex = cleaned.index(cleaned.startIndex, offsetBy: max(0, maxLength - 1))
        let prefix = cleaned[..<endIndex].trimmingCharacters(in: .whitespaces)
        return "\(prefix)…"
    }

    /// Parses AppleScript output formatted as records separated by `\u{1E}`, each with fields separated by `\u{1F}`:
    /// `id<field>title<field>folderName<field>dateString<field>body`
    /// where `dateString` is locale-independent `YYYY-MM-DD HH:MM`.
    public static func parseAppleNotesListOutput(
        _ output: String,
        calendar: Calendar = .current
    ) -> [QuickNoteItem] {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var items: [QuickNoteItem] = []
        var seenIDs = Set<String>()

        let records = trimmed.components(separatedBy: recordSeparator)
        for record in records {
            let cleanRecord = record.trimmingCharacters(in: .newlines)
            guard !cleanRecord.isEmpty else { continue }

            let fields = cleanRecord.components(separatedBy: fieldSeparator)
            guard fields.count >= 5 else { continue }

            let id = fields[0].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty, !seenIDs.contains(id) else { continue }

            let rawTitle = fields[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let title = rawTitle.isEmpty ? "Sem título" : rawTitle
            let rawFolder = fields[2].trimmingCharacters(in: .whitespacesAndNewlines)
            let folderName = rawFolder.isEmpty ? "Notas" : rawFolder
            let dateRaw = fields[3].trimmingCharacters(in: .whitespacesAndNewlines)
            let modifiedAt = parseNumericDate(dateRaw, calendar: calendar)
            let rawBody = fields[4...].joined(separator: fieldSeparator)

            var preview = stripHTMLToPreview(rawBody, maxLength: 140)
            if !rawTitle.isEmpty && preview.hasPrefix(rawTitle) {
                preview = String(preview.dropFirst(rawTitle.count))
                    .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "—-–:")))
            }

            seenIDs.insert(id)
            items.append(
                QuickNoteItem(
                    id: id,
                    title: title,
                    bodyPreview: preview,
                    modifiedAt: modifiedAt,
                    folderName: folderName,
                    isFromAppleNotes: true
                )
            )
        }

        return items
    }

    public static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    private static func decodeHTMLEntities(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
    }

    private static func parseNumericDate(_ raw: String, calendar: Calendar) -> Date? {
        guard !raw.isEmpty else { return nil }
        let parts = raw.components(separatedBy: " ")
        guard parts.count == 2 else { return nil }
        let dateParts = parts[0].components(separatedBy: "-")
        let timeParts = parts[1].components(separatedBy: ":")
        guard dateParts.count == 3, timeParts.count == 2,
              let year = Int(dateParts[0]),
              let month = Int(dateParts[1]),
              let day = Int(dateParts[2]),
              let hour = Int(timeParts[0]),
              let minute = Int(timeParts[1]) else {
            return nil
        }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components)
    }
}
