import Foundation
import PDFKit
import UIKit

/// Reads text from PDFs: embedded text first, Vision OCR for scanned pages.
protocol PDFTextServicing: Sendable {
    func lines(fromPDF data: Data, startingIndex: Int) async throws -> [TextLine]
}

struct PDFTextService: PDFTextServicing {
    var ocr: any OCRServicing
    /// A page with fewer characters than this is treated as scanned and sent to OCR.
    static let scannedPageThreshold = 20

    func lines(fromPDF data: Data, startingIndex: Int = 0) async throws -> [TextLine] {
        guard data.count <= ImportLimits.maxFileBytes else { throw ImportError.tooLarge }
        guard let document = PDFDocument(data: data) else { throw ImportError.unreadable }
        guard !document.isLocked else { throw ImportError.unreadable }
        guard document.pageCount <= ImportLimits.maxPDFPages else { throw ImportError.tooManyPages(document.pageCount) }

        var result: [TextLine] = []
        for pageIndex in 0..<document.pageCount {
            guard let page = document.page(at: pageIndex) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let text = page.string ?? ""
            let rows: [LineGrouper.Row]
            if text.trimmingCharacters(in: .whitespacesAndNewlines).count < Self.scannedPageThreshold {
                let image = page.thumbnail(of: CGSize(width: bounds.width * 2, height: bounds.height * 2), for: .mediaBox)
                guard let cgImage = image.cgImage else { continue }
                rows = try await ocr.recognize(cgImage, orientation: .up)
            } else {
                rows = Self.textRows(page: page, bounds: bounds)
            }
            for row in rows {
                result.append(TextLine(index: startingIndex + result.count, text: row.text, page: pageIndex + 1,
                                       confidence: row.confidence, box: row.box))
            }
        }
        return result
    }

    /// Embedded text, one selection per printed line, regrouped into rows so table columns stay together.
    private static func textRows(page: PDFPage, bounds: CGRect) -> [LineGrouper.Row] {
        guard let selection = page.selection(for: bounds), bounds.width > 0, bounds.height > 0 else { return [] }
        let pieces = selection.selectionsByLine().compactMap { line -> TextPiece? in
            guard let string = line.string?.trimmingCharacters(in: .whitespacesAndNewlines), !string.isEmpty else { return nil }
            let rect = line.bounds(for: page)
            return TextPiece(text: string,
                             box: LineBox(x: (rect.minX - bounds.minX) / bounds.width,
                                          y: (rect.minY - bounds.minY) / bounds.height,
                                          width: rect.width / bounds.width,
                                          height: rect.height / bounds.height),
                             confidence: 1)
        }
        return LineGrouper.rows(from: pieces)
    }
}
