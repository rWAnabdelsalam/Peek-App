import Foundation

/// Rebuilds rows from text pieces using their bounding boxes.
///
/// Vision (and some PDFs) return each table column as its own piece, so "10:00", "Opening talk" and
/// "Hall A" arrive separately. Pieces that share most of their height are the same row.
nonisolated enum LineGrouper {
    /// Fraction of the smaller piece's height two pieces must share to be one row.
    static let overlapThreshold = 0.5
    /// Columns are joined with this separator so the model and the user can still see them.
    static let columnSeparator = "  |  "

    struct Row: Equatable, Sendable {
        var text: String
        var box: LineBox
        var confidence: Double
    }

    static func rows(from pieces: [TextPiece]) -> [Row] {
        let sorted = pieces
            .filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
            .sorted { $0.box.midY > $1.box.midY }  // top of the page first
        var groups: [[TextPiece]] = []
        for piece in sorted {
            if let last = groups.indices.last, groups[last].contains(where: { sameRow($0.box, piece.box) }) {
                groups[last].append(piece)
            } else {
                groups.append([piece])
            }
        }
        return groups.map(makeRow)
    }

    static func sameRow(_ a: LineBox, _ b: LineBox) -> Bool {
        let overlap = min(a.maxY, b.maxY) - max(a.y, b.y)
        let smaller = min(a.height, b.height)
        guard smaller > 0 else { return false }
        return overlap / smaller >= overlapThreshold
    }

    private static func makeRow(_ pieces: [TextPiece]) -> Row {
        let arabic = pieces.map(\.text).joined().containsArabicLetters
        // Right-to-left rows read from the right edge.
        let ordered = arabic ? pieces.sorted { $0.box.maxX > $1.box.maxX } : pieces.sorted { $0.box.x < $1.box.x }
        let minX = pieces.map(\.box.x).min() ?? 0
        let minY = pieces.map(\.box.y).min() ?? 0
        let maxX = pieces.map(\.box.maxX).max() ?? 0
        let maxY = pieces.map(\.box.maxY).max() ?? 0
        return Row(
            text: ordered.map { $0.text.trimmingCharacters(in: .whitespaces) }.joined(separator: columnSeparator),
            box: LineBox(x: minX, y: minY, width: maxX - minX, height: maxY - minY),
            confidence: pieces.map(\.confidence).min() ?? 0
        )
    }
}

nonisolated extension String {
    /// True if more than a third of the letters are Arabic script.
    var containsArabicLetters: Bool {
        let letters = unicodeScalars.filter { CharacterSet.letters.contains($0) }
        guard !letters.isEmpty else { return false }
        let arabic = letters.filter { (0x0600...0x06FF).contains($0.value) || (0x0750...0x077F).contains($0.value) }
        return Double(arabic.count) / Double(letters.count) > 0.33
    }
}
