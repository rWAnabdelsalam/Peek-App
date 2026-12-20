import SwiftUI

/// Edits one session. Conflicts are picked from what the program printed; the original text is always visible.
struct DraftEditorView: View {
    @Binding var draft: SessionDraft
    let dayCount: Int
    let dayLabel: (Int?) -> String
    var onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            if !draft.issues.isEmpty {
                Section("Why Peek is asking") {
                    ForEach(draft.issues, id: \.self) { issue in
                        Label(issue.explanation, systemImage: issue.isConflict ? "arrow.triangle.branch" : "exclamationmark.magnifyingglass")
                    }
                }
            }
            Section("Original text") {
                Text(draft.sourceText)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
            }
            Section("Session") {
                TextField("Title", text: $draft.title, axis: .vertical)
                Picker("Day", selection: dayBinding) {
                    ForEach(0..<dayCount, id: \.self) { Text(dayLabel($0)).tag(Optional($0)) }
                }
                if draft.startOptions.count > 1 && draft.issues.contains(.multipleTimes) {
                    choiceRow(title: "Start time", options: draft.startOptions.map { (PeekFormat.minutes($0), $0) }) {
                        draft.chooseStart($0)
                    }
                }
                DatePicker("Starts", selection: minutesBinding(\.startMinutes), displayedComponents: .hourAndMinute)
                    .environment(\.timeZone, .gmt)
                Toggle("Has an end time", isOn: hasEndBinding)
                if draft.endMinutes != nil {
                    DatePicker("Ends", selection: endBinding, displayedComponents: .hourAndMinute)
                        .environment(\.timeZone, .gmt)
                }
            }
            Section("Room") {
                if draft.roomOptions.count > 1 && draft.issues.contains(.multipleRooms) {
                    choiceRow(title: "The program lists", options: draft.roomOptions.map { ($0, $0) }) { draft.chooseRoom($0) }
                }
                TextField("Room", text: Binding(get: { draft.room ?? "" }, set: { draft.room = $0.isEmpty ? nil : $0 }))
            }
            Section {
                Button("Delete Session", role: .destructive, action: onDelete)
            }
        }
        .navigationTitle("Session")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(draft.status == .checkThis ? "Looks Right" : "Done") {
                    if !draft.issues.contains(where: \.isConflict) { draft.isConfirmed = true }
                    dismiss()
                }
                .disabled(draft.title.trimmingCharacters(in: .whitespaces).isEmpty)
                .accessibilityIdentifier("editor.done")
            }
        }
    }

    /// Buttons for each printed option, side by side.
    private func choiceRow<Value>(title: LocalizedStringKey, options: [(String, Value)], choose: @escaping (Value) -> Void) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack {
                ForEach(options.indices, id: \.self) { index in
                    Button(options[index].0) { choose(options[index].1) }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private var dayBinding: Binding<Int?> {
        Binding(get: { draft.dayIndex }, set: { newValue in
            draft.dayIndex = newValue
            draft.issues.removeAll { $0 == .unknownDay || $0 == .outsideEventDates }
        })
    }

    private func minutesBinding(_ keyPath: WritableKeyPath<SessionDraft, Int>) -> Binding<Date> {
        Binding(get: { Date(timeIntervalSince1970: TimeInterval(draft[keyPath: keyPath] * 60)) },
                set: { draft[keyPath: keyPath] = Self.minutes(of: $0); draft.issues.removeAll { $0 == .ambiguousMeridiem } })
    }

    private var hasEndBinding: Binding<Bool> {
        Binding(get: { draft.endMinutes != nil }, set: { draft.endMinutes = $0 ? draft.startMinutes + 60 : nil })
    }

    private var endBinding: Binding<Date> {
        Binding(get: { Date(timeIntervalSince1970: TimeInterval((draft.endMinutes ?? draft.startMinutes) * 60)) },
                set: {
                    draft.endMinutes = Self.minutes(of: $0)
                    if let end = draft.endMinutes, end > draft.startMinutes { draft.issues.removeAll { $0 == .endBeforeStart } }
                })
    }

    private static func minutes(of date: Date) -> Int {
        let components = Calendar(identifier: .gregorian).dateComponents(in: .gmt, from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }
}

#if DEBUG
#Preview {
    @Previewable @State var draft = PreviewData.reviewModel.drafts[0]
    NavigationStack { DraftEditorView(draft: $draft, dayCount: 2, dayLabel: { "Day \(($0 ?? 0) + 1)" }, onDelete: {}) }
}
#endif
