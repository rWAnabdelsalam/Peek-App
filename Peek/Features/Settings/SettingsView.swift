import SwiftData
import SwiftUI

/// Reminders, privacy, and deleting events or everything.
struct SettingsView: View {
    @Query(sort: \Event.createdAt, order: .reverse) private var events: [Event]
    @Environment(\.modelContext) private var modelContext
    @Environment(AppServices.self) private var services
    @AppStorage(NotificationService.leadTimeKey) private var leadMinutes = NotificationService.defaultLeadMinutes
    @State private var eventToDelete: Event?
    @State private var confirmingDeleteAll = false
    @State private var testReminderMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Remind me", selection: $leadMinutes) {
                        ForEach([2, 5, 10, 15, 30], id: \.self) { Text("\($0) min before").tag($0) }
                    }
                    .onChange(of: leadMinutes) { services.refresh(modelContext) }
                } header: {
                    Text("Reminders")
                } footer: {
                    Text("Peek reminds you before each starred session, with the room.")
                }

                Section("Events") {
                    if events.isEmpty {
                        Text("No events yet.").foregroundStyle(.secondary)
                    }
                    ForEach(events) { event in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(event.name)
                                Text("\(event.sessions.count) sessions · \(event.timeZoneID)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(role: .destructive) { eventToDelete = event } label: {
                                Label("Delete \(event.name)", systemImage: "trash").labelStyle(.iconOnly)
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }

                Section {
                    Label("Everything stays on this iPhone. Peek makes no network requests, has no account and no analytics.",
                          systemImage: "lock.shield")
                    Label("Programs are read by Apple Intelligence on device. Only schedule details are stored.",
                          systemImage: "apple.intelligence")
                } header: {
                    Text("Privacy")
                }

                Section {
                    Button("Delete All Data", role: .destructive) { confirmingDeleteAll = true }
                        .accessibilityIdentifier("settings.deleteAll")
                }

                #if DEBUG
                Section("Developer") {
                    Button("Send a Test Reminder") { Task { await sendTestReminder() } }
                        .accessibilityIdentifier("settings.testReminder")
                    if let testReminderMessage {
                        Text(testReminderMessage).font(.footnote).foregroundStyle(.secondary)
                    }
                    NavigationLink("Ask Peek Tool Calls") { ToolCallLogView() }
                    NavigationLink("Evaluation") { EvaluationView() }
                    NavigationLink("User Test Timer") { UserTestTimerView() }
                }
                #endif
            }
            .scrollContentBackground(.hidden)
            .background(PeekBackdrop().ignoresSafeArea())
            .navigationTitle("Settings")
            .confirmationDialog("Delete this event?", isPresented: Binding(get: { eventToDelete != nil }, set: { if !$0 { eventToDelete = nil } }),
                                titleVisibility: .visible, presenting: eventToDelete) { event in
                Button("Delete \(event.name)", role: .destructive) {
                    try? services.scheduleService(modelContext).delete(event)
                }
            } message: { _ in
                Text("Its sessions, stars and reminders are removed. This can't be undone.")
            }
            .confirmationDialog("Delete all data?", isPresented: $confirmingDeleteAll, titleVisibility: .visible) {
                Button("Delete Everything", role: .destructive) { deleteAll() }
            } message: {
                Text("All events, sessions, stars, reminders and the Live Activity are removed from this iPhone. This can't be undone.")
            }
        }
    }

    #if DEBUG
    /// Sends the real reminder for your next starred session (or a stand-in) in 5 seconds. Lock the phone to see it.
    private func sendTestReminder() async {
        let snapshot = SnapshotBuilder.make(from: modelContext)
        let session = snapshot.current(at: .now) ?? snapshot.next(after: .now)
            ?? UpcomingSession(id: UUID(), title: String(localized: "Test session"), room: "Hall B",
                               start: .now.addingTimeInterval(TimeInterval(NotificationService.leadMinutes * 60)), end: nil,
                               eventName: "Peek", timeZoneID: TimeZone.current.identifier)
        let sent = await services.notifications.sendTestReminder(for: session)
        testReminderMessage = sent
            ? String(localized: "A reminder for \(session.title) arrives in 5 seconds.")
            : String(localized: "Notifications are off for Peek. Turn them on in the Settings app.")
    }
    #endif

    private func deleteAll() {
        try? services.scheduleService(modelContext).deleteAll()
        Task { await services.liveActivity.endAll() }
        if let url = UpcomingSnapshot.fileURL { try? FileManager.default.removeItem(at: url) }
        EvaluationStore.deleteAll()
    }
}

#if DEBUG
#Preview { SettingsView().previewEnvironment() }
#endif
