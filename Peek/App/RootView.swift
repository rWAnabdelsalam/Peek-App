import SwiftUI

/// Tabs: Home is always first.
struct RootView: View {
    @State private var showingImport = false

    var body: some View {
        TabView {
            Tab("Now", systemImage: "door.left.hand.open") {
                NavigationStack {
                    EmptyStateView(title: "Import a program to get started",
                                   message: "Peek turns a PDF, poster photo or screenshot into what you can still catch.") {
                        Button("Import a Program") { showingImport = true }
                            .buttonStyle(.glassProminent)
                            .accessibilityIdentifier("home.import")
                    }
                    .navigationTitle("Peek")
                }
            }
        }
        .tint(.brandBlue)
        .sheet(isPresented: $showingImport) { ImportView() }
    }
}

#Preview { RootView().environment(AppServices.preview()) }
