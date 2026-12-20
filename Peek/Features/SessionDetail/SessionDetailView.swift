import SwiftData
import SwiftUI

/// Title, time, room, speakers, description, and the original program text one tap away.
struct SessionDetailView: View {
    let session: Session
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @State private var showingSource = false

    private var timeZone: TimeZone { session.event?.timeZone ?? .current }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(PeekFormat.timeRange(session.start, session.end, in: timeZone))
                            .font(PeekFont.bigTime)
                        Text(PeekFormat.day(session.start, in: timeZone))
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        StatusLabel(title: LocalizedStringKey(PeekFormat.countdown(to: session.start, end: session.end, now: timeline.date)),
                                    systemImage: "clock", tint: .brandBlue)
                    }
                }
                Text(session.title)
                    .font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
                if !session.room.isEmpty {
                    Label(session.room, systemImage: "mappin.and.ellipse").font(.title2.weight(.semibold))
                }
                if !session.speakers.isEmpty {
                    Label(session.speakers.joined(separator: ", "), systemImage: "person.2").font(.title3)
                }
                if let track = session.track {
                    Label(track, systemImage: "tag")
                }
                if let details = session.details, !details.isEmpty {
                    Text(details).font(.body)
                }
                Button {
                    services.toggleStar(session, context: modelContext)
                } label: {
                    Label(session.isStarred ? "Starred" : "Star", systemImage: session.isStarred ? "star.fill" : "star")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .sensoryFeedback(.selection, trigger: session.isStarred)
                DisclosureGroup("Original text from the program", isExpanded: $showingSource) {
                    Text(session.sourceText)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                }
                .peekCard()
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        if let session = PreviewData.session { SessionDetailView(session: session) }
    }
    .previewEnvironment()
}
#endif
