import AppKit
import NotchIslandCore
import SwiftUI

struct MediaPlayerView: View {
    let media: MediaController
    var theme: NotchTheme = .obsidian

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: theme.cardFillHex).opacity(theme.cardFillOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color(hex: theme.borderHex).opacity(theme.borderOpacity * 0.7), lineWidth: 1)
                )

            if let track = media.currentTrack {
                activePlayerContent(track: track)
                    .padding(12)
            } else {
                idleContent
                    .padding(12)
            }
        }
    }

    private func activePlayerContent(track: MediaTrack) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                artworkView(source: track.source)

                VStack(alignment: .leading, spacing: 3) {
                    Text(track.source.displayName)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(track.source == .spotify ? Color.green : Color.pink)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule()
                                .fill((track.source == .spotify ? Color.green : Color.pink).opacity(0.16))
                        )

                    Text(track.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(track.artist.isEmpty ? track.album : track.artist)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }

            // Progress bar
            VStack(spacing: 4) {
                GeometryReader { geo in
                    let width = max(1, geo.size.width)
                    let fraction = track.duration > 0
                        ? min(max(media.displayPosition / track.duration, 0), 1)
                        : 0

                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.16))
                            .frame(height: 5)
                        Capsule()
                            .fill(Color.white.opacity(0.92))
                            .frame(width: width * fraction, height: 5)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard track.duration > 0 else { return }
                        let ratio = min(max(location.x / width, 0), 1)
                        media.seek(to: ratio * track.duration)
                    }
                }
                .frame(height: 8)

                HStack {
                    Text(MediaTrack.formatTime(media.displayPosition))
                    Spacer()
                    let remaining = max(0, track.duration - media.displayPosition)
                    Text("-\(MediaTrack.formatTime(remaining))")
                }
                .font(.system(size: 9.5, weight: .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(.white.opacity(0.5))
            }

            // Controls
            HStack(spacing: 22) {
                Button {
                    media.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.88))
                }
                .buttonStyle(.plain)

                Button {
                    media.playPause()
                } label: {
                    Image(systemName: track.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white))
                }
                .buttonStyle(.plain)

                Button {
                    media.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.88))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func artworkView(source: MediaSource) -> some View {
        Group {
            if let image = media.artworkImage {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    LinearGradient(
                        colors: source == .spotify
                            ? [Color.green.opacity(0.55), Color.black]
                            : [Color.pink.opacity(0.55), Color.purple.opacity(0.6)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "music.note")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
        }
        .frame(width: 54, height: 54)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var idleContent: some View {
        VStack(spacing: 10) {
            Image(systemName: "music.note.list")
                .font(.system(size: 24))
                .foregroundStyle(.white.opacity(0.45))

            Text("Nenhuma mídia tocando")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.88))

            if let error = media.automationError {
                Text(error)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            } else {
                Text("Abra um player para controlar por aqui")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.5))
            }

            HStack(spacing: 8) {
                Button {
                    media.launchSpotify()
                } label: {
                    Label("Spotify", systemImage: "play.circle.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.green.opacity(0.28), in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    media.launchAppleMusic()
                } label: {
                    Label("Music", systemImage: "music.note")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.pink.opacity(0.28), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}
