import SwiftData
import SwiftUI
import UserNotifications

@main
struct PeekApp: App {
    @AppStorage("hasOnboarded") private var hasOnboarded = false
    @State private var services = AppServices.live()
    private let container: ModelContainer? = try? PeekStore.makeContainer()

    init() {
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
    }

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
            // Western digits in every language, to match the times printed in programs.
            .environment(\.locale, PeekFormat.locale)
            .modelContainer(container ?? Self.fallbackContainer)
            .onOpenURL { url in
                hasOnboarded = true
                services.openedURL = url
            }
        }
    }
}
