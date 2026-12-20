import NotchIslandCore
import SwiftUI

struct CollapsedNotchView: View {
    let viewModel: NotchViewModel

    private var isPlayingMedia: Bool {
        viewModel.media.currentTrack?.isPlaying == true
    }

    private var isPomodoroRunning: Bool {
        viewModel.pomodoro.snapshot.isRunning
    }

    private var urgentEvent: CalendarEventItem? {
        guard let next = viewModel.calendar.nextEvent,
              next.isStartingSoon(withinMinutes: 15) else {
            return nil
        }
        return next
    }

    var body: some View {
        HStack(spacing: 0) {
            if viewModel.hasLiveActivity {
                leftWing
                    .frame(width: NotchScreenMetrics.defaultWingWidth, height: viewModel.metrics.notchHeight)
                    .padding(.leading, 2)
            }

            // Physical notch / camera dead zone
            Color.clear
                .frame(width: viewModel.metrics.notchWidth, height: viewModel.metrics.notchHeight)

            if viewModel.hasLiveActivity {
                rightWing
                    .frame(width: NotchScreenMetrics.defaultWingWidth, height: viewModel.metrics.notchHeight)
                    .padding(.trailing, 2)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var leftWing: some View {
        HStack {
            if isPlayingMedia {
                if let art = viewModel.media.artworkImage {
                    Image(nsImage: art)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            } else if isPomodoroRunning {
                Image(systemName: viewModel.pomodoro.snapshot.phase == .focus ? "flame.fill" : "cup.and.saucer.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(viewModel.pomodoro.snapshot.phase == .focus ? Color.orange : Color.mint)
            } else if let event = urgentEvent {
                Circle()
                    .fill(Color(hex: event.calendarColorHex))
                    .frame(width: 8, height: 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    @ViewBuilder
    private var rightWing: some View {
        HStack {
            if isPlayingMedia {
                MiniEqualizerView()
            } else if isPomodoroRunning {
                Text(viewModel.pomodoro.snapshot.formattedTime)
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(viewModel.pomodoro.snapshot.phase == .focus ? Color.orange : Color.mint)
            } else if let event = urgentEvent {
                Text(CalendarTimeFormatter.compactBadge(for: event))
                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.92))
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

struct MiniEqualizerView: View {
    @State private var phase = false

    var body: some View {
        HStack(spacing: 2.2) {
            Capsule()
                .fill(Color.green.opacity(0.95))
                .frame(width: 2.6, height: phase ? 12 : 5)
            Capsule()
                .fill(Color.green.opacity(0.95))
                .frame(width: 2.6, height: phase ? 6 : 13)
            Capsule()
                .fill(Color.green.opacity(0.95))
                .frame(width: 2.6, height: phase ? 11 : 4)
        }
        .frame(height: 14, alignment: .center)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) {
                phase = true
            }
        }
    }
}
