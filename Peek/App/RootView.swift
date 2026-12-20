import SwiftUI

/// Tabs: Home is always first.
struct RootView: View {
    @State private var showingImport = false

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
    }
}
