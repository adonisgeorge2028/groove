import SwiftUI

/// Full-screen overlay that sits behind your windows: lyrics, colour wash and a spinning record.
struct DesktopView: View {
    @ObservedObject var state: PlayerState

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if state.track != nil {
                    background
                    content(geo.size)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var background: some View {
        ZStack {
            LinearGradient(colors: [state.tint.opacity(0.0), state.tint.opacity(0.22)],
                           startPoint: .top, endPoint: .bottom)
            if state.lyricStyle == .aura { AuraBackground(c1: state.tint, c2: state.tint2) }
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func content(_ size: CGSize) -> some View {
        ZStack {
            if state.showRecord {
                Record(state: state)
                    .padding(56)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            }
            if state.lyricStyle == .scroll {
                LyricScroller(state: state)
                    .frame(width: size.width * 0.56, height: size.height)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 60)
            } else {
                SingleLineLyrics(state: state)
            }
        }
    }
}

// MARK: - Scrolling lyrics (Apple-Music style)

struct LyricScroller: View {
    @ObservedObject var state: PlayerState

    var body: some View {
        let cur: Int = state.currentLine ?? -1
        GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 28) {
                        Color.clear.frame(height: geo.size.height * 0.4)
                        if state.lyrics.isEmpty {
                            Text(state.lyricsStatus)
                                .font(.system(size: 26, weight: .medium, design: .rounded))
                                .foregroundStyle(Color.white.opacity(0.5))
                        }
                        ForEach(Array(state.lyrics.enumerated()), id: \.offset) { (pair: (offset: Int, element: LyricLine)) in
                            LyricRow(text: pair.element.text,
                                     distance: abs(pair.offset - cur),
                                     c1: state.tint, c2: state.tint2)
                                .id(pair.offset)
                        }
                        Color.clear.frame(height: geo.size.height * 0.5)
                    }
                    .padding(.horizontal, 10)
                }
                .onChange(of: state.currentLine) { _, newValue in
                    withAnimation(.easeInOut(duration: 0.55)) {
                        proxy.scrollTo(newValue ?? 0, anchor: .center)
                    }
                }
                .onChange(of: state.lyrics.count) { _, _ in
                    proxy.scrollTo(0, anchor: .center)
                }
            }
        }
        .mask(
            LinearGradient(stops: [
                Gradient.Stop(color: Color.clear, location: 0.0),
                Gradient.Stop(color: Color.black, location: 0.18),
                Gradient.Stop(color: Color.black, location: 0.82),
                Gradient.Stop(color: Color.clear, location: 1.0)
            ], startPoint: .top, endPoint: .bottom)
        )
    }
}

struct LyricRow: View {
    let text: String
    let distance: Int
    let c1: Color
    let c2: Color

    var body: some View {
        let current: Bool = distance == 0
        let fade: Double = max(0.1, 0.5 - 0.12 * Double(distance))
        let opacity: Double = current ? 1.0 : fade
        let blurR: CGFloat = (distance >= 1 && distance <= 3) ? CGFloat(distance) : 0
        let fill: AnyShapeStyle = current
            ? AnyShapeStyle(LinearGradient(colors: [c1, c2], startPoint: .leading, endPoint: .trailing))
            : AnyShapeStyle(Color.white)
        Text(text.isEmpty ? "♪" : text)
            .font(.system(size: 40, weight: .bold, design: .rounded))
            .foregroundStyle(fill)
            .opacity(opacity)
            .blur(radius: blurR)
            .scaleEffect(current ? 1.0 : 0.9, anchor: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.easeInOut(duration: 0.5), value: distance)
    }
}

// MARK: - One-line styles

struct SingleLineLyrics: View {
    @ObservedObject var state: PlayerState

    var body: some View {
        let idx: Int? = state.currentLine
        VStack(alignment: .leading, spacing: 14) {
            if state.lyrics.isEmpty {
                Text(state.lyricsStatus)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.5))
            } else {
                dim(idx.map { $0 - 1 }, 0.25)
                CurrentLine(state: state, idx: idx).id(idx ?? -1)
                dim(idx.map { $0 + 1 } ?? 0, 0.35)
                dim(idx.map { $0 + 2 } ?? 1, 0.2)
            }
        }
        .padding(.leading, 80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.35), value: idx)
    }

    @ViewBuilder
    private func dim(_ i: Int?, _ opacity: Double) -> some View {
        if let i, state.lyrics.indices.contains(i) {
            Text(state.lyrics[i].text)
                .font(state.lyricStyle == .terminal
                      ? Font.system(size: 24, design: .monospaced)
                      : Font.system(size: 28, weight: .semibold))
                .foregroundStyle(Color.white.opacity(opacity))
                .lineLimit(2)
        }
    }
}

struct CurrentLine: View {
    @ObservedObject var state: PlayerState
    let idx: Int?

    var body: some View {
        if let idx, state.lyrics.indices.contains(idx) {
            let text: String = state.lyrics[idx].text.isEmpty ? "♪" : state.lyrics[idx].text
            switch state.lyricStyle {
            case .bigWords, .terminal:
                ProgressLine(state: state, text: text)
            case .lens:
                LensLine(text: text, color: state.tint)
            case .stars:
                StarsLine(text: text, seed: idx, color: state.tint)
            case .aura:
                Text(text)
                    .font(.system(size: 52, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.white)
                    .shadow(color: state.tint.opacity(0.8), radius: 18)
            case .scroll:
                EmptyView()
            }
        } else {
            Text("♪").font(.system(size: 44)).foregroundStyle(state.tint)
        }
    }
}

/// Word-by-word (or typed) highlight; only this small view ticks, a few times a second.
struct ProgressLine: View {
    @ObservedObject var state: PlayerState
    let text: String

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.15)) { ctx in
            let frac: Double = state.lineProgress(at: state.position(at: ctx.date))
            if state.lyricStyle == .terminal {
                let typed: Double = min(frac * 1.5, 1.0)
                let n: Int = Int(Double(text.count) * typed)
                Text("> " + String(text.prefix(n)) + "▌")
                    .font(.system(size: 34, weight: .medium, design: .monospaced))
                    .foregroundStyle(state.tint)
            } else {
                let words: [String] = text.split(separator: " ").map { String($0) }
                let scaled: Double = min(frac * 1.4, 1.0)
                let lit: Int = Int((Double(words.count) * scaled).rounded(.up))
                WrapWords(words: words, lit: lit, color: state.tint)
            }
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

/// Each word comes into focus: blur melts away once when the line appears.
struct LensLine: View {
    let text: String
    let color: Color
    @State private var blur: CGFloat = 14
    var body: some View {
        Text(text)
            .font(.system(size: 52, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .blur(radius: blur)
            .onAppear { withAnimation(.easeOut(duration: 0.7)) { blur = 0 } }
    }
}

struct StarsLine: View {
    let text: String
    let seed: Int
    let color: Color
    @State private var opacity: Double = 0
    var body: some View {
        ZStack(alignment: .leading) {
            Constellation(seed: seed, color: color)
                .frame(width: 700, height: 160)
                .opacity(opacity)
            Text(text)
                .font(.system(size: 44, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white)
                .shadow(color: color, radius: 12)
        }
        .onAppear { withAnimation(.easeIn(duration: 0.9)) { opacity = 1 } }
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
                ctx.fill(Path(ellipseIn: r), with: .color(Color.white))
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

// MARK: - Aura background (gradients, no blur: light on the GPU)

struct AuraBackground: View {
    let c1: Color
    let c2: Color
    @State private var drift = false

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [c1.opacity(0.55), Color.clear], center: .center, startRadius: 0, endRadius: 420))
                .frame(width: 840, height: 840)
                .offset(x: drift ? 280 : -240, y: drift ? -120 : 160)
            Circle()
                .fill(RadialGradient(colors: [c2.opacity(0.45), Color.clear], center: .center, startRadius: 0, endRadius: 380))
                .frame(width: 760, height: 760)
                .offset(x: drift ? -300 : 260, y: drift ? 200 : -180)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeInOut(duration: 9).repeatForever(autoreverses: true), value: drift)
        .onAppear { drift = true }
    }
}

// MARK: - Spinning record

struct Record: View {
    @ObservedObject var state: PlayerState

    var body: some View {
        ZStack {
            Circle().fill(Color.black).frame(width: 220, height: 220)
                .shadow(color: Color.black.opacity(0.5), radius: 20, y: 10)
            TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !state.isPlaying)) { ctx in
                let t: Double = ctx.date.timeIntervalSinceReferenceDate
                let angle: Double = (t * 200.0).truncatingRemainder(dividingBy: 360.0)
                disc.rotationEffect(.degrees(angle))
            }
        }
        .frame(width: 220, height: 220)
    }

    private var disc: some View {
        ZStack {
            Circle().fill(Color.black)
            ForEach(1..<7) { (i: Int) in
                Circle().stroke(Color.white.opacity(0.06), lineWidth: 1).padding(CGFloat(i) * 12)
            }
            Group {
                if let img = state.artwork {
                    Image(nsImage: img).resizable().scaledToFill()
                } else {
                    Color.gray.opacity(0.4)
                }
            }
            .frame(width: 90, height: 90).clipShape(Circle())
            Circle().fill(Color.black).frame(width: 10, height: 10)
        }
        .frame(width: 220, height: 220)
        .drawingGroup()
    }
}
