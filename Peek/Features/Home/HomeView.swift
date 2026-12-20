import SwiftData
import SwiftUI

/// Now and Next: what's on, what you can still reach, the countdown and the room. Always the first screen.
struct HomeView: View {
    @Query(sort: \Event.createdAt, order: .reverse) private var events: [Event]
    @AppStorage("selectedEventID") private var selectedEventID = ""
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @Binding var showingImport: Bool
    @Namespace private var transition
    @State private var sharing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var event: Event? { events.first { $0.id.uuidString == selectedEventID } ?? events.first }

    var body: some View {
        NavigationStack {
            Group {
                if let event {
                    TimelineView(.periodic(from: .now, by: 30)) { timeline in
                        board(event, now: timeline.date)
                    }
                } else {
                    EmptyStateView(title: "Import a program to get started",
                                   message: "Peek turns a PDF, poster photo or screenshot into what you can still catch.") {
                        Button("Import a Program") { showingImport = true }
                            .buttonStyle(.glassProminent)
                            .accessibilityIdentifier("home.import")
                    }
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(event?.name ?? String(localized: "Peek"))
            .toolbar { toolbar }
            .sheet(isPresented: $sharing) {
                if let event { ShareProgramView(event: event) }
            }
            .navigationDestination(for: UUID.self) { id in
                if let session = event?.sessions.first(where: { $0.id == id }) {
                    if reduceMotion {
                        SessionDetailView(session: session)
                    } else {
                        SessionDetailView(session: session)
                            .navigationTransition(.zoom(sourceID: id, in: transition))
                    }
                }
            }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button { showingImport = true } label: { Label("Import", systemImage: "plus") }
                .accessibilityIdentifier("home.importButton")
        }
        if event != nil {
            ToolbarItem(placement: .topBarTrailing) {
                Button { sharing = true } label: { Label("Share Program", systemImage: "square.and.arrow.up") }
            }
        }
        if events.count > 1 {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Picker("Event", selection: $selectedEventID) {
                        ForEach(events) { Text($0.name).tag($0.id.uuidString) }
                    }
                } label: { Label("Events", systemImage: "calendar") }
            }
        }
    }

    private func board(_ event: Event, now: Date) -> some View {
        let sessions = event.sortedSessions
        let board = ScheduleLogic.board(sessions.map(\.scheduleItem), at: now)
        let byID = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
        let starred = sessions.filter(\.isStarred)
        let overlaps = ScheduleLogic.overlaps(starred.map(\.scheduleItem))
        let next = board.next.first
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                AskPeekBar(event: event)
                LiveActivityBanner(now: now)
                if !board.now.isEmpty {
                    sectionTitle("On Now", systemImage: "dot.radiowaves.left.and.right")
                    ForEach(board.now) { item in
                        if let session = byID[item.id] { card(session, event: event, now: now, overlaps: overlaps, byID: byID, prominent: true) }
                    }
                }
                if let next, let session = byID[next.id] {
                    sectionTitle("Next", systemImage: "door.left.hand.open")
                    card(session, event: event, now: now, overlaps: overlaps, byID: byID, prominent: true)
                }
                let later = board.next.dropFirst()
                if !later.isEmpty {
                    sectionTitle("Still to Come", systemImage: "clock")
                    ForEach(Array(later)) { item in
                        if let session = byID[item.id] {
                            dayHeader(for: session, before: later, event: event, byID: byID)
                            card(session, event: event, now: now, overlaps: overlaps, byID: byID, prominent: false)
                        }
                    }
                }
                if board.now.isEmpty && board.next.isEmpty {
                    EmptyStateView(title: "That's everything", message: "All sessions in this program have ended.") {
                        Button("Import Another Program") { showingImport = true }.buttonStyle(.glass)
                    }
                }
                if !board.past.isEmpty {
                    DisclosureGroup {
                        ForEach(board.past) { item in
                            if let session = byID[item.id] {
                                card(session, event: event, now: now, overlaps: overlaps, byID: byID, prominent: false)
                            }
                        }
                    } label: {
                        Label("Ended (\(board.past.count))", systemImage: "checkmark.circle")
                            .font(.headline)
                    }
                    .padding(.top, 8)
                }
            }
            .padding()
        }
        // A gentle tap when a session starts while Home is open.
        .sensoryFeedback(.start, trigger: board.now.map(\.id))
    }

    private func sectionTitle(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.title3.bold())
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }

    /// A day heading when a multi-day list moves to a new day.
    @ViewBuilder
    private func dayHeader(for session: Session, before list: ArraySlice<ScheduleItem>, event: Event, byID: [UUID: Session]) -> some View {
        let context = event.context
        let day = context.dayIndex(containing: session.start)
        let previous = list.firstIndex { $0.id == session.id }.flatMap { $0 > list.startIndex ? list[$0 - 1] : nil }
        let previousDay = previous.flatMap { context.dayIndex(containing: $0.start) }
        if event.dayCount > 1, let day, previous == nil || previousDay != day {
            Text("Day \(day + 1) · \(PeekFormat.day(session.start, in: event.timeZone))")
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func card(_ session: Session, event: Event, now: Date, overlaps: [UUID: [UUID]], byID: [UUID: Session], prominent: Bool) -> some View {
        SessionLinkCard(session: session, onStar: { services.toggleStar(session, context: modelContext) }) {
            NavigationLink(value: session.id) {
                SessionCard(session: session, timeZone: event.timeZone, now: now,
                            overlaps: (overlaps[session.id] ?? []).compactMap { byID[$0]?.title },
                            prominent: prominent)
            }
            .buttonStyle(.plain)
        }
        .matchedTransitionSource(id: session.id, in: transition)
    }
}

#if DEBUG
#Preview { HomeView(showingImport: .constant(false)).previewEnvironment() }
#endif
