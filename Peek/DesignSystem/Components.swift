import SwiftUI

/// A status shown with an icon and a label, never by color alone.
struct StatusLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    var tint: Color = .secondary
    var filled = false
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .labelStyle(TightLabelStyle())
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .foregroundStyle(filled ? Color.ink : tint)
            .background(filled ? tint : tint.opacity(contrast == .increased ? 0.28 : 0.14), in: Capsule())
            .overlay { if contrast == .increased && !filled { Capsule().strokeBorder(tint, lineWidth: 1) } }
    }
}

/// Icon and text close together, for chips.
struct TightLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
    }
}

/// A small grey label over a bold value, like the fields on a ticket.
struct LabeledValue: View {
    let label: LocalizedStringKey
    let value: String
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: 3) {
            Text(label)
                .font(PeekFont.label)
                .foregroundStyle(.secondary)
            Text(verbatim: value)
                .font(PeekFont.value)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// An empty state that always offers the next action.
struct EmptyStateView<Actions: View>: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 18) {
            PeekMark(color: .brandBlue)
                .frame(width: 76)
                .padding(.bottom, 6)
            Text(title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            actions
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

/// Rounded card background used for panels.
struct CardBackground: ViewModifier {
    var tint: Color? = nil

    func body(content: Content) -> some View {
        content
            .padding(PeekMetrics.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.regularMaterial),
                        in: RoundedRectangle(cornerRadius: PeekMetrics.cardRadius, style: .continuous))
    }
}

extension View {
    func peekCard(tint: Color? = nil) -> some View { modifier(CardBackground(tint: tint)) }

    /// A section heading with an optional count, marked as a header for VoiceOver.
    func peekSectionTitle() -> some View {
        font(PeekFont.sectionTitle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 10)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: Tiles

/// The four tile colors.
enum TileStyle { case surface, ink, yellow, blue }

/// A bento tile: a rounded block with a big number or word and a caption.
struct Tile<Content: View>: View {
    var style: TileStyle = .surface
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: PeekMetrics.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: PeekMetrics.cardRadius, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(style == .surface ? 0.9 : 0.35), .white.opacity(0)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            }
    }

    private var foreground: Color {
        switch style {
        case .surface: .primary
        case .ink, .blue: .white
        case .yellow: .ink
        }
    }

    private var background: AnyShapeStyle {
        switch style {
        case .surface: AnyShapeStyle(.regularMaterial)
        case .ink: AnyShapeStyle(LinearGradient(colors: [Color(red: 0.42, green: 0.36, blue: 0.98), Color(red: 0.2, green: 0.27, blue: 0.95)],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
        case .yellow: AnyShapeStyle(LinearGradient(colors: [Color.accentSoft, Color(red: 0.9, green: 0.85, blue: 1)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        case .blue: AnyShapeStyle(LinearGradient(colors: [Color(red: 0.25, green: 0.4, blue: 1), .brandBlue],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }
}

// MARK: Backdrop

/// The app's background: a soft wash from periwinkle to near white, with a warm glow from the logo's yellow.
/// Frosted cards and glass controls sit on it. Deep navy in Dark Mode.
struct PeekBackdrop: View {
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.42], [0.55, 0.38], [1, 0.45],
            [0, 1], [0.5, 1], [1, 1],
        ], colors: [
            .backdropTop, .backdropTop, .backdropMid,
            .backdropMid, .backdropMid, .backdropTop,
            .backdropBottom, .backdropBottom, .backdropBottom,
        ])
        .overlay(alignment: .topTrailing) {
            RadialGradient(colors: [Color.backdropGlow.opacity(0.55), .clear], center: .topTrailing, startRadius: 0, endRadius: 320)
        }
        .accessibilityHidden(true)
    }
}

/// The brand blue as a mesh of blues, for the few places that carry the brand (the event card in Review).
struct PeekBrandGradient: View {
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.5], [0.6, 0.45], [1, 0.5],
            [0, 1], [0.5, 1], [1, 1],
        ], colors: [
            Color(red: 0.16, green: 0.33, blue: 1), .brandBlue, Color(red: 0.0, green: 0.1, blue: 0.75),
            .brandBlue, Color(red: 0.08, green: 0.24, blue: 1), .brandDeep,
            Color(red: 0.0, green: 0.12, blue: 0.82), .brandBlue, Color(red: 0.2, green: 0.3, blue: 0.95),
        ])
        .overlay(alignment: .bottomLeading) {
            RadialGradient(colors: [Color(red: 0.55, green: 0.7, blue: 1).opacity(0.45), .clear], center: .bottomLeading, startRadius: 0, endRadius: 380)
        }
        .accessibilityHidden(true)
    }
}

// MARK: Pill action

/// The main action on a screen: a yellow capsule with a dark round icon, like a slider you push.
struct PillButtonStyle: ButtonStyle {
    var systemImage: String
    /// `.brandBlue` for the main action; `.surface` for a quiet, already-done state.
    var tint: Color = .brandBlue
    @Environment(\.isEnabled) private var isEnabled

    private var quiet: Bool { tint == .surface || !isEnabled }

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.body.weight(.bold))
                .foregroundStyle(quiet ? Color.white : Color.brandBlue)
                .frame(width: 44, height: 44)
                .background(quiet ? Color.brandBlue : Color.white, in: Circle())
                .accessibilityHidden(true)
            configuration.label
                .font(.headline)
                .foregroundStyle(quiet ? Color.primary : Color.white)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.forward")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(quiet ? Color.secondary : Color.white.opacity(0.7))
                .padding(.trailing, 10)
                .accessibilityHidden(true)
        }
        .padding(6)
        // Liquid Glass tinted with the brand blue. Disabled or quiet, it's plain glass.
        .glassEffect(quiet ? .regular.interactive() : .regular.tint(tint).interactive(), in: .capsule)
        .scaleEffect(configuration.isPressed ? 0.97 : 1)
        .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

/// A round icon button on a colored background, like the reference's circular controls.
struct CircleIconButtonStyle: ButtonStyle {
    var background: Color = .surface
    var foreground: Color = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .labelStyle(.iconOnly)
            .foregroundStyle(foreground)
            .frame(width: 44, height: 44)
            .background(background, in: Circle())
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

// MARK: Ticket

/// One half of a ticket: a rounded card with two half-circle notches cut where it meets the other half.
nonisolated struct TicketHalf: Shape {
    enum Notch { case top, bottom }
    var notch: Notch
    var radius: CGFloat = PeekMetrics.cardRadius
    var notchRadius: CGFloat = 12

    func path(in rect: CGRect) -> Path {
        let base = UnevenRoundedRectangle(
            topLeadingRadius: notch == .top ? 0 : radius, bottomLeadingRadius: notch == .bottom ? 0 : radius,
            bottomTrailingRadius: notch == .bottom ? 0 : radius, topTrailingRadius: notch == .top ? 0 : radius,
            style: .continuous
        ).path(in: rect)
        let y = notch == .top ? rect.minY : rect.maxY
        var holes = Path()
        holes.addEllipse(in: CGRect(x: rect.minX - notchRadius, y: y - notchRadius, width: notchRadius * 2, height: notchRadius * 2))
        holes.addEllipse(in: CGRect(x: rect.maxX - notchRadius, y: y - notchRadius, width: notchRadius * 2, height: notchRadius * 2))
        return base.subtracting(holes)
    }
}

/// The dashed tear line between the two halves of a ticket.
struct TearLine: View {
    var body: some View {
        Line()
            .stroke(Color.brandBlue.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 6]))
            .frame(height: 1.5)
            .padding(.horizontal, 18)
            .accessibilityHidden(true)
    }

    nonisolated private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

/// A ticket: the main facts on top, the details under a tear line. Used for the next session and the detail screen.
struct Ticket<Top: View, Bottom: View>: View {
    var fill: Color = .surface
    @ViewBuilder var top: Top
    @ViewBuilder var bottom: Bottom

    var body: some View {
        VStack(spacing: 0) {
            top
                .padding(PeekMetrics.padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill, in: TicketHalf(notch: .bottom))
            TearLine()
                .background(fill)
                .padding(.horizontal, 12)
            bottom
                .padding(PeekMetrics.padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(fill, in: TicketHalf(notch: .top))
        }
    }
}
