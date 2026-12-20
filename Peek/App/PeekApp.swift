import SwiftUI

@main
struct PeekApp: App {
    @AppStorage("hasOnboarded") private var hasOnboarded = false

    var body: some Scene {
        WindowGroup {
            if hasOnboarded {
                RootView()
            } else {
                OnboardingView { hasOnboarded = true }
            }
        }
    }
}
