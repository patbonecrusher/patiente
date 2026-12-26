import AVFoundation

/// Plays the game's sound effects. They are synthesised when first needed, so the app ships no audio files.
@MainActor
final class SoundPlayer {
    enum Effect: CaseIterable { case place, flip, deal, foundation, run, nope, win, lose }

    var enabled = true

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private var next = 0

    init() {
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
    }

    func play(_ effect: Effect) {
        guard enabled else { return }
        if !engine.isRunning {
            #if os(iOS)
            // Ambient: obeys the silent switch and plays alongside the player's music.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
            #endif
            guard (try? engine.start()) != nil else { return }
        }
        let buffer = buffers[effect] ?? render(effect)
        buffers[effect] = buffer
        let player = players[next]
        next = (next + 1) % players.count
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    private func render(_ effect: Effect) -> AVAudioPCMBuffer {
        var seed: UInt32 = 12345
        func noise() -> Double {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Double(seed >> 8) / Double(1 << 23) - 1
        }
        /// A short knock of wood or plastic starting at `start`.
        func clack(_ t: Double, start: Double, pitch: Double, ring: Double, gain: Double) -> Double {
            let u = t - start
            guard u >= 0 else { return 0 }
            let tone = sin(2 * .pi * pitch * u) * 0.6 + sin(2 * .pi * pitch * 2.31 * u) * 0.3
            return gain * (tone * exp(-u / ring) + noise() * 0.5 * exp(-u / 0.004))
        }
        /// A soft bell note.
        func note(_ t: Double, start: Double, pitch: Double) -> Double {
            let u = t - start
            guard u >= 0 else { return 0 }
            return (sin(2 * .pi * pitch * u) + 0.3 * sin(4 * .pi * pitch * u)) * exp(-u / 0.28) * min(u / 0.005, 1) * 0.3
        }

        /// A brush of paper on cloth: filtered noise that swells and fades.
        func swish(_ t: Double, start: Double, length: Double, gain: Double) -> Double {
            let u = t - start
            guard u >= 0, u < length else { return 0 }
            let envelope = sin(.pi * u / length)
            return noise() * envelope * envelope * gain
        }

        let duration: Double
        let sample: (Double) -> Double
        switch effect {
        case .place:
            // A card laid down: a soft slap with a short papery tail.
            duration = 0.12
            sample = { clack($0, start: 0, pitch: 300, ring: 0.01, gain: 0.45) + swish($0, start: 0, length: 0.05, gain: 0.25) }
        case .flip: duration = 0.1; sample = { swish($0, start: 0, length: 0.08, gain: 0.35) + clack($0, start: 0.05, pitch: 900, ring: 0.004, gain: 0.2) }
        case .deal:
            duration = 0.32
            sample = { t in (0..<4).reduce(0) { $0 + swish(t, start: Double($1) * 0.06, length: 0.07, gain: 0.3) } }
        case .foundation:
            duration = 0.3
            sample = { clack($0, start: 0, pitch: 320, ring: 0.01, gain: 0.4) + note($0, start: 0.01, pitch: 1318.5) * 0.45 * exp(-$0 / 0.08) }
        case .run:
            duration = 0.7
            sample = { t in zip([0, 0.08, 0.16], [783.99, 987.77, 1174.66]).reduce(0) { $0 + note(t, start: $1.0, pitch: $1.1) * 0.8 } }
        case .nope: duration = 0.16; sample = { clack($0, start: 0, pitch: 140, ring: 0.03, gain: 0.5) + clack($0, start: 0.07, pitch: 120, ring: 0.03, gain: 0.35) }
        case .win:
            duration = 1.3
            sample = { t in zip([0, 0.12, 0.24, 0.36, 0.52], [523.25, 659.25, 783.99, 1046.5, 1318.5]).reduce(0) { $0 + note(t, start: $1.0, pitch: $1.1) } }
        case .lose:
            duration = 1.0
            sample = { t in zip([0, 0.18, 0.36], [392.0, 329.63, 261.63]).reduce(0) { $0 + note(t, start: $1.0, pitch: $1.1) } }
        }

        let frames = AVAudioFrameCount(duration * format.sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let samples = buffer.floatChannelData![0]
        for i in 0..<Int(frames) {
            let t = Double(i) / format.sampleRate
            let fadeOut = min((duration - t) / 0.01, 1)
            samples[i] = Float(max(-1, min(1, sample(t))) * fadeOut)
        }
        return buffer
    }
}
