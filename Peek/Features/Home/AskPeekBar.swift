import SwiftData
import SwiftUI

/// "What can I still catch after lunch?" Answers come with the matching session cards, so you can tap straight in.
struct AskPeekBar: View {
    let event: Event
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @State private var model = AskPeekViewModel()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "sparkle")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color.ink)
                    .frame(width: 32, height: 32)
                    .background(Color.brandYellow, in: Circle())
                    .symbolEffect(.pulse, isActive: model.state == .thinking)
                    .accessibilityHidden(true)
                TextField("Ask Peek: what's on after lunch?", text: $model.question)
                    .focused($focused)
                    .submitLabel(.search)
                    .onSubmit { Task { await model.ask(event: event, services: services) } }
                    .accessibilityIdentifier("ask.field")
                if model.state != .idle || !model.question.isEmpty {
                    Button { model.clear() } label: { Image(systemName: "xmark.circle.fill") }
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Clear question")
                }
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 56)
            .glassEffect(.regular.interactive(), in: .capsule)

            switch model.state {
            case .idle:
                EmptyView()
            case .thinking:
                ProgressView("Checking your schedule…")
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle").font(.callout)
            case .answered(let answer):
                Text(answer.text)
                    .font(.callout)
                    .accessibilityIdentifier("ask.answer")
                let sessions = answer.sessionIDs.compactMap { id in event.sessions.first { $0.id == id } }
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    VStack(spacing: 10) {
                        ForEach(sessions.prefix(6)) { session in
                            SessionLinkCard(session: session, onStar: { services.toggleStar(session, context: modelContext) }) {
                                NavigationLink(value: session.id) {
                                    SessionCard(session: session, timeZone: event.timeZone, now: timeline.date)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    Group { if let event = PreviewData.event { AskPeekBar(event: event).padding() } }
        .previewEnvironment()
}
#endif
