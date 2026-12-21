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

    @Test func sideBySideColumnsAreReadOneAfterTheOther() {
        let rows = LineGrouper.rows(from: [
            piece("08:30 Check-in", x: 0.08, y: 0.80), piece("12:30 Lunch", x: 0.54, y: 0.80),
            piece("09:00 Keynote", x: 0.08, y: 0.70), piece("13:30 Panel", x: 0.54, y: 0.70),
        ])
        #expect(rows.map(\.text) == ["08:30 Check-in", "09:00 Keynote", "12:30 Lunch", "13:30 Panel"])
    }

    @Test func roomGridBecomesOneLinePerSession() {
        let rows = LineGrouper.rows(from: [
            piece("Time", x: 0.1, y: 0.80), piece("Hall A", x: 0.33, y: 0.80), piece("Hall B", x: 0.64, y: 0.80),
            piece("10:00", x: 0.1, y: 0.70), piece("Voice", x: 0.33, y: 0.70), piece("Data", x: 0.64, y: 0.70),
            piece("11:00", x: 0.1, y: 0.60), piece("Forms —", x: 0.33, y: 0.60),
            piece("12:00", x: 0.1, y: 0.50), piece("Lunch", x: 0.55, y: 0.50),
        ])
        #expect(rows.map(\.text) == ["Time  |  Hall A  |  Hall B", "10:00  |  Voice  |  Hall A", "10:00  |  Data  |  Hall B",
                                     "11:00  |  Forms  |  Hall A", "12:00  |  Lunch"])
    }

    @Test func fieldTableIsLeftAsIs() {
        let rows = LineGrouper.rows(from: [
            piece("Time", x: 0.1, y: 0.80), piece("Session", x: 0.3, y: 0.80), piece("Room", x: 0.6, y: 0.80),
            piece("09:00", x: 0.1, y: 0.70), piece("Opening", x: 0.3, y: 0.70), piece("Auditorium", x: 0.6, y: 0.70),
        ])
        #expect(rows.map(\.text) == ["Time  |  Session  |  Room", "09:00  |  Opening  |  Auditorium"])
    }

    @Test func roomPrintedUnderTheTitleJoinsItsSession() {
        let rows = LineGrouper.rows(from: [
            piece("09:30  Registration", x: 0.07, y: 0.80), piece("Lobby", x: 0.24, y: 0.765),
            piece("Wednesday 11 November", x: 0.05, y: 0.70),
        ])
        #expect(rows.map(\.text) == ["09:30  Registration  |  Lobby", "Wednesday 11 November"])
    }

    @Test func nothingJoinsALineThatIsOnlyATime() {
        let rows = LineGrouper.rows(from: [piece("9:41", x: 0.05, y: 0.96), piece("example.com/schedule", x: 0.1, y: 0.93)])
        #expect(rows.map(\.text) == ["9:41", "example.com/schedule"])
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
