import Foundation
import Testing
@testable import Peek

struct PeekFileTests {
    static let start = ISO8601DateFormatter().date(from: "2026-03-10T09:00:00Z")!

    static func sample(sessions count: Int = 2) -> PeekFile {
        PeekFile(
            schemaVersion: 1,
            event: .init(name: "Design Week", timeZone: "Europe/London", firstDay: "2026-03-10", dayCount: 2),
            sessions: (0..<count).map { index in
                .init(id: UUID(), title: "Session \(index) with a reasonably descriptive title",
                      start: start.addingTimeInterval(Double(index % 40) * 900), end: start.addingTimeInterval(Double(index % 40) * 900 + 1800),
                      room: "Hall \(index % 5)", speakers: ["Speaker \(index)"], track: nil, details: nil,
                      sourceText: "09:00 | Session \(index) | Hall \(index % 5)")
            }
        )
    }

    private func json(_ file: PeekFile) throws -> [String: Any] {
        try #require(JSONSerialization.jsonObject(with: PeekFileCodec.encode(file)) as? [String: Any])
    }

    private func data(_ object: [String: Any]) throws -> Data { try JSONSerialization.data(withJSONObject: object) }

    @Test func roundTripsAValidFile() throws {
        let file = Self.sample()
        #expect(try PeekFileCodec.decode(PeekFileCodec.encode(file)) == file)
    }

    @Test func rejectsMalformedData() {
        #expect(throws: PeekFileError.malformed) { try PeekFileCodec.decode(Data("not json".utf8)) }
        #expect(throws: PeekFileError.malformed) { try PeekFileCodec.decode(Data("[1,2]".utf8)) }
    }

    @Test func rejectsOversizedFiles() {
        #expect(throws: PeekFileError.tooLarge) { try PeekFileCodec.decode(Data(count: PeekFileCodec.maxBytes + 1)) }
    }

    @Test func rejectsOtherVersions() throws {
        var object = try json(Self.sample())
        object["schemaVersion"] = 2
        #expect(throws: PeekFileError.unsupportedVersion(2)) { try PeekFileCodec.decode(try data(object)) }
    }

    @Test func rejectsUnknownFields() throws {
        var object = try json(Self.sample())
        object["script"] = "alert(1)"
        #expect(throws: PeekFileError.unknownField("script")) { try PeekFileCodec.decode(try data(object)) }
        var nested = try json(Self.sample())
        var sessions = try #require(nested["sessions"] as? [[String: Any]])
        sessions[0]["url"] = "https://example.com"
        nested["sessions"] = sessions
        #expect(throws: PeekFileError.unknownField("url")) { try PeekFileCodec.decode(try data(nested)) }
    }

    @Test func rejectsBadValues() throws {
        var file = Self.sample()
        file.event.timeZone = "Mars/Olympus"
        #expect(throws: PeekFileError.self) { try PeekFileCodec.decode(PeekFileCodec.encode(file)) }
        file = Self.sample()
        file.sessions[0].end = file.sessions[0].start.addingTimeInterval(-60)
        #expect(throws: PeekFileError.self) { try PeekFileCodec.decode(PeekFileCodec.encode(file)) }
        file = Self.sample()
        file.sessions[0].start = Self.start.addingTimeInterval(10 * 86_400)
        file.sessions[0].end = nil
        #expect(throws: PeekFileError.self) { try PeekFileCodec.decode(PeekFileCodec.encode(file)) }
        file = Self.sample()
        file.sessions[1].id = file.sessions[0].id
        #expect(throws: PeekFileError.self) { try PeekFileCodec.decode(PeekFileCodec.encode(file)) }
    }

    @Test func smallProgramsFitInAQRLink() throws {
        let file = Self.sample(sessions: 5)
        let link = try PeekFileCodec.qrLink(for: file)
        #expect(link.hasPrefix("peek://import?d="))
        #expect(try PeekFileCodec.decode(link: #require(URL(string: link))) == file)
    }

    @Test func largeProgramsSayTheyDoNotFit() {
        #expect(throws: PeekFileError.tooLargeForQR) { try PeekFileCodec.qrLink(for: Self.sample(sessions: 200)) }
    }

    @Test func rejectsTamperedLinks() {
        #expect(throws: PeekFileError.malformed) { try PeekFileCodec.decode(link: URL(string: "peek://import?d=AAAA")!) }
        #expect(throws: PeekFileError.malformed) { try PeekFileCodec.decode(link: URL(string: "https://import?d=AAAA")!) }
    }
}
