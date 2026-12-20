import Foundation
import Observation
import SwiftData
import WidgetKit
import UniformTypeIdentifiers

/// All services, created once and shared through the SwiftUI environment.
/// Previews and UI tests use fakes so nothing depends on the real model.
@Observable
final class AppServices {
    let availability: any ModelAvailabilityChecking
    let importer: any ImportServicing
    let extraction: ExtractionPipeline
    let askPeek: AskPeekService
    /// A `.peek` file, PDF, image or `peek://` link opened from another app, waiting to be imported.
    var openedURL: URL?

    init(availability: any ModelAvailabilityChecking, importer: any ImportServicing, extractor: any ProgramExtracting,
         asker: any AskPeekAnswering) {
        self.availability = availability
        self.importer = importer
        self.extraction = ExtractionPipeline(extractor: extractor, availability: availability)
        self.askPeek = AskPeekService(answerer: asker, availability: availability)
    }

    let notifications = NotificationService()
    let liveActivity = LiveActivityService()
    /// Shown once, the first time the user stars a session, before iOS asks about notifications.
    var showNotificationPrimer = false
    private static let primerShownKey = "notificationPrimerShown"

    /// Called after any change to stored schedules: refreshes the widget, reminders and Live Activity.
    func scheduleChanged(_ context: ModelContext) {
        let snapshot = SnapshotBuilder.make(from: context)
        try? snapshot.save()
        WidgetCenter.shared.reloadAllTimelines()
        let notifications = notifications, liveActivity = liveActivity
        Task {
            await notifications.reschedule(snapshot.sessions)
            await liveActivity.update(snapshot: snapshot)
        }
    }

    /// Brings reminders, widget and Live Activity up to date, for example when the app comes to the front.
    func refresh(_ context: ModelContext) { scheduleChanged(context) }

    func toggleStar(_ session: Session, context: ModelContext) {
        scheduleService(context).toggleStar(session)
        if session.isStarred && !UserDefaults.standard.bool(forKey: Self.primerShownKey) && !Self.isUITesting {
            UserDefaults.standard.set(true, forKey: Self.primerShownKey)
            showNotificationPrimer = true
        }
    }

    func scheduleService(_ context: ModelContext) -> ScheduleService {
        ScheduleService(context: context, onChange: { [weak self] in self?.scheduleChanged($0) })
    }

    /// True when launched by UI tests (`-uiTesting`).
    static var isUITesting: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }

    static func live() -> AppServices {
        let ocr = OCRService()
        return AppServices(
            availability: isUITesting ? FakeModelAvailability() : ModelAvailabilityService(),
            importer: ImportService(ocr: ocr, pdf: PDFTextService(ocr: ocr)),
            // UI tests never call the real model: the fake reads the bundled sample's simple format.
            extractor: isUITesting ? FakeExtractor() : FoundationModelsExtractor(),
            asker: FoundationModelsAsker()
        )
    }

    static func preview() -> AppServices { live() }
}

nonisolated extension UTType {
    /// The `.peek` program type. Its identifier follows the app's bundle ID, so it changes with `PEEK_BUNDLE_PREFIX`.
    static var peekProgram: UTType {
        UTType(exportedAs: (Bundle.main.bundleIdentifier ?? "peek") + ".program", conformingTo: .json)
    }
}

/// The bundled sample program, as lines. Used by "Try the sample" and by UI tests.
enum SampleProgram {
    static func lines() -> [TextLine] {
        guard let url = Bundle.main.url(forResource: "SampleProgram", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return TextLines.from(plainText: text)
    }
}

/// Builds the small snapshot of starred sessions the widget, intents and Live Activity read.
enum SnapshotBuilder {
    static let maxSessions = 40

    static func make(from context: ModelContext, now: Date = .now) -> UpcomingSnapshot {
        let descriptor = FetchDescriptor<Session>(predicate: #Predicate { $0.isStarred }, sortBy: [SortDescriptor(\.start)])
        let starred = (try? context.fetch(descriptor)) ?? []
        let sessions = starred
            .filter { ScheduleLogic.phase(of: $0.scheduleItem, at: now) != .past }
            .prefix(maxSessions)
            .map {
                UpcomingSession(id: $0.id, title: $0.title, room: $0.room, start: $0.start, end: $0.end,
                                eventName: $0.event?.name ?? "", timeZoneID: $0.event?.timeZoneID ?? TimeZone.current.identifier)
            }
        return UpcomingSnapshot(generatedAt: now, sessions: Array(sessions))
    }
}
