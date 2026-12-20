import NotchIslandCore
import SwiftUI

struct PomodoroTabView: View {
    let pomodoro: PomodoroController
    var theme: NotchTheme = .obsidian

    private var accent: Color {
        pomodoro.snapshot.phase == .focus
            ? Color(hex: theme.accentHex)
            : Color(hex: theme.secondaryAccentHex)
    }

    var body: some View {
        let snap = pomodoro.snapshot

        HStack(spacing: 20) {
            // Circular progress ring
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 7)
                Circle()
                    .trim(from: 0, to: snap.progress)
                    .stroke(accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.35), value: snap.progress)

                VStack(spacing: 2) {
                    Text(snap.formattedTime)
                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text(snap.phase.displayName.uppercased())
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(accent.opacity(0.95))
                }
            }
            .frame(width: 118, height: 118)
            .padding(.leading, 8)

            // Controls column
            VStack(alignment: .leading, spacing: 11) {
                // Phase selector
                HStack(spacing: 6) {
                    ForEach(PomodoroPhase.allCases, id: \.self) { phase in
                        Button {
                            pomodoro.selectPhase(phase)
                        } label: {
                            Text(phase.shortName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(snap.phase == phase ? .black : .white.opacity(0.75))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(
                                    Capsule()
                                        .fill(
                                            snap.phase == phase
                                                ? (phase == .focus ? Color(hex: theme.accentHex) : Color(hex: theme.secondaryAccentHex))
                                                : Color.white.opacity(0.1)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Duration adjust + completed session dots
                HStack(spacing: 10) {
                    Button {
                        pomodoro.adjustDuration(minutesDelta: -5)
                    } label: {
                        Text("-5m")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        pomodoro.adjustDuration(minutesDelta: 5)
                    } label: {
                        Text("+5m")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    HStack(spacing: 5) {
                        ForEach(0..<PomodoroEngine.sessionsBeforeLongBreak, id: \.self) { idx in
                            let filled = idx < (snap.completedFocusSessions % PomodoroEngine.sessionsBeforeLongBreak)
                                || (snap.completedFocusSessions > 0
                                    && snap.completedFocusSessions % PomodoroEngine.sessionsBeforeLongBreak == 0
                                    && snap.phase == .longBreak)
                            Circle()
                                .fill(filled ? Color(hex: theme.accentHex) : Color.white.opacity(0.18))
                                .frame(width: 7, height: 7)
                        }
                    }
                    .help("Sessões de foco concluídas: \(snap.completedFocusSessions)")
                }

                // Transport buttons
                HStack(spacing: 10) {
                    Button {
                        pomodoro.toggle()
                    } label: {
                        Label(
                            snap.isRunning ? "Pausar" : "Iniciar",
                            systemImage: snap.isRunning ? "pause.fill" : "play.fill"
                        )
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(accent, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        pomodoro.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                    .help("Reiniciar fase")

                    Button {
                        pomodoro.skip()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 32, height: 32)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                    .help("Pular para próxima fase")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: theme.cardFillHex).opacity(theme.cardFillOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(hex: theme.borderHex).opacity(theme.borderOpacity * 0.7), lineWidth: 1)
                )
        )
    }
}
