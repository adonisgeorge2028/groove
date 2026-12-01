import AppKit
import SwiftUI

/// Reads Spotify and Apple Music through AppleScript (on a background queue, so the UI never stalls).
@MainActor
final class NowPlayingService {
    let state: PlayerState
    private var timer: Timer?
    private var tickCount = 0
    private var polling = false
    private var lastKey = ""
    private let scriptQueue = DispatchQueue(label: "groove.applescript", qos: .utility)

    init(state: PlayerState) { self.state = state }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        poll()
    }

    private func tick() {
        state.updateLine()
        tickCount += 1
        if tickCount % 5 == 0 { poll() }
    }

    // MARK: Polling

    struct Snapshot {
        var track: Track
        var position: Double
        var playing: Bool
        var artworkURL: URL?
    }

    private func poll() {
        if polling { return }
        polling = true
        scriptQueue.async { [weak self] in
            let snaps = [NowPlayingService.query(app: "Spotify"), NowPlayingService.query(app: "Music")].compactMap { $0 }
            Task { @MainActor in
                self?.apply(snaps)
                self?.polling = false
            }
        }
    }

    private func apply(_ candidates: [Snapshot]) {
        guard let snap = candidates.first(where: { $0.playing }) ?? candidates.first else {
            if state.track != nil {
                state.track = nil
                state.isPlaying = false
                state.lyrics = []
                state.currentLine = nil
            }
            lastKey = ""
            return
        }
        state.isPlaying = snap.playing
        // Re-sync only on drift, so the progress bar doesn't jitter.
        if abs(state.position() - snap.position) > 0.8 || !snap.playing { state.setPosition(snap.position) }

        let key = "\(snap.track.source)|\(snap.track.title)|\(snap.track.artist)"
        if key != lastKey {
            lastKey = key
            state.track = snap.track
            state.setPosition(snap.position)
            state.artwork = nil
            state.lyrics = []
            state.currentLine = nil
            state.lyricsStatus = "Looking for lyrics…"
            Diary.log(snap.track)
            readVolume()
            Task { await loadArtwork(for: snap) }
            Task { await loadLyrics(for: snap.track) }
        }
    }

    nonisolated private static func query(app: String) -> Snapshot? {
        let isSpotify = app == "Spotify"
        let artworkLine = isSpotify ? "& \"|||\" & (artwork url of current track)" : ""
        let source = """
        if application "\(app)" is running then
          tell application "\(app)"
            try
              if player state is stopped then return ""
              return (name of current track) & "|||" & (artist of current track) & "|||" & (album of current track) & "|||" & (duration of current track as string) & "|||" & (player position as string) & "|||" & (player state as string) \(artworkLine)
            on error
              return ""
            end try
          end tell
        end if
        return ""
        """
        guard let out = run(source), !out.isEmpty else { return nil }
        let p = out.components(separatedBy: "|||")
        guard p.count >= 6 else { return nil }
        func num(_ s: String) -> Double { Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        let duration = isSpotify ? num(p[3]) / 1000 : num(p[3])
        let track = Track(title: p[0], artist: p[1], album: p[2], duration: duration, source: app)
        let url = (isSpotify && p.count > 6) ? URL(string: p[6]) : nil
        return Snapshot(track: track, position: num(p[4]), playing: p[5].lowercased().contains("play"), artworkURL: url)
    }

    @discardableResult
    nonisolated private static func run(_ source: String) -> String? {
        var err: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&err)
        if let err, let code = err[NSAppleScript.errorNumber] as? Int, code == -1743 {
            print("Groove: Automation permission denied. Allow it in System Settings > Privacy & Security > Automation.")
        }
        return result?.stringValue
    }

    // MARK: Controls

    func readVolume() {
        if let v = NowPlayingService.run("output volume of (get volume settings)"), let d = Double(v) { state.volume = d }
    }
    func setVolume(_ v: Double) {
        state.volume = v
        NowPlayingService.run("set volume output volume \(Int(v))")
    }

    func playPause() { control("playpause") }
    func next() { control("next track") }
    func previous() { control("previous track") }

    private func control(_ cmd: String) {
        let app = state.track?.source ?? "Spotify"
        NowPlayingService.run("if application \"\(app)\" is running then tell application \"\(app)\" to \(cmd)")
        poll()
    }

    // MARK: Artwork

    private func loadArtwork(for snap: Snapshot) async {
        var url = snap.artworkURL
        if url == nil {
            // Apple Music has no easy artwork URL via AppleScript, so ask the iTunes Search API.
            var c = URLComponents(string: "https://itunes.apple.com/search")!
            c.queryItems = [
                .init(name: "term", value: "\(snap.track.artist) \(snap.track.album)"),
                .init(name: "entity", value: "album"), .init(name: "limit", value: "1")
            ]
            if let u = c.url, let (data, _) = try? await URLSession.shared.data(from: u),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let r = (json["results"] as? [[String: Any]])?.first,
               let s = r["artworkUrl100"] as? String {
                url = URL(string: s.replacingOccurrences(of: "100x100", with: "600x600"))
            }
        }
        guard let url, let (data, _) = try? await URLSession.shared.data(from: url),
              let img = NSImage(data: data) else { return }
        guard state.track == snap.track else { return }
        state.artwork = img
        if let pal = img.palette() {
            state.tint = pal.0
            state.tint2 = pal.1
        }
    }

    // MARK: Lyrics (LRCLIB)

    private func loadLyrics(for t: Track) async {
        var c = URLComponents(string: "https://lrclib.net/api/get")!
        c.queryItems = [
            .init(name: "track_name", value: t.title),
            .init(name: "artist_name", value: t.artist),
            .init(name: "album_name", value: t.album),
            .init(name: "duration", value: String(Int(t.duration.rounded())))
        ]
        var req = URLRequest(url: c.url!)
        req.setValue("Groove/0.3 (personal project)", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            if state.track == t { state.lyricsStatus = "No lyrics found" }
            return
        }
        guard state.track == t else { return }
        if let synced = json["syncedLyrics"] as? String, !synced.isEmpty {
            state.lyrics = Self.parseLRC(synced)
            state.lyricsStatus = ""
        } else {
            state.lyricsStatus = "No synced lyrics for this song"
        }
    }

    static func parseLRC(_ text: String) -> [LyricLine] {
        let re = try! NSRegularExpression(pattern: #"^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$"#)
        var out: [LyricLine] = []
        for raw in text.split(separator: "\n") {
            let line = String(raw)
            let ns = line as NSString
            guard let m = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { continue }
            let mins = Double(ns.substring(with: m.range(at: 1))) ?? 0
            let secs = Double(ns.substring(with: m.range(at: 2))) ?? 0
            let words = ns.substring(with: m.range(at: 3)).trimmingCharacters(in: .whitespaces)
            out.append(LyricLine(time: mins * 60 + secs, text: words))
        }
        return out.sorted { $0.time < $1.time }
    }
}
