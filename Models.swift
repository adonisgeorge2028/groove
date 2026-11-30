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
    case bigWords = "Big words"
    case terminal = "Terminal"
    case lens = "Lens"
    case stars = "Stars"
    case aura = "Aura"
}

@MainActor
final class PlayerState: ObservableObject {
    @Published var track: Track?
    @Published var isPlaying = false
    @Published var artwork: NSImage?
    @Published var tint: Color = .purple
    @Published var lyrics: [LyricLine] = []
    @Published var lyricsStatus: String = ""
    @Published var expanded = false
    @Published var lyricStyle: LyricStyle = .bigWords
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

    /// Fraction (0...1) of the current line that has elapsed.
    func lineProgress(at pos: Double) -> Double {
        guard let i = lineIndex(at: pos) else { return 0 }
        let start = lyrics[i].time
        let end = i + 1 < lyrics.count ? lyrics[i + 1].time : start + 4
        let span = max(end - start, 0.5)
        return min(max((pos - start) / span, 0), 1)
    }
}

extension NSImage {
    /// Average colour of the image, boosted a bit so it reads on black.
    func averageColor() -> Color? {
        guard let tiff = tiffRepresentation, let ci = CIImage(data: tiff) else { return nil }
        let filter = CIFilter(name: "CIAreaAverage", parameters: [
            kCIInputImageKey: ci,
            kCIInputExtentKey: CIVector(cgRect: ci.extent)
        ])
        guard let out = filter?.outputImage else { return nil }
        var px = [UInt8](repeating: 0, count: 4)
        CIContext().render(out, toBitmap: &px, rowBytes: 4,
                           bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                           format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        var c = NSColor(red: CGFloat(px[0]) / 255, green: CGFloat(px[1]) / 255,
                        blue: CGFloat(px[2]) / 255, alpha: 1)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.usingColorSpace(.deviceRGB)?.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let sat: CGFloat = min(CGFloat(1.0), s * 1.2 + 0.1)
        let bri: CGFloat = max(b, CGFloat(0.75))
        c = NSColor(hue: h, saturation: sat, brightness: bri, alpha: 1)
        return Color(nsColor: c)
    }
}
