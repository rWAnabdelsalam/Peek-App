import Foundation
import UserNotifications

/// Gentle local reminders a few minutes before each starred session, with the room.
struct NotificationService {
    static let idPrefix = "peek.session."
    /// iOS keeps at most 64 pending notifications per app; leave room for others.
    static let maxPending = 60
    static let leadTimeKey = "reminderLeadMinutes"
    static let defaultLeadMinutes = 5

    var center: UNUserNotificationCenter = .current()

    static var leadMinutes: Int {
        let stored = UserDefaults.standard.integer(forKey: leadTimeKey)
        return stored > 0 ? stored : defaultLeadMinutes
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Replaces Peek's pending reminders with one per upcoming starred session.
    func reschedule(_ sessions: [UpcomingSession], now: Date = .now) async {
        let pending = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.idPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: pending)
        guard await authorizationStatus() == .authorized else { return }

        let lead = TimeInterval(Self.leadMinutes * 60)
        let upcoming = sessions
            .map { ($0, $0.start.addingTimeInterval(-lead)) }
            .filter { $0.1 > now }
            .sorted { $0.1 < $1.1 }
            .prefix(Self.maxPending)
        for (session, fireDate) in upcoming {
            let content = Self.content(for: session)
            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: Self.idPrefix + session.id.uuidString, content: content, trigger: trigger))
        }
    }

    /// The reminder for one session: title and lead time, then room and start time.
    static func content(for session: UpcomingSession) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = String(localized: "\(session.title) starts in \(leadMinutes) min", locale: PeekFormat.locale)
        content.body = session.room.isEmpty
            ? String(localized: "At \(PeekFormat.time(session.start, in: session.timeZone))")
            : String(localized: "\(session.room) · \(PeekFormat.time(session.start, in: session.timeZone))")
        content.sound = .default
        content.threadIdentifier = session.eventName
        return content
    }

    #if DEBUG
    /// Developer check: the real reminder for `session`, delivered in a few seconds instead of before the start.
    func sendTestReminder(for session: UpcomingSession, after seconds: TimeInterval = 5) async -> Bool {
        if await authorizationStatus() == .notDetermined { await requestAuthorization() }
        guard await authorizationStatus() == .authorized else { return false }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: "peek.test." + UUID().uuidString, content: Self.content(for: session), trigger: trigger)
        return (try? await center.add(request)) != nil
    }
    #endif
}

/// Shows reminders as banners even while Peek is open: a schedule app is often on screen when a session is near.
nonisolated final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = NotificationPresenter()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
