import Foundation
import FoundationModels

/// One session as the on-device model read it. Everything is "as printed": Swift parses and checks it later.
@Generable(description: "One session copied from the event program exactly as printed")
nonisolated struct ExtractedSession {
    @Guide(description: "The session title, copied exactly as printed")
    var title: String
    @Guide(description: "The day as printed near the session, such as 'Day 2' or 'Tuesday 12 March'. Leave empty if none is printed.")
    var day: String?
    @Guide(description: "The start time exactly as printed, such as '09:30' or '2 PM'")
    var startTime: String
    @Guide(description: "The end time exactly as printed. Leave empty if none is printed.")
    var endTime: String?
    @Guide(description: "Every room or place printed for this session. Keep all of them if more than one is printed. Empty if none.")
    var rooms: [String]
    @Guide(description: "Speaker names exactly as printed. Empty if none.")
    var speakers: [String]
    @Guide(description: "The track or category if printed")
    var track: String?
    @Guide(description: "The bracketed numbers of the program lines this session comes from")
    var sourceLineIndices: [Int]
}

/// What the model returns for one chunk of the program.
@Generable(description: "The sessions in a piece of an event program")
nonisolated struct ExtractedProgram {
    @Guide(description: "The event's name if printed")
    var eventName: String?
    @Guide(description: "Event dates exactly as printed, if any")
    var dates: [String]
    @Guide(description: "Every session printed in these lines")
    var sessions: [ExtractedSession]
}

nonisolated extension ExtractedSession {
    var raw: RawSession {
        RawSession(title: title, day: day, startTime: startTime, endTime: endTime, rooms: rooms,
                   speakers: speakers, track: track, sourceLineIndices: sourceLineIndices)
    }
}
