import SwiftUI

/// A session in a list: big time and room, readable while walking. Status always has an icon and a label.
struct SessionCard: View {
    let session: Session
    let timeZone: TimeZone
    let now: Date
    var overlaps: [String] = []
    var prominent = false

    private var phase: ScheduleLogic.Phase { ScheduleLogic.phase(of: session.scheduleItem, at: now) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(PeekFormat.time(session.start, in: timeZone))
                    .font(prominent ? PeekFont.bigTime : PeekFont.time)
                Spacer()
                // Room for the star button, which sits on top of the card so it isn't part of the link.
                Color.clear.frame(width: 44, height: 44)
            }
            Text(session.title)
                .font(prominent ? PeekFont.cardTitle : .headline)
                .fixedSize(horizontal: false, vertical: true)
            if !session.room.isEmpty {
                Label(session.room, systemImage: "mappin.and.ellipse")
                    .font(PeekFont.room)
            }
            ViewThatFits(in: .horizontal) {
                HStack { badges }
                VStack(alignment: .leading) { badges }
            }
        }
        .foregroundStyle(prominent && phase == .ongoing ? Color.black : Color.primary)
        .peekCard(tint: prominent ? (phase == .ongoing ? .brandYellow : Color(.secondarySystemGroupedBackground)) : nil)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder private var badges: some View {
        switch phase {
        case .ongoing:
            StatusLabel(title: "Now", systemImage: "dot.radiowaves.left.and.right", tint: prominent ? .black : .orange)
        case .upcoming:
            StatusLabel(title: LocalizedStringKey(PeekFormat.countdown(to: session.start, end: session.end, now: now)),
                        systemImage: "clock", tint: prominent ? .brandBlue : .secondary)
        case .past:
            StatusLabel(title: "Ended", systemImage: "checkmark.circle", tint: .secondary)
        }
        if !overlaps.isEmpty {
            StatusLabel(title: "Overlaps", systemImage: "exclamationmark.2", tint: .red)
        }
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
                .padding(.top, PeekMetrics.padding - 6)
                .padding(.trailing, PeekMetrics.padding - 8)
        }
    }
}

/// One tap to star, with a light haptic.
struct StarButton: View {
    let isStarred: Bool
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isStarred ? "star.fill" : "star")
                .font(.title2)
                .foregroundStyle(isStarred ? Color.brandYellow : Color.secondary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isStarred ? Text("Remove star from \(title)") : Text("Star \(title)"))
        .accessibilityIdentifier("star.\(title)")
        .sensoryFeedback(.selection, trigger: isStarred)
    }
}
