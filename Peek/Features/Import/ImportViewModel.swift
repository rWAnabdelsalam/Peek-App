import Foundation
import Observation

/// Drives one import: read the input, get text lines, extract with the on-device model, then review.
@Observable
final class ImportViewModel {
    enum Phase {
        case idle
        case reading
        case extracting
        case review(ReviewViewModel)
        /// The model can't run. The user can still add sessions by hand.
        case unavailable(ModelStatus, [TextLine])
        case failed(String, [TextLine])
    }

    private(set) var phase: Phase = .idle
    private let services: AppServices

    init(services: AppServices) { self.services = services }

    func importFile(at url: URL) async {
        do {
            await run(try services.importer.input(fromFileAt: url))
        } catch {
            phase = .failed(error.localizedDescription, [])
        }
    }

    func run(_ input: ImportInput) async {
        phase = .reading
        do {
            let lines = try await services.importer.lines(for: input)
            await extract(lines)
        } catch {
            phase = .failed(error.localizedDescription, [])
        }
    }

    func useSample() async { await extract(SampleProgram.lines()) }

    func extract(_ lines: [TextLine]) async {
        let status = services.availability.status()
        guard status == .available else {
            phase = .unavailable(status, lines)
            return
        }
        phase = .extracting
        do {
            let outcome = try await services.extraction.run(lines: lines)
            phase = .review(ReviewViewModel(lines: lines, outcome: outcome))
        } catch {
            phase = .failed(error.localizedDescription, lines)
        }
    }

    /// Skips the model: an empty review where the user adds sessions.
    func addByHand(_ lines: [TextLine]) {
        let review = ReviewViewModel(lines: lines, outcome: nil)
        phase = .review(review)
    }

    func reset() { phase = .idle }
}
