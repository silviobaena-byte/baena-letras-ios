import Foundation
import BackgroundTasks

// Experimental: one finite, user-initiated lyric delivery session.
// The OS may refuse or terminate it. No audio/background keep-alive tricks.
@MainActor
final class LyricsBackgroundExperiment {
    static let shared = LyricsBackgroundExperiment()
    private var task: BGContinuedProcessingTask?
    private var pending = false
    private var registered = false
    private var generation = 0
    private var delivered = 0
    var onState: ((String) -> Void)?
    var onStop: (() -> Void)?
    var active: Bool { task != nil }
    private var identifier = ""
    private var attemptedRegistration = false
    private var diagnostic = ""

    private init() {}

    private func registerIfNeeded() {
        guard !attemptedRegistration else { return }
        attemptedRegistration = true
        let bundle = Bundle.main.bundleIdentifier ?? "desconhecido"
        let allowed = Bundle.main.object(forInfoDictionaryKey: "BGTaskSchedulerPermittedIdentifiers") as? [String] ?? []
        let chosen = allowed.first(where: { $0.hasPrefix(bundle + ".") }) ?? allowed.first
        guard let chosen, !chosen.isEmpty else {
            diagnostic = "Sem identificadores permitidos no aplicativo instalado. Bundle: \(bundle)."
            return
        }
        // For a wildcard declaration use a concrete job suffix at registration/submission.
        identifier = chosen.hasSuffix(".*") ? String(chosen.dropLast()) + "session" : chosen
        registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) { received in
            guard let continued = received as? BGContinuedProcessingTask else {
                received.setTaskCompleted(success: false); return
            }
            Task { @MainActor in LyricsBackgroundExperiment.shared.accepted(continued) }
        }
        diagnostic = "Bundle: \(bundle) | Tarefa: \(identifier) | Permitidos: \(allowed.joined(separator: ", "))"
    }
    func begin() {
        registerIfNeeded()
        guard registered else {
            onState?("Registro recusado. " + diagnostic)
            return
        }
        guard task == nil && !pending else { return }
        generation += 1
        pending = true
        let request = BGContinuedProcessingTaskRequest(identifier: identifier, title: "Baena Letras: teste", subtitle: "Entrega de linhas · máximo de 5 minutos")
        request.strategy = .fail
        do {
            try BGTaskScheduler.shared.submit(request)
            onState?("Solicitado. Aguarde a confirmação antes de bloquear.")
            let currentGeneration = generation
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(10))
                guard let self, self.generation == currentGeneration, self.pending else { return }
                self.finish(success: false)
                self.onState?("Sem confirmação do iOS. Teste cancelado; mantenha o app aberto.")
            }
        } catch {
            pending = false
            let ns = error as NSError
            onState?("iOS recusou a solicitação: \(ns.domain) código \(ns.code). \(error.localizedDescription). " + diagnostic)
        }
    }
    private func accepted(_ received: BGContinuedProcessingTask) {
        guard pending else { received.setTaskCompleted(success: false); return }
        pending = false; task = received; delivered = 0
        received.progress.totalUnitCount = 1
        received.expirationHandler = { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.finish(success: false)
                self.onState?("O iOS encerrou ou o usuário cancelou o teste.")
                self.onStop?()
            }
        }
        onState?("Teste aceito pelo iOS. Pode bloquear por 30 segundos para verificar.")
    }
    func report(delivered count: Int, total: Int) {
        guard let task else { return }
        // Progress reflects lines reached, not invented CPU work or heartbeat ticks.
        delivered = max(delivered, count)
        task.progress.totalUnitCount = Int64(max(1, total + 1))
        task.progress.completedUnitCount = Int64(min(delivered, total))
    }
    func finish(success: Bool) {
        generation += 1; pending = false
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
        if let task {
            task.expirationHandler = nil
            if success { task.progress.completedUnitCount = task.progress.totalUnitCount }
            task.setTaskCompleted(success: success)
        }
        task = nil
    }
}
