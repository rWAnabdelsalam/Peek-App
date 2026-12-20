import Foundation

/// The minimum a schedule calculation needs about a session.
nonisolated struct ScheduleItem: Hashable, Sendable, Identifiable {
    var id: UUID
    var start: Date
    var end: Date?
}

/// Pure time logic: what's on now, what's still reachable, and which sessions overlap.
/// The model never makes these decisions.
nonisolated enum ScheduleLogic {
    /// A session with no printed end is treated as this long.
    static let assumedDuration: TimeInterval = UpcomingSnapshot.assumedDuration
    /// You can still walk into a session this long after it starts.
    static let joinGrace: TimeInterval = 10 * 60

    enum Phase: Equatable, Sendable { case past, ongoing, upcoming }

    static func effectiveEnd(_ item: ScheduleItem) -> Date {
        if let end = item.end, end > item.start { return end }
        return item.start.addingTimeInterval(assumedDuration)
    }

    static func phase(of item: ScheduleItem, at now: Date) -> Phase {
        if now < item.start { return .upcoming }
        if now < effectiveEnd(item) { return .ongoing }
        return .past
    }

    /// Upcoming, or started less than `joinGrace` ago.
    static func isReachable(_ item: ScheduleItem, at now: Date) -> Bool {
        switch phase(of: item, at: now) {
        case .upcoming: true
        case .ongoing: now.timeIntervalSince(item.start) < joinGrace
        case .past: false
        }
    }

    struct Board: Equatable, Sendable {
        var now: [ScheduleItem]
        var next: [ScheduleItem]
        var past: [ScheduleItem]
    }

    /// Splits sessions into on now, coming up (sorted by start) and past.
    static func board(_ items: [ScheduleItem], at now: Date) -> Board {
        let sorted = items.sorted { ($0.start, $0.id.uuidString) < ($1.start, $1.id.uuidString) }
        return Board(
            now: sorted.filter { phase(of: $0, at: now) == .ongoing },
            next: sorted.filter { phase(of: $0, at: now) == .upcoming },
            past: sorted.filter { phase(of: $0, at: now) == .past }
        )
    }

    /// For each session, the sessions it overlaps with. Touching end-to-start is not an overlap.
    static func overlaps(_ items: [ScheduleItem]) -> [UUID: [UUID]] {
        var result: [UUID: [UUID]] = [:]
        let sorted = items.sorted { $0.start < $1.start }
        for (index, a) in sorted.enumerated() {
            let aEnd = effectiveEnd(a)
            for b in sorted[(index + 1)...] {
                guard b.start < aEnd else { break }
                if a.start < effectiveEnd(b) {
                    result[a.id, default: []].append(b.id)
                    result[b.id, default: []].append(a.id)
                }
            }
        }
        return result
    }
}
