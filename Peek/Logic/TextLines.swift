import Foundation

nonisolated enum TextLines {
    /// Splits plain text into numbered lines (page 1, full confidence). Blank lines are dropped.
    static func from(plainText: String, page: Int = 1) -> [TextLine] {
        plainText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .enumerated()
            .map { TextLine(index: $0.offset, text: $0.element, page: page, confidence: 1, box: nil) }
    }
}
