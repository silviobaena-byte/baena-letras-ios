import WidgetKit
import SwiftUI
import ActivityKit

struct LyricsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricsAttributes.self) { context in
            LyricsActivityView(context: context)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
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
        .supplementalActivityFamilies([.small, .medium])
    }
}

struct LyricsActivityView: View {
    @Environment(\.activityFamily) private var family
    let context: ActivityViewContext<LyricsAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: family == .small ? 4 : 8) {
            Text(context.attributes.song)
                .font(.caption.bold())
                .foregroundStyle(.mint)
                .lineLimit(1)
            Text(context.state.current)
                .font(family == .small ? .subheadline.bold() : .headline)
                .lineLimit(family == .small ? 2 : 3)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            if family != .small {
                Text(context.state.next)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text(context.state.status)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if context.state.status != "Sincronização manual" {
                Text(context.state.status)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(family == .small ? 8 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

@main
struct BaenaLyricsBundle: WidgetBundle {
    var body: some Widget {
        LyricsLiveActivity()
        LyricsControlWidget()
    }
}
