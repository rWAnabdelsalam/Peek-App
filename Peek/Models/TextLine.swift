import Foundation

/// A box in page-relative coordinates (0...1), origin at the bottom left like Vision and PDFKit.
nonisolated struct LineBox: Codable, Hashable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    var midY: Double { y + height / 2 }
    var maxX: Double { x + width }
    var maxY: Double { y + height }
}

/// One recognized piece of text before rows are rebuilt (Vision returns each table column separately).
nonisolated struct TextPiece: Hashable, Sendable {
    var text: String
    var box: LineBox
    var confidence: Double
}

/// One line of the program as read from the page, kept so every extracted session can point back to it.
nonisolated struct TextLine: Codable, Hashable, Sendable, Identifiable {
    /// Position in the whole program, starting at 0. The model cites these numbers.
    var index: Int
    var text: String
    /// Page or photo number, starting at 1.
    var page: Int
    /// 0...1. PDF text is 1; OCR uses the lowest confidence of the pieces in the line.
    var confidence: Double
    var box: LineBox?

    var id: Int { index }
}
