import SwiftUI

/// For organisers: share the checked program as a `.peek` file, and as a QR code when it fits.
struct ShareProgramView: View {
    let event: Event
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Text("Attendees open this file and get your checked schedule straight away, with no AI step and no account.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    if let export = try? ShareService.export(event) {
                        ShareLink(item: export, preview: SharePreview(event.name)) {
                            Label("Share .peek File", systemImage: "square.and.arrow.up")
                                .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                    }
                    qrSection
                }
                .padding()
            }
            .navigationTitle("Share Program")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    @ViewBuilder private var qrSection: some View {
        switch Result(catching: { try ShareService.qrImage(for: event) }) {
        case .success(let image):
            VStack(spacing: 12) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 280)
                    .accessibilityLabel("QR code for \(event.name)")
                Text("People with Peek can scan this with the Camera app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .peekCard()
        case .failure(let error):
            Label(error.localizedDescription, systemImage: "qrcode")
                .foregroundStyle(.secondary)
                .peekCard()
        }
    }
}

#if DEBUG
#Preview {
    Group { if let event = PreviewData.event { ShareProgramView(event: event) } }
        .previewEnvironment()
}
#endif
