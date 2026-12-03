import SwiftUI

@main
struct BaenaApp: App {
    @StateObject private var model = LyricsModel()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .preferredColorScheme(.dark)
                .onChange(of: phase) { _, phase in
                    if phase == .background { model.pauseForBackground() }
                    if phase == .active { model.returnToForeground() }
                }
        }
    }
}
