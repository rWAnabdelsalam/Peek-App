import ActivityKit
import Foundation

/// The Live Activity that shows the next starred session on the Lock Screen and in the Dynamic Island.
nonisolated struct PeekActivityAttributes: ActivityAttributes {
    /// Changing content: which session is next and when it starts.
    struct ContentState: Codable, Hashable, Sendable {
        var title: String
        var room: String
        var start: Date
        var end: Date?
        /// True while the session is running, so the view counts down to its end instead.
        var isOngoing: Bool
    }

    var eventName: String
}
