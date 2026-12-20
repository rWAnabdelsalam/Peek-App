import SwiftData
import SwiftUI

/// Review before use: event details, then sessions grouped by what still needs the user.
struct ReviewView: View {
    @Bindable var model: ReviewViewModel
    var onSaved: () -> Void
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @State private var editing: EditTarget?
    @State private var saveError: String?

    var body: some View {
        Group {
            switch model.step {
            case .details: EventDetailsForm(model: model)
            case .sessions: sessionList
            }
        }
        .navigationTitle(model.step == .details ? "Event Details" : "Check the Program")
        .navigationBarBackButtonHidden(model.step == .sessions)
        .sheet(item: $editing) { target in
            let id = target.id
            if let index = model.index(of: id) {
                NavigationStack {
                    DraftEditorView(draft: $model.drafts[index], dayCount: model.dayCount, dayLabel: model.dayLabel,
                                    onDelete: { editing = nil; model.delete(id) })
                }
            }
        }
        .alert("Couldn't save", isPresented: .constant(saveError != nil), presenting: saveError) { _ in
            Button("OK") { saveError = nil }
        } message: { Text($0) }
    }

    private var sessionList: some View {
        List {
            Section {
                summary
            }
            if !model.conflicts.isEmpty {
                Section {
                    ForEach(model.conflicts) { row($0) }
                } header: {
                    Label("Pick One", systemImage: "arrow.triangle.branch")
                } footer: {
                    Text("The program lists more than one room or time. Peek keeps both and lets you choose.")
                }
            }
            if !model.toCheck.isEmpty {
                Section {
                    ForEach(model.toCheck) { row($0) }
                } header: {
                    Label("Check This", systemImage: "exclamationmark.magnifyingglass")
                }
            }
            Section {
                ForEach(model.ready) { row($0) }
                Button {
                    editing = EditTarget(id: model.addManualSession())
                } label: {
                    Label("Add Session", systemImage: "plus")
                }
                .accessibilityIdentifier("review.add")
            } header: {
                Label("Ready", systemImage: "checkmark.circle")
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                save()
            } label: {
                Text(model.canSave ? "Save Schedule" : "Check \(model.blockingCount) more to save")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .disabled(!model.canSave)
            .padding()
            .accessibilityIdentifier("review.save")
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(model.eventName).font(.headline)
            Text("\(model.drafts.count) sessions found. Tap any session to see the original text.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let rejected = model.outcome?.rejected.count, rejected > 0 {
                Label("\(rejected) items weren't in the program's text and were left out.", systemImage: "eye.slash")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func row(_ draft: SessionDraft) -> some View {
        Button { editing = EditTarget(id: draft.id) } label: {
            DraftRow(draft: draft, dayLabel: model.dayLabel(draft.dayIndex))
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading) {
            if draft.status == .checkThis {
                Button("Looks Right") { model.confirm(draft.id) }.tint(.green)
            }
        }
        .swipeActions(edge: .trailing) {
            Button("Delete", role: .destructive) { model.delete(draft.id) }
        }
    }

    private func save() {
        do {
            try services.scheduleService(modelContext).save(name: model.eventName, eventContext: model.context,
                                                            drafts: model.savableDrafts)
            onSaved()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

/// Which draft the editor sheet shows.
struct EditTarget: Identifiable { let id: UUID }

/// One draft in the review list.
struct DraftRow: View {
    let draft: SessionDraft
    let dayLabel: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(draft.title.isEmpty ? String(localized: "Untitled session") : draft.title).font(.headline)
                Spacer()
                statusLabel
            }
            Text(verbatim: "\(dayLabel) · \(PeekFormat.minutes(draft.startMinutes))\(draft.endMinutes.map { " – " + PeekFormat.minutes($0) } ?? "")")
                .font(.subheadline.monospacedDigit())
            if draft.roomOptions.count > 1 {
                HStack {
                    ForEach(draft.roomOptions, id: \.self) { room in
                        Text(room).font(.caption).padding(6).background(.quaternary, in: Capsule())
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Rooms: \(draft.roomOptions.joined(separator: ", "))")
            } else if let room = draft.room {
                Label(room, systemImage: "mappin.and.ellipse").font(.subheadline)
            }
            if draft.startOptions.count > 1 && draft.issues.contains(.multipleTimes) {
                Text("Times: \(draft.startOptions.map(PeekFormat.minutes).joined(separator: " / "))")
                    .font(.caption)
            }
            if let first = draft.issues.first(where: { !$0.isConflict }), draft.status == .checkThis {
                Text(first.explanation).font(.caption).foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder private var statusLabel: some View {
        switch draft.status {
        case .conflict: StatusLabel(title: "Pick one", systemImage: "arrow.triangle.branch", tint: .orange)
        case .checkThis: StatusLabel(title: "Check this", systemImage: "exclamationmark.magnifyingglass", tint: .orange)
        case .ready: StatusLabel(title: "Ready", systemImage: "checkmark.circle", tint: .green)
        }
    }
}

/// Step 1: name, first day, number of days and time zone.
struct EventDetailsForm: View {
    @Bindable var model: ReviewViewModel

    var body: some View {
        Form {
            Section {
                TextField("Event name", text: $model.eventName)
                DatePicker("First day", selection: $model.firstDay, displayedComponents: .date)
                Stepper("Days: \(model.dayCount)", value: $model.dayCount, in: 1...14)
                Picker("Time zone", selection: $model.timeZone) {
                    ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { id in
                        if let zone = TimeZone(identifier: id) { Text(id).tag(zone) }
                    }
                }
                .pickerStyle(.navigationLink)
            } footer: {
                Text("Peek guessed these from the program. Times are kept in the event's time zone, so they stay right when you travel.")
            }
            Section {
                Button("Continue") { model.confirmDetails() }
                    .bold()
                    .accessibilityIdentifier("review.continue")
            }
        }
    }
}

#if DEBUG
#Preview {
    NavigationStack { ReviewView(model: PreviewData.reviewModel, onSaved: {}) }
        .previewEnvironment()
}
#endif
