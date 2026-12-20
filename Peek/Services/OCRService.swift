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
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        let wanted = [Locale.Language(identifier: "en-US"), Locale.Language(identifier: "ar")]
        let supported = request.supportedRecognitionLanguages
        let languages = wanted.filter { language in
            supported.contains { $0.languageCode == language.languageCode }
        }
        if !languages.isEmpty { request.recognitionLanguages = languages }

        let observations = try await request.perform(on: image, orientation: orientation)
        let pieces = observations.compactMap { observation -> TextPiece? in
            guard let best = observation.topCandidates(1).first else { return nil }
            let xs = [observation.topLeft.x, observation.topRight.x, observation.bottomLeft.x, observation.bottomRight.x]
            let ys = [observation.topLeft.y, observation.topRight.y, observation.bottomLeft.y, observation.bottomRight.y]
            let minX = Double(xs.min() ?? 0), maxX = Double(xs.max() ?? 0)
            let minY = Double(ys.min() ?? 0), maxY = Double(ys.max() ?? 0)
            return TextPiece(text: best.string,
                             box: LineBox(x: minX, y: minY, width: maxX - minX, height: maxY - minY),
                             confidence: Double(best.confidence))
        }
        return LineGrouper.rows(from: pieces)
    }
}
