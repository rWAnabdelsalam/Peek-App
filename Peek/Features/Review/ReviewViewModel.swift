import Foundation
import Observation

/// Holds the program while the user checks it, on one screen: event details on top, then every session.
@Observable
final class ReviewViewModel {
    var eventName: String
    /// The first day as picked in the date picker (device calendar); converted to components for the event.
    var firstDay: Date
    var dayCount: Int
    var timeZone: TimeZone
    var drafts: [SessionDraft]
    let lines: [TextLine]
    let outcome: ExtractionOutcome?

    init(lines: [TextLine], outcome: ExtractionOutcome?) {
        self.lines = lines
        self.outcome = outcome
        let context = outcome?.context ?? EventContext.guess(from: lines)
        self.eventName = outcome?.eventName ?? lines.first?.text ?? ""
        self.firstDay = Calendar.current.date(from: context.firstDay) ?? .now
        self.dayCount = context.dayCount
        self.timeZone = context.timeZone
        self.drafts = outcome?.drafts ?? []
    }

    var context: EventContext {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: firstDay)
        return EventContext(timeZone: timeZone, firstDay: components, dayCount: dayCount)
    }

    /// Rebuilds sessions when the user changes the event's dates (day names and printed dates depend on them).
    /// Choices made so far are rebuilt too, so the details sit at the top of the screen.
    func redraft() {
        if let outcome {
            let manual = drafts.filter { $0.sourceLineIndices.isEmpty }
            drafts = outcome.redrafted(lines: lines, context: context) + manual
        }
    }

    func chooseRoom(_ id: SessionDraft.ID, _ room: String) {
        guard let index = index(of: id) else { return }
        drafts[index].chooseRoom(room)
    }

    func chooseStart(_ id: SessionDraft.ID, _ minutes: Int) {
        guard let index = index(of: id) else { return }
        drafts[index].chooseStart(minutes)
    }

    var conflicts: [SessionDraft] { drafts.filter { $0.status == .conflict } }
    var toCheck: [SessionDraft] { drafts.filter { $0.status == .checkThis } }
    var ready: [SessionDraft] { drafts.filter { $0.status == .ready } }

    /// Sessions the user still has to look at before saving.
    var blockingCount: Int { conflicts.count + toCheck.count }
    var canSave: Bool { blockingCount == 0 && !drafts.isEmpty && !eventName.trimmingCharacters(in: .whitespaces).isEmpty }

    func index(of id: SessionDraft.ID) -> Int? { drafts.firstIndex { $0.id == id } }

    func confirm(_ id: SessionDraft.ID) {
        guard let index = index(of: id), !drafts[index].issues.contains(where: \.isConflict) else { return }
        drafts[index].isConfirmed = true
    }

    func delete(_ id: SessionDraft.ID) { drafts.removeAll { $0.id == id } }

    /// A blank session the user fills in. Confirmed by the user, so it isn't "Check this".
    func addManualSession() -> SessionDraft.ID {
        let draft = SessionDraft(title: "", dayIndex: 0, startMinutes: 9 * 60, endMinutes: nil, roomOptions: [], room: nil,
                                 startOptions: [9 * 60], speakers: [], track: nil, sourceLineIndices: [],
                                 sourceText: String(localized: "Added by hand"), issues: [], isConfirmed: true)
        drafts.append(draft)
        return draft.id
    }

    /// Drafts with a title, ready to store.
    var savableDrafts: [SessionDraft] { drafts.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty } }

    func dayLabel(_ index: Int?) -> String {
        guard let index else { return String(localized: "Day unknown") }
        guard let date = context.startOfDay(index).map({ PeekFormat.day($0, in: timeZone) }) else {
            return String(localized: "Day \(index + 1)", locale: PeekFormat.locale)
        }
        return String(localized: "Day \(index + 1), \(date)", locale: PeekFormat.locale)
    }
}
