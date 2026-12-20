import Foundation
import Observation
import SwiftData
import UniformTypeIdentifiers

/// All services, created once and shared through the SwiftUI environment.
/// Previews and UI tests use fakes so nothing depends on the real model.
@Observable
final class AppServices {
    let availability: any ModelAvailabilityChecking
    let importer: any ImportServicing
    let extraction: ExtractionPipeline
    /// A `.peek` file, PDF, image or `peek://` link opened from another app, waiting to be imported.
    var openedURL: URL?

    init(availability: any ModelAvailabilityChecking, importer: any ImportServicing, extractor: any ProgramExtracting) {
        self.availability = availability
        self.importer = importer
        self.extraction = ExtractionPipeline(extractor: extractor, availability: availability)
    }

    /// Called after any change to stored schedules. Milestone 6 adds the widget, notifications and Live Activity.
    func scheduleChanged(_ context: ModelContext) {}

    func toggleStar(_ session: Session, context: ModelContext) {
        scheduleService(context).toggleStar(session)
    }

    func scheduleService(_ context: ModelContext) -> ScheduleService {
        ScheduleService(context: context, onChange: { [weak self] in self?.scheduleChanged($0) })
    }

    /// True when launched by UI tests (`-uiTesting`).
    static var isUITesting: Bool { ProcessInfo.processInfo.arguments.contains("-uiTesting") }

    static func live() -> AppServices {
        let ocr = OCRService()
        return AppServices(
            availability: isUITesting ? FakeModelAvailability() : ModelAvailabilityService(),
            importer: ImportService(ocr: ocr, pdf: PDFTextService(ocr: ocr)),
            // UI tests never call the real model: the fake reads the bundled sample's simple format.
            extractor: isUITesting ? FakeExtractor() : FoundationModelsExtractor()
        )
    }

    static func preview() -> AppServices { live() }
}

nonisolated extension UTType {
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
