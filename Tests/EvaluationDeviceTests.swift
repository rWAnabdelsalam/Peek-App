import Foundation
import FoundationModels
import Testing
@testable import Peek

/// The evaluation, run on a real iPhone with Apple Intelligence: every bundled `eval-*` program goes through
/// the real OCR, PDF reading and on-device model, and is scored against its ground truth. Skipped unless
/// `PEEK_EVAL=1` (pass it to xcodebuild as `TEST_RUNNER_PEEK_EVAL=1`). It records numbers; it doesn't judge them.
/// The CSV is attached to the test result and printed between `PEEK_EVAL_CSV_BEGIN` and `PEEK_EVAL_CSV_END`.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PEEK_EVAL"] == "1" && SystemLanguageModel.default.isAvailable),
       .timeLimit(.minutes(40)))
struct EvaluationDeviceTests {
    @Test func runAllSamples() async throws {
        let ocr = OCRService()
        let runner = EvaluationRunner(
            importer: ImportService(ocr: ocr, pdf: PDFTextService(ocr: ocr)),
            extraction: ExtractionPipeline(extractor: FoundationModelsExtractor(), availability: ModelAvailabilityService())
        )
        let samples = EvaluationRunner.samples()
        try #require(!samples.isEmpty)
        var results: [EvalResult] = []
        for url in samples {
            let result = await runner.run(url)
            print("PEEK_EVAL_ROW \(result.sample): \(result.matched ?? -1)/\(result.expected ?? -1) in \(result.seconds)s \(result.error ?? "")")
            results.append(result)
        }
        let csv = CSV.evaluation(results)
        print("PEEK_EVAL_CSV_BEGIN\n\(csv)PEEK_EVAL_CSV_END")
        Attachment.record(Data(csv.utf8), named: "peek-evaluation.csv")
        #expect(results.count == samples.count)
    }
}
