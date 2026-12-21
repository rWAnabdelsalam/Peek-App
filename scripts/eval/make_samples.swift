// Renders the synthetic evaluation programs in Peek/Resources/EvalSamples (PDFs and images).
// Every program's printed content is written by hand below. Its ground truth is written by hand in the
// matching .truth.json file, from what is printed here. Run from the repo root:
//   swiftc -O -swift-version 5 scripts/eval/make_samples.swift -o /tmp/make-samples && /tmp/make-samples

import AppKit
import CoreImage

let out = URL(fileURLWithPath: "Peek/Resources/EvalSamples")

// MARK: Drawing

enum Item {
    case text(String, x: CGFloat, y: CGFloat, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .black, mono: Bool = false)
    case line(CGFloat, CGFloat, CGFloat, CGFloat, color: NSColor = .black, width: CGFloat = 1)
    case rect(CGFloat, CGFloat, CGFloat, CGFloat, color: NSColor, radius: CGFloat = 0)
}

struct Doc {
    var width: CGFloat
    var height: CGFloat
    var background: NSColor = .white
    var pages: [[Item]]
}

func draw(_ items: [Item], in ctx: CGContext, height: CGFloat, background: NSColor, width: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: 0, y: height)
    ctx.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    background.setFill()
    NSBezierPath(rect: CGRect(x: 0, y: 0, width: width, height: height)).fill()
    for item in items {
        switch item {
        case let .text(s, x, y, size, weight, color, mono):
            let font = mono ? NSFont.monospacedSystemFont(ofSize: size, weight: weight) : NSFont.systemFont(ofSize: size, weight: weight)
            NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color]).draw(at: CGPoint(x: x, y: y))
        case let .line(x1, y1, x2, y2, color, w):
            color.setStroke()
            let p = NSBezierPath(); p.move(to: CGPoint(x: x1, y: y1)); p.line(to: CGPoint(x: x2, y: y2)); p.lineWidth = w; p.stroke()
        case let .rect(x, y, w, h, color, r):
            color.setFill()
            NSBezierPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r).fill()
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    ctx.restoreGState()
}

func writePDF(_ doc: Doc, _ name: String) {
    var box = CGRect(x: 0, y: 0, width: doc.width, height: doc.height)
    let url = out.appendingPathComponent(name)
    guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else { fatalError("pdf \(name)") }
    for page in doc.pages {
        ctx.beginPDFPage(nil)
        draw(page, in: ctx, height: doc.height, background: doc.background, width: doc.width)
        ctx.endPDFPage()
    }
    ctx.closePDF()
}

func bitmap(_ doc: Doc) -> CGImage {
    let ctx = CGContext(data: nil, width: Int(doc.width), height: Int(doc.height), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(doc.pages[0], in: ctx, height: doc.height, background: doc.background, width: doc.width)
    return ctx.makeImage()!
}

/// Makes a clean render look photographed: rotation on a darker surface, uneven light, blur, sensor noise.
func photograph(_ image: CGImage, degrees: CGFloat, blur: Double, noise: Double, seed: UInt32) -> CGImage {
    let w = CGFloat(image.width), h = CGFloat(image.height)
    let W = Int(w * 1.12), H = Int(h * 1.1)
    let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(NSColor(calibratedRed: 0.36, green: 0.31, blue: 0.27, alpha: 1).cgColor)   // a wooden table
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    ctx.saveGState()
    ctx.translateBy(x: CGFloat(W) / 2, y: CGFloat(H) / 2)
    ctx.rotate(by: degrees * .pi / 180)
    ctx.setShadow(offset: CGSize(width: 6, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.45).cgColor)
    ctx.draw(image, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
    ctx.restoreGState()
    // Uneven light: darker toward one corner.
    let gradient = CGGradient(colorsSpace: nil, colors: [NSColor.black.withAlphaComponent(0).cgColor,
                                                         NSColor.black.withAlphaComponent(0.28).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(gradient, startCenter: CGPoint(x: CGFloat(W) * 0.3, y: CGFloat(H) * 0.7), startRadius: 0,
                           endCenter: CGPoint(x: CGFloat(W) * 0.3, y: CGFloat(H) * 0.7), endRadius: CGFloat(max(W, H)), options: [])
    var cg = ctx.makeImage()!
    if blur > 0 {
        let ci = CIImage(cgImage: cg).clampedToExtent().applyingGaussianBlur(sigma: blur).cropped(to: CGRect(x: 0, y: 0, width: W, height: H))
        cg = CIContext().createCGImage(ci, from: ci.extent)!
    }
    // Sensor noise.
    let n = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    n.draw(cg, in: CGRect(x: 0, y: 0, width: W, height: H))
    var s = seed
    let p = n.data!.bindMemory(to: UInt8.self, capacity: W * H * 4)
    for i in 0..<(W * H) {
        s = s &* 1_664_525 &+ 1_013_904_223
        let d = (Double(s >> 24) / 255 - 0.5) * noise
        for c in 0..<3 { p[i * 4 + c] = UInt8(max(0, min(255, Double(p[i * 4 + c]) + d))) }
    }
    return n.makeImage()!
}

func writeImage(_ image: CGImage, _ name: String, jpeg: Bool) {
    let rep = NSBitmapImageRep(cgImage: image)
    let data = jpeg ? rep.representation(using: .jpeg, properties: [.compressionFactor: 0.72])!
                    : rep.representation(using: .png, properties: [:])!
    try! data.write(to: out.appendingPathComponent(name))
}

let grey = NSColor(white: 0.4, alpha: 1)
let blue = NSColor(calibratedRed: 0.1, green: 0.25, blue: 0.75, alpha: 1)

/// Simple list rows: time, title, room, one per line.
func rows(_ list: [(String, String, String)], x: CGFloat, y: CGFloat, gap: CGFloat, size: CGFloat, sep: String = "  |  ") -> [Item] {
    list.enumerated().map { i, r in
        let line = r.2.isEmpty ? "\(r.0)\(sep)\(r.1)" : "\(r.0)\(sep)\(r.1)\(sep)\(r.2)"
        return .text(line, x: x, y: y + CGFloat(i) * gap, size: size)
    }
}

// MARK: 01 PDF grid (two rooms side by side, lunch across both)

do {
    var items: [Item] = [
        .text("Interaction Summit 2026", x: 60, y: 50, size: 26, weight: .bold),
        .text("Thursday 14 May 2026  ·  Kulturhaus, Berlin", x: 60, y: 88, size: 14, color: grey),
        .text("Time", x: 60, y: 140, size: 13, weight: .semibold),
        .text("Hall A", x: 200, y: 140, size: 13, weight: .semibold),
        .text("Hall B", x: 390, y: 140, size: 13, weight: .semibold),
        .line(60, 162, 552, 162, width: 1.5),
    ]
    let grid: [(String, String, String)] = [
        ("09:00–09:45", "Keynote: Calm technology", "—"),
        ("10:00–10:45", "Designing for voice", "Data visualisation basics"),
        ("11:00–11:45", "Motion with purpose", "Inclusive forms"),
        ("12:00–13:00", "", ""),
        ("13:00–13:45", "Prototyping with AI", "Research on a budget"),
    ]
    for (i, r) in grid.enumerated() {
        let y = 176 + CGFloat(i) * 52
        items.append(.text(r.0, x: 60, y: y, size: 12, mono: true))
        if r.1.isEmpty {
            items.append(.rect(200, y - 6, 352, 30, color: NSColor(white: 0.93, alpha: 1)))
            items.append(.text("Lunch", x: 340, y: y, size: 13, weight: .medium))
        } else {
            items.append(.text(r.1, x: 200, y: y, size: 13))
            items.append(.text(r.2, x: 390, y: y, size: 13))
        }
        items.append(.line(60, y + 36, 552, y + 36, color: NSColor(white: 0.8, alpha: 1)))
    }
    items.append(.line(190, 140, 190, 176 + 5 * 52 - 16, color: NSColor(white: 0.8, alpha: 1)))
    items.append(.line(380, 140, 380, 176 + 5 * 52 - 16, color: NSColor(white: 0.8, alpha: 1)))
    writePDF(Doc(width: 612, height: 792, pages: [items]), "eval-01-pdf-grid.pdf")
}

// MARK: 02 Poster, photographed (12-hour times, display type, colored paper)

do {
    let ink = NSColor(calibratedRed: 0.12, green: 0.1, blue: 0.3, alpha: 1)
    let accent = NSColor(calibratedRed: 0.85, green: 0.25, blue: 0.2, alpha: 1)
    var items: [Item] = [
        .rect(0, 0, 1000, 1400, color: NSColor(calibratedRed: 0.98, green: 0.86, blue: 0.62, alpha: 1)),
        .rect(60, 60, 880, 300, color: ink, radius: 30),
        .text("OPEN STUDIO", x: 110, y: 100, size: 96, weight: .black, color: NSColor(calibratedRed: 0.98, green: 0.86, blue: 0.62, alpha: 1)),
        .text("NIGHT", x: 110, y: 210, size: 96, weight: .black, color: accent),
        .text("Friday 5 June 2026  ·  The Old Mill", x: 80, y: 410, size: 36, weight: .semibold, color: ink),
    ]
    let acts = [("6:00 PM", "Doors open & welcome", "Courtyard"), ("6:30 PM", "Live screen printing", "Studio 3"),
                ("7:15 PM", "Artist talk: Mira Osei", "Main Room"), ("8:00 PM", "Zine swap", "Library"),
                ("8:45 PM", "Closing DJ set", "Courtyard")]
    for (i, a) in acts.enumerated() {
        let y = 520 + CGFloat(i) * 150
        items.append(.text(a.0, x: 80, y: y, size: 40, weight: .heavy, color: accent))
        items.append(.text(a.1, x: 330, y: y, size: 40, weight: .bold, color: ink))
        items.append(.text(a.2, x: 330, y: y + 54, size: 30, color: ink.withAlphaComponent(0.75)))
    }
    let clean = bitmap(Doc(width: 1000, height: 1400, pages: [items]))
    writeImage(photograph(clean, degrees: -2.5, blur: 1.1, noise: 22, seed: 2), "eval-02-poster-photo.jpg", jpeg: true)
}

// MARK: 03 Phone screenshot of a web page (cards, 24-hour, a break with no room)

do {
    var items: [Item] = [
        .text("9:41", x: 70, y: 40, size: 34, weight: .semibold),
        .rect(40, 120, 1100, 90, color: NSColor(white: 0.94, alpha: 1), radius: 45),
        .text("frontendday.example/schedule", x: 120, y: 146, size: 30, color: grey),
        .text("Frontend Day", x: 70, y: 260, size: 72, weight: .bold),
        .text("Schedule  ·  Saturday, 12 September 2026", x: 70, y: 360, size: 36, color: grey),
    ]
    let talks = [("09:30", "Registration", "Lobby"), ("10:00", "State of CSS", "Auditorium"),
                 ("10:45", "Testing that matters", "Room 2"), ("11:30", "Coffee break", ""),
                 ("11:45", "Building with Web Components", "Auditorium"), ("12:30", "Lightning talks", "Room 2")]
    for (i, t) in talks.enumerated() {
        let y = 450 + CGFloat(i) * 200
        items.append(.rect(40, y, 1100, 176, color: NSColor(white: 0.96, alpha: 1), radius: 36))
        items.append(.text(t.0, x: 90, y: y + 30, size: 40, weight: .bold, color: blue, mono: true))
        items.append(.text(t.1, x: 300, y: y + 30, size: 42, weight: .semibold))
        if !t.2.isEmpty { items.append(.text(t.2, x: 300, y: y + 96, size: 34, color: grey)) }
    }
    writeImage(bitmap(Doc(width: 1180, height: 2556, pages: [items])), "eval-03-screenshot.png", jpeg: false)
}

// MARK: 04 Multi-day PDF (three days, "Day N" headings, 24-hour)

do {
    var items: [Item] = [
        .text("Summer School in Service Design", x: 60, y: 50, size: 24, weight: .bold),
        .text("6–8 July 2026  ·  Lisbon", x: 60, y: 86, size: 14, color: grey),
    ]
    let days: [(String, [(String, String, String)])] = [
        ("Day 1 · Monday 6 July", [("09:00–10:30", "Introduction to service design", "Room A"),
                                   ("11:00–12:30", "Stakeholder mapping", "Room B"),
                                   ("14:00–15:00", "Field visit briefing", "Room A")]),
        ("Day 2 · Tuesday 7 July", [("09:00–10:30", "Journey mapping", "Room A"),
                                    ("11:00–12:30", "Service blueprints", "Room B"),
                                    ("14:00–17:00", "Field visit", "City Library")]),
        ("Day 3 · Wednesday 8 July", [("09:30–11:30", "Prototyping services", "Room A"),
                                      ("12:00–13:30", "Final presentations", "Room A"),
                                      ("15:00–16:00", "Closing reception", "Terrace")]),
    ]
    var y: CGFloat = 140
    for d in days {
        items.append(.text(d.0, x: 60, y: y, size: 16, weight: .semibold))
        y += 34
        items += rows(d.1, x: 76, y: y, gap: 26, size: 12, sep: "   ")
        y += 26 * 3 + 30
    }
    writePDF(Doc(width: 612, height: 792, pages: [items]), "eval-04-multiday.pdf")
}

// MARK: 05 12-hour times in a PDF (including noon)

do {
    var items: [Item] = [
        .text("Product Meetup", x: 60, y: 50, size: 26, weight: .bold),
        .text("Wednesday 21 October 2026  ·  New York", x: 60, y: 88, size: 14, color: grey),
    ]
    items += rows([("9:00 AM – 9:20 AM", "Welcome coffee", "Atrium"),
                   ("9:30 AM – 10:00 AM", "Opening talk: Roadmaps that work", "Stage"),
                   ("10:15 AM – 11:00 AM", "Panel: Pricing experiments", "Stage"),
                   ("11:15 AM – 12:00 PM", "Workshop: Writing specs", "Room 4"),
                   ("12:00 PM – 1:00 PM", "Lunch", "Atrium"),
                   ("1:00 PM – 1:45 PM", "Talk: Metrics that matter", "Stage"),
                   ("2:00 PM – 2:30 PM", "Wrap-up", "Stage")], x: 60, y: 140, gap: 30, size: 12)
    writePDF(Doc(width: 612, height: 792, pages: [items]), "eval-05-12h-times.pdf")
}

// MARK: 06 Date headings instead of "Day N", as an image (a clean scan)

do {
    var items: [Item] = [
        .text("Climate & Design Forum", x: 80, y: 70, size: 52, weight: .bold),
        .text("Dublin", x: 80, y: 140, size: 30, color: grey),
    ]
    items.append(.text("Tuesday 10 November 2026", x: 80, y: 240, size: 36, weight: .semibold))
    items += rows([("10:00", "Opening remarks", "Hall 1"), ("10:30", "Climate data for designers", "Hall 1"),
                   ("13:30", "Mapping workshop", "Lab 2")], x: 100, y: 310, gap: 60, size: 30, sep: "    ")
    items.append(.text("Wednesday 11 November 2026", x: 80, y: 540, size: 36, weight: .semibold))
    items += rows([("09:30", "Sensors in the field", "Hall 1"), ("11:00", "Open data clinic", "Lab 2"),
                   ("15:00", "Closing remarks", "Hall 1")], x: 100, y: 610, gap: 60, size: 30, sep: "    ")
    writeImage(bitmap(Doc(width: 1240, height: 1000, pages: [items])), "eval-06-dated-headings.png", jpeg: false)
}

// MARK: 07 Two rooms printed for one session

do {
    var items: [Item] = [
        .text("Community Workshop Day", x: 60, y: 50, size: 26, weight: .bold),
        .text("Saturday 28 November 2026", x: 60, y: 88, size: 14, color: grey),
    ]
    items += rows([("10:00 – 10:45", "Bike repair basics", "Garage"),
                   ("11:00 – 11:45", "Composting at home", "Room 1 / Room 2"),
                   ("12:00 – 12:45", "Lunch", "Hall"),
                   ("13:00 – 13:45", "Sewing for beginners", "Room 3 or Room 4"),
                   ("14:00 – 14:45", "Seed swap", "Hall"),
                   ("15:00 – 15:30", "Closing circle", "Garden / Hall")], x: 60, y: 140, gap: 30, size: 13)
    writePDF(Doc(width: 612, height: 792, pages: [items]), "eval-07-two-rooms.pdf")
}

// MARK: 08 Tilted photo of a printed handout

do {
    var items: [Item] = [
        .text("Photography Walk", x: 70, y: 70, size: 56, weight: .bold),
        .text("Sunday 7 March 2027", x: 70, y: 150, size: 32, color: grey),
    ]
    items += rows([("08:30", "Meet at the north gate", "North Gate"), ("09:00", "Light and shadow walk", "Old Town"),
                   ("10:30", "Coffee stop", "Café Lumen"), ("11:00", "Street portraits", "Market Square"),
                   ("12:15", "Review and edit session", "Studio 5")], x: 70, y: 260, gap: 80, size: 32, sep: "  —  ")
    let clean = bitmap(Doc(width: 1100, height: 760, background: NSColor(white: 0.98, alpha: 1), pages: [items]))
    writeImage(photograph(clean, degrees: 8, blur: 0.9, noise: 18, seed: 8), "eval-08-tilted-photo.jpg", jpeg: true)
}

// MARK: 09 Speaker lines under each title (screenshot-like image)

do {
    var items: [Item] = [
        .text("Accessibility Day", x: 60, y: 60, size: 60, weight: .bold),
        .text("Thursday 3 December 2026", x: 60, y: 140, size: 32, color: grey),
    ]
    let list = [("09:00–09:30", "Welcome", "Room Aurora", "Hosts: Lena Park"),
                ("09:30–10:15", "Screen readers in practice", "Room Aurora", "Sam Ortiz, Access Lab"),
                ("10:30–11:15", "Color and contrast clinic", "Room Borealis", "Priya Nair"),
                ("11:30–12:15", "Captions done right", "Room Aurora", "Tom Becker & Ana Silva"),
                ("12:15–13:15", "Lunch", "", ""),
                ("13:15–14:00", "Keyboard-first design", "Room Borealis", "Jo Kim")]
    for (i, l) in list.enumerated() {
        let y = 240 + CGFloat(i) * 130
        items.append(.text(l.2.isEmpty ? "\(l.0)  \(l.1)" : "\(l.0)  \(l.1)  |  \(l.2)", x: 60, y: y, size: 32, weight: .semibold))
        if !l.3.isEmpty { items.append(.text(l.3, x: 100, y: y + 50, size: 26, color: grey)) }
    }
    writeImage(bitmap(Doc(width: 1170, height: 1100, pages: [items])), "eval-09-speakers.png", jpeg: false)
}

// MARK: 10 Dense day in two columns (morning left, afternoon right), PDF

do {
    var items: [Item] = [
        .text("Design Leadership Day", x: 50, y: 44, size: 24, weight: .bold),
        .text("Thursday 8 October 2026  ·  Madrid", x: 50, y: 80, size: 13, color: grey),
        .text("Morning", x: 50, y: 126, size: 15, weight: .semibold),
        .text("Afternoon", x: 330, y: 126, size: 15, weight: .semibold),
        .line(316, 126, 316, 420, color: NSColor(white: 0.8, alpha: 1)),
    ]
    let morning = [("08:30", "Check-in", "Foyer"), ("09:00", "Opening keynote", "Hall A"), ("09:45", "Designing trust", "Hall A"),
                   ("09:45", "Rapid usability tests", "Hall B"), ("10:30", "Coffee break", "Foyer"),
                   ("11:00", "Service maps", "Hall B"), ("11:45", "Ethics in AI products", "Hall A")]
    let afternoon = [("12:30", "Lunch", "Foyer"), ("13:30", "Design ops at scale", "Hall A"), ("13:30", "Typography deep dive", "Hall B"),
                     ("14:15", "Inclusive research", "Hall B"), ("15:00", "Closing panel", "Hall A")]
    for (i, m) in morning.enumerated() {
        items.append(.text("\(m.0)  \(m.1)", x: 50, y: 158 + CGFloat(i) * 38, size: 11.5))
        items.append(.text(m.2, x: 68, y: 158 + CGFloat(i) * 38 + 15, size: 10, color: grey))
    }
    for (i, a) in afternoon.enumerated() {
        items.append(.text("\(a.0)  \(a.1)", x: 330, y: 158 + CGFloat(i) * 38, size: 11.5))
        items.append(.text(a.2, x: 348, y: 158 + CGFloat(i) * 38 + 15, size: 10, color: grey))
    }
    writePDF(Doc(width: 612, height: 792, pages: [items]), "eval-10-two-columns.pdf")
}

// MARK: Held-out column layouts (11-14). Made before the column-layout fix and not used to tune it.

// 11 PDF grid with three rooms
do {
    var items: [Item] = [
        .text("Maker Faire Workshops", x: 50, y: 50, size: 24, weight: .bold),
        .text("Saturday 16 May 2026  ·  Utrecht", x: 50, y: 86, size: 13, color: grey),
        .text("Time", x: 50, y: 136, size: 12, weight: .semibold),
        .text("Studio 1", x: 160, y: 136, size: 12, weight: .semibold),
        .text("Studio 2", x: 310, y: 136, size: 12, weight: .semibold),
        .text("Studio 3", x: 460, y: 136, size: 12, weight: .semibold),
        .line(50, 156, 580, 156, width: 1.5),
    ]
    let grid: [(String, String, String, String)] = [
        ("10:00", "Soldering 101", "Laser cutting", "Kids coding"),
        ("11:30", "Arduino basics", "Wood joinery", "3D printing"),
        ("14:00", "Repair café", "Textile hacking", "—"),
    ]
    for (i, r) in grid.enumerated() {
        let y = 170 + CGFloat(i) * 50
        items.append(.text(r.0, x: 50, y: y, size: 12, mono: true))
        items.append(.text(r.1, x: 160, y: y, size: 12))
        items.append(.text(r.2, x: 310, y: y, size: 12))
        items.append(.text(r.3, x: 460, y: y, size: 12))
        items.append(.line(50, y + 34, 580, y + 34, color: NSColor(white: 0.8, alpha: 1)))
    }
    writePDF(Doc(width: 612, height: 792, pages: [items]), "eval-11-grid-three-rooms.pdf")
}

// 12 Dark-mode app screenshot: time column on the left, title and room stacked on the right
do {
    let white = NSColor.white, dim = NSColor(white: 0.62, alpha: 1)
    var items: [Item] = [
        .text("9:41", x: 70, y: 40, size: 34, weight: .semibold, color: white),
        .text("Game Dev Jam", x: 70, y: 180, size: 70, weight: .bold, color: white),
        .text("Friday 20 November 2026", x: 70, y: 280, size: 36, color: dim),
    ]
    let list = [("13:00", "Theme reveal", "Main stage"), ("13:30", "Team forming", "Atrium"), ("15:00", "Pixel art crash course", "Room 3"),
                ("17:00", "Sound design for games", "Room 5"), ("19:00", "Pizza and playtests", "Atrium")]
    for (i, l) in list.enumerated() {
        let y = 380 + CGFloat(i) * 210
        items.append(.rect(40, y, 1100, 180, color: NSColor(white: 0.14, alpha: 1), radius: 40))
        items.append(.text(l.0, x: 90, y: y + 62, size: 44, weight: .bold, color: NSColor(calibratedRed: 0.55, green: 0.65, blue: 1, alpha: 1), mono: true))
        items.append(.text(l.1, x: 320, y: y + 36, size: 42, weight: .semibold, color: white))
        items.append(.text(l.2, x: 320, y: y + 100, size: 34, color: dim))
    }
    writeImage(bitmap(Doc(width: 1180, height: 2556, background: .black, pages: [items])), "eval-12-dark-cards.png", jpeg: false)
}

// 13 Two days side by side, as an image
do {
    var items: [Item] = [
        .text("Illustration Weekend", x: 70, y: 60, size: 56, weight: .bold),
        .text("Porto", x: 70, y: 136, size: 30, color: grey),
        .text("Saturday 24 October 2026", x: 70, y: 230, size: 32, weight: .semibold),
        .text("Sunday 25 October 2026", x: 760, y: 230, size: 32, weight: .semibold),
        .line(730, 230, 730, 760, color: NSColor(white: 0.8, alpha: 1), width: 2),
    ]
    let sat = [("10:00", "Sketching the city", "Rooftop"), ("12:00", "Ink techniques", "Room 1"), ("15:00", "Portfolio reviews", "Room 2")]
    let sun = [("10:30", "Children's books today", "Room 1"), ("13:00", "Risograph printing", "Print lab"), ("16:00", "Farewell drinks", "Rooftop")]
    for (i, d) in sat.enumerated() {
        items.append(.text("\(d.0)  \(d.1)", x: 70, y: 300 + CGFloat(i) * 140, size: 30))
        items.append(.text(d.2, x: 100, y: 345 + CGFloat(i) * 140, size: 26, color: grey))
    }
    for (i, d) in sun.enumerated() {
        items.append(.text("\(d.0)  \(d.1)", x: 760, y: 300 + CGFloat(i) * 140, size: 30))
        items.append(.text(d.2, x: 790, y: 345 + CGFloat(i) * 140, size: 26, color: grey))
    }
    writeImage(bitmap(Doc(width: 1440, height: 820, pages: [items])), "eval-13-days-side-by-side.png", jpeg: false)
}

// 14 Agenda table with four columns: time, session, room, speaker
do {
    var items: [Item] = [
        .text("Open Source Health Summit", x: 40, y: 50, size: 22, weight: .bold),
        .text("Monday 9 November 2026  ·  Copenhagen", x: 40, y: 84, size: 12, color: grey),
        .text("Time", x: 40, y: 130, size: 11, weight: .semibold),
        .text("Session", x: 130, y: 130, size: 11, weight: .semibold),
        .text("Room", x: 350, y: 130, size: 11, weight: .semibold),
        .text("Speaker", x: 450, y: 130, size: 11, weight: .semibold),
        .line(40, 148, 572, 148, width: 1.2),
    ]
    let rowsList = [("09:00", "Opening", "Auditorium", "Freja Holm"), ("09:30", "FHIR in practice", "Room 201", "Omar Haddad"),
                    ("10:30", "Privacy by design", "Room 202", "Ines Duarte"), ("11:30", "Funding open source", "Auditorium", "Panel"),
                    ("13:00", "Clinical data pipelines", "Room 201", "Ken Watanabe"), ("14:00", "Closing keynote", "Auditorium", "Mette Lund")]
    for (i, r) in rowsList.enumerated() {
        let y = 160 + CGFloat(i) * 30
        items.append(.text(r.0, x: 40, y: y, size: 11, mono: true))
        items.append(.text(r.1, x: 130, y: y, size: 11))
        items.append(.text(r.2, x: 350, y: y, size: 11))
        items.append(.text(r.3, x: 450, y: y, size: 11, color: grey))
    }
    writePDF(Doc(width: 612, height: 792, pages: [items]), "eval-14-agenda-table.pdf")
}

print("done")
