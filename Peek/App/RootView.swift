import SwiftUI

/// Tabs: Home is always first.
struct RootView: View {
    var body: some View {
        TabView {
            Tab("Now", systemImage: "door.left.hand.open") {
                NavigationStack {
                    EmptyStateView(title: "Import a program to get started",
                                   message: "Peek turns a PDF, poster photo or screenshot into what you can still catch.") {
                        AvailabilityView(status: ModelAvailabilityService().status())
                    }
                    .navigationTitle("Peek")
                }
            }
        }
        .tint(.brandBlue)
    }
}

#Preview { RootView() }
