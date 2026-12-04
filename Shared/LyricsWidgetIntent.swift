import Foundation
import AppIntents

enum LyricsWidgetAction: String, AppEnum {
    case show, pause, back, forward
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Controle da letra"
    static var caseDisplayRepresentations: [LyricsWidgetAction: DisplayRepresentation] = [
        .show: "Mostrar letra", .pause: "Pausar letra", .back: "Voltar 5 segundos", .forward: "Avançar 5 segundos"
    ]
}

enum LyricsWidgetError: LocalizedError {
    case busy, noLyrics, noActivity, unavailable
    case startFailed(String)
    var errorDescription: String? {
        switch self {
        case .busy: return "Aguarde a busca da letra terminar."
        case .noLyrics: return "Carregue uma letra no Baena Letras pelo iPhone ou pelo atalho primeiro."
        case .noActivity: return "Toque em Letras para iniciar a atividade antes de usar os ajustes."
        case .unavailable: return "O controle precisa ser executado pelo aplicativo Baena Letras. Abra o app no iPhone e tente novamente."
        case .startFailed(let message): return message
        }
    }
}

/// LiveActivityIntent runs in the app process, sharing the model used by the iPhone UI.
struct LyricsWidgetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Controlar Baena Letras"
    static var description = IntentDescription("Mostra ou ajusta a atividade da letra já carregada, sem controlar o áudio.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Ação") var action: LyricsWidgetAction

    init() { action = .show }
    init(action: LyricsWidgetAction) { self.action = action }

    func perform() async throws -> some IntentResult {
        #if BAENA_APP
        let command = action
        try await MainActor.run {
            try LyricsModel.shared.controlFromWidget(command)
        }
        #else
        // WidgetKit routes LiveActivityIntent execution to the containing app.
        // Do not report success if the system unexpectedly invokes this copy.
        throw LyricsWidgetError.unavailable
        #endif
        return .result()
    }
}
