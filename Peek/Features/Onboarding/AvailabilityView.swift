import SwiftUI

/// Explains why the on-device model can't read a program right now, and what still works.
struct AvailabilityView: View {
    let status: ModelStatus
    var onRetry: () -> Void = {}
    var onAddManually: () -> Void = {}
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: symbol)
                .font(.title3.bold())
            Text(message)
                .foregroundStyle(.secondary)
            Text("You can still open a .peek file from an organiser, or add sessions by hand.")
                .font(.callout)
                .foregroundStyle(.secondary)
            HStack {
                switch status {
                case .appleIntelligenceNotEnabled:
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.glassProminent)
                case .modelNotReady, .unknown:
                    Button("Try Again", action: onRetry).buttonStyle(.glassProminent)
                case .available, .deviceNotEligible:
                    EmptyView()
                }
                Button("Add Sessions by Hand", action: onAddManually).buttonStyle(.glass)
            }
        }
        .peekCard()
        .accessibilityElement(children: .contain)
    }

    private var title: LocalizedStringKey {
        switch status {
        case .available: "Apple Intelligence is ready"
        case .deviceNotEligible: "This iPhone can't read programs"
        case .appleIntelligenceNotEnabled: "Turn on Apple Intelligence"
        case .modelNotReady: "Apple Intelligence is getting ready"
        case .unknown: "Apple Intelligence isn't available"
        }
    }

    private var message: LocalizedStringKey {
        switch status {
        case .available: "Peek can read programs on this iPhone."
        case .deviceNotEligible: "Reading a program needs an iPhone that supports Apple Intelligence."
        case .appleIntelligenceNotEnabled: "Peek reads programs with Apple Intelligence, on your iPhone. Turn it on in Settings, then come back."
        case .modelNotReady: "The on-device model is still downloading. This can take a while on Wi-Fi and power."
        case .unknown: "The on-device model isn't available right now. Try again later."
        }
    }

    private var symbol: String {
        switch status {
        case .available: "checkmark.circle"
        case .deviceNotEligible: "iphone.slash"
        case .appleIntelligenceNotEnabled: "apple.intelligence"
        case .modelNotReady: "arrow.down.circle"
        case .unknown: "exclamationmark.triangle"
        }
    }
}

#Preview {
    ScrollView {
        VStack {
            AvailabilityView(status: .appleIntelligenceNotEnabled)
            AvailabilityView(status: .modelNotReady)
            AvailabilityView(status: .deviceNotEligible)
        }
        .padding()
    }
    .background(Color(.systemGroupedBackground))
}
