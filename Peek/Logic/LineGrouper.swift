import Foundation

/// Rebuilds rows from text pieces using their bounding boxes.
///
/// Vision (and some PDFs) return each table column as its own piece, so "10:00", "Opening talk" and
/// "Hall A" arrive separately. Pieces that share most of their height are the same row. Then three layout fixes:
/// side-by-side page columns are read one at a time, room grids become one line per session with the room from
/// the header, and a room or speaker printed under a session's title is joined to that session's line.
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
        let cleaned = pieces.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
        // Page columns (morning | afternoon, day 1 | day 2) are read one after the other, not across.
        return pageColumns(cleaned).flatMap { column in
            let groups = groupRows(column)
            return mergeContinuations(expandRoomGrid(groups).map(makeRow))
        }
    }

    // MARK: Rows

    private static func groupRows(_ pieces: [TextPiece]) -> [[TextPiece]] {
        let sorted = pieces.sorted { $0.box.midY > $1.box.midY }  // top of the page first
        var groups: [[TextPiece]] = []
        for piece in sorted {
            if let last = groups.indices.last, groups[last].contains(where: { sameRow($0.box, piece.box) }) {
                groups[last].append(piece)
            } else {
                groups.append([piece])
            }
        }
        return groups.map(ordered)
    }

    static func sameRow(_ a: LineBox, _ b: LineBox) -> Bool {
        let overlap = min(a.maxY, b.maxY) - max(a.y, b.y)
        let smaller = min(a.height, b.height)
        guard smaller > 0 else { return false }
        return overlap / smaller >= overlapThreshold
    }

    /// Reading order within a row: right to left for Arabic rows.
    private static func ordered(_ pieces: [TextPiece]) -> [TextPiece] {
        let arabic = pieces.map(\.text).joined().containsArabicLetters
        return arabic ? pieces.sorted { $0.box.maxX > $1.box.maxX } : pieces.sorted { $0.box.x < $1.box.x }
    }

    static func startsWithTime(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        return TimeParser.findTimes(in: trimmed).first?.range.lowerBound == 0
    }

    // MARK: Page columns

    /// Minimum gap, as a fraction of the page width, between the left edges of two columns of times.
    static let columnGap = 0.2

    /// Splits the page into side-by-side columns when times start at two or more distinct left edges,
    /// each used by at least two pieces. Otherwise returns the page as one column.
    static func pageColumns(_ pieces: [TextPiece]) -> [[TextPiece]] {
        let starts = pieces.filter { startsWithTime($0.text) }.map(\.box.x).sorted()
        guard starts.count >= 4, !pieces.map(\.text).joined().containsArabicLetters else { return [pieces] }
        var clusters: [[Double]] = [[starts[0]]]
        for x in starts.dropFirst() {
            if let last = clusters.last?.last, x - last > columnGap { clusters.append([x]) } else { clusters[clusters.count - 1].append(x) }
        }
        let columns = clusters.filter { $0.count >= 2 }
        guard columns.count >= 2 else { return [pieces] }
        // A piece belongs to the right-most column whose times start at or left of it (with a little slack).
        let edges = columns.dropFirst().compactMap { $0.min() }.map { $0 - 0.02 }
        var result = Array(repeating: [TextPiece](), count: edges.count + 1)
        for piece in pieces {
            let index = edges.lastIndex { piece.box.x >= $0 }.map { $0 + 1 } ?? 0
            result[index].append(piece)
        }
        return result.filter { !$0.isEmpty }
    }

    // MARK: Room grids

    /// Header words that name a field, not a room: a table with these columns is already one session per row.
    private static let fieldWords: Set<String> = ["time", "session", "sessions", "title", "talk", "talks", "topic", "room", "rooms",
                                                  "location", "venue", "where", "speaker", "speakers", "who", "what", "track",
                                                  "host", "hosts", "description", "duration", "end", "start", "type", "day", "date"]

    /// A grid with rooms as column headers ("Time | Hall A | Hall B") becomes one row per session,
    /// with the room from the header added to it: "10:00 | Designing for voice | Hall A".
    /// A cell that spans the columns (a lunch break) gets no room. Empty "—" cells are skipped.
    static func expandRoomGrid(_ rows: [[TextPiece]]) -> [[TextPiece]] {
        var result: [[TextPiece]] = []
        var header: [TextPiece]?
        for row in rows {
            let timed = row.first.map { startsWithTime($0.text) } ?? false
            if !timed {
                let labels = Array(row.dropFirst())
                let isHeader = row.count >= 3 && labels.allSatisfy { !fieldWords.contains(normalizedLabel($0.text)) }
                    && row.allSatisfy { !startsWithTime($0.text) }
                header = isHeader ? labels : nil
                result.append(row)
                continue
            }
            guard let labels = header, let time = row.first, row.count >= 2 else { result.append(row); continue }
            let cells = row.dropFirst().compactMap(withoutPlaceholder)
            if cells.count == 1, let cell = cells.first, nearest(cell, labels).distance > 0.05 {
                result.append([time, cell])   // spans the columns
                continue
            }
            for cell in cells {
                let match = nearest(cell, labels)
                var label = match.label
                label.box = LineBox(x: cell.box.maxX + 0.001, y: cell.box.y, width: label.box.width, height: label.box.height)
                result.append(match.distance <= 0.08 ? [time, cell, label] : [time, cell])
            }
        }
        return result
    }

    private static func normalizedLabel(_ text: String) -> String {
        text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    /// Drops a cell that is only a dash, and a dash left at the end of a cell that ran into an empty neighbour.
    private static func withoutPlaceholder(_ piece: TextPiece) -> TextPiece? {
        var text = piece.text.trimmingCharacters(in: .whitespaces)
        let dashes = CharacterSet(charactersIn: "-–—")
        if text.unicodeScalars.allSatisfy({ dashes.contains($0) || $0 == " " }) { return nil }
        while let last = text.unicodeScalars.last, dashes.contains(last) || last == " " { text.removeLast() }
        var copy = piece
        copy.text = text
        return copy
    }

    private static func nearest(_ cell: TextPiece, _ labels: [TextPiece]) -> (label: TextPiece, distance: Double) {
        let best = labels.min { abs($0.box.x - cell.box.x) < abs($1.box.x - cell.box.x) } ?? cell
        return (best, abs(best.box.x - cell.box.x))
    }

    // MARK: Lines under a session

    /// A short, indented line right under a line that starts with a time (the room or speaker printed below
    /// the title) is joined to it, so the session's line holds everything printed for it.
    static func mergeContinuations(_ rows: [Row]) -> [Row] {
        var result: [Row] = []
        var anchorX: Double?
        for row in rows {
            if let last = result.last, let x = anchorX, !startsWithTime(row.text), !row.text.containsArabicLetters,
               row.text.count <= 60, row.box.x > x + 0.01,
               last.box.y - row.box.maxY < max(last.box.height, row.box.height) * 1.5 {
                var merged = last
                merged.text += columnSeparator + row.text.trimmingCharacters(in: .whitespaces)
                let minY = min(last.box.y, row.box.y), maxY = max(last.box.maxY, row.box.maxY)
                let minX = min(last.box.x, row.box.x), maxX = max(last.box.maxX, row.box.maxX)
                merged.box = LineBox(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
                merged.confidence = min(last.confidence, row.confidence)
                result[result.count - 1] = merged
                continue
            }
            result.append(row)
            // A line that is only a time (a status-bar clock) is not a session, so nothing joins it.
            let hasWords = row.text.unicodeScalars.contains { CharacterSet.letters.contains($0) }
            anchorX = startsWithTime(row.text) && hasWords ? row.box.x : nil
        }
        return result
    }

    private static func makeRow(_ pieces: [TextPiece]) -> Row {
        let minX = pieces.map(\.box.x).min() ?? 0
        let minY = pieces.map(\.box.y).min() ?? 0
        let maxX = pieces.map(\.box.maxX).max() ?? 0
        let maxY = pieces.map(\.box.maxY).max() ?? 0
        return Row(
            text: pieces.map { $0.text.trimmingCharacters(in: .whitespaces) }.joined(separator: columnSeparator),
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
