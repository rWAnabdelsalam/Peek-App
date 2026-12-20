import SwiftData
import SwiftUI

/// Starred sessions by day, with overlaps flagged as soon as they happen.
struct MyPlanView: View {
    @Query(filter: #Predicate<Session> { $0.isStarred }, sort: \Session.start) private var starred: [Session]
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            Group {
                if starred.isEmpty {
                    EmptyStateView(title: "No starred sessions yet",
                                   message: "Tap the star on any session to build your plan. You'll get a reminder before each one.") {
                        EmptyView()
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    list
                }
            }
            .background(PeekBackdrop().ignoresSafeArea())
            .navigationTitle("My Plan")
        }
    }

    private var list: some View {
        let overlaps = ScheduleLogic.overlaps(starred.map(\.scheduleItem))
        let byID = Dictionary(uniqueKeysWithValues: starred.map { ($0.id, $0) })
        return TimelineView(.periodic(from: .now, by: 30)) { timeline in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: PeekMetrics.gap) {
                    if !overlaps.isEmpty {
                        Tile(style: .yellow) {
                            Image(systemName: "exclamationmark.2").font(.title3.weight(.bold)).accessibilityHidden(true)
                            Text("\(overlaps.count) starred sessions overlap. Pick which to attend.")
                                .font(.headline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }
                    ForEach(starred) { session in
                        dayHeader(for: session)
                        VStack(alignment: .leading, spacing: 6) {
                            SessionLinkCard(session: session, onStar: { services.toggleStar(session, context: modelContext) }) {
                                NavigationLink {
                                    SessionDetailView(session: session)
                                } label: {
                                    SessionCard(session: session, timeZone: session.event?.timeZone ?? .current, now: timeline.date,
                                                overlaps: (overlaps[session.id] ?? []).compactMap { byID[$0]?.title })
                                }
                                .buttonStyle(.plain)
                            }
                            if let others = overlaps[session.id] {
                                Label("Overlaps with \(others.compactMap { byID[$0]?.title }.joined(separator: ", "))",
                                      systemImage: "exclamationmark.2")
                                    .labelStyle(TightLabelStyle())
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 8)
                            }
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                }
                .padding(PeekMetrics.padding)
                .animation(PeekMotion.animation(reduceMotion), value: starred.map(\.id))
            }
        }
    }

    /// A day chip before the first starred session of each day.
    @ViewBuilder private func dayHeader(for session: Session) -> some View {
        let timeZone = session.event?.timeZone ?? .current
        let calendar = EventContext.calendar(timeZone)
        let index = starred.firstIndex { $0.id == session.id } ?? 0
        if index == 0 || !calendar.isDate(starred[index - 1].start, inSameDayAs: session.start) {
            Text(verbatim: PeekFormat.day(session.start, in: timeZone))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.accentSoft, in: Capsule())
                .padding(.top, index == 0 ? 0 : 10)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

#if DEBUG
#Preview { MyPlanView().previewEnvironment() }
#endif
