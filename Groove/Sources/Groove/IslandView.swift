import SwiftUI

struct IslandView: View {
    @ObservedObject var state: PlayerState
    let service: NowPlayingService

    static let compactSize = CGSize(width: 290, height: 38)
    static let expandedSize = CGSize(width: 420, height: 206)

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24, style: .continuous)
    }

    var body: some View {
        let size: CGSize = state.expanded ? Self.expandedSize : Self.compactSize
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                if state.expanded {
                    expandedView.transition(.opacity)
                } else {
                    compactView.transition(.opacity)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .background(islandBackground)
            .clipShape(shape)
            .contentShape(shape)
            .onHover { hovering in state.expanded = hovering }
            .animation(.spring(response: 0.3, dampingFraction: 0.86), value: state.expanded)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    private var islandBackground: some View {
        ZStack {
            Color.black
            LinearGradient(colors: [state.tint.opacity(0.0), state.tint.opacity(0.38)],
                           startPoint: .top, endPoint: .bottom)
                .opacity(state.expanded ? 1 : 0)
        }
    }

    // MARK: Compact

    private var compactView: some View {
        HStack(spacing: 10) {
            artwork(size: 22, radius: 5)
            Text(compactTitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.9))
                .lineLimit(1)
            Spacer(minLength: 0)
            Bars(active: state.isPlaying, color: state.tint)
        }
        .padding(.horizontal, 14)
        .frame(maxHeight: .infinity)
    }

    private var compactTitle: String {
        guard let t = state.track else { return "Nothing playing" }
        return t.title + " · " + t.artist
    }

    // MARK: Expanded

    private var expandedView: some View {
        VStack(spacing: 10) {
            HStack(spacing: 14) {
                artwork(size: 72, radius: 10)
                VStack(alignment: .leading, spacing: 3) {
                    Text(state.track?.title ?? "Nothing playing")
                        .font(.system(size: 15, weight: .semibold)).lineLimit(1)
                    Text(state.track?.artist ?? "Open Spotify or Music")
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                    currentLyric
                }
                Spacer(minLength: 0)
            }
            progress
            controls
            volumeRow
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    private var currentLyric: some View {
        let text: String = lyricText
        return Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(state.tint)
            .lineLimit(2)
            .padding(.top, 2)
    }

    private var lyricText: String {
        if let i = state.currentLine, state.lyrics.indices.contains(i), !state.lyrics[i].text.isEmpty {
            return state.lyrics[i].text
        }
        return state.lyrics.isEmpty ? state.lyricsStatus : "♪"
    }

    private var progress: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let dur: Double = max(state.track?.duration ?? 1, 1)
            let frac: Double = min(max(state.position(at: ctx.date) / dur, 0), 1)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.15))
                    Capsule()
                        .fill(LinearGradient(colors: [state.tint, state.tint2], startPoint: .leading, endPoint: .trailing))
                        .frame(width: g.size.width * CGFloat(frac))
                }
            }
            .frame(height: 4)
        }
    }

    private var volumeRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.fill").font(.system(size: 10)).foregroundStyle(.secondary)
            Slider(value: Binding(get: { state.volume }, set: { service.setVolume($0) }), in: 0...100)
                .controlSize(.mini).tint(state.tint)
            Image(systemName: "speaker.wave.3.fill").font(.system(size: 10)).foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        HStack(spacing: 28) {
            button("backward.fill") { service.previous() }
            button(state.isPlaying ? "pause.fill" : "play.fill", size: 22) { service.playPause() }
            button("forward.fill") { service.next() }
        }
    }

    private func button(_ name: String, size: CGFloat = 16, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: name).font(.system(size: size)) }
            .buttonStyle(.plain)
            .foregroundStyle(Color.white)
    }

    @ViewBuilder
    private func artwork(size: CGFloat, radius: CGFloat) -> some View {
        if let img = state.artwork {
            Image(nsImage: img).resizable().scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Color.white.opacity(0.12))
                .frame(width: size, height: size)
                .overlay(Image(systemName: "music.note").font(.system(size: size * 0.4)).foregroundStyle(.secondary))
        }
    }
}

/// Tiny animated equaliser.
struct Bars: View {
    var active: Bool
    var color: Color

    static func barHeight(t: Double, i: Int, active: Bool) -> CGFloat {
        if !active { return 3 }
        let phase: Double = t * 4.0 + Double(i) * 1.3
        let amp: Double = abs(sin(phase))
        return CGFloat(4.0 + 10.0 * amp)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.1, paused: !active)) { ctx in
            let t: Double = ctx.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2) {
                ForEach(0..<4, id: \.self) { (i: Int) in
                    Capsule().fill(color).frame(width: 2.5, height: Self.barHeight(t: t, i: i, active: active))
                }
            }
            .frame(height: 16)
        }
    }
}
