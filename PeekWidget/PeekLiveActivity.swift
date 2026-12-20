import ActivityKit
import SwiftUI
import WidgetKit

/// "Next: title, room, in 8 min" on the Lock Screen and in the Dynamic Island.
struct PeekLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PeekActivityAttributes.self) { context in
            LockScreenView(state: context.state, isStale: context.isStale)
                .activityBackgroundTint(Color("BrandBlue"))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.isOngoing ? "Now" : "Next", systemImage: "door.left.hand.open")
                        .font(.caption.bold())
                        .foregroundStyle(Color("BrandYellow"))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context.state).font(.title3.bold().monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading) {
                        Text(context.state.title).font(.headline).lineLimit(1)
                        if !context.state.room.isEmpty {
                            Label(context.state.room, systemImage: "mappin.and.ellipse").font(.subheadline)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } compactLeading: {
                Image(systemName: "door.left.hand.open").foregroundStyle(Color("BrandYellow"))
            } compactTrailing: {
                countdown(context.state).monospacedDigit().frame(maxWidth: 56)
            } minimal: {
                Image(systemName: "door.left.hand.open").foregroundStyle(Color("BrandYellow"))
            }
        }
    }
}

/// Counts down to the start, or to the end while the session is on.
private func countdown(_ state: PeekActivityAttributes.ContentState) -> Text {
    let target = state.isOngoing ? (state.end ?? state.start.addingTimeInterval(UpcomingSnapshot.assumedDuration)) : state.start
    return Text(timerInterval: Date.now...max(target, .now), countsDown: true, showsHours: true)
}

private struct LockScreenView: View {
    let state: PeekActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Label(state.isOngoing ? "Now" : "Next", systemImage: "door.left.hand.open")
                    .font(.caption.bold())
                    .foregroundStyle(Color("BrandYellow"))
                Text(state.title).font(.headline).lineLimit(2)
                if !state.room.isEmpty {
                    Label(state.room, systemImage: "mappin.and.ellipse").font(.subheadline.weight(.semibold))
                }
                if isStale {
                    Text("Open Peek to update").font(.caption2)
                }
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(state.isOngoing ? "Ends in" : "Starts in").font(.caption2)
                countdown(state).font(.title2.bold().monospacedDigit()).multilineTextAlignment(.trailing)
            }
        }
        .foregroundStyle(.white)
        .padding()
    }
}
