import Foundation
import Testing
import UIKit
@testable import Peek

struct LineGrouperTests {
    private func piece(_ text: String, x: Double, y: Double, confidence: Double = 0.9) -> TextPiece {
        TextPiece(text: text, box: LineBox(x: x, y: y, width: 0.2, height: 0.03), confidence: confidence)
    }

    @Test func columnsOnOneRowAreJoinedLeftToRight() {
        let rows = LineGrouper.rows(from: [
            piece("Hall A", x: 0.7, y: 0.80),
            piece("10:00", x: 0.05, y: 0.801),
            piece("Opening talk", x: 0.3, y: 0.799, confidence: 0.4),
            piece("11:00", x: 0.05, y: 0.70),
        ])
        #expect(rows.count == 2)
        #expect(rows[0].text == "10:00  |  Opening talk  |  Hall A")
        #expect(rows[0].confidence == 0.4)
        #expect(rows[1].text == "11:00")
    }

    @Test func arabicRowsReadFromTheRight() {
        let rows = LineGrouper.rows(from: [
            piece("القاعة أ", x: 0.05, y: 0.5),
            piece("الافتتاح", x: 0.7, y: 0.5),
        ])
        #expect(rows.first?.text == "الافتتاح  |  القاعة أ")
    }

    @Test func plainTextBecomesNumberedLines() {
        let lines = TextLines.from(plainText: "Day 1\n\n  09:00 Talk  \n")
        #expect(lines.map(\.text) == ["Day 1", "09:00 Talk"])
        #expect(lines.map(\.index) == [0, 1])
    }

    @Test func sampleProgramIsBundled() {
        #expect(SampleProgram.lines().count > 10)
    }
}

/// Runs the real Vision and PDFKit code on documents drawn in the test.
struct RealExtractionTests {
    @Test func pdfColumnsAreRegroupedIntoRows() async throws {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
        let data = renderer.pdfData { context in
            context.beginPage()
            let font = [NSAttributedString.Key.font: UIFont.systemFont(ofSize: 18)]
            ("10:00" as NSString).draw(at: CGPoint(x: 40, y: 100), withAttributes: font)
            ("Opening keynote" as NSString).draw(at: CGPoint(x: 200, y: 100), withAttributes: font)
            ("Main Hall" as NSString).draw(at: CGPoint(x: 450, y: 100), withAttributes: font)
            ("11:00" as NSString).draw(at: CGPoint(x: 40, y: 160), withAttributes: font)
            ("Type on small screens" as NSString).draw(at: CGPoint(x: 200, y: 160), withAttributes: font)
        }
        let lines = try await PDFTextService(ocr: OCRService()).lines(fromPDF: data, startingIndex: 0)
        #expect(lines.first?.text.contains("10:00") == true)
        #expect(lines.first?.text.contains("Main Hall") == true)
        #expect(lines.count == 2)
    }

    @Test func ocrReadsADrawnImage() async throws {
        let size = CGSize(width: 900, height: 300)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let font = [NSAttributedString.Key.font: UIFont.boldSystemFont(ofSize: 44)]
            ("09:30" as NSString).draw(at: CGPoint(x: 30, y: 100), withAttributes: font)
            ("Workshop" as NSString).draw(at: CGPoint(x: 330, y: 100), withAttributes: font)
            ("Studio 2" as NSString).draw(at: CGPoint(x: 650, y: 100), withAttributes: font)
        }
        let cgImage = try #require(image.cgImage)
        let rows = try await OCRService().recognize(cgImage, orientation: .up)
        let text = rows.map(\.text).joined(separator: " ")
        #expect(text.contains("Workshop"))
        #expect(rows.count == 1)
    }

    @Test func oversizedPDFIsRefused() async {
        let data = Data(count: ImportLimits.maxFileBytes + 1)
        await #expect(throws: ImportError.tooLarge) {
            try await PDFTextService(ocr: OCRService()).lines(fromPDF: data, startingIndex: 0)
        }
    }
}
