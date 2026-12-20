// Original electronic soundtrack for the Peek launch video, synthesized from scratch (no samples, no licensing).
// 145 BPM, so one bar (1.65 s) lands on each half scene and two bars on each scene cut.
// Intro: a ticking clock, filtered chords and word blips. Logo hit, then a snare-roll build and riser.
// Drop at 4.3 s when the phone lands: four-on-the-floor kick, pumping sub bass, wide supersaw chords,
// claps, hats, crashes. Second half adds a plucked arpeggio. Effects: whooshes on phone moves,
// UI pops on captions, glassy taps, a notification ding, a fill and a final impact on the end card.
// Run from the repo root:
//   swiftc -O -swift-version 5 scripts/launch_video/Soundtrack.swift -o /tmp/peek-sound
//   /tmp/peek-sound /tmp/Peek-launch-video.mp4 docs/media/Peek-launch-video-sound.mp4

import AVFoundation

let sr = 48_000.0, length = 20.0
let n = Int(sr * length)
var musicL = [Float](repeating: 0, count: n), musicR = [Float](repeating: 0, count: n)  // ducked by the kick
var L = [Float](repeating: 0, count: n), R = [Float](repeating: 0, count: n)            // drums and effects

let beat = 60.0 / 145.4545, bar = beat * 4
let drop = 4.3, fillStart = 17.5 - 2 * beat, outro = 17.5

func midi(_ m: Double) -> Double { 440 * pow(2, (m - 69) / 12) }
func put(_ i: Int, _ v: Double, _ pan: Double = 0, music: Bool = false) {
    guard i >= 0 && i < n else { return }
    let l = Float(v * min(1, 1 - pan)), r = Float(v * min(1, 1 + pan))
    if music { musicL[i] += l; musicR[i] += r } else { L[i] += l; R[i] += r }
}
var seed: UInt32 = 7
func noise() -> Double { seed = seed &* 1_664_525 &+ 1_013_904_223; return Double(seed) / Double(UInt32.max) * 2 - 1 }
func coef(_ hz: Double) -> Double { 1 - exp(-2 * .pi * min(hz, sr * 0.45) / sr) }

// MARK: Harmony: F#m - D - A - E, one chord per bar after the drop

let fsm: [Double] = [54, 57, 61, 66], dmaj: [Double] = [50, 57, 62, 66], amaj: [Double] = [52, 57, 61, 64], emaj: [Double] = [52, 56, 59, 64]
let roots: [Double] = [42, 38, 33, 40]
func chordIndex(_ t: Double) -> Int {
    if t < drop { return t < 2.45 ? 0 : 1 }
    if t >= outro { return 0 }
    return Int((t - drop) / bar) % 4
}
let chordTable = [fsm, dmaj, amaj, emaj]

/// Filter cutoff for the chords over time: closed in the intro, opening through the build, wide after the drop.
func cutoff(_ t: Double) -> Double {
    if t < 2.45 { return 500 }
    if t < drop { return 500 * pow(12, (t - 2.45) / (drop - 2.45)) }
    if t < outro { return 4200 + 1500 * sin(t * 1.3) }
    return 4200 * pow(0.06, min((t - outro) / 2.4, 1))
}

// MARK: Supersaw chords, rendered per chord span

var spans: [(Double, Double, Int)] = [(0, 2.45, 0), (2.45, drop - 0.12, 1)]
var s = drop
while s < fillStart - 0.01 { spans.append((s, min(s + bar, fillStart), chordIndex(s + 0.01))); s += bar }
spans.append((fillStart, outro, 3))
spans.append((outro, length, 0))

for (a, b, c) in spans {
    let start = Int(a * sr), end = min(Int((b + 0.08) * sr), n)
    for note in chordTable[c] {
        for (k, det) in [-0.011, -0.005, 0, 0.005, 0.011].enumerated() {
            let f = midi(note) * (1 + det)
            var ph = Double(k) * 0.21
            var lp1 = 0.0, lp2 = 0.0
            let pan = (Double(k) - 2) * 0.35
            for i in start..<end {
                let t = Double(i) / sr
                ph += f / sr; if ph >= 1 { ph -= 1 }
                let c1 = coef(cutoff(t))
                lp1 += c1 * ((ph * 2 - 1) - lp1)
                lp2 += c1 * (lp1 - lp2)
                let env = min((t - a) / 0.02, 1) * min(max((b + 0.08 - t) / 0.08, 0), 1)
                let level = t < drop ? 0.055 : 0.022
                put(i, lp2 * env * level, pan, music: true)
            }
        }
    }
}

// MARK: Sub bass after the drop: a saturated sine following the roots

for i in Int(drop * sr)..<Int(17.5 * sr + 1.6 * sr) {
    let t = Double(i) / sr
    let r = t >= outro ? roots[0] : roots[chordIndex(t)]
    let f = midi(r)
    let p = 2 * Double.pi * f * t
    let raw = sin(p) + 0.35 * sin(2 * p) + 0.12 * sin(3 * p)
    let env = t >= outro ? exp(-2.2 * (t - outro)) : min((t - drop) / 0.01, 1)
    put(i, tanh(raw * 1.6) * 0.17 * env, 0, music: true)
}

// MARK: Plucked arpeggio, second half (16ths with a ping-pong echo)

do {
    var t = 10.9, k = 0
    let pattern = [0, 1, 2, 3, 2, 1, 3, 2]
    while t < fillStart {
        let notes = chordTable[chordIndex(t + 0.001)].map { $0 + 12 }
        let f = midi(notes[pattern[k % 8] % notes.count])
        let start = Int(t * sr)
        for j in 0..<Int(0.35 * sr) {
            let tt = Double(j) / sr
            let pulse = sin(2 * .pi * f * tt) > 0.2 ? 1.0 : -1.0
            let v = (pulse * 0.5 + sin(2 * .pi * f * 2 * tt) * 0.5) * exp(-14 * tt) * min(tt / 0.002, 1) * 0.045
            put(start + j, v, -0.3, music: true)
            put(start + j + Int(beat * 0.75 * sr), v * 0.45, 0.6, music: true)
            put(start + j + Int(beat * 1.5 * sr), v * 0.22, -0.6, music: true)
        }
        t += beat / 4; k += 1
    }
}

// MARK: Drums

var kicks: [Double] = []
func kick(_ t0: Double, _ g: Double = 1) {
    kicks.append(t0)
    let start = Int(t0 * sr)
    var ph = 0.0
    for j in 0..<Int(0.45 * sr) {
        let tt = Double(j) / sr
        ph += (45 + 140 * exp(-35 * tt)) / sr
        let body = sin(2 * .pi * ph) * exp(-6 * tt)
        let click = tt < 0.004 ? noise() * (1 - tt / 0.004) * 0.5 : 0
        put(start + j, tanh((body + click) * 1.8) * 0.55 * g)
    }
}
func clap(_ t0: Double, _ g: Double = 1) {
    let start = Int(t0 * sr)
    var lp = 0.0, hp = 0.0
    for j in 0..<Int(0.25 * sr) {
        let tt = Double(j) / sr
        let x = noise()
        lp += 0.35 * (x - lp); hp = x - lp
        let bursts = [0, 0.011, 0.022].map { tt >= $0 ? exp(-90 * (tt - $0)) : 0 }.reduce(0, +)
        let env = bursts * 0.5 + exp(-16 * tt) * 0.6
        put(start + j, (hp * 0.8 + sin(2 * .pi * 190 * tt) * exp(-40 * tt) * 0.4) * env * 0.3 * g, 0.05)
    }
}
func hat(_ t0: Double, open: Bool, _ g: Double = 1, pan: Double = 0) {
    let start = Int(t0 * sr)
    var lp = 0.0
    for j in 0..<Int((open ? 0.22 : 0.05) * sr) {
        let tt = Double(j) / sr
        let x = noise(); lp += 0.6 * (x - lp)
        put(start + j, (x - lp) * exp(-(open ? 14 : 70) * tt) * 0.14 * g, pan)
    }
}
func crash(_ t0: Double, _ g: Double = 1) {
    let start = Int(t0 * sr)
    var lp = 0.0
    for j in 0..<Int(2.2 * sr) {
        let tt = Double(j) / sr
        let x = noise(); lp += 0.4 * (x - lp)
        let shimmer = sin(2 * .pi * 5200 * tt + 3 * sin(2 * .pi * 7300 * tt)) * 0.15
        put(start + j, ((x - lp) + shimmer) * exp(-2.4 * tt) * 0.11 * g, sin(tt * 9) * 0.5)
    }
}
func impact(_ t0: Double, _ g: Double = 1) {
    let start = Int(t0 * sr)
    var ph = 0.0
    for j in 0..<Int(1.8 * sr) {
        let tt = Double(j) / sr
        ph += (32 + 90 * exp(-8 * tt)) / sr
        put(start + j, tanh(sin(2 * .pi * ph) * 2) * exp(-2.2 * tt) * 0.5 * g)
    }
    crash(t0, 1.3 * g)
}

// Intro: a clock tick on every beat ("what's next?"), softer through the build.
do {
    var t = 0.08
    var k = 0
    while t < 2.4 {
        let start = Int(t * sr)
        let f = k % 2 == 0 ? 3100.0 : 2500.0
        for j in 0..<Int(0.03 * sr) {
            let tt = Double(j) / sr
            put(start + j, sin(2 * .pi * f * tt) * exp(-220 * tt) * 0.5, k % 2 == 0 ? -0.3 : 0.3)
        }
        t += beat; k += 1
    }
}

// Build 2.45 - 4.18: snare roll that speeds up and rises, plus a noise riser.
do {
    var t = 2.6
    while t < 4.16 {
        let p = (t - 2.45) / (drop - 2.45)
        let start = Int(t * sr)
        var lp = 0.0
        for j in 0..<Int(0.09 * sr) {
            let tt = Double(j) / sr
            let x = noise(); lp += 0.3 * (x - lp)
            let tone = sin(2 * .pi * (180 + 260 * p) * tt)
            put(start + j, ((x - lp) * 0.7 + tone * 0.3) * exp(-38 * tt) * (0.08 + 0.22 * p))
        }
        t += p < 0.45 ? beat / 2 : (p < 0.8 ? beat / 4 : beat / 8)
    }
    var lp = 0.0, ph = 0.0
    for i in Int(2.45 * sr)..<Int(4.2 * sr) {
        let t = Double(i) / sr
        let p = (t - 2.45) / (4.2 - 2.45)
        let x = noise()
        lp += coef(300 + 9000 * p * p) * (x - lp)
        ph += (220 * pow(8, p)) / sr
        let saw = (ph - floor(ph)) * 2 - 1
        put(i, (lp * 0.5 + saw * 0.12) * p * p * 0.5, sin(t * 7) * 0.4)
    }
}

// Main groove: kick on every beat, clap on 2 and 4, hats on the off-beats (16ths in the second half).
do {
    var t = drop, k = 0
    while t < fillStart - 0.001 {
        kick(t)
        if k % 2 == 1 { clap(t) }
        hat(t + beat / 2, open: true, 0.8, pan: 0.25)
        if t >= 10.9 {
            hat(t + beat / 4, open: false, 0.6, pan: -0.35)
            hat(t + beat * 3 / 4, open: false, 0.6, pan: 0.35)
        }
        t += beat; k += 1
    }
}
// Fill into the end card: a fast snare roll.
do {
    var t = fillStart, k = 0
    while t < outro - 0.01 {
        clap(t, 0.5 + 0.5 * Double(k) / 16)
        t += beat / 8; k += 1
    }
}

// Section hits.
impact(drop, 1.1)
for t in [drop + 2 * bar, drop + 4 * bar, drop + 6 * bar] { crash(t, 0.8) }
impact(outro, 1.2)
kick(outro, 1.2)

// MARK: Effects synced to the picture

/// A swish of filtered noise that sweeps across the stereo field (phone moving between sides).
func whoosh(_ center: Double, toRight: Bool, _ g: Double = 1) {
    let dur = 0.7, start = Int((center - dur / 2) * sr)
    var lp = 0.0
    for j in 0..<Int(dur * sr) {
        let tt = Double(j) / sr, p = tt / dur
        let env = sin(.pi * p) * sin(.pi * p)
        let x = noise(); lp += coef(500 + 6000 * env) * (x - lp)
        put(start + j, lp * env * 0.5 * g, (toRight ? 1 : -1) * (p * 2 - 1) * 0.9)
    }
}
/// A short rising "pop" for UI elements appearing.
func pop(_ t0: Double, _ f0: Double = 700, _ g: Double = 1) {
    let start = Int(t0 * sr)
    var ph = 0.0
    for j in 0..<Int(0.12 * sr) {
        let tt = Double(j) / sr
        ph += (f0 + 900 * tt / 0.12) / sr
        put(start + j, sin(2 * .pi * ph) * exp(-30 * tt) * min(tt / 0.003, 1) * 0.22 * g)
    }
}
func tap(_ t0: Double) {
    let start = Int(t0 * sr)
    for j in 0..<Int(0.08 * sr) {
        let tt = Double(j) / sr
        put(start + j, (sin(2 * .pi * 1800 * tt) * 0.6 + sin(2 * .pi * 3600 * tt) * 0.3 + noise() * 0.2) * exp(-75 * tt) * 0.32)
    }
}
func ding(_ t0: Double) {
    for (k, note) in [88.0, 93.0, 100.0].enumerated() {
        let start = Int((t0 + Double(k) * 0.09) * sr), f = midi(note)
        for j in 0..<Int(1.4 * sr) {
            let tt = Double(j) / sr
            let v = (sin(2 * .pi * f * tt) + 0.4 * sin(2 * .pi * f * 2.76 * tt) * exp(-8 * tt)) * exp(-3.2 * tt) * min(tt / 0.002, 1)
            put(start + j, v * 0.14, Double(k - 1) * 0.3)
        }
    }
}
/// A reverse swell that pulls into the logo.
func swell(into t1: Double, _ dur: Double = 0.9) {
    let start = Int((t1 - dur) * sr)
    var lp = 0.0
    for j in 0..<Int(dur * sr) {
        let tt = Double(j) / sr, p = tt / dur
        let x = noise(); lp += coef(800 + 7000 * p) * (x - lp)
        put(start + j, lp * pow(p, 3) * 0.55)
    }
}

pop(0.15, 600, 0.8); pop(1.05, 750, 0.8)                         // hook lines
swell(into: 2.45); impact(2.45, 0.8)                             // logo
for (t, f) in [(5.0, 700.0), (8.1, 760), (11.3, 820), (14.7, 880)] { pop(t, f) }   // caption pills
whoosh(7.95, toRight: false); whoosh(11.25, toRight: true); whoosh(14.6, toRight: false)  // phone moves
for t in [6.9, 9.05, 10.55] { tap(t) }                           // on-screen taps
ding(15.1)                                                       // reminder
swell(into: outro, 0.5)

// MARK: Mix: duck the music under each kick, glue with saturation, normalize

do {
    kicks.sort()
    var ki = 0
    for i in 0..<n {
        let t = Double(i) / sr
        while ki + 1 < kicks.count && kicks[ki + 1] <= t { ki += 1 }
        var duck = 1.0
        if !kicks.isEmpty && kicks[ki] <= t { duck = 1 - 0.75 * exp(-(t - kicks[ki]) / 0.11) }
        L[i] += musicL[i] * Float(duck)
        R[i] += musicR[i] * Float(duck)
    }
}
// Small stereo room on everything.
for (delay, g) in [(0.023, 0.18), (0.041, 0.14), (0.067, 0.1)] {
    let d = Int(delay * sr)
    for i in stride(from: n - 1, through: d, by: -1) {
        L[i] += R[i - d] * Float(g)
        R[i] += L[i - d] * Float(g)
    }
}
let pre = max(L.map(abs).max() ?? 1, R.map(abs).max() ?? 1)
let drive: Float = 1.8
for i in 0..<n {
    L[i] = tanh(drive * L[i] / pre) / tanh(drive)
    R[i] = tanh(drive * R[i] / pre) / tanh(drive)
}
let peak = max(L.map(abs).max() ?? 1, R.map(abs).max() ?? 1)
let norm = Float(pow(10, -0.8 / 20)) / max(peak, 1e-6)
for i in 0..<n {
    let tt = Double(i) / sr
    let f = Float(min(1, (length - tt) / 0.3)) * Float(min(1, tt / 0.01))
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
