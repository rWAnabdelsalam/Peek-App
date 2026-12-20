import SwiftUI

/// Explains reminders before iOS asks for notification permission.
struct NotificationPrimerView: View {
    @Environment(AppServices.self) private var services
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "bell.badge.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 72, height: 72)
                .background(Color.brandYellow, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .symbolEffect(.bounce, options: .nonRepeating)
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
                Text("Allow Reminders")
            }
            .buttonStyle(PillButtonStyle(systemImage: "bell.fill"))
            Button("Not Now") { dismiss() }
                .font(.body.weight(.semibold))
                .frame(minHeight: 44)
        }
        .padding(28)
        .presentationDetents([.medium])
    }
}

#if DEBUG
#Preview { Text("Home").sheet(isPresented: .constant(true)) { NotificationPrimerView() }.previewEnvironment() }
#endif
