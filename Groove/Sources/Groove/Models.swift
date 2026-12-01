import SwiftUI
import AppKit

struct Track: Equatable {
    var title: String
    var artist: String
    var album: String
    var duration: Double      // seconds
    var source: String        // "Spotify" or "Music"
}

struct LyricLine: Equatable {
    var time: Double
    var text: String
}

enum LyricStyle: String, CaseIterable {
    case scroll = "Scrolling lyrics"
    case bigWords = "Big words"
    case terminal = "Terminal"
    case lens = "Lens"
    case stars = "Stars"
    case aura = "Aura"
}

/// Kept separate from PlayerState so the fast-changing glow value
/// only redraws the edge lights, not the whole UI.
final class BeatState: ObservableObject {
    @Published var glow: Double = 0
}

@MainActor
final class PlayerState: ObservableObject {
    @Published var track: Track?
    @Published var isPlaying = false
    @Published var artwork: NSImage?
    @Published var tint: Color = Color(hue: 0.75, saturation: 0.6, brightness: 0.95)
    @Published var tint2: Color = Color(hue: 0.92, saturation: 0.6, brightness: 0.95)
    @Published var lyrics: [LyricLine] = []
    @Published var lyricsStatus: String = ""
    @Published var currentLine: Int? = nil
    @Published var expanded = false
    @Published var lyricStyle: LyricStyle = .scroll
    @Published var showRecord = true
    @Published var volume: Double = 50

    private var basePosition: Double = 0
    private var baseStamp = Date()

    func setPosition(_ p: Double) {
        basePosition = p
        baseStamp = Date()
    }

    func position(at date: Date = Date()) -> Double {
        guard isPlaying else { return basePosition }
        let p = basePosition + date.timeIntervalSince(baseStamp)
        if let d = track?.duration, d > 0 { return min(p, d) }
        return p
    }

    func lineIndex(at pos: Double) -> Int? {
        var idx: Int? = nil
        for (i, l) in lyrics.enumerated() {
            if l.time <= pos + 0.15 { idx = i } else { break }
        }
        return idx
    }

    /// Called ten times a second; only publishes when the line actually changes.
    func updateLine() {
        let i = lineIndex(at: position())
        if i != currentLine { currentLine = i }
    }

    /// Fraction (0...1) of the current line that has elapsed.
    func lineProgress(at pos: Double) -> Double {
        guard let i = lineIndex(at: pos), lyrics.indices.contains(i) else { return 0 }
        let start = lyrics[i].time
        let end = i + 1 < lyrics.count ? lyrics[i + 1].time : start + 4
        let span = max(end - start, 0.5)
        return min(max((pos - start) / span, 0), 1)
    }
}

extension NSImage {
    /// Picks two good-looking colours from the cover: the most vivid one, and a different-hued runner-up.
    func palette() -> (Color, Color)? {
        guard let cg = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let n = 24
        var px = [UInt8](repeating: 0, count: n * n * 4)
        var ok = false
        px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: n, height: n, bitsPerComponent: 8,
                                      bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
            ok = true
        }
        guard ok else { return nil }

        var w = [Double](repeating: 0, count: 12)
        var hSum = [Double](repeating: 0, count: 12)
        var sSum = [Double](repeating: 0, count: 12)
        var bSum = [Double](repeating: 0, count: 12)
        for i in 0..<(n * n) {
            let r = CGFloat(px[i * 4]) / 255
            let g = CGFloat(px[i * 4 + 1]) / 255
            let b = CGFloat(px[i * 4 + 2]) / 255
            let c = NSColor(red: r, green: g, blue: b, alpha: 1)
            var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, a: CGFloat = 0
            c.getHue(&h, saturation: &s, brightness: &v, alpha: &a)
            let k = min(11, Int(h * 12))
            let weight = Double(s * v) + 0.01
            w[k] += weight
            hSum[k] += Double(h) * weight
            sSum[k] += Double(s) * weight
            bSum[k] += Double(v) * weight
        }

        func make(_ k: Int) -> Color {
            let hue = hSum[k] / w[k]
            let sAvg = sSum[k] / w[k]
            let bAvg = bSum[k] / w[k]
            let sat: Double = sAvg < 0.12 ? sAvg : min(1.0, max(0.5, sAvg * 1.15))
            let bri: Double = max(0.85, bAvg)
            return Color(hue: hue, saturation: sat, brightness: bri)
        }

        var a = 0
        for k in 0..<12 where w[k] > w[a] { a = k }
        var b = -1
        for k in 0..<12 {
            let d = min((k - a + 12) % 12, (a - k + 12) % 12)
            if d >= 2 && (b < 0 || w[k] > w[b]) { b = k }
        }
        let first = make(a)
        if b >= 0 && w[b] > w[a] * 0.25 { return (first, make(b)) }
        // Cover is basically one colour: nudge the hue for the second.
        let hue = hSum[a] / w[a]
        let second = Color(hue: (hue + 0.08).truncatingRemainder(dividingBy: 1.0), saturation: 0.55, brightness: 0.95)
        return (first, second)
    }
}
