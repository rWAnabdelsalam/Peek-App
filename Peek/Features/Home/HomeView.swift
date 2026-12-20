import SwiftData
import SwiftUI

/// Now and Next. A blue zone with your next session as a ticket, then counts, Ask Peek and the rest of the day.
struct HomeView: View {
    @Query(sort: \Event.createdAt, order: .reverse) private var events: [Event]
    @AppStorage("selectedEventID") private var selectedEventID = ""
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @Binding var showingImport: Bool
    @Binding var tab: RootTab
    @Namespace private var transition
    @State private var sharing = false
    @State private var showingEnded = false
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
                    welcome
                }
            }
            .background(Color.paper)
            .toolbar { toolbar }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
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

    // MARK: Toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if events.count > 1 {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Picker("Event", selection: $selectedEventID) {
                        ForEach(events) { Text($0.name).tag($0.id.uuidString) }
                    }
                } label: { Label("Events", systemImage: "calendar") }
            }
        }
        if event != nil {
            ToolbarItem(placement: .topBarTrailing) {
                Button { sharing = true } label: { Label("Share Program", systemImage: "square.and.arrow.up") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showingImport = true } label: { Label("Import", systemImage: "plus") }
                    .accessibilityIdentifier("home.importButton")
            }
        }
    }

    // MARK: No event yet

    private var welcome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                PeekMark()
                    .frame(width: 104)
                    .padding(.top, 24)
                Text("Every program, made clear.")
                    .font(PeekFont.display)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Import a PDF, poster photo or screenshot. Peek reads it on your iPhone and shows what you can still catch, when and where.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Import a Program") { showingImport = true }
                    .buttonStyle(PillButtonStyle(systemImage: "plus"))
                    .accessibilityIdentifier("home.import")
            }
            .padding(PeekMetrics.padding)
            .padding(.bottom, 32)
            .background(alignment: .top) { blueZone }

            VStack(alignment: .leading, spacing: PeekMetrics.gap) {
                HStack(spacing: PeekMetrics.gap) {
                    step(1, "Import", systemImage: "doc.viewfinder")
                    step(2, "Check", systemImage: "checkmark.seal")
                    step(3, "Go", systemImage: "door.left.hand.open")
                }
                Label("Everything stays on your iPhone.", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
            .padding(PeekMetrics.padding)
        }
    }

    private func step(_ number: Int, _ title: LocalizedStringKey, systemImage: String) -> some View {
        Tile(style: number == 3 ? .yellow : .surface) {
            Image(systemName: systemImage).font(.title3.weight(.semibold)).accessibilityHidden(true)
            Spacer(minLength: 8)
            Text(verbatim: "\(number)").font(.caption.weight(.bold)).opacity(0.5)
            Text(title).font(.headline)
        }
    }

    /// Brand blue that runs up behind the status bar, with rounded bottom corners.
    private var blueZone: some View {
        PeekBackdrop()
            .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: PeekMetrics.heroRadius,
                                              bottomTrailingRadius: PeekMetrics.heroRadius, style: .continuous))
            .padding(.top, -1000)
            .accessibilityHidden(true)
    }

    // MARK: Board

    private func board(_ event: Event, now: Date) -> some View {
        let sessions = event.sortedSessions
        let board = ScheduleLogic.board(sessions.map(\.scheduleItem), at: now)
        let byID = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
        let overlaps = ScheduleLogic.overlaps(sessions.filter(\.isStarred).map(\.scheduleItem))
        let live = board.now + board.next
        // Your next starred session leads; without stars, whatever is next.
        let hero = live.first { byID[$0.id]?.isStarred == true } ?? live.first
        let rest = live.filter { $0.id != hero?.id }
        let calendar = EventContext.calendar(event.timeZone)
        let starredAhead = live.filter { byID[$0.id]?.isStarred == true }.count
        let leftToday = live.filter { calendar.isDate($0.start, inSameDayAs: now) || $0.start <= now }.count

        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(greeting(now))
                        .font(PeekFont.display)
                        .foregroundStyle(.white)
                    Text(event.name)
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(2)
                }
                .accessibilityElement(children: .combine)

                Group {
                    if let hero, let session = byID[hero.id] {
                        heroTicket(session, event: event, now: now)
                            .id(session.id)
                            .transition(.asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                    } else {
                        finishedTicket
                    }
                }
                .animation(PeekMotion.animation(reduceMotion), value: hero?.id)

                LiveActivityBanner(now: now)
            }
            .padding(.horizontal, PeekMetrics.padding)
            .padding(.top, 4)
            .padding(.bottom, 28)
            .background(alignment: .top) { blueZone }

            VStack(alignment: .leading, spacing: PeekMetrics.gap) {
                HStack(spacing: PeekMetrics.gap) {
                    Button { tab = .plan } label: {
                        Tile(style: .ink) {
                            Image(systemName: "star.fill").foregroundStyle(Color.brandYellow).accessibilityHidden(true)
                            Spacer(minLength: 6)
                            Text(verbatim: "\(starredAhead)")
                                .font(PeekFont.bigTime)
                                .contentTransition(.numericText(value: Double(starredAhead)))
                            Text(overlaps.isEmpty ? "Starred ahead" : "Starred, with overlaps")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(overlaps.isEmpty ? .white.opacity(0.7) : Color.brandYellow)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Opens My Plan"))

                    Tile(style: .surface) {
                        Image(systemName: "calendar").foregroundStyle(Color.brandBlue).accessibilityHidden(true)
                        Spacer(minLength: 6)
                        Text(verbatim: "\(leftToday)")
                            .font(PeekFont.bigTime)
                            .contentTransition(.numericText(value: Double(leftToday)))
                        Text("Left today")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }

                AskPeekBar(event: event)

                let alsoNow = rest.filter { board.now.contains($0) }
                if !alsoNow.isEmpty {
                    Text("Also on now").peekSectionTitle()
                    ForEach(alsoNow) { item in
                        if let session = byID[item.id] { card(session, event: event, now: now, overlaps: overlaps, byID: byID) }
                    }
                }

                let later = rest.filter { !board.now.contains($0) }
                if !later.isEmpty {
                    Text("Still to come").peekSectionTitle()
                    ForEach(later) { item in
                        if let session = byID[item.id] {
                            dayHeader(for: session, in: later, event: event)
                            card(session, event: event, now: now, overlaps: overlaps, byID: byID)
                        }
                    }
                }

                if !board.past.isEmpty {
                    Button {
                        withAnimation(PeekMotion.animation(reduceMotion)) { showingEnded.toggle() }
                    } label: {
                        HStack {
                            Text("Ended")
                            Text(verbatim: "\(board.past.count)").foregroundStyle(.secondary)
                            Spacer()
                            Image(systemName: "chevron.down")
                                .rotationEffect(.degrees(showingEnded ? 180 : 0))
                                .accessibilityHidden(true)
                        }
                        .peekSectionTitle()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(showingEnded ? Text("Shown") : Text("Hidden"))
                    if showingEnded {
                        ForEach(board.past) { item in
                            if let session = byID[item.id] { card(session, event: event, now: now, overlaps: overlaps, byID: byID) }
                        }
                    }
                }
            }
            .padding(PeekMetrics.padding)
        }
        // A gentle tap when a session starts while Home is open.
        .sensoryFeedback(.start, trigger: board.now.map(\.id))
    }

    /// Stars move the whole page together: the ticket, the Lock Screen pill and the counts.
    private func star(_ session: Session) {
        withAnimation(PeekMotion.animation(reduceMotion)) { services.toggleStar(session, context: modelContext) }
    }

    private func greeting(_ now: Date) -> LocalizedStringKey {
        switch Calendar.current.component(.hour, from: now) {
        case 5..<12: "Good morning"
        case 12..<18: "Good afternoon"
        default: "Good evening"
        }
    }

    // MARK: Hero ticket

    private func heroTicket(_ session: Session, event: Event, now: Date) -> some View {
        let phase = ScheduleLogic.phase(of: session.scheduleItem, at: now)
        let timeZone = event.timeZone
        let until = PeekFormat.until(session.start, end: session.end, now: now)
        return ZStack(alignment: .topTrailing) {
            NavigationLink(value: session.id) {
                Ticket {
                    VStack(alignment: .leading, spacing: 12) {
                        if phase == .ongoing {
                            StatusLabel(title: "On now", systemImage: "dot.radiowaves.left.and.right", tint: .brandYellow, filled: true)
                        } else {
                            StatusLabel(title: session.isStarred ? "Your next session" : "Next up",
                                        systemImage: "door.left.hand.open", tint: .brandBlue)
                        }
                        Text(session.title)
                            .font(PeekFont.heroTitle)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.trailing, 32)
                        if !until.isEmpty {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(phase == .ongoing ? "Ends in" : "Starts in")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.secondary)
                                Text(verbatim: until)
                                    .font(PeekFont.bigTime)
                                    .foregroundStyle(Color.brandBlue)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                                    .contentTransition(.numericText(countsDown: true))
                                    .animation(PeekMotion.animation(reduceMotion), value: until)
                            }
                        }
                    }
                } bottom: {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) { ticketFields(session, timeZone: timeZone) }
                        VStack(alignment: .leading, spacing: 12) { ticketFields(session, timeZone: timeZone) }
                    }
                }
                .foregroundStyle(Color.primary)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)

            StarButton(isStarred: session.isStarred, title: session.title) {
                star(session)
            }
            .padding(8)
        }
        .matchedTransitionSource(id: session.id, in: transition)
        .compositingGroup()
        .shadow(color: .black.opacity(0.18), radius: 24, y: 12)
    }

    @ViewBuilder private func ticketFields(_ session: Session, timeZone: TimeZone) -> some View {
        // Time and day never wrap; the room takes whatever space is left.
        LabeledValue(label: "Time", value: PeekFormat.timeRange(session.start, session.end, in: timeZone))
            .fixedSize()
        LabeledValue(label: "Room", value: session.room.isEmpty ? "—" : session.room)
            .frame(maxWidth: .infinity, alignment: .leading)
        LabeledValue(label: "Day", value: PeekFormat.day(session.start, in: timeZone))
            .fixedSize()
    }

    private var finishedTicket: some View {
        Ticket {
            VStack(alignment: .leading, spacing: 8) {
                Text("That's everything").font(PeekFont.heroTitle)
                Text("All sessions in this program have ended.").foregroundStyle(.secondary)
            }
        } bottom: {
            Button("Import Another Program") { showingImport = true }
                .buttonStyle(PillButtonStyle(systemImage: "plus"))
        }
    }

    // MARK: List

    /// A day heading when a multi-day list moves to a new day.
    @ViewBuilder
    private func dayHeader(for session: Session, in list: [ScheduleItem], event: Event) -> some View {
        let context = event.context
        let day = context.dayIndex(containing: session.start)
        let position = list.firstIndex { $0.id == session.id } ?? 0
        let previousDay = position > 0 ? context.dayIndex(containing: list[position - 1].start) : nil
        if event.dayCount > 1, let day, position == 0 || previousDay != day {
            HStack(spacing: 8) {
                Text("Day \(day + 1)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.brandYellow, in: Capsule())
                Text(verbatim: PeekFormat.day(session.start, in: event.timeZone))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 6)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }

    private func card(_ session: Session, event: Event, now: Date, overlaps: [UUID: [UUID]], byID: [UUID: Session]) -> some View {
        SessionLinkCard(session: session, onStar: { star(session) }) {
            NavigationLink(value: session.id) {
                SessionCard(session: session, timeZone: event.timeZone, now: now,
                            overlaps: (overlaps[session.id] ?? []).compactMap { byID[$0]?.title })
            }
            .buttonStyle(.plain)
        }
        .matchedTransitionSource(id: session.id, in: transition)
    }
}

#if DEBUG
#Preview { HomeView(showingImport: .constant(false), tab: .constant(.now)).previewEnvironment() }
#endif
