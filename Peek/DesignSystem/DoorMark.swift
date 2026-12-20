import SwiftUI

/// The open door from the app icon, drawn as vectors so it stays sharp at any size.
struct DoorMark: View {
    var frameColor: Color = .white
    var lightColor: Color = .brandYellow

    var body: some View {
        ZStack {
            DoorShape(part: .frame).fill(frameColor)
            DoorShape(part: .panel).fill(frameColor)
            DoorShape(part: .light).fill(lightColor)
        }
        .aspectRatio(707.0 / 695.0, contentMode: .fit)
        // A logo, not a direction: never mirror it in right-to-left languages.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// One part of the door. Points are traced from the 1254-pixel icon and normalised to the door's bounds.
nonisolated struct DoorShape: Shape {
    enum Part { case frame, panel, light }
    var part: Part

    private static let origin = CGPoint(x: 273, y: 283)
    private static let size = CGSize(width: 707, height: 695)

    private var points: [CGPoint] {
        switch part {
        case .frame:
            [CGPoint(x: 273, y: 283), CGPoint(x: 868, y: 283), CGPoint(x: 915, y: 327),
             CGPoint(x: 777, y: 386), CGPoint(x: 425, y: 386), CGPoint(x: 385, y: 425),
             CGPoint(x: 385, y: 978), CGPoint(x: 273, y: 978)]
        case .panel:
            [CGPoint(x: 798, y: 425), CGPoint(x: 838, y: 386), CGPoint(x: 943, y: 352),
             CGPoint(x: 980, y: 392), CGPoint(x: 980, y: 978), CGPoint(x: 800, y: 978)]
        case .light:
            [CGPoint(x: 433, y: 978), CGPoint(x: 490, y: 912), CGPoint(x: 735, y: 912), CGPoint(x: 788, y: 978)]
        }
    }

    func path(in rect: CGRect) -> Path {
        let mapped = points.map { point in
            CGPoint(x: rect.minX + (point.x - Self.origin.x) / Self.size.width * rect.width,
                    y: rect.minY + (point.y - Self.origin.y) / Self.size.height * rect.height)
        }
        var path = Path()
        path.addLines(mapped)
        path.closeSubpath()
        // Soften the corners like the icon's rounded strokes.
        let radius = rect.width * 0.03
        return path.strokedPath(StrokeStyle(lineWidth: radius, lineJoin: .round)).union(path)
    }
}

#Preview {
    DoorMark().padding(60).background(Color.brandBlue)
}
