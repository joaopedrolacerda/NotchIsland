import Foundation

public enum MediaSource: String, Sendable, Equatable {
    case spotify
    case appleMusic
    case none

    public var displayName: String {
        switch self {
        case .spotify:
            return "Spotify"
        case .appleMusic:
            return "Apple Music"
        case .none:
            return "Sem mídia"
        }
    }

    public var bundleIdentifier: String? {
        switch self {
        case .spotify:
            return "com.spotify.client"
        case .appleMusic:
            return "com.apple.Music"
        case .none:
            return nil
        }
    }
}

public struct MediaTrack: Sendable, Equatable {
    public let source: MediaSource
    public let title: String
    public let artist: String
    public let album: String
    public let duration: Double
    public var position: Double
    public let isPlaying: Bool
    public let artworkURL: String?
    public let updatedAt: Date

    public init(
        source: MediaSource,
        title: String,
        artist: String,
        album: String,
        duration: Double,
        position: Double,
        isPlaying: Bool,
        artworkURL: String? = nil,
        updatedAt: Date = Date()
    ) {
        self.source = source
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = max(0, duration)
        self.position = min(max(0, position), max(0, duration))
        self.isPlaying = isPlaying
        self.artworkURL = artworkURL
        self.updatedAt = updatedAt
    }

    public var progress: Double {
        guard duration > 0 else { return 0 }
        return min(max(position / duration, 0), 1)
    }

    public func interpolatedPosition(at date: Date) -> Double {
        guard isPlaying else { return min(max(0, position), duration) }
        let elapsed = max(0, date.timeIntervalSince(updatedAt))
        guard duration > 0 else { return position + elapsed }
        return min(duration, max(0, position + elapsed))
    }

    public static func formatTime(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

public enum MediaParser {
    public static let unitSeparator = "\u{1F}"
    public static let fallbackSeparator = "|||"

    /// Parses AppleScript output formatted as:
    /// state<sep>title<sep>artist<sep>album<sep>duration<sep>position<sep>artworkURL
    ///
    /// Normalizes Spotify's millisecond duration to seconds; Apple Music duration is already in seconds.
    public static func parseDelimitedAppleScriptOutput(
        _ output: String,
        source: MediaSource,
        now: Date = Date()
    ) -> MediaTrack? {
        let trimmed = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, source != .none else { return nil }

        let separator = trimmed.contains(unitSeparator) ? unitSeparator : fallbackSeparator
        let fields = trimmed.components(separatedBy: separator)
        guard fields.count >= 6 else { return nil }

        let stateRaw = fields[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if stateRaw == "stopped" || stateRaw.isEmpty {
            return nil
        }
        let isPlaying = stateRaw == "playing"

        let title = fields[1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }

        let artist = fields[2].trimmingCharacters(in: .whitespacesAndNewlines)
        let album = fields[3].trimmingCharacters(in: .whitespacesAndNewlines)

        let rawDuration = parseLocalizedDouble(fields[4]) ?? 0
        let rawPosition = parseLocalizedDouble(fields[5]) ?? 0

        let durationSeconds: Double
        switch source {
        case .spotify:
            durationSeconds = rawDuration > 0 ? rawDuration / 1000.0 : 0
        case .appleMusic:
            durationSeconds = rawDuration
        case .none:
            durationSeconds = rawDuration
        }

        let artwork: String?
        if fields.count >= 7 {
            let candidate = fields[6].trimmingCharacters(in: .whitespacesAndNewlines)
            artwork = candidate.isEmpty || candidate == "missing value" ? nil : candidate
        } else {
            artwork = nil
        }

        return MediaTrack(
            source: source,
            title: title,
            artist: artist,
            album: album,
            duration: durationSeconds,
            position: rawPosition,
            isPlaying: isPlaying,
            artworkURL: artwork,
            updatedAt: now
        )
    }

    public static func parseNotificationUserInfo(
        title: String?,
        artist: String?,
        album: String?,
        durationSeconds: Double?,
        positionSeconds: Double? = nil,
        isPlaying: Bool,
        source: MediaSource,
        now: Date = Date()
    ) -> MediaTrack? {
        guard source != .none else { return nil }
        let cleanTitle = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !cleanTitle.isEmpty else { return nil }

        return MediaTrack(
            source: source,
            title: cleanTitle,
            artist: artist?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            album: album?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            duration: max(0, durationSeconds ?? 0),
            position: max(0, positionSeconds ?? 0),
            isPlaying: isPlaying,
            artworkURL: nil,
            updatedAt: now
        )
    }

    private static func parseLocalizedDouble(_ raw: String) -> Double? {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }
}
