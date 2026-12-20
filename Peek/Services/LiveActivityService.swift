import ActivityKit
import Foundation

/// The "Next: title, room, in 8 min" Live Activity.
///
/// What ActivityKit allows without a server (checked in the docs for iOS 26):
/// - The app can start a Live Activity only while it's in the foreground, or from a `LiveActivityIntent`
///   (for example a Shortcuts automation), or schedule one to start at a future date.
/// - The countdown text ticks on its own. Moving on to the following session needs an update from the app,
///   which Peek does whenever it's opened. Until then the activity is marked stale at the next change.
struct LiveActivityService {
    var isEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    var current: Activity<PeekActivityAttributes>? { Activity<PeekActivityAttributes>.activities.first }

    var isRunning: Bool { current.map { $0.activityState == .active || $0.activityState == .pending } ?? false }

    /// What the activity should show now: the session on now, else the next one.
    static func content(from snapshot: UpcomingSnapshot, now: Date) -> (PeekActivityAttributes.ContentState, Date, String)? {
        if let session = snapshot.current(at: now) {
            let end = session.end ?? session.start.addingTimeInterval(UpcomingSnapshot.assumedDuration)
            return (.init(title: session.title, room: session.room, start: session.start, end: session.end, isOngoing: true), end, session.eventName)
        }
        if let session = snapshot.next(after: now) {
            return (.init(title: session.title, room: session.room, start: session.start, end: session.end, isOngoing: false), session.start, session.eventName)
        }
        return nil
    }

    /// Starts now (app in the foreground or from an intent).
    func start(snapshot: UpcomingSnapshot, now: Date = .now) async throws {
        guard isEnabled, let (state, staleDate, eventName) = Self.content(from: snapshot, now: now) else { return }
        if !Activity<PeekActivityAttributes>.activities.isEmpty {
            await update(snapshot: snapshot, now: now)
            return
        }
        _ = try Activity.request(attributes: PeekActivityAttributes(eventName: eventName),
                                 content: ActivityContent(state: state, staleDate: staleDate))
    }

    /// Asks the system to start the activity at `date`, even if Peek isn't open then. The system shows an alert when it starts.
    func schedule(snapshot: UpcomingSnapshot, at date: Date) throws {
        guard isEnabled, let next = snapshot.next(after: date) ?? snapshot.next(after: .now) else { return }
        let state = PeekActivityAttributes.ContentState(title: next.title, room: next.room, start: next.start, end: next.end, isOngoing: false)
        let alert = AlertConfiguration(title: "\(next.title)", body: "\(next.room)", sound: .default)
        _ = try Activity.request(attributes: PeekActivityAttributes(eventName: next.eventName),
                                 content: ActivityContent(state: state, staleDate: next.start),
                                 style: .standard, alertConfiguration: alert, start: date)
    }

    /// Moves the activity on to the right session, or ends it when nothing is left.
    func update(snapshot: UpcomingSnapshot, now: Date = .now) async {
        for activity in Activity<PeekActivityAttributes>.activities {
            if let (state, staleDate, _) = Self.content(from: snapshot, now: now) {
                await activity.update(ActivityContent(state: state, staleDate: staleDate))
            } else {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    func endAll() async {
        for activity in Activity<PeekActivityAttributes>.activities { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
