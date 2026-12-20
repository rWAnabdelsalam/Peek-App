import SwiftUI
import WidgetKit

@main
struct PeekWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextSessionWidget()
        PeekLiveActivity()
    }
}
