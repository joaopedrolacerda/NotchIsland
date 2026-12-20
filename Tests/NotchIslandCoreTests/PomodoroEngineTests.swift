import Testing
@testable import NotchIslandCore

@Suite("PomodoroEngine")
struct PomodoroEngineTests {
    @Test("Transitions through focus, short break, and long break on 4th session")
    func fullCycleTransitions() {
        var engine = PomodoroEngine()
        #expect(engine.phase == .focus)

        for cycle in 1...4 {
            engine.start()
            engine.adjustDuration(minutesDelta: -24) // 1 min = 60s
            #expect(engine.totalSeconds == 60)

            var completed = false
            for _ in 0..<60 {
                if engine.tick() {
                    completed = true
                    break
                }
            }
            #expect(completed == true)
            #expect(engine.isRunning == false)
            #expect(engine.completedFocusSessions == cycle)

            if cycle < 4 {
                #expect(engine.phase == .shortBreak)
            } else {
                #expect(engine.phase == .longBreak)
            }

            // Finish break to return to focus
            engine.start()
            let breakSteps = engine.remainingSeconds
            var breakCompleted = false
            for _ in 0..<breakSteps {
                if engine.tick() {
                    breakCompleted = true
                    break
                }
            }
            #expect(breakCompleted == true)
            #expect(engine.phase == .focus)
        }
    }

    @Test("Clamps duration adjustment between 1 and 90 minutes")
    func durationClamping() {
        var engine = PomodoroEngine()
        engine.adjustDuration(minutesDelta: -100)
        #expect(engine.totalSeconds == 60)

        engine.adjustDuration(minutesDelta: 200)
        #expect(engine.totalSeconds == 90 * 60)
    }

    @Test("Formats remaining time and progress correctly")
    func snapshotFormatting() {
        var engine = PomodoroEngine()
        #expect(engine.snapshot.formattedTime == "25:00")
        #expect(engine.snapshot.progress == 0)

        engine.start()
        engine.tick()
        #expect(engine.snapshot.formattedTime == "24:59")
        #expect(engine.snapshot.progress > 0)

        engine.reset()
        #expect(engine.snapshot.isRunning == false)
        #expect(engine.snapshot.formattedTime == "25:00")
    }

    @Test("Skip advances phase without incrementing completed sessions")
    func skipBehavior() {
        var engine = PomodoroEngine()
        engine.skip()
        #expect(engine.phase == .shortBreak)
        #expect(engine.completedFocusSessions == 0)
        engine.skip()
        #expect(engine.phase == .focus)
    }
}
