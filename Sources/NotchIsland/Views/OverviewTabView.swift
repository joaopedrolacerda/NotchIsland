import AppKit
import NotchIslandCore
import SwiftUI

struct OverviewTabView: View {
    @Bindable var viewModel: NotchViewModel

    var body: some View {
        HStack(spacing: 10) {
            // Left Bento column (~56%): Media Player
            MediaPlayerView(media: viewModel.media, theme: viewModel.selectedTheme)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .layoutPriority(1)

            // Right Bento column (~44%): Pomodoro + Next Calendar Event
            VStack(spacing: 10) {
                pomodoroMiniCard
                nextEventMiniCard
            }
            .frame(width: 204)
        }
    }

    private var pomodoroMiniCard: some View {
        let snap = viewModel.pomodoro.snapshot
        let theme = viewModel.selectedTheme
        let accent = snap.phase == .focus ? Color(hex: theme.accentHex) : Color(hex: theme.secondaryAccentHex)

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                HStack(spacing: 4) {
                    Circle()
                        .fill(accent)
                        .frame(width: 6, height: 6)
                    Text(snap.phase.displayName)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        viewModel.selectedTab = .pomodoro
                    }
                } label: {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
            }

            HStack(alignment: .center) {
                Text(snap.formattedTime)
                    .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)

                Spacer()

                HStack(spacing: 6) {
                    Button {
                        viewModel.pomodoro.toggle()
                    } label: {
                        Image(systemName: snap.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(accent))
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.pomodoro.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(width: 24, height: 24)
                            .background(Circle().fill(Color.white.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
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

    private var nextEventMiniCard: some View {
        let theme = viewModel.selectedTheme
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("PRÓXIMO")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white.opacity(0.45))
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        viewModel.selectedTab = .calendar
                    }
                } label: {
                    Text("Agenda")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
            }

            switch viewModel.calendar.authorizationState {
            case .notDetermined:
                Button {
                    viewModel.calendar.requestAccess()
                } label: {
                    Label("Conectar Calendário", systemImage: "calendar.badge.plus")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color.blue.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            case .denied:
                Button {
                    viewModel.calendar.openSystemCalendarSettings()
                } label: {
                    Label("Liberar nos Ajustes", systemImage: "lock.fill")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            case .authorized:
                if let event = viewModel.calendar.nextEvent {
                    HStack(spacing: 7) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(Color(hex: event.calendarColorHex))
                            .frame(width: 3, height: 28)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(event.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(CalendarTimeFormatter.relativeLabel(for: event))
                                .font(.system(size: 10))
                                .foregroundStyle(event.isStartingSoon() ? Color.orange : .white.opacity(0.55))
                        }

                        Spacer(minLength: 0)

                        if let url = event.meetingURL {
                            Button {
                                NSWorkspace.shared.open(url)
                            } label: {
                                Text("Entrar")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.blue, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    Text("Agenda livre por hoje")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        .padding(10)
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
