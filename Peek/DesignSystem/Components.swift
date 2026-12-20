import SwiftUI

/// A status shown with an icon and a label, never by color alone.
struct StatusLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    var tint: Color = .secondary

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(tint)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

/// An empty state that always offers the next action.
struct EmptyStateView<Actions: View>: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 20) {
            DoorMark(frameColor: .brandBlue)
                .frame(width: 88)
                .padding(.bottom, 4)
            Text(title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            actions
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

/// Rounded card background used for sessions and panels.
struct CardBackground: ViewModifier {
    var tint: Color? = nil

    func body(content: Content) -> some View {
        content
            .padding(PeekMetrics.padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: PeekMetrics.cardRadius, style: .continuous)
                    .fill(tint ?? Color(.secondarySystemGroupedBackground))
            }
    }
}

extension View {
    func peekCard(tint: Color? = nil) -> some View { modifier(CardBackground(tint: tint)) }
}

/// Light haptics for starring and session start, using SwiftUI's sensory feedback.
extension View {
    func starHaptic(trigger: Bool) -> some View { sensoryFeedback(.selection, trigger: trigger) }
}
