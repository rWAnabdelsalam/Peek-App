import Foundation
import UIKit
import UniformTypeIdentifiers

/// What the user picked, before text extraction.
enum ImportInput: Sendable {
    case images([Data])
    case pdf(Data)
    /// A `.peek` file shared by an organiser. Never goes through the model.
    case peekFile(Data)
}

/// Turns picked files and photos into numbered text lines.
protocol ImportServicing: Sendable {
    func input(fromFileAt url: URL) throws -> ImportInput
    func lines(for input: ImportInput) async throws -> [TextLine]
}

struct ImportService: ImportServicing {
    var ocr: any OCRServicing
    var pdf: any PDFTextServicing

    /// Reads a file from Files, the share sheet or "Open in". Security-scoped URLs are handled here.
    func input(fromFileAt url: URL) throws -> ImportInput {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard size <= ImportLimits.maxFileBytes else { throw ImportError.tooLarge }
        let type = UTType(filenameExtension: url.pathExtension)
        guard let data = try? Data(contentsOf: url) else { throw ImportError.unreadable }
        if url.pathExtension.lowercased() == "peek" {
            guard data.count <= ImportLimits.maxPeekFileBytes else { throw ImportError.tooLarge }
            return .peekFile(data)
        }
        if type?.conforms(to: .pdf) == true { return .pdf(data) }
        if type?.conforms(to: .image) == true { return .images([data]) }
        throw ImportError.unsupportedType
    }

    func lines(for input: ImportInput) async throws -> [TextLine] {
        let lines: [TextLine]
        switch input {
        case .pdf(let data):
            lines = try await pdf.lines(fromPDF: data, startingIndex: 0)
        case .images(let images):
            guard images.count <= ImportLimits.maxImages else { throw ImportError.tooManyImages(images.count) }
            var result: [TextLine] = []
            for (photoIndex, data) in images.enumerated() {
                guard data.count <= ImportLimits.maxFileBytes else { throw ImportError.tooLarge }
                guard let image = UIImage(data: data), let cgImage = image.cgImage else { throw ImportError.unreadable }
                let rows = try await ocr.recognize(cgImage, orientation: CGImagePropertyOrientation(image.imageOrientation))
                for row in rows {
                    result.append(TextLine(index: result.count, text: row.text, page: photoIndex + 1,
                                           confidence: row.confidence, box: row.box))
                }
            }
            lines = result
        case .peekFile:
            lines = []
        }
        if case .peekFile = input { return [] }
        guard !lines.isEmpty else { throw ImportError.noText }
        return lines
    }
}

extension CGImagePropertyOrientation {
    init(_ orientation: UIImage.Orientation) {
        switch orientation {
        case .up: self = .up
        case .down: self = .down
        case .left: self = .left
        case .right: self = .right
        case .upMirrored: self = .upMirrored
        case .downMirrored: self = .downMirrored
        case .leftMirrored: self = .leftMirrored
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}
