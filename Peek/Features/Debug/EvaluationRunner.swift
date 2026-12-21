import Foundation

/// Runs bundled `eval-*` programs through the real import and extraction pipeline and scores them against
/// their hand-written ground truth. Used by the Evaluation screen and by the on-device evaluation test,
/// so both report the same numbers.
struct EvaluationRunner {
    var importer: any ImportServicing
    var extraction: ExtractionPipeline

    /// Every bundled sample program (not the `.truth.json` files), sorted by name.
    static func samples(in bundle: Bundle = .main) -> [URL] {
        (bundle.urls(forResourcesWithExtension: nil, subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("eval-") && !$0.lastPathComponent.hasSuffix(".truth.json") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func run(_ url: URL) async -> EvalResult {
        let name = url.lastPathComponent
        let ext = url.pathExtension.lowercased()
        let truthURL = url.deletingPathExtension().appendingPathExtension("truth.json")
        let truth = (try? Data(contentsOf: truthURL)).flatMap { try? JSONDecoder().decode(GroundTruth.self, from: $0) }
        let clock = ContinuousClock()
        let start = clock.now
        var result = EvalResult(sample: name, input: ext == "txt" ? "text" : (ext == "pdf" ? "pdf" : "image"),
                                sessionsFound: 0, expected: truth?.sessions.count, matched: nil,
                                checkThis: 0, conflicts: 0, rejected: 0, wrongUnflagged: nil,
                                firstTryValid: false, retried: false, seconds: 0)
        do {
            let lines: [TextLine]
            if ext == "txt" {
                lines = TextLines.from(plainText: try String(contentsOf: url, encoding: .utf8))
            } else {
                lines = try await importer.lines(for: importer.input(fromFileAt: url))
            }
            let outcome = try await extraction.run(lines: lines, context: truth?.context)
            result.sessionsFound = outcome.drafts.count
            result.checkThis = outcome.drafts.filter { $0.status == .checkThis }.count
            result.conflicts = outcome.drafts.filter { $0.status == .conflict }.count
            result.rejected = outcome.rejected.count
            result.firstTryValid = outcome.firstTryValid
            result.retried = outcome.retried
            if let truth {
                result.matched = EvalScoring.matchedCount(found: outcome.drafts, expected: truth.sessions)
                result.wrongUnflagged = EvalScoring.wrongUnflaggedCount(found: outcome.drafts, expected: truth.sessions)
            }
        } catch {
            result.error = error.localizedDescription
            if truth != nil { result.matched = 0; result.wrongUnflagged = 0 }
        }
        let elapsed = clock.now - start
        result.seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        return result
    }
}
