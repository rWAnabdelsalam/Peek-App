import SwiftUI

/// Runs every bundled `eval-*` program through the real import and extraction pipeline and reports counts.
/// Nothing here is filled in by hand: every number comes from a run on this device.
struct EvaluationView: View {
    @Environment(AppServices.self) private var services
    @State private var results: [EvalResult] = []
    @State private var running: String?
    @State private var csvURL: URL?

    private var samples: [URL] {
        (Bundle.main.urls(forResourcesWithExtension: nil, subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("eval-") && !$0.lastPathComponent.hasSuffix(".truth.json") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    var body: some View {
        List {
            Section {
                Button(running == nil ? "Run All Samples" : "Running…") { Task { await runAll() } }
                    .disabled(running != nil || samples.isEmpty)
                if let csvURL { ShareLink("Export CSV", item: csvURL) }
            } footer: {
                Text("\(samples.count) samples. Run on an iPhone with Apple Intelligence. Matches count title, day, start and room against the sample's ground truth.")
            }
            if let running {
                Section { Label(running, systemImage: "hourglass") }
            }
            ForEach(results) { result in
                Section(result.sample) { row(result) }
            }
        }
        .navigationTitle("Evaluation")
    }

    @ViewBuilder private func row(_ r: EvalResult) -> some View {
        if let error = r.error {
            Text(verbatim: error).foregroundStyle(.red)
        }
        LabeledContent("Sessions found", value: "\(r.sessionsFound)")
        LabeledContent("Matched ground truth", value: r.matched.map { "\($0) / \(r.expected ?? 0)" } ?? "—")
        LabeledContent("Check this", value: "\(r.checkThis)")
        LabeledContent("Conflicts", value: "\(r.conflicts)")
        LabeledContent("Rejected by Swift", value: "\(r.rejected)")
        LabeledContent("Valid on first try", value: r.firstTryValid ? "Yes" : "No")
        LabeledContent("Seconds", value: r.seconds.formatted(.number.precision(.fractionLength(1))))
    }

    private func runAll() async {
        results = []
        csvURL = nil
        for url in samples {
            running = url.lastPathComponent
            results.append(await run(url))
        }
        running = nil
        csvURL = EvaluationStore.csvFile(named: "peek-evaluation.csv", contents: CSV.evaluation(results))
    }

    private func run(_ url: URL) async -> EvalResult {
        let name = url.lastPathComponent
        let truthURL = url.deletingPathExtension().appendingPathExtension("truth.json")
        let truth = (try? Data(contentsOf: truthURL)).flatMap { try? JSONDecoder().decode(GroundTruth.self, from: $0) }
        let clock = ContinuousClock()
        let start = clock.now
        var result = EvalResult(sample: name, sessionsFound: 0, expected: truth?.sessions.count, matched: nil,
                                checkThis: 0, conflicts: 0, rejected: 0, firstTryValid: false, retried: false, seconds: 0)
        do {
            let lines: [TextLine]
            if url.pathExtension.lowercased() == "txt" {
                lines = TextLines.from(plainText: try String(contentsOf: url, encoding: .utf8))
            } else {
                lines = try await services.importer.lines(for: services.importer.input(fromFileAt: url))
            }
            let outcome = try await services.extraction.run(lines: lines, context: truth?.context)
            result.sessionsFound = outcome.drafts.count
            result.checkThis = outcome.drafts.filter { $0.status == .checkThis }.count
            result.conflicts = outcome.drafts.filter { $0.status == .conflict }.count
            result.rejected = outcome.rejected.count
            result.firstTryValid = outcome.firstTryValid
            result.retried = outcome.retried
            if let truth { result.matched = EvalScoring.matchedCount(found: outcome.drafts, expected: truth.sessions) }
        } catch {
            result.error = error.localizedDescription
            if truth != nil { result.matched = 0 }
        }
        let elapsed = clock.now - start
        result.seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        return result
    }
}
