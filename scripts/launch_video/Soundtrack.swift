// Original soundtrack for the Peek launch video, synthesized from scratch (no samples, no licensing).
// Soft pad chords that change on each scene cut, a light pluck arpeggio, airy whooshes into cuts,
// tap clicks synced to the on-screen taps, a two-note chime for the reminder, and a bloom on the logo.
// Run from the repo root:
//   swiftc -O -swift-version 5 scripts/launch_video/Soundtrack.swift -o /tmp/peek-sound
//   /tmp/peek-sound docs/media/Peek-launch-video.mp4 docs/media/Peek-launch-video-sound.mp4

import AVFoundation

let sr = 48_000.0, length = 20.0
let n = Int(sr * length)
var L = [Float](repeating: 0, count: n), R = [Float](repeating: 0, count: n)

func midi(_ m: Double) -> Double { 440 * pow(2, (m - 69) / 12) }
func add(_ i: Int, _ v: Double, pan: Double = 0) {
    guard i >= 0 && i < n else { return }
    L[i] += Float(v * (1 - pan) * 0.5 + v * 0.5 * (pan < 0 ? 1 : 1 - pan))
    R[i] += Float(v * (1 + pan) * 0.5 + v * 0.5 * (pan > 0 ? 1 : 1 + pan))
}

// Scene cuts, matching LaunchVideo.swift.
let cuts = [0.0, 2.45, 4.3, 7.6, 10.9, 14.3, 17.2, 20.0]
// One chord per scene (MIDI notes): Bm9, Dmaj9, Gmaj7(#11), Dmaj9/A, Em9, Gmaj9, Dmaj9.
let chords: [[Double]] = [
    [47, 54, 57, 61, 62], [50, 57, 61, 64, 66], [43, 54, 59, 62, 61], [45, 54, 57, 61, 64],
    [40, 55, 59, 62, 66], [43, 54, 57, 62, 69], [38, 54, 57, 61, 64, 69],
]

// MARK: Pad: detuned soft saws through a gentle low-pass, crossfading between chords

for s in 0..<(cuts.count - 1) {
    let a = cuts[s], b = cuts[s + 1]
    let start = Int(max(a - 0.25, 0) * sr), end = min(Int((b + 0.6) * sr), n)
    for (k, note) in chords[s].enumerated() {
        let f = midi(note)
        var lp = 0.0
        let pan = Double(k % 2 == 0 ? -1 : 1) * 0.35
        for i in start..<end {
            let t = Double(i) / sr
            let env = min(max((t - (a - 0.25)) / 0.5, 0), 1) * min(max((b + 0.6 - t) / 0.6, 0), 1)
            let fade = s == cuts.count - 2 ? max(0, 1 - max(0, t - 18.2) / 1.8) : 1
            let ph = t * f
            let saw = (ph - floor(ph)) * 2 - 1
            let ph2 = t * f * 1.004
            let saw2 = (ph2 - floor(ph2)) * 2 - 1
            let raw = (saw + saw2) * 0.5
            let cutoff = 0.035 + 0.02 * sin(t * 0.7)   // slow movement in the filter
            lp += cutoff * (raw - lp)
            let gain = note < 48 ? 0.05 : 0.026
            add(i, lp * env * fade * gain, pan: pan)
        }
    }
}

// MARK: Pluck arpeggio from the phone's entrance to the end card

func pluck(at t0: Double, note: Double, gain: Double, pan: Double, decay: Double = 5) {
    let f = midi(note), start = Int(t0 * sr), len = Int(1.2 * sr)
    for j in 0..<len {
        let t = Double(j) / sr
        let env = exp(-decay * t) * min(t / 0.004, 1)
        let v = (sin(2 * .pi * f * t) + 0.3 * sin(4 * .pi * f * t) * exp(-12 * t)) * env * gain
        add(start + j, v, pan: pan)
    }
}

let step = 0.25
var t = 4.3
var idx = 0
while t < 17.0 {
    let s = cuts.lastIndex { $0 <= t } ?? 0
    let tones = chords[s].dropFirst().map { $0 + 12 }
    let pattern = [0, 2, 1, 3, 2, 1, 3, 2]
    let note = tones[pattern[idx % pattern.count] % tones.count]
    let accent = idx % 4 == 0 ? 1.0 : 0.7
    pluck(at: t, note: note, gain: 0.07 * accent, pan: idx % 2 == 0 ? -0.4 : 0.4)
    t += step
    idx += 1
}

// MARK: Soft pulse (a round low thump) on the beat, scenes 3-6

for beat in stride(from: 4.3, to: 17.0, by: 0.5) {
    let start = Int(beat * sr)
    for j in 0..<Int(0.35 * sr) {
        let tt = Double(j) / sr
        let f = 52 + 60 * exp(-30 * tt)
        add(start + j, sin(2 * .pi * f * tt) * exp(-9 * tt) * 0.16)
    }
}

// MARK: Whooshes into each cut: filtered noise swelling up

var seed: UInt32 = 1
func noise() -> Double { seed = seed &* 1_664_525 &+ 1_013_904_223; return Double(seed) / Double(UInt32.max) * 2 - 1 }
for cut in cuts.dropFirst().dropLast() {
    let dur = 0.7, start = Int((cut - dur) * sr)
    var lp = 0.0, bp = 0.0
    for j in 0..<Int((dur + 0.25) * sr) {
        let tt = Double(j) / sr
        let rise = tt < dur ? pow(tt / dur, 2) : exp(-14 * (tt - dur))
        let c = 0.01 + 0.18 * rise
        lp += c * (noise() - lp)
        bp += 0.5 * (lp - bp)
        add(start + j, (lp - bp * 0.5) * rise * 0.22, pan: sin(tt * 6) * 0.6)
    }
}

// MARK: Taps (soft glassy clicks), matching the taps drawn on screen

for tap in [6.9, 9.05, 10.55] {
    let start = Int(tap * sr)
    for j in 0..<Int(0.12 * sr) {
        let tt = Double(j) / sr
        add(start + j, (sin(2 * .pi * 2400 * tt) * 0.5 + sin(2 * .pi * 1200 * tt)) * exp(-60 * tt) * 0.12)
    }
}

// MARK: Reminder chime and logo blooms

pluck(at: 15.1, note: 81, gain: 0.16, pan: 0, decay: 2.5)
pluck(at: 15.26, note: 88, gain: 0.14, pan: 0, decay: 2.2)
for (at, root) in [(2.45, 62.0), (17.35, 62.0)] {
    for (k, iv) in [0.0, 7, 11, 14, 16, 19].enumerated() {
        pluck(at: at + Double(k) * 0.035, note: root + 12 + iv, gain: 0.06, pan: Double(k % 2 == 0 ? -1 : 1) * 0.5, decay: 1.6)
    }
    let start = Int(at * sr)   // low bloom under the logo
    for j in 0..<Int(1.4 * sr) {
        let tt = Double(j) / sr
        add(start + j, sin(2 * .pi * 55 * tt) * exp(-3 * tt) * min(tt / 0.02, 1) * 0.2)
    }
}

// MARK: Space: a small stereo echo, then normalize to -1 dBFS with a short fade out

for (delay, g) in [(0.19, 0.22), (0.31, 0.16), (0.47, 0.1)] {
    let d = Int(delay * sr)
    for i in stride(from: n - 1, through: d, by: -1) {
        L[i] += R[i - d] * Float(g)
        R[i] += L[i - d] * Float(g)
    }
}
// Gentle tanh saturation for a fuller, louder mix (about -15 dB RMS instead of -21).
let pre = max(L.map(abs).max() ?? 1, R.map(abs).max() ?? 1)
let drive: Float = 3
for i in 0..<n {
    L[i] = tanh(drive * L[i] / pre) / tanh(drive)
    R[i] = tanh(drive * R[i] / pre) / tanh(drive)
}
let peak = max(L.map(abs).max() ?? 1, R.map(abs).max() ?? 1)
let norm = Float(pow(10, -1.0 / 20)) / max(peak, 1e-6)
for i in 0..<n {
    let tt = Double(i) / sr
    let f = Float(min(1, (length - tt) / 0.4)) * Float(min(1, tt / 0.05))
    L[i] *= norm * f
    R[i] *= norm * f
}

// MARK: Write audio, then mux with the silent video

let args = CommandLine.arguments
guard args.count == 3 else { print("usage: peek-sound <video.mp4> <out.mp4>"); exit(2) }
let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("peek-soundtrack.caf")
try? FileManager.default.removeItem(at: tmp)
let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 2)!
let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))!
buffer.frameLength = AVAudioFrameCount(n)
L.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: n) }
R.withUnsafeBufferPointer { buffer.floatChannelData![1].update(from: $0.baseAddress!, count: n) }
do {
    let file = try AVAudioFile(forWriting: tmp, settings: format.settings)
    try file.write(from: buffer)
}
// Keep a WAV next to the video so it can be reused in an editor.
let wav = URL(fileURLWithPath: args[2]).deletingPathExtension().appendingPathExtension("wav")
try? FileManager.default.removeItem(at: wav)
do {
    let file = try AVAudioFile(forWriting: wav, settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: sr,
                                                            AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 16,
                                                            AVLinearPCMIsFloatKey: false])
    try file.write(from: buffer)
}

let done = DispatchSemaphore(value: 0)
Task {
    do {
        let video = AVURLAsset(url: URL(fileURLWithPath: args[1]))
        let audio = AVURLAsset(url: tmp)
        let comp = AVMutableComposition()
        let dur = try await video.load(.duration)
        let range = CMTimeRange(start: .zero, duration: dur)
        guard let v = try await video.loadTracks(withMediaType: .video).first,
              let a = try await audio.loadTracks(withMediaType: .audio).first else { print("no tracks"); exit(1) }
        try comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)?.insertTimeRange(range, of: v, at: .zero)
        try comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)?.insertTimeRange(range, of: a, at: .zero)
        let out = URL(fileURLWithPath: args[2])
        try? FileManager.default.removeItem(at: out)
        guard let export = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetHighestQuality) else { exit(1) }
        try await export.export(to: out, as: .mp4)
        print("wrote \(out.path)")
    } catch { print("error: \(error)") }
    done.signal()
}
done.wait()
