#if DEBUG
import SwiftUI

/// Recent Ask Peek questions and the tool calls behind each answer. Debug builds only.
struct ToolCallLogView: View {
    var body: some View {
        List {
            if ToolCallHistory.recent.isEmpty {
                Text("Ask Peek a question on the Now tab, then come back.").foregroundStyle(.secondary)
            }
            ForEach(Array(ToolCallHistory.recent.enumerated()), id: \.offset) { _, entry in
                Section(entry.question) {
                    if entry.records.isEmpty {
                        Text("No tool calls: the answer wasn't shown.").foregroundStyle(.secondary)
                    }
                    ForEach(entry.records, id: \.self) { record in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(record.tool).font(.headline.monospaced())
                            Text(record.arguments).font(.caption.monospaced())
                            Text("\(record.sessionIDs.count) sessions returned").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Tool Calls")
    }
}
#endif
