import SwiftData
import SwiftUI

/// Tabs: Home is always first.
struct RootView: View {
    @State private var showingImport = false
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            Tab("Now", systemImage: "door.left.hand.open") {
                HomeView(showingImport: $showingImport)
            }
            Tab("My Plan", systemImage: "star") {
                MyPlanView()
            }
            Tab("Settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
        .tint(.brandBlue)
        .sheet(isPresented: $showingImport) { ImportView() }
        .sheet(isPresented: Binding(get: { services.showNotificationPrimer }, set: { services.showNotificationPrimer = $0 }),
               onDismiss: { services.refresh(modelContext) }) {
            NotificationPrimerView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { services.refresh(modelContext) }
        }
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

#if DEBUG
#Preview { RootView().previewEnvironment() }
#endif
