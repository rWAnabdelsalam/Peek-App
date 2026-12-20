import Foundation
import Observation

@Observable
final class AskPeekViewModel {
    enum State: Equatable {
        case idle
        case thinking
        case answered(AskAnswer)
        case failed(String)
    }

    var question = ""
    private(set) var state: State = .idle

    func ask(event: Event, services: AppServices) async {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        state = .thinking
        let query = ScheduleQuery(
            sessions: event.sessions.map {
                QuerySession(id: $0.id, title: $0.title, start: $0.start, end: $0.end, room: $0.room,
                             speakers: $0.speakers, track: $0.track, isStarred: $0.isStarred)
            },
            context: event.context, now: .now)
        do {
            state = .answered(try await services.askPeek.ask(trimmed, query: query))
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func clear() {
        question = ""
        state = .idle
    }
}
