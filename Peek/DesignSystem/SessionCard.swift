import SwiftUI

/// A session in a list: a time column on the leading side, then title and room. Readable while walking.
/// Status always has an icon and a label.
struct SessionCard: View {
    let session: Session
    let timeZone: TimeZone
    let now: Date
    var overlaps: [String] = []
    /// One width for every time column, so the bars line up down the list.
    @ScaledMetric(relativeTo: .headline) private var timeWidth: CGFloat = 84

    private var phase: ScheduleLogic.Phase { ScheduleLogic.phase(of: session.scheduleItem, at: now) }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: PeekFormat.time(session.start, in: timeZone))
                    .font(PeekFont.time)
                if let end = session.end {
                    Text(verbatim: PeekFormat.time(end, in: timeZone))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(width: timeWidth, alignment: .leading)

            RoundedRectangle(cornerRadius: 2)
                .fill(phase == .ongoing ? Color.brandYellow : Color.hairline)
                .frame(width: 3)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(session.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if !session.room.isEmpty {
                    Label(session.room, systemImage: "mappin")
                        .labelStyle(TightLabelStyle())
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if phase == .ongoing || !overlaps.isEmpty {
                    HStack(spacing: 6) {
                        if phase == .ongoing {
                            StatusLabel(title: "Now", systemImage: "dot.radiowaves.left.and.right", tint: .brandYellow, filled: true)
                        }
                        if !overlaps.isEmpty {
                            StatusLabel(title: "Overlaps", systemImage: "exclamationmark.2", tint: .red)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Room for the star button, which sits on top of the card so it isn't part of the link.
            Color.clear.frame(width: 36, height: 36)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: PeekMetrics.cardRadius - 4, style: .continuous))
        .opacity(phase == .past ? 0.55 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        var parts = [session.title]
        if !session.room.isEmpty { parts.append(session.room) }
        parts.append(PeekFormat.timeRange(session.start, session.end, in: timeZone))
        switch phase {
        case .ongoing: parts.append(String(localized: "on now"))
        case .upcoming: parts.append(PeekFormat.countdown(to: session.start, end: session.end, now: now))
        case .past: parts.append(String(localized: "ended"))
        }
        if session.isStarred { parts.append(String(localized: "starred")) }
        if !overlaps.isEmpty { parts.append(String(localized: "overlaps with \(overlaps.joined(separator: ", "))")) }
        return parts.joined(separator: ", ")
    }
}

/// A session card that opens the detail, with a star button on top.
struct SessionLinkCard<Link: View>: View {
    let session: Session
    var onStar: () -> Void
    @ViewBuilder var link: Link

    var body: some View {
        ZStack(alignment: .topTrailing) {
            link
            StarButton(isStarred: session.isStarred, title: session.title, action: onStar)
                .padding(.top, 6)
                .padding(.trailing, 6)
        }
    }
}

/// One tap to star, with a bounce and a light haptic.
struct StarButton: View {
    let isStarred: Bool
    let title: String
    var tint: Color = .brandYellow
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Image(systemName: isStarred ? "star.fill" : "star")
                .font(.title3.weight(.semibold))
                .foregroundStyle(isStarred ? tint : Color.secondary)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, options: reduceMotion ? .nonRepeating.speed(100) : .nonRepeating, value: isStarred)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isStarred ? Text("Remove star from \(title)") : Text("Star \(title)"))
        .accessibilityIdentifier("star.\(title)")
        .sensoryFeedback(.selection, trigger: isStarred)
    }
}
