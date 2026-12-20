import SwiftUI

/// Times one task, "Find your next session", with the printed PDF or with Peek.
/// Trials stay on this iPhone and export as CSV. No names: use a code like P1.
struct UserTestTimerView: View {
    @State private var trials = EvaluationStore.load()
    @State private var participant = ""
    @State private var condition = UserTestTrial.Condition.peek
    @State private var startedAt: Date?

    var body: some View {
        List {
            Section {
                TextField("Participant code, like P1", text: $participant)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                Picker("Condition", selection: $condition) {
                    Text("With the PDF").tag(UserTestTrial.Condition.pdf)
                    Text("With Peek").tag(UserTestTrial.Condition.peek)
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Task: Find your next session")
            } footer: {
                Text("Read the task aloud, tap Start, and tap Stop when the participant says the session's title, time and room.")
            }

            Section {
                if let startedAt {
                    TimelineView(.periodic(from: startedAt, by: 0.1)) { context in
                        Text(context.date.timeIntervalSince(startedAt).formatted(.number.precision(.fractionLength(1))))
                            .font(.largeTitle.monospacedDigit())
                    }
                    Button("Stop", role: .destructive) { stop(startedAt) }
                } else {
                    Button("Start") { startedAt = .now }
                        .disabled(participant.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            Section("Trials") {
                ForEach(trials) { trial in
                    LabeledContent {
                        Text(trial.seconds.formatted(.number.precision(.fractionLength(1))))
                    } label: {
                        Text(verbatim: "\(trial.participant) · \(trial.condition.rawValue)")
                    }
                }
                .onDelete { offsets in
                    trials.remove(atOffsets: offsets)
                    EvaluationStore.save(trials)
                }
                if !trials.isEmpty, let url = EvaluationStore.csvFile(named: "peek-user-test.csv", contents: UserTestTrial.csv(trials)) {
                    ShareLink("Export CSV", item: url)
                }
            }
        }
        .navigationTitle("User Test Timer")
    }

    private func stop(_ start: Date) {
        let trial = UserTestTrial(participant: participant.trimmingCharacters(in: .whitespaces), condition: condition,
                                  seconds: Date.now.timeIntervalSince(start), date: start)
        trials.append(trial)
        EvaluationStore.save(trials)
        startedAt = nil
    }
}
