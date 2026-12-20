import AppKit
import Foundation
import NotchIslandCore
import Observation

@MainActor
@Observable
final class PomodoroController {
    private var engine: PomodoroEngine
    private(set) var snapshot: PomodoroSnapshot
    private var timer: Timer?

    var onPhaseCompleted: ((PomodoroPhase) -> Void)?

    init() {
        let initialEngine = PomodoroEngine()
        self.engine = initialEngine
        self.snapshot = initialEngine.snapshot
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func start() {
        engine.start()
        syncSnapshot()
        ensureTimerRunning()
    }

    func pause() {
        engine.pause()
        syncSnapshot()
        stop()
    }

    func toggle() {
        if engine.isRunning {
            pause()
        } else {
            start()
        }
    }

    func reset() {
        engine.reset()
        syncSnapshot()
        stop()
    }

    func selectPhase(_ phase: PomodoroPhase) {
        engine.selectPhase(phase)
        syncSnapshot()
        stop()
    }

    func adjustDuration(minutesDelta: Int) {
        engine.adjustDuration(minutesDelta: minutesDelta)
        syncSnapshot()
    }

    func skip() {
        engine.skip()
        syncSnapshot()
        stop()
    }

    private func ensureTimerRunning() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handleTick()
            }
        }
    }

    private func handleTick() {
        let finishedPhase = engine.phase
        let completed = engine.tick()
        syncSnapshot()
        if completed {
            stop()
            NSSound(named: NSSound.Name("Glass"))?.play()
            onPhaseCompleted?(finishedPhase)
        }
    }

    private func syncSnapshot() {
        snapshot = engine.snapshot
    }
}
