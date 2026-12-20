import SwiftUI

/// Tabs: Home is always first.
struct RootView: View {
    @State private var showingImport = false
    @Environment(AppServices.self) private var services

    var body: some View {
        TabView {
            Tab("Now", systemImage: "door.left.hand.open") {
                HomeView(showingImport: $showingImport)
            }
            Tab("My Plan", systemImage: "star") {
                MyPlanView()
            }
        }
        .tint(.brandBlue)
        .sheet(isPresented: $showingImport) { ImportView() }
        .sheet(item: Binding(get: { services.openedURL.map(OpenedURL.init) }, set: { services.openedURL = $0?.url })) { opened in
            ImportView(openedURL: opened.url)
        }
    }
}

/// A file or link opened from another app.
struct OpenedURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}
