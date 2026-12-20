import Foundation

/// Spots program lines that talk to an AI instead of describing the event.
///
/// The model is told to ignore instructions in the program, but Swift doesn't rely on that:
/// a session that cites such a line is rejected. A fake session printed as a normal program line
/// can't be told apart from a real one, and is treated like anything else the organiser printed.
nonisolated enum InjectionGuard {
    private static let phrases = [
        "ignore previous", "ignore all previous", "ignore the above", "disregard previous", "disregard the above",
        "previous instructions", "system prompt", "you are an ai", "you are a language model", "as an ai",
        "new instructions", "do not follow", "assistant:", "instructions:",
        "تجاهل التعليمات", "تجاهل ما سبق", "التعليمات السابقه", "انت نموذج",
    ]

    static func isSuspicious(_ text: String) -> Bool {
        let lowered = TimeParser.normalizeDigits(text).lowercased()
            .replacingOccurrences(of: "ة", with: "ه").replacingOccurrences(of: "أ", with: "ا")
        return phrases.contains { lowered.contains($0) }
    }
}
