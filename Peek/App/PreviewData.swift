#if DEBUG
import SwiftData
import SwiftUI

/// Sample data for SwiftUI previews: the bundled sample program, stored in memory, starting an hour ago.
enum PreviewData {
    static let container: ModelContainer = {
        // shortcut: previews only; a failure here is a programming error.
        guard let container = try? PeekStore.makeContainer(inMemory: true) else { fatalError("Preview store") }
        let lines = SampleProgram.lines()
        let validator = ExtractionValidator(lines: lines, context: .today())
        let drafts = lines.compactMap { line -> SessionDraft? in
            let fields = line.text.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            guard fields.count >= 2 else { return nil }
            let raw = RawSession(title: fields[1], day: nil, startTime: fields[0], endTime: nil,
                                 rooms: fields.count > 2 ? [fields[2]] : [], speakers: [], track: nil, sourceLineIndices: [line.index])
            var draft = try? validator.validate(raw).get()
            if let options = draft?.roomOptions, options.count > 1 { draft?.chooseRoom(options[0]) }
            return draft
        }
        let service = ScheduleService(context: container.mainContext)
        if let event = try? service.save(name: "Peek Design Week", eventContext: .today(), drafts: drafts) {
            event.sessions.prefix(3).forEach { $0.isStarred = true }
        }
        return container
    }()

    static var event: Event? { try? container.mainContext.fetch(FetchDescriptor<Event>()).first }
    static var session: Session? { event?.sortedSessions.first }

    static var reviewModel: ReviewViewModel {
        let lines = SampleProgram.lines()
        let model = ReviewViewModel(lines: lines, outcome: nil)
        let validator = ExtractionValidator(lines: lines, context: model.context)
        model.drafts = [
            RawSession(title: "Accessible color systems", day: nil, startTime: "11:30", endTime: "12:15",
                       rooms: ["Hall B / Studio 1"], speakers: ["Maya Chen"], track: nil, sourceLineIndices: [6]),
            RawSession(title: "Opening keynote: Designing for glanceability", day: nil, startTime: "09:30", endTime: nil,
                       rooms: ["Main Hall"], speakers: [], track: nil, sourceLineIndices: [3]),
        ].compactMap { try? validator.validate($0).get() }
        model.step = .sessions
        return model
    }
}

extension View {
    /// Services and sample data for previews.
    func previewEnvironment() -> some View {
        environment(AppServices.preview()).modelContainer(PreviewData.container)
    }
}
#endif
