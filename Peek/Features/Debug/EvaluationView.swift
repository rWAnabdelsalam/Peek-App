import SwiftUI

/// Runs every bundled `eval-*` program through the real import and extraction pipeline and reports counts.
/// Nothing here is filled in by hand: every number comes from a run on this device.
struct EvaluationView: View {
    @Environment(AppServices.self) private var services
    @State private var results: [EvalResult] = []
    @State private var running: String?
    @State private var csvURL: URL?

    private var samples: [URL] { EvaluationRunner.samples() }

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
        LabeledContent("Wrong, not flagged", value: r.wrongUnflagged.map(String.init) ?? "—")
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
        await EvaluationRunner(importer: services.importer, extraction: services.extraction).run(url)
    }
}
