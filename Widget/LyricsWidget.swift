import WidgetKit
import SwiftUI
import ActivityKit

struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                Text(context.attributes.song).font(.caption.bold()).foregroundStyle(.mint).lineLimit(1)
                Text(context.state.current).font(.headline).lineLimit(3)
                Text(context.state.next).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                Text(context.state.status).font(.caption2).foregroundStyle(.secondary)
            }.padding().activityBackgroundTint(.black).activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    VStack {
                        Text(context.attributes.song).font(.caption).foregroundStyle(.mint)
                        Text(context.state.current).font(.headline).lineLimit(3)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) { Text(context.state.status).font(.caption2) }
            } compactLeading: { Image(systemName: "music.note") }
              compactTrailing: { Text("LRC").font(.caption2) }
              minimal: { Image(systemName: "music.note") }
        }
    }
}

@main
struct BaenaLyricsBundle: WidgetBundle {
    var body: some Widget { LyricsLiveActivity() }
}
