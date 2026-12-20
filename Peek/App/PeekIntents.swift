import AppIntents
import Foundation

/// "What's next in Peek?" for Siri, Shortcuts, Spotlight and the Action button.
struct NextSessionIntent: AppIntent {
    static var title: LocalizedStringResource { "What's Next" }
    static var description: IntentDescription { IntentDescription("Tells you your next starred session, with its room and time.") }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let now = Date.now
        guard let snapshot = UpcomingSnapshot.load() else {
            return .result(dialog: "You haven't starred any sessions in Peek yet.")
        }
        if let session = snapshot.current(at: now) {
            if session.room.isEmpty { return .result(dialog: "\(session.title) is on now.") }
            return .result(dialog: "\(session.title) is on now in \(session.room).")
        }
        guard let session = snapshot.next(after: now) else {
            return .result(dialog: "You have no more starred sessions coming up.")
        }
        let time = PeekFormat.time(session.start, in: session.timeZone)
        let wait = PeekFormat.duration(session.start.timeIntervalSince(now))
        if session.room.isEmpty {
            return .result(dialog: "Next is \(session.title) at \(time), in \(wait).")
        }
        return .result(dialog: "Next is \(session.title) in \(session.room) at \(time), in \(wait).")
    }
}

/// Starts the Live Activity. As a `LiveActivityIntent` it can run from a Shortcuts automation
/// (for example "when I arrive at the venue") even while Peek is in the background.
struct StartLiveActivityIntent: LiveActivityIntent {
    static var title: LocalizedStringResource { "Show Next Session on Lock Screen" }
    static var description: IntentDescription { IntentDescription("Shows your next starred session as a Live Activity.") }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let snapshot = UpcomingSnapshot.load(), !snapshot.sessions.isEmpty else {
            return .result(dialog: "Star a session in Peek first.")
        }
        try await LiveActivityService().start(snapshot: snapshot)
        return .result(dialog: "Your next session is on the Lock Screen.")
    }
}

struct PeekShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NextSessionIntent(),
                    phrases: ["What's next in \(.applicationName)?", "What's my next session in \(.applicationName)?"],
                    shortTitle: "What's Next", systemImageName: "door.left.hand.open")
        AppShortcut(intent: StartLiveActivityIntent(),
                    phrases: ["Show my next session with \(.applicationName)"],
                    shortTitle: "Next on Lock Screen", systemImageName: "lock.rectangle.on.rectangle")
    }
}
