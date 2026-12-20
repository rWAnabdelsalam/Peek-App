import Foundation
import SwiftData

/// Creates the SwiftData store and saves confirmed schedules.
enum PeekStore {
    /// The store lives in Application Support with complete file protection: unreadable while the iPhone is locked.
    static func makeContainer(inMemory: Bool = AppServices.isUITesting) throws -> ModelContainer {
        let schema = Schema([Event.self, Session.self])
        if inMemory {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        let folder = URL.applicationSupportDirectory.appendingPathComponent("Store", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.protectionKey: FileProtectionType.complete])
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(url: folder.appendingPathComponent("Peek.store")))
        protect(folder)
        return container
    }

    /// Applies complete protection to the store files SwiftData created.
    private static func protect(_ folder: URL) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files {
            try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: file.path)
        }
    }
}

/// Saves and changes schedules, then tells the widget, notifications and Live Activity.
@MainActor
struct ScheduleService {
    var context: ModelContext
    var onChange: @MainActor (ModelContext) -> Void = { _ in }

    /// Turns reviewed drafts into a stored event.
    @discardableResult
    func save(name: String, eventContext: EventContext, drafts: [SessionDraft]) throws -> Event {
        let event = Event(name: name, context: eventContext)
        context.insert(event)
        for draft in drafts {
            guard let start = eventContext.date(dayIndex: draft.dayIndex ?? 0, minutes: draft.startMinutes) else { continue }
            let end = draft.endMinutes.flatMap { eventContext.date(dayIndex: draft.dayIndex ?? 0, minutes: $0) }
            let session = Session(title: draft.title, start: start, end: end.flatMap { $0 > start ? $0 : nil },
                                  room: draft.room ?? "", speakers: draft.speakers, track: draft.track,
                                  sourceText: draft.sourceText)
            session.event = event
            context.insert(session)
        }
        try context.save()
        onChange(context)
        return event
    }

    func toggleStar(_ session: Session) {
        session.isStarred.toggle()
        try? context.save()
        onChange(context)
    }

    func delete(_ event: Event) throws {
        context.delete(event)
        try context.save()
        onChange(context)
    }

    func deleteAll() throws {
        try context.delete(model: Session.self)
        try context.delete(model: Event.self)
        try context.save()
        onChange(context)
    }
}
