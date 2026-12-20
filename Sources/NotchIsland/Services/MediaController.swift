import AppKit
import Foundation
import NotchIslandCore
import Observation

@MainActor
@Observable
final class MediaController {
    private(set) var currentTrack: MediaTrack?
    private(set) var artworkImage: NSImage?
    private(set) var isSpotifyRunning: Bool = false
    private(set) var isMusicRunning: Bool = false
    private(set) var automationError: String?
    private(set) var displayPosition: Double = 0

    private var spotifyObserver: NSObjectProtocol?
    private var musicObserver: NSObjectProtocol?
    private var syncTimer: Timer?
    private var progressTimer: Timer?
    private var lastArtworkURL: String?
    private var lastAppleMusicTrackKey: String?
    private var artworkCache: [String: NSImage] = [:]
    private var artworkTask: Task<Void, Never>?
    private var isFetching = false

    func start() {
        updateRunningApps()
        subscribeToNotifications()
        startTimers()
        Task { await refreshState() }
    }

    func stop() {
        if let spotifyObserver {
            DistributedNotificationCenter.default().removeObserver(spotifyObserver)
            self.spotifyObserver = nil
        }
        if let musicObserver {
            DistributedNotificationCenter.default().removeObserver(musicObserver)
            self.musicObserver = nil
        }
        syncTimer?.invalidate()
        syncTimer = nil
        progressTimer?.invalidate()
        progressTimer = nil
        artworkTask?.cancel()
    }

    func playPause() {
        updateRunningApps()
        let source = activeCommandSource()
        guard let script = commandScript(for: source, command: "playpause") else { return }
        runCommandAndRefresh(script)
    }

    func nextTrack() {
        updateRunningApps()
        let source = activeCommandSource()
        guard let script = commandScript(for: source, command: "next track") else { return }
        runCommandAndRefresh(script)
    }

    func previousTrack() {
        updateRunningApps()
        let source = activeCommandSource()
        guard let script = commandScript(for: source, command: "previous track") else { return }
        runCommandAndRefresh(script)
    }

    func seek(to seconds: Double) {
        guard let track = currentTrack else { return }
        let clamped = min(max(0, seconds), max(0, track.duration))
        displayPosition = clamped
        currentTrack = MediaTrack(
            source: track.source,
            title: track.title,
            artist: track.artist,
            album: track.album,
            duration: track.duration,
            position: clamped,
            isPlaying: track.isPlaying,
            artworkURL: track.artworkURL,
            updatedAt: Date()
        )

        let formatted = String(format: "%.2f", clamped)
        let script: String
        switch track.source {
        case .spotify:
            script = "tell application \"Spotify\" to set player position to \(formatted)"
        case .appleMusic:
            script = "tell application \"Music\" to set player position to \(formatted)"
        case .none:
            return
        }
        runCommandAndRefresh(script)
    }

    func launchSpotify() {
        launchApp(bundleID: "com.spotify.client")
    }

    func launchAppleMusic() {
        launchApp(bundleID: "com.apple.Music")
    }

    func refreshState() async {
        updateRunningApps()
        guard !isFetching else { return }
        isFetching = true
        defer { isFetching = false }

        var spotifyTrack: MediaTrack?
        var musicTrack: MediaTrack?
        var latestError: String?

        if isSpotifyRunning {
            let result = await Self.runOsascript(Self.spotifyFetchScript)
            switch result {
            case .success(let output):
                spotifyTrack = MediaParser.parseDelimitedAppleScriptOutput(output, source: .spotify)
            case .failure(let message):
                latestError = message
            }
        }

        if isMusicRunning {
            let result = await Self.runOsascript(Self.appleMusicFetchScript)
            switch result {
            case .success(let output):
                musicTrack = MediaParser.parseDelimitedAppleScriptOutput(output, source: .appleMusic)
            case .failure(let message):
                if latestError == nil {
                    latestError = message
                }
            }
        }

        let chosen = selectPreferredTrack(spotify: spotifyTrack, music: musicTrack)
        if let chosen {
            automationError = nil
            applyTrack(chosen)
        } else {
            currentTrack = nil
            displayPosition = 0
            artworkImage = nil
            lastArtworkURL = nil
            lastAppleMusicTrackKey = nil
            automationError = (isSpotifyRunning || isMusicRunning) ? latestError : nil
        }
    }

    private func selectPreferredTrack(spotify: MediaTrack?, music: MediaTrack?) -> MediaTrack? {
        if let spotify, spotify.isPlaying { return spotify }
        if let music, music.isPlaying { return music }
        if let currentSource = currentTrack?.source {
            if currentSource == .spotify, let spotify { return spotify }
            if currentSource == .appleMusic, let music { return music }
        }
        return spotify ?? music
    }

    private func applyTrack(_ track: MediaTrack) {
        currentTrack = track
        displayPosition = track.interpolatedPosition(at: Date())

        switch track.source {
        case .spotify:
            lastAppleMusicTrackKey = nil
            loadSpotifyArtwork(urlString: track.artworkURL)
        case .appleMusic:
            lastArtworkURL = nil
            loadAppleMusicArtwork(trackKey: "\(track.title)|\(track.artist)|\(track.album)")
        case .none:
            artworkImage = nil
        }
    }

    private func loadSpotifyArtwork(urlString: String?) {
        guard let urlString, !urlString.isEmpty else {
            lastArtworkURL = nil
            artworkImage = nil
            return
        }
        if lastArtworkURL == urlString, artworkImage != nil {
            return
        }
        lastArtworkURL = urlString

        if let cached = artworkCache[urlString] {
            artworkImage = cached
            return
        }

        guard let url = URL(string: urlString) else { return }
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                guard !Task.isCancelled, let image = NSImage(data: data) else { return }
                await MainActor.run {
                    guard let self, self.lastArtworkURL == urlString else { return }
                    if self.artworkCache.count > 20 {
                        self.artworkCache.removeAll()
                    }
                    self.artworkCache[urlString] = image
                    self.artworkImage = image
                }
            } catch {
                // Ignore transient artwork fetch errors.
            }
        }
    }

    private func loadAppleMusicArtwork(trackKey: String) {
        if lastAppleMusicTrackKey == trackKey, artworkImage != nil {
            return
        }
        lastAppleMusicTrackKey = trackKey

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("notchisland-apple-music-artwork.dat")
        let tempPath = tempURL.path

        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            let script = """
            tell application "Music"
                if player state is not stopped and (count of artworks of current track) > 0 then
                    set artData to raw data of artwork 1 of current track
                    set outFile to open for access POSIX file "\(tempPath)" with write permission
                    set eof outFile to 0
                    write artData to outFile
                    close access outFile
                    return "ok"
                end if
            end tell
            return "none"
            """
            let result = await Self.runOsascript(script)
            guard !Task.isCancelled else { return }
            if case .success(let output) = result,
               output.trimmingCharacters(in: .whitespacesAndNewlines) == "ok",
               let image = NSImage(contentsOfFile: tempPath) {
                await MainActor.run {
                    guard let self, self.lastAppleMusicTrackKey == trackKey else { return }
                    self.artworkImage = image
                }
            } else {
                await MainActor.run {
                    guard let self, self.lastAppleMusicTrackKey == trackKey else { return }
                    self.artworkImage = nil
                }
            }
        }
    }

    private func subscribeToNotifications() {
        let center = DistributedNotificationCenter.default()
        spotifyObserver = center.addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let info = notification.userInfo
            let state = info?["Player State"] as? String ?? ""
            let isPlaying = state.lowercased() == "playing"
            let title = info?["Name"] as? String
            let artist = info?["Artist"] as? String
            let album = info?["Album"] as? String
            let durationMs = info?["Duration"] as? Double
            let position = info?["Playback Position"] as? Double
            let track = MediaParser.parseNotificationUserInfo(
                title: title,
                artist: artist,
                album: album,
                durationSeconds: durationMs.map { $0 / 1000.0 },
                positionSeconds: position,
                isPlaying: isPlaying,
                source: .spotify
            )
            Task { @MainActor in
                guard let self else { return }
                if let track {
                    self.currentTrack = MediaTrack(
                        source: track.source,
                        title: track.title,
                        artist: track.artist,
                        album: track.album,
                        duration: track.duration,
                        position: track.position,
                        isPlaying: track.isPlaying,
                        artworkURL: self.currentTrack?.source == .spotify && self.currentTrack?.title == track.title
                            ? self.currentTrack?.artworkURL
                            : nil,
                        updatedAt: track.updatedAt
                    )
                    self.displayPosition = track.position
                }
                await self.refreshState()
            }
        }

        musicObserver = center.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let info = notification.userInfo
            let state = info?["Player State"] as? String ?? ""
            let isPlaying = state.lowercased() == "playing"
            let title = info?["Name"] as? String
            let artist = info?["Artist"] as? String
            let album = info?["Album"] as? String
            let totalTimeMs = info?["Total Time"] as? Double
            let track = MediaParser.parseNotificationUserInfo(
                title: title,
                artist: artist,
                album: album,
                durationSeconds: totalTimeMs.map { $0 / 1000.0 },
                isPlaying: isPlaying,
                source: .appleMusic
            )
            Task { @MainActor in
                guard let self else { return }
                if let track {
                    self.currentTrack = track
                }
                await self.refreshState()
            }
        }
    }

    private func startTimers() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let track = self.currentTrack, track.isPlaying else { return }
                self.displayPosition = track.interpolatedPosition(at: Date())
            }
        }

        syncTimer?.invalidate()
        syncTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.updateRunningApps()
                if self.isSpotifyRunning || self.isMusicRunning {
                    await self.refreshState()
                } else if self.currentTrack != nil {
                    self.currentTrack = nil
                    self.artworkImage = nil
                    self.displayPosition = 0
                }
            }
        }
    }

    private func updateRunningApps() {
        let apps = NSWorkspace.shared.runningApplications
        isSpotifyRunning = apps.contains { $0.bundleIdentifier == "com.spotify.client" }
        isMusicRunning = apps.contains { $0.bundleIdentifier == "com.apple.Music" }
    }

    private func activeCommandSource() -> MediaSource {
        if let source = currentTrack?.source, source != .none {
            return source
        }
        if isSpotifyRunning { return .spotify }
        if isMusicRunning { return .appleMusic }
        return .none
    }

    private func commandScript(for source: MediaSource, command: String) -> String? {
        switch source {
        case .spotify:
            return "tell application \"Spotify\" to \(command)"
        case .appleMusic:
            return "tell application \"Music\" to \(command)"
        case .none:
            return nil
        }
    }

    private func runCommandAndRefresh(_ script: String) {
        Task { [weak self] in
            let result = await Self.runOsascript(script)
            if case .failure(let message) = result {
                await MainActor.run {
                    self?.automationError = message
                }
            }
            try? await Task.sleep(for: .milliseconds(160))
            await self?.refreshState()
        }
    }

    private func launchApp(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { [weak self] _, _ in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                await self?.refreshState()
            }
        }
    }

    private static let spotifyFetchScript = """
    set sep to character id 31
    tell application "Spotify"
        set pState to (player state as text)
        if pState is "stopped" then
            return "stopped"
        end if
        set tName to ""
        set tArtist to ""
        set tAlbum to ""
        set tDur to "0"
        set tPos to "0"
        set tArt to ""
        try
            set tName to name of current track
            set tArtist to artist of current track
            set tAlbum to album of current track
            set tDur to (duration of current track) as text
            set tPos to (player position) as text
            set tArt to (artwork url of current track) as text
        end try
        return pState & sep & tName & sep & tArtist & sep & tAlbum & sep & tDur & sep & tPos & sep & tArt
    end tell
    """

    private static let appleMusicFetchScript = """
    set sep to character id 31
    tell application "Music"
        set pState to (player state as text)
        if pState is "stopped" then
            return "stopped"
        end if
        set tName to ""
        set tArtist to ""
        set tAlbum to ""
        set tDur to "0"
        set tPos to "0"
        try
            set tName to name of current track
            set tArtist to artist of current track
            set tAlbum to album of current track
            set tDur to (duration of current track) as text
            set tPos to (player position) as text
        end try
        return pState & sep & tName & sep & tArtist & sep & tAlbum & sep & tDur & sep & tPos & sep & ""
    end tell
    """

    private enum ScriptResult: Sendable {
        case success(String)
        case failure(String)
    }

    private static func runOsascript(_ script: String) async -> ScriptResult {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", script]

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            final class ResumeOnce: @unchecked Sendable {
                private let lock = NSLock()
                private var resumed = false
                private let continuation: CheckedContinuation<ScriptResult, Never>

                init(continuation: CheckedContinuation<ScriptResult, Never>) {
                    self.continuation = continuation
                }

                func resume(with result: ScriptResult) {
                    lock.lock()
                    guard !resumed else {
                        lock.unlock()
                        return
                    }
                    resumed = true
                    lock.unlock()
                    continuation.resume(returning: result)
                }
            }

            let once = ResumeOnce(continuation: continuation)

            process.terminationHandler = { finishedProcess in
                let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()

                if finishedProcess.terminationStatus == 0 {
                    let output = String(data: outData, encoding: .utf8) ?? ""
                    once.resume(with: .success(output))
                    return
                }

                let errText = String(data: errData, encoding: .utf8) ?? ""
                if errText.contains("-1743") {
                    once.resume(with: .failure("Permita o controle de mídia em Ajustes > Privacidade > Automação."))
                } else {
                    once.resume(with: .failure("Erro ao comunicar com o player de mídia."))
                }
            }

            do {
                try process.run()
            } catch {
                once.resume(with: .failure("Não foi possível executar osascript."))
                return
            }

            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + .seconds(3)) {
                if process.isRunning {
                    process.terminate()
                }
                once.resume(with: .failure("Tempo esgotado ao consultar player de mídia."))
            }
        }
    }
}
