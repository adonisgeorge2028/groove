import SwiftUI

struct IslandView: View {
    @ObservedObject var state: PlayerState
    let service: NowPlayingService

    static let compactSize = CGSize(width: 290, height: 38)
    static let expandedSize = CGSize(width: 420, height: 206)

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if state.expanded { expandedView } else { compactView }
            }
            .frame(width: state.expanded ? Self.expandedSize.width : Self.compactSize.width,
                   height: state.expanded ? Self.expandedSize.height : Self.compactSize.height)
            .background(
                UnevenRoundedRectangle(bottomLeadingRadius: 24, bottomTrailingRadius: 24, style: .continuous)
                    .fill(.black)
            )
            .onHover { hovering in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { state.expanded = hovering }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    // MARK: Compact

    private var compactView: some View {
        HStack(spacing: 10) {
            artwork(size: 22, radius: 5)
            Text(state.track.map { "\($0.title) · \($0.artist)" } ?? "Nothing playing")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
            Spacer(minLength: 0)
            Bars(active: state.isPlaying, color: state.tint)
        }
        .padding(.horizontal, 14)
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
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let pos = state.position(at: ctx.date)
            let text: String = {
                if let i = state.lineIndex(at: pos), !state.lyrics[i].text.isEmpty { return state.lyrics[i].text }
                return state.lyrics.isEmpty ? state.lyricsStatus : "♪"
            }()
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(state.tint)
                .lineLimit(2)
                .padding(.top, 2)
        }
    }

    private var progress: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { ctx in
            let dur = max(state.track?.duration ?? 1, 1)
            let frac = min(max(state.position(at: ctx.date) / dur, 0), 1)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.15))
                    Capsule().fill(state.tint).frame(width: g.size.width * frac)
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
            .foregroundStyle(.white)
    }

    @ViewBuilder
    private func artwork(size: CGFloat, radius: CGFloat) -> some View {
        if let img = state.artwork {
            Image(nsImage: img).resizable().scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(.white.opacity(0.12))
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
