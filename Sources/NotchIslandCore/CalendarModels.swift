import Foundation

public struct CalendarEventItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool
    public let calendarName: String
    public let calendarColorHex: String
    public let location: String?
    public let meetingURL: URL?

    public init(
        id: String,
        title: String,
        startDate: Date,
        endDate: Date,
        isAllDay: Bool,
        calendarName: String,
        calendarColorHex: String,
        location: String? = nil,
        meetingURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
        self.calendarName = calendarName
        self.calendarColorHex = calendarColorHex
        self.location = location
        self.meetingURL = meetingURL
    }

    public func isStartingSoon(referenceDate: Date = Date(), withinMinutes: Int = 15) -> Bool {
        guard !isAllDay else { return false }
        let delta = startDate.timeIntervalSince(referenceDate)
        if delta <= 0 && endDate > referenceDate {
            return true
        }
        return delta > 0 && delta <= TimeInterval(withinMinutes * 60)
    }

    public func isInProgress(referenceDate: Date = Date()) -> Bool {
        guard !isAllDay else { return false }
        return startDate <= referenceDate && endDate > referenceDate
    }
}

public enum MeetingLinkExtractor {
    private static let supportedHostSuffixes = [
        "meet.google.com",
        "zoom.us",
        "teams.microsoft.com",
        "teams.live.com",
        "webex.com",
        "facetime.apple.com"
    ]

    public static func extractMeetingURL(
        eventURL: URL?,
        location: String?,
        notes: String?
    ) -> URL? {
        if let eventURL, isSupportedMeetingURL(eventURL) {
            return eventURL
        }
        if let location, let found = findFirstSupportedURL(in: location) {
            return found
        }
        if let notes, let found = findFirstSupportedURL(in: notes) {
            return found
        }
        return nil
    }

    public static func isSupportedMeetingURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http" else {
            return false
        }
        guard let host = url.host?.lowercased() else { return false }
        return supportedHostSuffixes.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    private static func findFirstSupportedURL(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        for match in detector.matches(in: text, options: [], range: range) {
            if let url = match.url, isSupportedMeetingURL(url) {
                return url
            }
        }
        return nil
    }
}

public enum CalendarTimeFormatter {
    public static func relativeLabel(
        for event: CalendarEventItem,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        if event.isAllDay {
            if calendar.isDate(event.startDate, inSameDayAs: now) {
                return "Hoje"
            }
            if calendar.isDateInTomorrow(event.startDate) {
                return "Amanhã"
            }
            return shortDateString(event.startDate)
        }

        if event.startDate <= now && event.endDate > now {
            return "Agora"
        }

        let delta = event.startDate.timeIntervalSince(now)
        if delta < 0 {
            return "Encerrado"
        }

        let minutes = Int(ceil(delta / 60.0))
        if minutes < 1 {
            return "Agora"
        }
        if minutes < 60 {
            return "em \(minutes) min"
        }

        if !calendar.isDate(event.startDate, inSameDayAs: now) &&
            calendar.isDate(event.startDate, inSameDayAs: calendar.date(byAdding: .day, value: 1, to: now) ?? now) {
            return "Amanhã"
        }

        let hours = Int(round(delta / 3600.0))
        return "em \(hours) h"
    }

    public static func compactBadge(for event: CalendarEventItem, now: Date = Date()) -> String {
        if event.startDate <= now && event.endDate > now {
            return "Agora"
        }
        let minutes = max(1, Int(ceil(event.startDate.timeIntervalSince(now) / 60.0)))
        if minutes < 60 {
            return "\(minutes)m"
        }
        let hours = Int(round(Double(minutes) / 60.0))
        return "\(hours)h"
    }

    public static func timeRange(for event: CalendarEventItem, locale: Locale = Locale(identifier: "pt_BR")) -> String {
        if event.isAllDay {
            return "Dia inteiro"
        }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "HH:mm"
        return "\(formatter.string(from: event.startDate)) – \(formatter.string(from: event.endDate))"
    }

    private static func shortDateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.dateFormat = "dd/MM"
        return formatter.string(from: date)
    }
}
