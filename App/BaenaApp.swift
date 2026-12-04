import SwiftUI

@main
struct BaenaApp: App {
    @StateObject private var model = LyricsModel.shared
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    Task { await model.receiveShortcutURL(url) }
                }
                .onChange(of: phase) { _, phase in
                    if phase == .background { model.pauseForBackground() }
                    if phase == .active { model.returnToForeground() }
                }
        }
    }
}
