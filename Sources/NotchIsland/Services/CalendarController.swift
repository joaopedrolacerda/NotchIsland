import AppKit
import EventKit
import Foundation
import NotchIslandCore
import Observation

enum CalendarAuthorizationState: Sendable, Equatable {
    case notDetermined
    case authorized
    case denied
}

@MainActor
@Observable
final class CalendarController {
    private(set) var authorizationState: CalendarAuthorizationState = .notDetermined
    private(set) var upcomingEvents: [CalendarEventItem] = []

    var nextEvent: CalendarEventItem? {
        upcomingEvents.first
    }

    private let eventStore = EKEventStore()
    private var storeObserver: NSObjectProtocol?
    private var refreshTimer: Timer?

    func start() {
        updateAuthorizationState()
        if authorizationState == .authorized {
            loadEvents()
        }

        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.authorizationState == .authorized else { return }
                self.loadEvents()
            }
        }

        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.updateAuthorizationState()
                if self.authorizationState == .authorized {
                    self.loadEvents()
                }
            }
        }
    }

    func stop() {
        if let storeObserver {
            NotificationCenter.default.removeObserver(storeObserver)
            self.storeObserver = nil
        }
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func requestAccess() {
        Task { [weak self] in
            guard let self else { return }
            let granted = (try? await self.eventStore.requestFullAccessToEvents()) ?? false
            self.updateAuthorizationState()
            if granted || self.authorizationState == .authorized {
                self.loadEvents()
            }
        }
    }

    func refresh() {
        updateAuthorizationState()
        if authorizationState == .authorized {
            loadEvents()
        }
    }

    func openSystemCalendarSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func updateAuthorizationState() {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess, .authorized:
            authorizationState = .authorized
        case .denied, .restricted, .writeOnly:
            authorizationState = .denied
        case .notDetermined:
            authorizationState = .notDetermined
        @unknown default:
            authorizationState = .notDetermined
        }
    }

    private func loadEvents() {
        let calendar = Calendar.current
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        guard let endOfTomorrow = calendar.date(byAdding: .day, value: 2, to: startOfToday) else {
            return
        }

        let predicate = eventStore.predicateForEvents(
            withStart: now,
            end: endOfTomorrow,
            calendars: nil
        )
        let events = eventStore.events(matching: predicate)
            .filter { $0.endDate > now }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay {
                    return !lhs.isAllDay
                }
                return lhs.startDate < rhs.startDate
            }

        upcomingEvents = events.prefix(20).map { event in
            let meetingURL = MeetingLinkExtractor.extractMeetingURL(
                eventURL: event.url,
                location: event.location,
                notes: event.notes
            )
            let colorHex = Self.hexString(from: event.calendar.cgColor)
            let identifier = "\(event.eventIdentifier ?? UUID().uuidString)-\(event.startDate.timeIntervalSince1970)"
            return CalendarEventItem(
                id: identifier,
                title: event.title?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                    ? event.title
                    : "Sem título",
                startDate: event.startDate,
                endDate: event.endDate,
                isAllDay: event.isAllDay,
                calendarName: event.calendar.title,
                calendarColorHex: colorHex,
                location: event.location,
                meetingURL: meetingURL
            )
        }
    }

    private static func hexString(from cgColor: CGColor?) -> String {
        guard let cgColor,
              let nsColor = NSColor(cgColor: cgColor)?.usingColorSpace(.deviceRGB) else {
            return "#3B82F6"
        }
        let r = Int(round(nsColor.redComponent * 255))
        let g = Int(round(nsColor.greenComponent * 255))
        let b = Int(round(nsColor.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
