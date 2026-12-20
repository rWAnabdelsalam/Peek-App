import Foundation
import Observation
import UniformTypeIdentifiers

/// All services, created once and shared through the SwiftUI environment.
/// Previews and UI tests use fakes so nothing depends on the real model.
@Observable
final class AppServices {
    let availability: any ModelAvailabilityChecking
    let importer: any ImportServicing

    init(availability: any ModelAvailabilityChecking, importer: any ImportServicing) {
        self.availability = availability
        self.importer = importer
    }

    /// True when launched by UI tests (`-uiTesting`).
    static var isUITesting: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }

    static func live() -> AppServices {
        let ocr = OCRService()
        return AppServices(
            availability: isUITesting ? FakeModelAvailability() : ModelAvailabilityService(),
            importer: ImportService(ocr: ocr, pdf: PDFTextService(ocr: ocr))
        )
    }

    static func preview() -> AppServices { live() }
}

extension UTType {
    /// The `.peek` program type. Its identifier follows the app's bundle ID, so it changes with `PEEK_BUNDLE_PREFIX`.
    static var peekProgram: UTType {
        UTType(exportedAs: (Bundle.main.bundleIdentifier ?? "peek") + ".program", conformingTo: .json)
    }
}

/// The bundled sample program, as lines. Used by "Try the sample" and by UI tests.
enum SampleProgram {
    static func lines() -> [TextLine] {
        guard let url = Bundle.main.url(forResource: "SampleProgram", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return TextLines.from(plainText: text)
    }
}
