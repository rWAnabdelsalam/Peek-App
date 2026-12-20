import SwiftUI

/// Explains reminders before iOS asks for notification permission.
struct NotificationPrimerView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "bell.badge")
                .font(.system(size: 48))
                .foregroundStyle(.brandBlue)
                .accessibilityHidden(true)
            Text("Get a nudge before it starts").font(.title2.bold()).multilineTextAlignment(.center)
            Text("Peek can remind you \(NotificationService.leadMinutes) minutes before each starred session, with the room. Reminders are made on your iPhone. You can change the timing in Settings.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button {
                Task {
                    await services.notifications.requestAuthorization()
                    dismiss()
                }
            } label: {
                Text("Allow Reminders").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            Button("Not Now") { dismiss() }
        }
        .padding(28)
        .presentationDetents([.medium])
    }
}

#if DEBUG
#Preview { Text("Home").sheet(isPresented: .constant(true)) { NotificationPrimerView() }.previewEnvironment() }
#endif
