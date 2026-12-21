import CoreGraphics
import Foundation
import ImageIO
import Vision

/// Recognizes text in an image and returns rows rebuilt from bounding boxes.
protocol OCRServicing: Sendable {
    func recognize(_ image: CGImage, orientation: CGImagePropertyOrientation) async throws -> [LineGrouper.Row]
}

/// Vision text recognition in accurate mode, with English and Arabic when this iPhone supports them.
struct OCRService: OCRServicing {
    func recognize(_ image: CGImage, orientation: CGImagePropertyOrientation) async throws -> [LineGrouper.Row] {
        // English first gives full confidence on Latin text, but reads Arabic as Latin junk. Arabic first reads
        // Arabic well but lowers confidence on English. So: Arabic first, and if no Arabic is found, read again
        // English first. (Checked on an iPhone 17, iOS 27.2.1.)
        let arabicFirst = try await pieces(image, orientation: orientation, languageCodes: ["ar", "en"])
        if arabicFirst.map(\.text).joined().containsArabicLetters { return LineGrouper.rows(from: arabicFirst) }
        return LineGrouper.rows(from: try await pieces(image, orientation: orientation, languageCodes: ["en", "ar"]))
    }

    private func pieces(_ image: CGImage, orientation: CGImagePropertyOrientation, languageCodes: [String]) async throws -> [TextPiece] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        // Vision's own identifiers ("ar-SA"): plain "ar" is not recognized and Arabic comes out as junk.
        let supported = request.supportedRecognitionLanguages
        let languages = languageCodes.compactMap { code in supported.first { $0.languageCode == Locale.LanguageCode(code) } }
        if !languages.isEmpty { request.recognitionLanguages = languages }

        let observations = try await request.perform(on: image, orientation: orientation)
        return observations.compactMap { observation -> TextPiece? in
            guard let best = observation.topCandidates(1).first else { return nil }
            let xs = [observation.topLeft.x, observation.topRight.x, observation.bottomLeft.x, observation.bottomRight.x]
            let ys = [observation.topLeft.y, observation.topRight.y, observation.bottomLeft.y, observation.bottomRight.y]
            let minX = Double(xs.min() ?? 0), maxX = Double(xs.max() ?? 0)
            let minY = Double(ys.min() ?? 0), maxY = Double(ys.max() ?? 0)
            return TextPiece(text: best.string,
                             box: LineBox(x: minX, y: minY, width: maxX - minX, height: maxY - minY),
                             confidence: Double(best.confidence))
        }
    }
}
