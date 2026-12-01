import Foundation
import ScreenCaptureKit
import AVFoundation
import CoreMedia
import QuartzCore

/// Listens to whatever your Mac is playing (system audio, via Screen Recording permission)
/// and turns bass hits into a 0...1 "glow" value. Audio is analysed in memory and never stored.
final class AudioAnalyzer: NSObject, SCStreamOutput, SCStreamDelegate {
    var onGlow: (@MainActor (Double) -> Void)?

    private var stream: SCStream?
    private var running = false
    private let queue = DispatchQueue(label: "groove.audio", qos: .userInteractive)

    // analysis state
    private var lp: Float = 0
    private var avg: Float = 0.02
    private var pulse: Float = 0
    private var lastBeat: CFTimeInterval = 0
    private var lastEmit: CFTimeInterval = 0

    func start() {
        if running { return }
        running = true
        Task {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let display = content.displays.first else { running = false; return }
                let filter = SCContentFilter(display: display, excludingWindows: [])
                let cfg = SCStreamConfiguration()
                cfg.capturesAudio = true
                cfg.excludesCurrentProcessAudio = true
                cfg.sampleRate = 44100
                cfg.channelCount = 2
                cfg.width = 2
                cfg.height = 2
                cfg.minimumFrameInterval = CMTime(value: 1, timescale: 1)
                let s = SCStream(filter: filter, configuration: cfg, delegate: self)
                try s.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
                try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
                try await s.startCapture()
                stream = s
            } catch {
                print("Groove: Beat Glow could not start: \(error.localizedDescription)")
                print("Groove: allow Groove in System Settings > Privacy & Security > Screen Recording, then reopen the app.")
                running = false
            }
        }
    }

    func stop() {
        running = false
        let s = stream
        stream = nil
        Task {
            try? await s?.stopCapture()
            await MainActor.run { self.onGlow?(0) }
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        running = false
        self.stream = nil
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        guard let desc = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(desc),
              let format = AVAudioFormat(streamDescription: asbd) else { return }
        let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sampleBuffer))
        guard frames > 0, let pcm = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return }
        pcm.frameLength = frames
        let status = CMSampleBufferCopyPCMDataIntoAudioBufferList(sampleBuffer, at: 0, frameCount: Int32(frames),
                                                                 into: pcm.mutableAudioBufferList)
        guard status == noErr, let ch = pcm.floatChannelData else { return }

        let n = Int(frames)
        let channels = Int(format.channelCount)
        var bassSum: Float = 0
        var allSum: Float = 0
        let alpha: Float = 0.02            // one-pole low-pass, roughly 150 Hz at 44.1 kHz
        for i in 0..<n {
            var x: Float = ch[0][i]
            if channels > 1 { x = (x + ch[1][i]) * 0.5 }
            lp += alpha * (x - lp)
            bassSum += lp * lp
            allSum += x * x
        }
        let bass: Float = (bassSum / Float(n)).squareRoot()
        let all: Float = (allSum / Float(n)).squareRoot()

        let now = CACurrentMediaTime()
        let dt: Float = Float(Double(n) / format.sampleRate)
        let k: Float = min(1, dt / 1.5)
        avg = avg * (1 - k) + bass * k
        if bass > avg * 1.35 + 0.004 && now - lastBeat > 0.16 {
            pulse = 1
            lastBeat = now
        }
        pulse *= expf(-dt / 0.14)
        let level: Float = min(1, all * 5)
        let glow: Double = Double(max(pulse, level * 0.35))

        if now - lastEmit > 0.04 {
            lastEmit = now
            Task { @MainActor [weak self] in self?.onGlow?(glow) }
        }
    }
}
