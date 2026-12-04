import WidgetKit
import SwiftUI
import AppIntents

struct LyricsControlEntry: TimelineEntry {
    let date: Date
}

struct LyricsControlProvider: TimelineProvider {
    func placeholder(in context: Context) -> LyricsControlEntry { .init(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (LyricsControlEntry) -> Void) {
        completion(.init(date: Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LyricsControlEntry>) -> Void) {
        // The controls are static. Live lyrics remain in ActivityKit, not a slow widget timeline.
        completion(Timeline(entries: [.init(date: Date())], policy: .never))
    }
}

struct LyricsControlView: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("Baena Letras").font(.headline).lineLimit(1).minimumScaleFactor(0.8)
            Text("Letra já carregada").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            Button(intent: LyricsWidgetIntent(action: .show)) {
                Label("Letras", systemImage: "text.quote")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }.buttonStyle(.borderedProminent)
                .accessibilityLabel("Mostrar ou retomar a letra carregada")
            HStack(spacing: 4) {
                Button(intent: LyricsWidgetIntent(action: .back)) {
                    Text("−5 s").font(.caption.bold()).frame(maxWidth: .infinity, minHeight: 36)
                }.accessibilityLabel("Voltar a letra cinco segundos")
                Button(intent: LyricsWidgetIntent(action: .pause)) {
                    Image(systemName: "pause.fill").frame(maxWidth: .infinity, minHeight: 36)
                }.accessibilityLabel("Pausar somente a letra")
                Button(intent: LyricsWidgetIntent(action: .forward)) {
                    Text("+5 s").font(.caption.bold()).frame(maxWidth: .infinity, minHeight: 36)
                }.accessibilityLabel("Avançar a letra cinco segundos")
            }.buttonStyle(.bordered)
        }
        .tint(.mint)
        .containerBackground(.black, for: .widget)
    }
}

struct LyricsControlWidget: Widget {
    let kind = "BaenaLyricsControls"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LyricsControlProvider()) { _ in LyricsControlView() }
            .configurationDisplayName("Letras")
            .description("Inicie ou retome a letra carregada e ajuste seu tempo. O áudio continua no YouTube Music.")
            .supportedFamilies([.systemSmall])
    }
}
