// Peek launch video: 20 s, 1920x1080, 30 fps, rendered frame by frame from SwiftUI.
// Run from the repo root. Build:  swiftc -O -swift-version 5 scripts/launch_video/LaunchVideo.swift -o /tmp/peek-video
// Run:    /tmp/peek-video <shots dir> <out.mp4>            (whole video)
//         /tmp/peek-video <shots dir> <out dir> --stills 1,3.5,6   (PNG frames to review)
// Shots (docs/media/launch-shots): 1-import.png, 2-review.png, 3-ready.png, 4-home.png (simulator screenshots, 1320x2868),
// plus the wordmark SVG and app icon from the asset catalog.

import AppKit
import AVFoundation
import SwiftUI

let W: CGFloat = 1920, H: CGFloat = 1080
let fps = 30.0, duration = 20.0

// MARK: Palette (same as the app)

extension Color {
    init(hex: UInt32, _ a: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: a)
    }
    static let brand = Color(hex: 0x0028EE)
    static let soft = Color(hex: 0xDCE2FF)
    static let text = Color(hex: 0x111318)
    static let muted = Color(hex: 0x6B7080)
}

// MARK: Timing

func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp((t - a) / (b - a)) }
func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
func easeIn(_ x: Double) -> Double { x * x * x }
func easeInOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
/// A soft spring with a little overshoot, settles by x = 1.
func spring(_ x: Double) -> Double { x <= 0 ? 0 : 1 - exp(-6 * x) * cos(9 * x) }
func lerp(_ a: Double, _ b: Double, _ p: Double) -> Double { a + (b - a) * p }

/// Piecewise keyframes, eased in and out between each pair.
func keyframes(_ t: Double, _ ks: [(Double, Double)]) -> Double {
    guard let first = ks.first, let last = ks.last else { return 0 }
    if t <= first.0 { return first.1 }
    if t >= last.0 { return last.1 }
    for i in 0..<(ks.count - 1) where t >= ks[i].0 && t <= ks[i + 1].0 {
        return lerp(ks[i].1, ks[i + 1].1, easeInOut(seg(t, ks[i].0, ks[i + 1].0)))
    }
    return last.1
}

// MARK: Assets

struct Assets {
    let shots: [String: NSImage]
    let wordmark: NSImage
    let icon: NSImage
}

// MARK: Background: a drifting pastel mesh, like the app's backdrop

struct Backdrop: View {
    let t: Double
    var body: some View {
        let dx = Float(0.08 * sin(t * 0.5)), dy = Float(0.06 * cos(t * 0.4))
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.45], [0.55 + dx, 0.42 + dy], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1],
        ], colors: [
            Color(hex: 0xC7D2FF), Color(hex: 0xD9DCFF), Color(hex: 0xECE9FF),
            Color(hex: 0xECE9FF), Color(hex: 0xF1EEFF), Color(hex: 0xC9D4FF),
            Color(hex: 0xF7F8FC), Color(hex: 0xF4F1FF), Color(hex: 0xE6EBFF),
        ])
        .overlay {
            Circle().fill(Color(hex: 0xF1D9FF, 0.75)).frame(width: 900).blur(radius: 140)
                .offset(x: 620 + 60 * sin(t * 0.3), y: -420 + 40 * cos(t * 0.35))
        }
        .overlay {
            Circle().fill(Color(hex: 0xB9C6FF, 0.55)).frame(width: 700).blur(radius: 160)
                .offset(x: -700 + 50 * cos(t * 0.25), y: 380)
        }
    }
}

// MARK: Kinetic text: words rise in from a blur, one after another

struct Kinetic: View {
    let lines: [String]   // a word wrapped in * is brand blue
    let t: Double, start: Double, end: Double
    var size: CGFloat = 84
    var weight: Font.Weight = .bold
    var color: Color = .text
    var align: HorizontalAlignment = .leading
    var stagger = 0.06

    var body: some View {
        let words = lines.map { $0.split(separator: " ").map(String.init) }
        VStack(alignment: align, spacing: size * 0.02) {
            ForEach(Array(words.enumerated()), id: \.offset) { li, line in
                HStack(spacing: size * 0.24) {
                    ForEach(Array(line.enumerated()), id: \.offset) { wi, raw in
                        let k = Double(words[..<li].reduce(0) { $0 + $1.count } + wi)
                        let p = easeOut(seg(t, start + k * stagger, start + k * stagger + 0.6))
                        let q = easeIn(seg(t, end - 0.35, end))
                        let blue = raw.hasPrefix("*")
                        Text(raw.replacingOccurrences(of: "*", with: ""))
                            .font(.system(size: size, weight: weight))
                            .tracking(-size * 0.025)
                            .foregroundStyle(blue ? Color.brand : color)
                            .opacity(p * (1 - q))
                            .offset(y: (1 - p) * size * 0.55 - q * size * 0.25)
                            .blur(radius: (1 - p) * 14 + q * 10)
                    }
                }
            }
        }
        .fixedSize()
    }
}

/// Eyebrow pill (step number and name) plus title and a line of detail.
struct Caption: View {
    let step: String, name: String, title: [String], detail: String
    let t: Double, start: Double, end: Double

    var body: some View {
        let p = easeOut(seg(t, start, start + 0.5)), q = easeIn(seg(t, end - 0.35, end))
        let d = easeOut(seg(t, start + 0.55, start + 1.1))
        VStack(alignment: .leading, spacing: 26) {
            HStack(spacing: 10) {
                Text(step).font(.system(size: 22, weight: .heavy)).monospacedDigit()
                Text(name).font(.system(size: 24, weight: .semibold))
            }
            .foregroundStyle(Color.brand)
            .padding(.horizontal, 20).padding(.vertical, 10)
            .background(Color.soft, in: Capsule())
            .opacity(p * (1 - q)).offset(y: (1 - p) * 20).blur(radius: q * 8)
            Kinetic(lines: title, t: t, start: start + 0.12, end: end, size: 82)
            Text(detail)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Color.muted)
                .frame(width: 620, alignment: .leading)
                .opacity(d * (1 - q)).offset(y: (1 - d) * 16).blur(radius: (1 - d) * 8 + q * 8)
        }
        .frame(width: 720, alignment: .leading)
    }
}

// MARK: Phone

let screenH: CGFloat = 880, screenW: CGFloat = 880 * 1320 / 2868, bezel: CGFloat = 12

struct Phone: View {
    let a: Assets, t: Double

    /// Which screenshot shows when, each pushing in over the last.
    static let screens: [(String, Double)] = [("1-import", 0), ("2-review", 7.45), ("3-ready", 9.4), ("4-home", 10.9)]

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 70, style: .continuous).fill(Color(hex: 0x16171C))
            RoundedRectangle(cornerRadius: 70, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.05)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2)
            ZStack {
                ForEach(Array(Self.screens.enumerated()), id: \.offset) { i, s in
                    let p = i == 0 ? 1 : easeOut(seg(t, s.1, s.1 + 0.4))
                    if let img = a.shots[s.0], p > 0 {
                        Image(nsImage: img).resizable().frame(width: screenW, height: screenH)
                            .opacity(p).offset(x: (1 - p) * 60)
                    }
                }
                overlays
                Capsule().fill(.black).frame(width: 118, height: 34).position(x: screenW / 2, y: 30)
            }
            .frame(width: screenW, height: screenH)
            .clipShape(RoundedRectangle(cornerRadius: 58, style: .continuous))
        }
        .frame(width: screenW + bezel * 2, height: screenH + bezel * 2)
    }

    /// Highlights and taps drawn on the screen, in fractions of its size.
    @ViewBuilder private var overlays: some View {
        highlight(x: 0.046, y: 0.461, w: 0.908, h: 0.262, from: 8.1, to: 9.2)   // the conflict card
        highlight(x: 0.046, y: 0.214, w: 0.908, h: 0.256, from: 11.7, to: 13.9) // the next-session ticket
        tap(x: 0.266, y: 0.305, at: 6.9)   // Photos tile
        tap(x: 0.175, y: 0.635, at: 9.05)  // pick Hall B
        tap(x: 0.5, y: 0.927, at: 10.55)   // Save
    }

    private func highlight(x: Double, y: Double, w: Double, h: Double, from: Double, to: Double) -> some View {
        let p = easeOut(seg(t, from, from + 0.4)) * (1 - easeIn(seg(t, to - 0.3, to)))
        let pulse = 0.5 + 0.5 * sin((t - from) * 5)
        return RoundedRectangle(cornerRadius: 22, style: .continuous)
            .strokeBorder(Color.brand, lineWidth: 3)
            .shadow(color: Color.brand.opacity(0.35 + 0.35 * pulse), radius: 14)
            .frame(width: screenW * w + 8, height: screenH * h + 8)
            .scaleEffect(1.04 - 0.04 * p)
            .opacity(p)
            .position(x: screenW * (x + w / 2), y: screenH * (y + h / 2))
    }

    private func tap(x: Double, y: Double, at: Double) -> some View {
        let p = seg(t, at, at + 0.55)
        let visible = t >= at - 0.25 && t <= at + 0.55
        let dot = easeOut(seg(t, at - 0.25, at))
        return ZStack {
            Circle().fill(Color.brand.opacity(0.22)).frame(width: 40, height: 40).scaleEffect(0.6 + 2.2 * easeOut(p))
                .opacity(1 - p)
            Circle().fill(Color.white.opacity(0.9)).frame(width: 30, height: 30)
                .overlay(Circle().strokeBorder(Color.brand.opacity(0.5), lineWidth: 2))
                .scaleEffect(t < at ? 0.7 + 0.3 * dot : 1 - 0.15 * sin(.pi * p))
                .opacity(t < at ? dot : 1 - easeIn(p))
                .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
        }
        .opacity(visible ? 1 : 0)
        .position(x: screenW * x, y: screenH * y)
    }
}

// MARK: Notification banner (the reminder Peek schedules, same wording as the app)

struct Banner: View {
    let a: Assets
    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            Image(nsImage: a.icon).resizable().frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Registration and coffee starts in 5 min").font(.system(size: 23, weight: .semibold))
                    Spacer(minLength: 8)
                    Text("now").font(.system(size: 19)).foregroundStyle(Color.muted)
                }
                Text("Foyer · 9:00 AM").font(.system(size: 22)).foregroundStyle(Color.text.opacity(0.8))
            }
            .foregroundStyle(Color.text)
        }
        .padding(22)
        .frame(width: 640)
        .background(Color.white.opacity(0.94), in: RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 34, style: .continuous).strokeBorder(.white, lineWidth: 1.5))
        .shadow(color: Color(hex: 0x2A3BD9, 0.22), radius: 40, y: 20)
    }
}

// MARK: One frame

struct Frame: View {
    let a: Assets, t: Double

    var body: some View {
        ZStack {
            Backdrop(t: t)

            // 1. Hook
            VStack(spacing: 10) {
                Kinetic(lines: ["Event programs are long."], t: t, start: 0.15, end: 2.45, size: 96, align: .center)
                Kinetic(lines: ["You just need *what's *next."], t: t, start: 1.05, end: 2.45, size: 96, align: .center)
            }
            .position(x: W / 2, y: H / 2)

            // 2. Logo
            logo

            // 3-6. Phone with captions on alternating sides
            phone
            caption(step: "01", name: "Import", title: ["Snap a poster.", "Drop a *PDF."],
                    detail: "Photos, scans and files. Several pages at once.", start: 5.0, end: 7.7, left: true)
            caption(step: "02", name: "Check", title: ["Read on", "your *iPhone."],
                    detail: "Apple Intelligence reads it. Anything unclear, you decide.", start: 8.1, end: 10.9, left: false)
            caption(step: "03", name: "Go", title: ["Know what's next.", "And *where."],
                    detail: "A countdown, the room, and your plan.", start: 11.3, end: 14.3, left: true)
            caption(step: "04", name: "Remind", title: ["A nudge before", "it *starts."],
                    detail: "No account. Nothing leaves your iPhone.", start: 14.7, end: 17.3, left: false)
            banner

            // 7. End card
            endCard
        }
        .frame(width: W, height: H)
        .clipped()
    }

    private var logo: some View {
        let p = spring(seg(t, 2.45, 3.6)), q = easeIn(seg(t, 4.05, 4.5))
        let tag = easeOut(seg(t, 3.0, 3.6))
        return VStack(spacing: 34) {
            Image(nsImage: a.wordmark).resizable().renderingMode(.template).scaledToFit()
                .foregroundStyle(Color.brand).frame(width: 300)
                .scaleEffect(0.7 + 0.3 * p - 0.15 * q)
                .blur(radius: (1 - min(p, 1)) * 18 + q * 16)
            Text("Every program, made clear.")
                .font(.system(size: 44, weight: .semibold)).tracking(-0.8)
                .foregroundStyle(Color.text)
                .opacity(tag).offset(y: (1 - tag) * 18).blur(radius: (1 - tag) * 8 + q * 10)
        }
        .opacity(min(p * 1.4, 1) * (1 - q))
        .position(x: W / 2, y: H / 2)
    }

    private var phone: some View {
        let enter = spring(seg(t, 4.3, 5.4)), exit = easeIn(seg(t, 17.05, 17.5))
        let x = keyframes(t, [(4.3, 1330), (7.6, 1330), (8.3, 590), (10.9, 590), (11.6, 1330), (14.3, 1330), (15.0, 590)])
        // Tilt a little while it travels, like a hand moving it.
        let moving = [7.6, 10.9, 14.3].map { sin(.pi * seg(t, $0, $0 + 0.7)) }.reduce(0, +)
        let dir: Double = (t > 10.9 && t < 14.3) ? 1 : -1
        let zoom = keyframes(t, [(11.6, 1), (12.4, 1.06), (13.9, 1.06), (14.3, 1)])
        return Phone(a: a, t: t)
            .rotation3DEffect(.degrees(dir * 10 * moving), axis: (0, 1, 0), perspective: 0.6)
            .rotationEffect(.degrees((1 - enter) * 8))
            .scaleEffect((0.9 + 0.1 * enter) * zoom * (1 - 0.12 * exit))
            .shadow(color: Color(hex: 0x2A3BD9, 0.25), radius: 60, y: 40)
            .opacity(t < 4.3 ? 0 : 1 - exit)
            .position(x: x, y: H / 2 + (1 - enter) * 900 - exit * 40)
    }

    private func caption(step: String, name: String, title: [String], detail: String,
                         start: Double, end: Double, left: Bool) -> some View {
        Caption(step: step, name: name, title: title, detail: detail, t: t, start: start, end: end)
            .opacity(t > start - 0.1 && t < end + 0.1 ? 1 : 0)
            .position(x: left ? 560 : 1360 + 40, y: H / 2)
    }

    private var banner: some View {
        let p = spring(seg(t, 15.1, 16.1)), q = easeIn(seg(t, 16.95, 17.35))
        return Banner(a: a)
            .scaleEffect(0.92 + 0.08 * p)
            .opacity(min(p * 1.5, 1) * (1 - q))
            .position(x: 590, y: 250 - (1 - p) * 70 - q * 30)
    }

    private var endCard: some View {
        let p = spring(seg(t, 17.5, 18.6)), tag = easeOut(seg(t, 18.0, 18.6)), foot = easeOut(seg(t, 18.5, 19.1))
        return VStack(spacing: 30) {
            Image(nsImage: a.wordmark).resizable().renderingMode(.template).scaledToFit()
                .foregroundStyle(Color.brand).frame(width: 260)
                .scaleEffect(0.75 + 0.25 * p).blur(radius: (1 - min(p, 1)) * 16)
                .opacity(min(p * 1.4, 1))
            Kinetic(lines: ["Every program, made *clear."], t: t, start: 17.95, end: 99, size: 72, align: .center)
                .opacity(tag > 0 ? 1 : 0)
            Text("For iPhone")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Color.brand)
                .padding(.horizontal, 26).padding(.vertical, 12)
                .background(Color.soft, in: Capsule())
                .opacity(foot).offset(y: (1 - foot) * 14)
        }
        .opacity(t < 17.45 ? 0 : 1)
        .position(x: W / 2, y: H / 2)
    }
}

// MARK: Rendering

@MainActor func image(_ a: Assets, _ t: Double) -> CGImage? {
    let r = ImageRenderer(content: Frame(a: a, t: t))
    r.proposedSize = ProposedViewSize(width: W, height: H)
    r.scale = 1
    return r.cgImage
}

@MainActor func run() throws {
    let args = CommandLine.arguments
    guard args.count >= 3 else { print("usage: peek-video <shots dir> <out> [--stills t1,t2]"); exit(2) }
    let shotsDir = URL(fileURLWithPath: args[1])
    let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var shots: [String: NSImage] = [:]
    for name in Phone.screens.map(\.0) {
        guard let img = NSImage(contentsOf: shotsDir.appendingPathComponent(name + ".png")) else {
            print("missing shot \(name).png"); exit(1)
        }
        shots[name] = img
    }
    let xc = repo.appendingPathComponent("Peek/Resources/Assets.xcassets")
    guard let wordmark = NSImage(contentsOf: xc.appendingPathComponent("PeekWordmark.imageset/PeekWordmark.svg")),
          let icon = NSImage(contentsOf: repo.appendingPathComponent("Peek_icon_1024.png")) else {
        print("missing wordmark or icon"); exit(1)
    }
    wordmark.isTemplate = true
    let assets = Assets(shots: shots, wordmark: wordmark, icon: icon)

    if let i = args.firstIndex(of: "--stills"), i + 1 < args.count {
        let out = URL(fileURLWithPath: args[2])
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        for s in args[i + 1].split(separator: ",") {
            guard let t = Double(s), let cg = image(assets, t) else { continue }
            let rep = NSBitmapImageRep(cgImage: cg)
            try rep.representation(using: .png, properties: [:])?.write(to: out.appendingPathComponent("still-\(s).png"))
        }
        return
    }

    let outURL = URL(fileURLWithPath: args[2])
    try? FileManager.default.removeItem(at: outURL)
    let writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(W), AVVideoHeightKey: Int(H),
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 16_000_000,
                                          AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
    ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: Int(W), kCVPixelBufferHeightKey as String: Int(H),
    ])
    writer.add(input)
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    let frames = Int(duration * fps)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    for f in 0..<frames {
        guard let cg = image(assets, Double(f) / fps), let pool = adaptor.pixelBufferPool else { continue }
        var pb: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
        guard let buffer = pb else { continue }
        CVPixelBufferLockBaseAddress(buffer, [])
        let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: Int(W), height: Int(H), bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        ctx?.draw(cg, in: CGRect(x: 0, y: 0, width: W, height: H))
        CVPixelBufferUnlockBaseAddress(buffer, [])
        while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.005) }
        adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: CMTimeScale(fps)))
        if f % 60 == 0 { print("frame \(f)/\(frames)") }
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    while done.wait(timeout: .now() + 0.01) == .timedOut { RunLoop.current.run(until: .now + 0.01) }
    print(writer.status == .completed ? "wrote \(outURL.path)" : "failed: \(String(describing: writer.error))")
}

MainActor.assumeIsolated {
    do { try run() } catch { print("error: \(error)"); exit(1) }
}
