import SwiftData
import SwiftUI

/// Tabs: Home is always first.
struct RootView: View {
    @State private var showingImport = false
    @State private var tab = RootTab.now
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $tab) {
            Tab("Now", systemImage: "door.left.hand.open", value: RootTab.now) {
                HomeView(showingImport: $showingImport, tab: $tab)
            }
            Tab("My Plan", systemImage: "star", value: RootTab.plan) {
                MyPlanView()
            }
            Tab("Settings", systemImage: "gearshape", value: RootTab.settings) {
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

/// The app's tabs. Home can jump to My Plan.
enum RootTab: Hashable { case now, plan, settings }

/// A file or link opened from another app.
struct OpenedURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

#if DEBUG
#Preview { RootView().previewEnvironment() }
#endif
