import Foundation
import Observation

/// Drives one import: read the input, get text lines, then hand over to extraction.
@Observable
final class ImportViewModel {
    enum Phase: Equatable {
        case idle
        case reading
        case read([TextLine])
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private let services: AppServices

    init(services: AppServices) { self.services = services }

    func importFile(at url: URL) async {
        do {
            await run(try services.importer.input(fromFileAt: url))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func run(_ input: ImportInput) async {
        phase = .reading
        do {
            phase = .read(try await services.importer.lines(for: input))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func useSample() { phase = .read(SampleProgram.lines()) }

    func reset() { phase = .idle }
}
