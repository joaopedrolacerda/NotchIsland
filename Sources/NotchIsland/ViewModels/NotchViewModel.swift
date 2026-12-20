import Foundation
import NotchIslandCore
import Observation
import SwiftUI

enum NotchTab: String, CaseIterable, Identifiable {
    case overview
    case pomodoro
    case calendar
    case notes
    case stickies

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview:
            return "Início"
        case .pomodoro:
            return "Foco"
        case .calendar:
            return "Agenda"
        case .notes:
            return "Notas"
        case .stickies:
            return "Post-its"
        }
    }

    var iconName: String {
        switch self {
        case .overview:
            return "house.fill"
        case .pomodoro:
            return "timer"
        case .calendar:
            return "calendar"
        case .notes:
            return "doc.text.fill"
        case .stickies:
            return "square.on.square.fill"
        }
    }
}

@MainActor
@Observable
final class NotchViewModel {
    private static let themeDefaultsKey = "NotchIsland.selectedTheme"

    var isExpanded: Bool = false
    var isPinned: Bool = false
    var isEditingText: Bool = false
    var isThemePickerVisible: Bool = false
    var selectedTab: NotchTab = .overview
    var selectedTheme: NotchTheme {
        didSet {
            UserDefaults.standard.set(selectedTheme.rawValue, forKey: Self.themeDefaultsKey)
        }
    }
    var metrics: NotchScreenMetrics = NotchScreenMetrics(
        screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
        notchWidth: 190,
        notchHeight: 32,
        hasHardwareNotch: false
    )
    var bannerMessage: String?

    let media = MediaController()
    let pomodoro = PomodoroController()
    let calendar = CalendarController()
    let notes = QuickNotesController()
    let stickies = StickyNotesController()
    let launchAtLogin = LaunchAtLoginController()

    var onRequestKeyFocus: (() -> Void)?

    private var peekTask: Task<Void, Never>?

    var hasUrgentMeeting: Bool {
        guard let event = calendar.nextEvent else { return false }
        return event.isStartingSoon(withinMinutes: 15)
    }

    var hasLiveActivity: Bool {
        (media.currentTrack?.isPlaying == true) || pomodoro.snapshot.isRunning || hasUrgentMeeting
    }

    var displayState: NotchDisplayState {
        if isExpanded {
            return .expanded
        }
        return hasLiveActivity ? .collapsedWithWings : .collapsed
    }

    init() {
        self.selectedTheme = NotchTheme.fromStorageKey(
            UserDefaults.standard.string(forKey: Self.themeDefaultsKey)
        )
        pomodoro.onPhaseCompleted = { [weak self] completedPhase in
            guard let self else { return }
            self.selectedTab = .pomodoro
            self.peek(message: completedPhase.completionMessage, duration: 4.5)
        }
    }

    func startServices() {
        media.start()
        calendar.start()
        notes.start()
        launchAtLogin.configureDefaultOnLaunch()
    }

    func stopServices() {
        peekTask?.cancel()
        media.stop()
        pomodoro.stop()
        calendar.stop()
        notes.stop()
    }

    func openQuickNoteComposer() {
        selectedTab = .notes
        expand()
        onRequestKeyFocus?()
    }

    func openStickyComposer() {
        selectedTab = .stickies
        expand()
        onRequestKeyFocus?()
    }

    func expand() {
        guard !isExpanded else { return }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
            isExpanded = true
        }
    }

    func collapse() {
        guard isExpanded else { return }
        peekTask?.cancel()
        bannerMessage = nil
        isEditingText = false
        isThemePickerVisible = false
        withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
            isExpanded = false
        }
    }

    func togglePin() {
        isPinned.toggle()
        if isPinned && !isExpanded {
            expand()
        }
    }

    func peek(message: String, duration: TimeInterval = 4.0) {
        peekTask?.cancel()
        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
            bannerMessage = message
            isExpanded = true
        }

        peekTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            guard let self, !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
                self.bannerMessage = nil
                if !self.isPinned {
                    self.isExpanded = false
                }
            }
        }
    }
}
