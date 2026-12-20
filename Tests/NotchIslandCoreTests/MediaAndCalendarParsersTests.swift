import Foundation
import Testing
@testable import NotchIslandCore

@Suite("MediaAndCalendarParsers")
struct MediaAndCalendarParsersTests {
    @Test("Parses Spotify output converting milliseconds to seconds")
    func parseSpotifyOutput() {
        let sep = MediaParser.unitSeparator
        let raw = "playing\(sep)Blinding Lights\(sep)The Weeknd\(sep)After Hours\(sep)200040\(sep)42,5\(sep)https://i.scdn.co/image/abc"
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        let track = MediaParser.parseDelimitedAppleScriptOutput(raw, source: .spotify, now: now)
        #expect(track != nil)
        #expect(track?.source == .spotify)
        #expect(track?.title == "Blinding Lights")
        #expect(track?.artist == "The Weeknd")
        #expect(track?.album == "After Hours")
        #expect(track?.isPlaying == true)
        #expect(abs((track?.duration ?? 0) - 200.04) < 0.001)
        #expect(abs((track?.position ?? 0) - 42.5) < 0.001)
        #expect(track?.artworkURL == "https://i.scdn.co/image/abc")
    }

    @Test("Parses Apple Music output preserving seconds duration")
    func parseAppleMusicOutput() {
        let raw = "paused|||Midnight City|||M83|||Hurry Up, We're Dreaming|||243.8|||100.2|||"
        let track = MediaParser.parseDelimitedAppleScriptOutput(raw, source: .appleMusic)
        #expect(track != nil)
        #expect(track?.source == .appleMusic)
        #expect(track?.isPlaying == false)
        #expect(abs((track?.duration ?? 0) - 243.8) < 0.001)
        #expect(abs((track?.position ?? 0) - 100.2) < 0.001)
        #expect(track?.artworkURL == nil)
    }

    @Test("Returns nil for stopped playback state")
    func parseStoppedState() {
        #expect(MediaParser.parseDelimitedAppleScriptOutput("stopped", source: .spotify) == nil)
        #expect(MediaParser.parseDelimitedAppleScriptOutput("", source: .appleMusic) == nil)
    }

    @Test("Interpolates playback position while playing")
    func interpolatePosition() {
        let start = Date(timeIntervalSince1970: 1000)
        let track = MediaTrack(
            source: .spotify,
            title: "Song",
            artist: "Artist",
            album: "Album",
            duration: 100,
            position: 20,
            isPlaying: true,
            updatedAt: start
        )
        #expect(track.interpolatedPosition(at: start.addingTimeInterval(15)) == 35)
        #expect(track.interpolatedPosition(at: start.addingTimeInterval(500)) == 100)
        #expect(MediaTrack.formatTime(125.9) == "2:05")
    }

    @Test("Extracts Google Meet, Zoom, and Teams links from event metadata")
    func extractMeetingLinks() {
        let meet = MeetingLinkExtractor.extractMeetingURL(
            eventURL: nil,
            location: "Online",
            notes: "Link da call: https://meet.google.com/abc-defg-hij obrigado"
        )
        #expect(meet?.absoluteString == "https://meet.google.com/abc-defg-hij")

        let zoom = MeetingLinkExtractor.extractMeetingURL(
            eventURL: URL(string: "https://us02web.zoom.us/j/123456789"),
            location: nil,
            notes: nil
        )
        #expect(zoom?.host == "us02web.zoom.us")

        let teams = MeetingLinkExtractor.extractMeetingURL(
            eventURL: nil,
            location: "https://teams.microsoft.com/l/meetup-join/123",
            notes: nil
        )
        #expect(teams?.host == "teams.microsoft.com")

        let ignored = MeetingLinkExtractor.extractMeetingURL(
            eventURL: URL(string: "https://example.com/docs"),
            location: nil,
            notes: "Ver agenda em https://google.com"
        )
        #expect(ignored == nil)
    }

    @Test("Formats relative labels in Portuguese")
    func calendarRelativeFormatting() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let soon = CalendarEventItem(
            id: "1",
            title: "Daily",
            startDate: now.addingTimeInterval(12 * 60),
            endDate: now.addingTimeInterval(42 * 60),
            isAllDay: false,
            calendarName: "Trabalho",
            calendarColorHex: "#3B82F6"
        )
        #expect(soon.isStartingSoon(referenceDate: now, withinMinutes: 15))
        #expect(CalendarTimeFormatter.relativeLabel(for: soon, now: now) == "em 12 min")
        #expect(CalendarTimeFormatter.compactBadge(for: soon, now: now) == "12m")

        let active = CalendarEventItem(
            id: "2",
            title: "Review",
            startDate: now.addingTimeInterval(-5 * 60),
            endDate: now.addingTimeInterval(25 * 60),
            isAllDay: false,
            calendarName: "Trabalho",
            calendarColorHex: "#10B981"
        )
        #expect(active.isInProgress(referenceDate: now))
        #expect(CalendarTimeFormatter.relativeLabel(for: active, now: now) == "Agora")
    }
}
