import Foundation

/// The `.peek` file an organiser shares: a reviewed, validated schedule as versioned JSON.
/// Attendees import it with no AI step. Every file is treated as untrusted.
nonisolated struct PeekFile: Codable, Equatable, Sendable {
    static let currentVersion = 1

    struct EventInfo: Codable, Equatable, Sendable {
        var name: String
        /// IANA identifier, such as "Europe/London".
        var timeZone: String
        /// "YYYY-MM-DD"
        var firstDay: String
        var dayCount: Int
    }

    struct SessionInfo: Codable, Equatable, Sendable {
        var id: UUID
        var title: String
        var start: Date
        var end: Date?
        var room: String
        var speakers: [String]
        var track: String?
        var details: String?
        var sourceText: String
    }

    var schemaVersion: Int
    var event: EventInfo
    var sessions: [SessionInfo]
}

/// Why a `.peek` file was refused. Messages are shown to the user.
nonisolated enum PeekFileError: LocalizedError, Equatable {
    case tooLarge
    case malformed
    case unknownField(String)
    case unsupportedVersion(Int)
    case invalid(String)
    case tooLargeForQR

    var errorDescription: String? {
        switch self {
        case .tooLarge: String(localized: "This .peek file is too large.")
        case .malformed: String(localized: "This .peek file is damaged or isn't a Peek program.")
        case .unknownField(let field): String(localized: "This .peek file has an unexpected field (\(field)), so Peek didn't open it.")
        case .unsupportedVersion(let version): String(localized: "This .peek file uses version \(version). Update Peek to open it.")
        case .invalid(let reason): String(localized: "This .peek file has a problem: \(reason)")
        case .tooLargeForQR: String(localized: "This program is too big for a QR code. Share the .peek file instead.")
        }
    }
}

/// Encodes and strictly decodes `.peek` files and QR links.
nonisolated enum PeekFileCodec {
    static let maxBytes = 1024 * 1024
    static let maxSessions = 500
    static let maxTextLength = 2_000
    /// Byte capacity of the largest QR code at low error correction.
    static let maxQRBytes = 2_900
    static let urlScheme = "peek"

    private static let allowedKeys: [String: Set<String>] = [
        "root": ["schemaVersion", "event", "sessions"],
        "event": ["name", "timeZone", "firstDay", "dayCount"],
        "session": ["id", "title", "start", "end", "room", "speakers", "track", "details", "sourceText"],
    ]

    static func encode(_ file: PeekFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(file)
    }

    static func decode(_ data: Data) throws -> PeekFile {
        guard data.count <= maxBytes else { throw PeekFileError.tooLarge }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw PeekFileError.malformed }
        // Check the version first so a newer file gets the right message.
        guard let version = root["schemaVersion"] as? Int else { throw PeekFileError.malformed }
        guard version == PeekFile.currentVersion else { throw PeekFileError.unsupportedVersion(version) }
        try checkKeys(root, level: "root")
        guard let event = root["event"] as? [String: Any], let sessions = root["sessions"] as? [[String: Any]] else {
            throw PeekFileError.malformed
        }
        try checkKeys(event, level: "event")
        for session in sessions { try checkKeys(session, level: "session") }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let file = try? decoder.decode(PeekFile.self, from: data) else { throw PeekFileError.malformed }
        try validate(file)
        return file
    }

    private static func checkKeys(_ object: [String: Any], level: String) throws {
        let allowed = allowedKeys[level] ?? []
        if let unknown = object.keys.sorted().first(where: { !allowed.contains($0) }) {
            throw PeekFileError.unknownField(String(unknown.prefix(40)))
        }
    }

    /// Checks values, not just shape: names, time zone, dates and limits.
    static func validate(_ file: PeekFile) throws {
        let event = file.event
        guard !event.name.trimmingCharacters(in: .whitespaces).isEmpty, event.name.count <= 200 else {
            throw PeekFileError.invalid(String(localized: "the event name is missing or too long."))
        }
        guard let timeZone = TimeZone(identifier: event.timeZone) else {
            throw PeekFileError.invalid(String(localized: "the time zone isn't recognised."))
        }
        guard (1...14).contains(event.dayCount), let context = context(for: event, timeZone: timeZone) else {
            throw PeekFileError.invalid(String(localized: "the event dates aren't valid."))
        }
        guard !file.sessions.isEmpty, file.sessions.count <= maxSessions else {
            throw PeekFileError.invalid(String(localized: "it has no sessions, or too many."))
        }
        guard Set(file.sessions.map(\.id)).count == file.sessions.count else {
            throw PeekFileError.invalid(String(localized: "two sessions share an ID."))
        }
        for session in file.sessions {
            let texts = [session.title, session.room, session.sourceText, session.track ?? "", session.details ?? ""] + session.speakers
            guard !session.title.trimmingCharacters(in: .whitespaces).isEmpty,
                  texts.allSatisfy({ $0.count <= maxTextLength }), session.speakers.count <= 20 else {
                throw PeekFileError.invalid(String(localized: "a session has a missing or overlong field."))
            }
            if let end = session.end, end <= session.start {
                throw PeekFileError.invalid(String(localized: "a session ends before it starts."))
            }
            guard context.dayIndex(containing: session.start) != nil else {
                throw PeekFileError.invalid(String(localized: "a session is outside the event's dates."))
            }
        }
    }

    static func context(for event: PeekFile.EventInfo, timeZone: TimeZone) -> EventContext? {
        let parts = event.firstDay.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        return EventContext(timeZone: timeZone, firstDay: DateComponents(year: parts[0], month: parts[1], day: parts[2]),
                            dayCount: event.dayCount)
    }

    static func firstDayString(_ context: EventContext) -> String {
        String(format: "%04d-%02d-%02d", context.firstDay.year ?? 0, context.firstDay.month ?? 0, context.firstDay.day ?? 0)
    }

    // MARK: QR links

    /// A `peek://import?d=…` link holding the compressed file, or `.tooLargeForQR`.
    static func qrLink(for file: PeekFile) throws -> String {
        let json = try encode(file)
        guard let compressed = try? (json as NSData).compressed(using: .zlib) as Data else { throw PeekFileError.malformed }
        let link = "\(urlScheme)://import?d=" + base64URL(compressed)
        guard link.utf8.count <= maxQRBytes else { throw PeekFileError.tooLargeForQR }
        return link
    }

    /// Reads a link made by `qrLink(for:)`. The same strict checks as a file apply.
    static func decode(link url: URL) throws -> PeekFile {
        guard url.scheme == urlScheme,
              let payload = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "d" })?.value,
              payload.utf8.count <= maxQRBytes,
              let compressed = fromBase64URL(payload),
              let json = try? (compressed as NSData).decompressed(using: .zlib) as Data else {
            throw PeekFileError.malformed
        }
        return try decode(json)
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func fromBase64URL(_ text: String) -> Data? {
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        return Data(base64Encoded: base64)
    }
}
