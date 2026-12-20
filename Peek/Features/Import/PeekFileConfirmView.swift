import SwiftUI

/// Shown when an attendee opens a `.peek` file: what's in it, then one tap to add it.
struct PeekFileConfirmView: View {
    let file: PeekFile
    var onAdd: () throws -> Void
    @State private var error: String?

    var body: some View {
        VStack(spacing: 20) {
            DoorMark(frameColor: .brandBlue).frame(width: 72)
            Text(file.event.name).font(.title.bold()).multilineTextAlignment(.center)
            Text("\(file.sessions.count) sessions over \(file.event.dayCount) days")
                .font(.headline)
            Label("Checked by the organiser. Opening it doesn't use AI.", systemImage: "checkmark.seal")
                .font(.callout)
                .foregroundStyle(.secondary)
            if let error {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
            }
            Button {
                do { try onAdd() } catch { self.error = error.localizedDescription }
            } label: {
                Text("Add to Peek").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .accessibilityIdentifier("peekfile.add")
        }
        .padding(32)
    }
}

#Preview {
    PeekFileConfirmView(file: PeekFile(schemaVersion: 1,
        event: .init(name: "Peek Design Week", timeZone: "Europe/London", firstDay: "2026-03-10", dayCount: 2),
        sessions: []), onAdd: {})
}
