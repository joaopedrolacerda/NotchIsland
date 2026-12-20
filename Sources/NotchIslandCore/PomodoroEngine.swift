import Foundation

public enum PomodoroPhase: String, CaseIterable, Sendable, Equatable {
    case focus
    case shortBreak
    case longBreak

    public var displayName: String {
        switch self {
        case .focus:
            return "Foco"
        case .shortBreak:
            return "Pausa Curta"
        case .longBreak:
            return "Pausa Longa"
        }
    }

    public var shortName: String {
        switch self {
        case .focus:
            return "Foco"
        case .shortBreak:
            return "Curta"
        case .longBreak:
            return "Longa"
        }
    }

    public var defaultDurationSeconds: Int {
        switch self {
        case .focus:
            return 25 * 60
        case .shortBreak:
            return 5 * 60
        case .longBreak:
            return 15 * 60
        }
    }

    public var completionMessage: String {
        switch self {
        case .focus:
            return "Foco concluído! Hora da pausa."
        case .shortBreak:
            return "Pausa encerrada! Pronto para focar."
        case .longBreak:
            return "Pausa longa encerrada! Vamos retomar."
        }
    }
}

public struct PomodoroSnapshot: Sendable, Equatable {
    public let phase: PomodoroPhase
    public let isRunning: Bool
    public let remainingSeconds: Int
    public let totalSeconds: Int
    public let completedFocusSessions: Int

    public init(
        phase: PomodoroPhase,
        isRunning: Bool,
        remainingSeconds: Int,
        totalSeconds: Int,
        completedFocusSessions: Int
    ) {
        self.phase = phase
        self.isRunning = isRunning
        self.remainingSeconds = remainingSeconds
        self.totalSeconds = totalSeconds
        self.completedFocusSessions = completedFocusSessions
    }

    public var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        let elapsed = Double(totalSeconds - remainingSeconds)
        return min(max(elapsed / Double(totalSeconds), 0), 1)
    }

    public var formattedTime: String {
        let clamped = max(0, remainingSeconds)
        let minutes = clamped / 60
        let seconds = clamped % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

public struct PomodoroEngine: Sendable, Equatable {
    public static let minDurationMinutes = 1
    public static let maxDurationMinutes = 90
    public static let sessionsBeforeLongBreak = 4

    public private(set) var phase: PomodoroPhase
    public private(set) var isRunning: Bool = false
    public private(set) var remainingSeconds: Int
    public private(set) var totalSeconds: Int
    public private(set) var completedFocusSessions: Int = 0
    private var customDurations: [PomodoroPhase: Int] = [:]

    public init(initialPhase: PomodoroPhase = .focus) {
        self.phase = initialPhase
        let seconds = initialPhase.defaultDurationSeconds
        self.totalSeconds = seconds
        self.remainingSeconds = seconds
    }

    public var snapshot: PomodoroSnapshot {
        PomodoroSnapshot(
            phase: phase,
            isRunning: isRunning,
            remainingSeconds: remainingSeconds,
            totalSeconds: totalSeconds,
            completedFocusSessions: completedFocusSessions
        )
    }

    public func durationSeconds(for phase: PomodoroPhase) -> Int {
        customDurations[phase] ?? phase.defaultDurationSeconds
    }

    public mutating func start() {
        if remainingSeconds <= 0 {
            remainingSeconds = totalSeconds
        }
        isRunning = true
    }

    public mutating func pause() {
        isRunning = false
    }

    public mutating func toggle() {
        if isRunning {
            pause()
        } else {
            start()
        }
    }

    public mutating func reset() {
        isRunning = false
        totalSeconds = durationSeconds(for: phase)
        remainingSeconds = totalSeconds
    }

    public mutating func selectPhase(_ newPhase: PomodoroPhase) {
        phase = newPhase
        isRunning = false
        totalSeconds = durationSeconds(for: newPhase)
        remainingSeconds = totalSeconds
    }

    public mutating func adjustDuration(minutesDelta: Int) {
        let currentMinutes = max(Self.minDurationMinutes, durationSeconds(for: phase) / 60)
        let clampedMinutes = min(
            Self.maxDurationMinutes,
            max(Self.minDurationMinutes, currentMinutes + minutesDelta)
        )
        let newTotal = clampedMinutes * 60
        customDurations[phase] = newTotal
        totalSeconds = newTotal
        if !isRunning {
            remainingSeconds = newTotal
        } else {
            remainingSeconds = min(remainingSeconds, newTotal)
        }
    }

    /// Advances the timer to the next phase immediately (without incrementing completedFocusSessions).
    public mutating func skip() {
        let next = nextPhaseAfter(phase, completedFocusSessions: completedFocusSessions)
        selectPhase(next)
    }

    /// Ticks one second when running. Returns true if the active phase just completed.
    @discardableResult
    public mutating func tick() -> Bool {
        guard isRunning else { return false }
        if remainingSeconds > 1 {
            remainingSeconds -= 1
            return false
        }

        // Phase completed
        let finishedPhase = phase
        isRunning = false
        if finishedPhase == .focus {
            completedFocusSessions += 1
        }
        let next = nextPhaseAfter(finishedPhase, completedFocusSessions: completedFocusSessions)
        phase = next
        totalSeconds = durationSeconds(for: next)
        remainingSeconds = totalSeconds
        return true
    }

    private func nextPhaseAfter(_ current: PomodoroPhase, completedFocusSessions: Int) -> PomodoroPhase {
        switch current {
        case .focus:
            if completedFocusSessions > 0 && completedFocusSessions % Self.sessionsBeforeLongBreak == 0 {
                return .longBreak
            }
            return .shortBreak
        case .shortBreak, .longBreak:
            return .focus
        }
    }
}
