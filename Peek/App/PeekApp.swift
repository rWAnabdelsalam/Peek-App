import SwiftUI

@main
struct PeekApp: App {
    @AppStorage("hasOnboarded") private var hasOnboarded = false
    @State private var services = AppServices.live()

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
        }
    }
}
