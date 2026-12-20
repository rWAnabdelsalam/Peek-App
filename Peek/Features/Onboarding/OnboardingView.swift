import SwiftUI

/// Three short cards, then straight to import.
struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Card: Identifiable {
        let id: Int
        let symbol: String
        let title: LocalizedStringKey
        let message: LocalizedStringKey
    }

    private let cards = [
        Card(id: 0, symbol: "doc.viewfinder", title: "Peek at what's next",
             message: "Turn a PDF, a poster photo or a screenshot of an event program into a clear list of what you can still catch."),
        Card(id: 1, symbol: "checkmark.seal", title: "You check, Peek never guesses",
             message: "Apple Intelligence reads the program on your iPhone. Anything unclear is marked \"Check this\" so you decide."),
        Card(id: 2, symbol: "lock.shield", title: "Private and offline",
             message: "No account, no sign-up, nothing leaves your iPhone. Star sessions to get reminders, a widget and a Live Activity."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                PeekMark()
                    .frame(width: 56)
                Spacer()
                Button("Skip", action: onFinish)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("onboarding.skip")
            }
            .padding(.horizontal, PeekMetrics.padding)
            .padding(.top, 12)

            TabView(selection: $page) {
                ForEach(cards) { card in
                    VStack(alignment: .leading, spacing: 20) {
                        Spacer(minLength: 0)
                        Image(systemName: card.symbol)
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(Color.ink)
                            .frame(width: 72, height: 72)
                            .background(Color.brandYellow, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .accessibilityHidden(true)
                        Text(card.title)
                            .font(PeekFont.display)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(card.message)
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, PeekMetrics.padding)
                    .tag(card.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 6) {
                ForEach(cards) { card in
                    Capsule()
                        .fill(card.id == page ? Color.brandYellow : Color.white.opacity(0.35))
                        .frame(width: card.id == page ? 22 : 8, height: 8)
                }
            }
            .animation(PeekMotion.animation(reduceMotion), value: page)
            .padding(.horizontal, PeekMetrics.padding)
            .padding(.bottom, 20)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(page + 1) / \(cards.count)"))

            Button {
                if page < cards.count - 1 {
                    withAnimation(PeekMotion.animation(reduceMotion)) { page += 1 }
                } else {
                    onFinish()
                }
            } label: {
                Text(page < cards.count - 1 ? "Continue" : "Import a Program")
                    .contentTransition(.opacity)
            }
            .buttonStyle(PillButtonStyle(systemImage: page < cards.count - 1 ? "arrow.forward" : "plus"))
            .padding(.horizontal, PeekMetrics.padding)
            .padding(.bottom, 16)
        }
        .background(PeekBackdrop().ignoresSafeArea())
    }
}

#Preview { OnboardingView(onFinish: {}) }
