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
        ZStack {
            LinearGradient(colors: [.brandBlue, .brandDeep], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 24) {
                DoorMark()
                    .frame(width: 96)
                    .padding(.top, 40)
                TabView(selection: $page) {
                    ForEach(cards) { card in
                        VStack(spacing: 16) {
                            Image(systemName: card.symbol)
                                .font(.system(size: 44, weight: .semibold))
                                .foregroundStyle(.brandYellow)
                                .accessibilityHidden(true)
                            Text(card.title)
                                .font(.largeTitle.bold())
                                .multilineTextAlignment(.center)
                            Text(card.message)
                                .font(.title3)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 32)
                        .tag(card.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                Button {
                    if page < cards.count - 1 {
                        withAnimation(reduceMotion ? nil : .default) { page += 1 }
                    } else {
                        onFinish()
                    }
                } label: {
                    Text(page < cards.count - 1 ? "Continue" : "Import a Program")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(.brandYellow)
                .foregroundStyle(.black)
                .padding(.horizontal, 32)
                Button("Skip", action: onFinish)
                    .foregroundStyle(.white)
                    .padding(.bottom, 24)
                    .accessibilityIdentifier("onboarding.skip")
            }
        }
    }
}

#Preview { OnboardingView(onFinish: {}) }
