import SwiftData
import SwiftUI

/// Starred sessions, with overlaps flagged as soon as they happen.
struct MyPlanView: View {
    @Query(filter: #Predicate<Session> { $0.isStarred }, sort: \Session.start) private var starred: [Session]
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services

    var body: some View {
        NavigationStack {
            Group {
                if starred.isEmpty {
                    EmptyStateView(title: "No starred sessions yet",
                                   message: "Tap the star on any session to build your plan. You'll get a reminder before each one.") {
                        EmptyView()
                    }
                } else {
                    list
                }
            }
            .navigationTitle("My Plan")
        }
    }

    private var list: some View {
        let overlaps = ScheduleLogic.overlaps(starred.map(\.scheduleItem))
        let byID = Dictionary(uniqueKeysWithValues: starred.map { ($0.id, $0) })
        return TimelineView(.periodic(from: .now, by: 30)) { timeline in
            List {
                if !overlaps.isEmpty {
                    Section {
                        Label("\(overlaps.count) starred sessions overlap. Pick which to attend.", systemImage: "exclamationmark.2")
                            .foregroundStyle(.red)
                    }
                }
                ForEach(starred) { session in
                    VStack(alignment: .leading, spacing: 4) {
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
                            Text("Overlaps with \(others.compactMap { byID[$0]?.title }.joined(separator: ", "))")
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .background(Color(.systemGroupedBackground))
        }
    }
}

#if DEBUG
#Preview { MyPlanView().previewEnvironment() }
#endif
