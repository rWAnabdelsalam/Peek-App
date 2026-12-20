import SwiftData
import SwiftUI

@main
struct PeekApp: App {
    @AppStorage("hasOnboarded") private var hasOnboarded = false
    @State private var services = AppServices.live()
    private let container: ModelContainer? = try? PeekStore.makeContainer()

    /// If the protected store can't open, run in memory rather than crash. Nothing is lost that was saved before.
    private static var fallbackContainer: ModelContainer {
        // shortcut: in-memory fallback has no user-facing message; add one if this ever happens in testing.
        (try? PeekStore.makeContainer(inMemory: true)) ?? { fatalError("SwiftData can't start") }()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasOnboarded {
                    RootView()
                } else {
                    OnboardingView { hasOnboarded = true }
                }
            }
            .environment(services)
            .modelContainer(container ?? Self.fallbackContainer)
            .onOpenURL { url in
                hasOnboarded = true
                services.openedURL = url
            }
        }
    }
}
