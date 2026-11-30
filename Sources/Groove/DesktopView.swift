import SwiftUI

/// Full-screen overlay that sits behind your windows: spinning record + live lyrics.
struct DesktopView: View {
    @ObservedObject var state: PlayerState

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if state.track != nil {
                LinearGradient(colors: [state.tint.opacity(0.0), state.tint.opacity(0.18)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                if state.lyricStyle == .aura { aura }
                lyricsLayer
                if state.showRecord { Record(state: state).padding(48) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var aura: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { ctx in
            let t: Double = ctx.date.timeIntervalSinceReferenceDate
            let ax: CGFloat = CGFloat(260.0 * cos(t * 0.2))
            let ay: CGFloat = CGFloat(180.0 * sin(t * 0.25))
            let bx: CGFloat = CGFloat(-300.0 * sin(t * 0.15))
            let by: CGFloat = CGFloat(-160.0 * cos(t * 0.2))
            ZStack {
                Circle().fill(state.tint.opacity(0.55)).frame(width: 700, height: 700)
                    .blur(radius: 140).offset(x: ax, y: ay)
                Circle().fill(state.tint.opacity(0.35)).frame(width: 600, height: 600)
                    .blur(radius: 160).offset(x: bx, y: by)
                if let img = state.artwork {
                    Image(nsImage: img).resizable().scaledToFill()
                        .frame(width: 320, height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .shadow(color: .black.opacity(0.5), radius: 30, y: 12)
                        .frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 120)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .allowsHitTesting(false)
    }

    private var lyricsLayer: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { ctx in
            let pos = state.position(at: ctx.date)
            let idx = state.lineIndex(at: pos)
            VStack(alignment: .leading, spacing: 14) {
                if state.lyrics.isEmpty {
                    Text(state.lyricsStatus).font(.system(size: 22, weight: .medium)).foregroundStyle(.white.opacity(0.5))
                } else {
                    line(idx.map { $0 - 1 }, dim: 0.25)
                    current(idx, pos: pos)
                    line(idx.map { $0 + 1 } ?? 0, dim: 0.35)
                    line(idx.map { $0 + 2 } ?? 1, dim: 0.2)
                }
            }
            .padding(.leading, 80)
            .frame(maxWidth: 900, maxHeight: .infinity, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func line(_ i: Int?, dim: Double) -> some View {
        if let i, state.lyrics.indices.contains(i) {
            Text(state.lyrics[i].text)
                .font(style == .terminal ? .system(size: 24, design: .monospaced) : .system(size: 28, weight: .semibold))
                .foregroundStyle(.white.opacity(dim))
                .lineLimit(2)
        }
    }

    private var style: LyricStyle { state.lyricStyle }

    @ViewBuilder
    private func current(_ idx: Int?, pos: Double) -> some View {
        if let idx, state.lyrics.indices.contains(idx) {
            let text = state.lyrics[idx].text
            let frac = state.lineProgress(at: pos)
            switch style {
            case .bigWords:
                // Words light up one by one across the line's duration.
                let words: [String] = text.split(separator: " ").map { String($0) }
                let scaled: Double = min(frac * 1.4, 1.0)
                let lit: Int = Int((Double(words.count) * scaled).rounded(.up))
                WrapWords(words: words, lit: lit, color: state.tint)
            case .lens:
                let blurAmount: Double = max(0.0, 14.0 * (1.0 - frac * 3.0))
                Text(text)
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(state.tint)
                    .blur(radius: CGFloat(blurAmount))
                    .animation(.easeOut(duration: 0.3), value: idx)
            case .stars:
                let starOpacity: Double = min(frac * 4.0, 1.0)
                let textOpacity: Double = min(0.3 + frac * 3.0, 1.0)
                ZStack(alignment: .leading) {
                    Constellation(seed: idx, color: state.tint)
                        .frame(width: 700, height: 160)
                        .opacity(starOpacity)
                    Text(text)
                        .font(.system(size: 44, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.white)
                        .shadow(color: state.tint, radius: 12)
                        .opacity(textOpacity)
                }
            case .aura:
                Text(text)
                    .font(.system(size: 52, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: state.tint.opacity(0.8), radius: 18)
            case .terminal:
                let typed: Double = min(frac * 1.5, 1.0)
                let n: Int = Int(Double(text.count) * typed)
                Text("> " + String(text.prefix(n)) + "▌")
                    .font(.system(size: 34, weight: .medium, design: .monospaced))
                    .foregroundStyle(state.tint)
            }
        } else {
            Text("♪").font(.system(size: 44)).foregroundStyle(state.tint)
        }
    }
}

struct WrapWords: View {
    let words: [String]
    let lit: Int
    let color: Color
    private var built: Text {
        var result = Text("")
        let dim: Color = Color.white.opacity(0.35)
        for (i, w) in words.enumerated() {
            let c: Color = i < lit ? color : dim
            result = result + Text(w + " ").foregroundColor(c)
        }
        return result
    }
    var body: some View {
        built
        .font(.system(size: 54, weight: .bold, design: .rounded))
        .lineLimit(3)
        .animation(.easeOut(duration: 0.2), value: lit)
    }
}

struct Record: View {
    @ObservedObject var state: PlayerState
    @State private var angle: Double = 0
    private let tick = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Circle().fill(Color.black)
            ForEach(1..<7) { i in
                Circle().stroke(.white.opacity(0.06), lineWidth: 1).padding(CGFloat(i) * 12)
            }
            Group {
                if let img = state.artwork {
                    Image(nsImage: img).resizable().scaledToFill()
                } else { Color.gray.opacity(0.4) }
            }
            .frame(width: 90, height: 90).clipShape(Circle())
            Circle().fill(.black).frame(width: 10, height: 10)
        }
        .frame(width: 220, height: 220)
        .rotationEffect(.degrees(angle))
        .shadow(color: .black.opacity(0.5), radius: 20, y: 10)
        .onReceive(tick) { _ in
            if state.isPlaying {
                let step: Double = 200.0 / 30.0
                angle = (angle + step).truncatingRemainder(dividingBy: 360.0)
            }
        }
    }
}

/// Lyrics "drawn as constellations": a few stars joined by thin lines, different for every line.
struct Constellation: View {
    let seed: Int
    let color: Color
    var body: some View {
        Canvas { ctx, size in
            let s0: UInt64 = UInt64(truncatingIfNeeded: seed)
            var rng = SeededRandom(seed: s0 &* 7919 &+ 17)
            var raw: [CGPoint] = []
            for _ in 0..<9 {
                let px: CGFloat = CGFloat(rng.next()) * size.width
                let py: CGFloat = CGFloat(rng.next()) * size.height
                raw.append(CGPoint(x: px, y: py))
            }
            let pts: [CGPoint] = raw.sorted { $0.x < $1.x }
            var path = Path()
            path.move(to: pts[0])
            for p in pts.dropFirst() { path.addLine(to: p) }
            ctx.stroke(path, with: .color(color.opacity(0.45)), lineWidth: 1)
            for p in pts {
                let r = CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6)
                ctx.fill(Path(ellipseIn: r.insetBy(dx: -4, dy: -4)), with: .color(color.opacity(0.2)))
                ctx.fill(Path(ellipseIn: r), with: .color(.white))
            }
        }
    }
}

struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 1 : seed }
    mutating func next() -> Double {          // xorshift64
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state % 10_000) / 10_000
    }
}
