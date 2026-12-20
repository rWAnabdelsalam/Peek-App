import SwiftUI

/// Shows every recognized line with its number, page and confidence. Useful for checking OCR and for debugging.
struct RecognizedLinesView: View {
    let lines: [TextLine]

    var body: some View {
        List(lines) { line in
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: "\(line.index)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 28, alignment: .trailing)
                VStack(alignment: .leading, spacing: 4) {
                    Text(line.text)
                    HStack(spacing: 8) {
                        Text("Page \(line.page)")
                        Text("Confidence \(line.confidence, format: .percent.precision(.fractionLength(0)))")
                        if line.confidence < ConfidencePolicy.checkThreshold {
                            Label("Low", systemImage: "exclamationmark.triangle")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .navigationTitle("Recognized Lines")
    }
}

#Preview {
    NavigationStack { RecognizedLinesView(lines: SampleProgram.lines()) }
}
