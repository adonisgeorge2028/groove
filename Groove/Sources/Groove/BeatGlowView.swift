import SwiftUI

/// Soft coloured light along the screen edges that pulses with the music.
/// Plain gradients (no blur), so it stays cheap on older Macs.
struct BeatGlowView: View {
    @ObservedObject var beat: BeatState
    @ObservedObject var state: PlayerState

    var body: some View {
        let g: Double = beat.glow
        let thickness: CGFloat = CGFloat(40.0 + 110.0 * g)
        let a: Double = 0.15 + 0.85 * g
        ZStack {
            VStack(spacing: 0) {
                LinearGradient(colors: [state.tint.opacity(a), Color.clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: thickness)
                Spacer(minLength: 0)
                LinearGradient(colors: [Color.clear, state.tint.opacity(a)], startPoint: .top, endPoint: .bottom)
                    .frame(height: thickness)
            }
            HStack(spacing: 0) {
                LinearGradient(colors: [state.tint2.opacity(a), Color.clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: thickness)
                Spacer(minLength: 0)
                LinearGradient(colors: [Color.clear, state.tint2.opacity(a)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: thickness)
            }
        }
        .opacity(state.isPlaying ? 1 : 0)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
