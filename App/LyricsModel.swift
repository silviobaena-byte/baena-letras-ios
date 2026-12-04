import Foundation
import SwiftUI
import ActivityKit
import UIKit

struct Track: Decodable, Identifiable {
    let id: Int
    let trackName: String
    let artistName: String
    let albumName: String
    let duration: Double
    let syncedLyrics: String?
    var durationLabel: String { String(format: "%d:%02d", Int(duration) / 60, Int(duration) % 60) }
}

@MainActor
final class LyricsModel: ObservableObject {
    static let shared = LyricsModel()
    @Published var title = "It's My Turn"
    @Published var artist = "Diana Ross"
    @Published var results: [Track] = []
    @Published var lines: [LyricLine] = []
    @Published var lrc = ""
    @Published var message = "Busque a faixa ou carregue a demonstração."
    @Published var busy = false
    @Published var running = false
    @Published var position: Double = 0
    @Published var compensation: Double = 0 {
        didSet {
            UserDefaults.standard.set(compensation, forKey: "baena.compensation")
            if let id = savedSelectionID {
                savedLibrary.setCompensation(id: id, value: compensation)
                persistLibrary()
            }
        }
    }
    @Published var keepScreenAwake = true {
        didSet {
            UserDefaults.standard.set(keepScreenAwake, forKey: "baena.keepScreenAwake")
            updateIdleTimer()
        }
    }
    @Published var autoStartFromShortcut = false {
        didSet {
            UserDefaults.standard.set(autoStartFromShortcut, forKey: "baena.autoStartFromShortcut")
            if !autoStartFromShortcut { pendingShortcutStart = false }
        }
    }
    private var pendingShortcutStart = false
    private var incomingSnippet: (text: String, receivedAt: TimeInterval)?
    private var estimatedStart: (time: TimeInterval, receivedAt: TimeInterval)?
    @Published var synchronizationMessage = "Posição manual. Envie um trecho pelo atalho para tentar estimar o início."
    @Published var activityOn = false
    @Published var backgroundMessage = "Experimental desativado. Atualizações com tela bloqueada não garantidas."
    private let backgroundExperiment = LyricsBackgroundExperiment.shared
    private var experimentStarted: TimeInterval?
    private var experimentFirstLine = 0
    private var experimentLimit: TimeInterval = 0
    @Published var usingSavedVersion = false
    private var savedLibrary = SavedLyricsLibrary()
    private var savedSelectionID: String?
    private var requestedTitle = ""
    private var requestedArtist = ""
    private var anchor: TimeInterval = 0
    private var timer: Timer?
    private var activity: Activity<LyricsAttributes>?
    private var lastState: LyricsAttributes.ContentState?
    private var retryAfter = Date.distantPast
    private var activityStatus = "Pausada · controle manual"
    private init() {
        backgroundExperiment.onState = { [weak self] text in self?.backgroundMessage = text }
        backgroundExperiment.onStop = { [weak self] in
            self?.pause()
            self?.experimentStarted = nil
        }
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "baena.library.v1"),
           let stored = try? JSONDecoder().decode(SavedLyricsLibrary.self, from: data) {
            savedLibrary = stored
        }
        autoStartFromShortcut = defaults.bool(forKey: "baena.autoStartFromShortcut")
        keepScreenAwake = defaults.object(forKey: "baena.keepScreenAwake") as? Bool ?? true
        if let text = defaults.string(forKey: "baena.lrc"), !LRC.parse(text).isEmpty {
            lrc = text
            title = defaults.string(forKey: "baena.title") ?? title
            artist = defaults.string(forKey: "baena.artist") ?? artist
            lines = LRC.parse(text)
            compensation = min(10, max(-10, defaults.double(forKey: "baena.compensation")))
            message = "Última letra restaurada. Inicie a música e a letra manualmente."
        }
    }
    private func persistLibrary() {
        guard let data = try? JSONEncoder().encode(savedLibrary) else { return }
        UserDefaults.standard.set(data, forKey: "baena.library.v1")
    }
    private func restoreSaved(title requestedTitle: String, artist requestedArtist: String) -> Bool {
        guard let saved = savedLibrary.find(title: requestedTitle, artist: requestedArtist), !LRC.parse(saved.lrc).isEmpty else { return false }
        savedSelectionID = nil
        title = saved.title; artist = saved.artist; lrc = saved.lrc
        let shouldStart = pendingShortcutStart
        let snippet = incomingSnippet
        apply()
        incomingSnippet = snippet
        pendingShortcutStart = shouldStart
        compensation = saved.compensation
        savedSelectionID = saved.id
        usingSavedVersion = true
        results = []
        message = "Versão escolhida anteriormente restaurada. Inicie CarPlay quando ajustar o áudio."
        finishShortcutSelection()
        return true
    }
    private func finishShortcutSelection() {
        if let snippet = incomingSnippet {
            incomingSnippet = nil
            // A supplied passage that cannot locate a unique point must not auto-start at zero.
            var located = false
            switch LyricSnippetMatcher.match(snippet: snippet.text, lines: lines) {
            case .matched(let time):
                if let value = LyricSnippetMatcher.estimatedPosition(time: time, receivedAt: snippet.receivedAt,
                    now: ProcessInfo.processInfo.systemUptime, limit: limit) {
                    seek(value)
                    estimatedStart = (time, snippet.receivedAt)
                    located = true
                    synchronizationMessage = "Início estimado pelo trecho reconhecido. Confira com a voz e refine a compensação."
                } else {
                    synchronizationMessage = "Trecho antigo ou fora da duração desta letra. Ajuste a posição manualmente."
                }
            case .ambiguous:
                synchronizationMessage = "Trecho repetido na letra. Posição incerta; ajuste manualmente."
            case .insufficient:
                synchronizationMessage = snippet.text.isEmpty ? "Atalho sem trecho: posição manual." : "Trecho curto ou inválido. Ajuste a posição manualmente."
            case .notFound:
                synchronizationMessage = "Trecho não encontrado nesta versão da letra. Ajuste manualmente ou escolha outra gravação."
            }
            if !located && !snippet.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                pendingShortcutStart = false
            }
        }
        let shouldStart = pendingShortcutStart
        pendingShortcutStart = false
        if shouldStart && autoStartFromShortcut { startCarPlay() }
    }
    func chooseAnotherVersion() async {
        guard !busy else { return }
        let searchTitle = requestedTitle.isEmpty ? title : requestedTitle
        let searchArtist = requestedArtist.isEmpty ? artist : requestedArtist
        if let id = savedSelectionID { savedLibrary.remove(id: id); persistLibrary() }
        savedSelectionID = nil; usingSavedVersion = false
        pause(); endActivity(); lines = []; lrc = ""; position = 0
        title = searchTitle; artist = searchArtist
        await search(useSaved: false)
    }
    func controlFromWidget(_ action: LyricsWidgetAction) throws {
        guard !busy else { throw LyricsWidgetError.busy }
        guard !lines.isEmpty else { throw LyricsWidgetError.noLyrics }
        guard action == .show || activityOn else { throw LyricsWidgetError.noActivity }
        switch action {
        case .show:
            startCarPlay()
            guard activityOn else { throw LyricsWidgetError.startFailed(message) }
        case .pause:
            pause()
        case .back:
            seek(position - 5)
        case .forward:
            seek(position + 5)
        }
    }
    func startCarPlay() {
        guard !lines.isEmpty else { message = "Carregue uma letra primeiro."; return }
        if let estimate = estimatedStart {
            estimatedStart = nil
            if let value = LyricSnippetMatcher.estimatedPosition(time: estimate.time, receivedAt: estimate.receivedAt,
                now: ProcessInfo.processInfo.systemUptime, limit: limit) {
                seek(value)
            } else {
                seek(0)
                synchronizationMessage = "Estimativa expirou. Ajuste a posição atual manualmente."
            }
        }
        startActivity()
        guard activityOn else { return }
        if !running { toggle() }
        startBackgroundExperiment()
        message = "Letra e atividade iniciadas. Confira abaixo se o iOS aceitou o segundo plano."
    }
    func receiveShortcutURL(_ url: URL) async {
        guard url.scheme?.lowercased() == "baenaletras", url.host?.lowercased() == "recognize" else { return }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let incomingTitle = (components.queryItems?.first(where: { $0.name == "title" })?.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let incomingArtist = (components.queryItems?.first(where: { $0.name == "artist" })?.value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !incomingTitle.isEmpty, !incomingArtist.isEmpty, incomingTitle.count <= 300, incomingArtist.count <= 300 else {
            message = "O atalho deve enviar título e artista. Confira as variáveis na URL."; return
        }
        guard !busy else { message = "Já existe uma busca em andamento. Aguarde e tente novamente."; return }
        pause(); endActivity(); lines = []; lrc = ""; position = 0
        savedSelectionID = nil; usingSavedVersion = false
        title = incomingTitle; artist = incomingArtist
        let snippet = components.queryItems?.first(where: { $0.name == "snippet" })?.value ?? ""
        let trimmedSnippet = snippet.trimmingCharacters(in: .whitespacesAndNewlines)
        incomingSnippet = (String(trimmedSnippet.prefix(8_001)), ProcessInfo.processInfo.systemUptime)
        estimatedStart = nil
        synchronizationMessage = trimmedSnippet.isEmpty ? "Atalho sem trecho: posição manual." : "Comparando trecho reconhecido com a letra…"
        await search(fromShortcut: true)
    }
    func startBackgroundExperiment() {
        guard running, activityOn else {
            backgroundMessage = "Inicie a letra e a Atividade ao Vivo primeiro."; return
        }
        if backgroundExperiment.active { return }
        experimentStarted = ProcessInfo.processInfo.systemUptime
        experimentFirstLine = max(0, index + 1)
        experimentLimit = min(limit, position + 300)
        backgroundExperiment.begin()
    }
    func stopBackgroundExperiment() {
        backgroundExperiment.finish(success: false)
        experimentStarted = nil
        backgroundMessage = "Experimento encerrado. Modo normal ativo."
    }
    private func saveTrack() {
        let defaults = UserDefaults.standard
        defaults.set(lrc, forKey: "baena.lrc")
        defaults.set(title, forKey: "baena.title")
        defaults.set(artist, forKey: "baena.artist")
    }
    private func updateIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = running && keepScreenAwake
    }
    func returnToForeground() { updateIdleTimer() }
    var limit: Double { max(30, (lines.last?.time ?? 0) + 10) }
    var index: Int { lines.lastIndex(where: { $0.time <= position + compensation }) ?? -1 }
    var current: String { index >= 0 ? lines[index].text : "Aguardando primeira linha…" }
    var next: String { lines.indices.contains(index + 1) ? lines[index + 1].text : "" }
    var clock: String { String(format: "%02d:%02d", Int(position) / 60, Int(position) % 60) }
    var content: LyricsAttributes.ContentState {
        .init(current: String(current.prefix(300)), next: String(next.prefix(300)), status: activityStatus)
    }
    func search(useSaved: Bool = true, fromShortcut: Bool = false) async {
        guard !busy else { return }
        pendingShortcutStart = fromShortcut && autoStartFromShortcut
        if !fromShortcut {
            incomingSnippet = nil; estimatedStart = nil
            synchronizationMessage = "Busca manual: ajuste a posição ao áudio."
        }
        requestedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        requestedArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        if useSaved && restoreSaved(title: requestedTitle, artist: requestedArtist) { return }
        guard Date() >= retryAfter else { pendingShortcutStart = false; message = "Aguarde antes de repetir a busca."; return }
        guard !title.trimmingCharacters(in: .whitespaces).isEmpty, !artist.trimmingCharacters(in: .whitespaces).isEmpty else { pendingShortcutStart = false; message = "Preencha música e artista."; return }
        busy = true; results = []; message = "Buscando no LRCLIB…"
        defer {
            busy = false
            if results.isEmpty {
                pendingShortcutStart = false
                incomingSnippet = nil
                synchronizationMessage = "Busca sem letra selecionada. Nenhuma estimativa aplicada."
            }
        }
        var components = URLComponents(string: "https://lrclib.net/api/search")!
        components.queryItems = [.init(name: "track_name", value: title), .init(name: "artist_name", value: artist)]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 20
        request.setValue("BaenaLetras/0.8 (local prototype)", forHTTPHeaderField: "Lrclib-Client")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            if http.statusCode == 429 || http.statusCode == 503 {
                let delay = max(1, Double(http.value(forHTTPHeaderField: "Retry-After") ?? "60") ?? 60)
                retryAfter = Date().addingTimeInterval(delay)
                message = "Serviço ocupado. Aguarde \(Int(delay)) segundos."; return
            }
            guard http.statusCode == 200 else { message = "Falha na busca: HTTP \(http.statusCode)."; return }
            results = try JSONDecoder().decode([Track].self, from: data).filter { !($0.syncedLyrics ?? "").isEmpty }
            message = results.isEmpty ? "Sem letra sincronizada. Tente outra versão ou cole um LRC." : "Selecione pela duração da faixa no YouTube Music."
        } catch { message = "Não foi possível buscar: \(error.localizedDescription)" }
    }
    func choose(_ track: Track) {
        guard !LRC.parse(track.syncedLyrics ?? "").isEmpty else {
            pendingShortcutStart = false
            incomingSnippet = nil
            message = "Esta versão não tem tempos válidos. Escolha outra gravação."
            return
        }
        let lookupTitle = requestedTitle.isEmpty ? track.trackName : requestedTitle
        let lookupArtist = requestedArtist.isEmpty ? track.artistName : requestedArtist
        savedSelectionID = nil
        title = track.trackName; artist = track.artistName; lrc = track.syncedLyrics ?? ""
        let shouldStart = pendingShortcutStart
        let snippet = incomingSnippet
        apply(); results = []
        incomingSnippet = snippet
        pendingShortcutStart = shouldStart
        defer { finishShortcutSelection() }
        guard !lines.isEmpty, (track.syncedLyrics?.utf8.count ?? 0) <= 200_000 else { return }
        let key = SavedLyricsLibrary.key(title: lookupTitle, artist: lookupArtist)
        savedLibrary.remember(SavedLyric(id: key, title: title, artist: artist, album: track.albumName,
            duration: track.duration, lrc: lrc, compensation: compensation))
        savedSelectionID = key; usingSavedVersion = true; persistLibrary()
    }
    func apply() {
        pendingShortcutStart = false
        incomingSnippet = nil; estimatedStart = nil
        synchronizationMessage = "Posição manual. Envie um trecho pelo atalho para tentar estimar o início."
        let parsed = LRC.parse(lrc)
        guard !parsed.isEmpty else { message = "Use uma letra LRC com tempos [00:05.00]."; return }
        savedSelectionID = nil; usingSavedVersion = false
        pause(); endActivity(); lines = parsed; position = 0; compensation = 0
        saveTrack()
        message = "Letra pronta. Inicie o áudio e a letra manualmente."
    }
    func demo() {
        title = "Demonstração"; artist = "Sem áudio"
        lrc = "[00:00.00]Vamos testar a sincronização\n[00:04.00]Esta é uma demonstração sem áudio\n[00:08.00]Ajuste o atraso no aplicativo\n[00:12.00]A letra usa um relógio manual\n[00:16.00]Fim do teste"
        apply()
    }
    func toggle() {
        guard !lines.isEmpty else { return }
        if running { pause(); return }
        if position >= limit { position = 0 }
        anchor = ProcessInfo.processInfo.systemUptime - position
        running = true; updateIdleTimer(); activityStatus = "Sincronização manual"
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        publish()
    }
    private func tick() {
        guard running else { return }
        position = min(limit, max(0, ProcessInfo.processInfo.systemUptime - anchor))
        if let started = experimentStarted {
            if backgroundExperiment.active {
                let count = max(0, index + 1 - experimentFirstLine)
                let total = max(1, lines.filter { $0.time >= 0 && $0.time <= experimentLimit + compensation }.count - experimentFirstLine)
                backgroundExperiment.report(delivered: count, total: total)
                if ProcessInfo.processInfo.systemUptime - started >= 300 || position >= limit {
                    backgroundExperiment.finish(success: true)
                    experimentStarted = nil
                    backgroundMessage = "Teste concluído: fim da faixa ou limite de 5 minutos."
                    if UIApplication.shared.applicationState == .background { pause(); return }
                }
            }
        }
        if position >= limit { pause() } else { publish() }
    }
    func pause() {
        if experimentStarted != nil {
            backgroundExperiment.finish(success: false)
            experimentStarted = nil
            backgroundMessage = "Teste encerrado ao pausar."
        }
        if running { position = min(limit, max(0, ProcessInfo.processInfo.systemUptime - anchor)) }
        timer?.invalidate(); timer = nil; running = false; updateIdleTimer()
        activityStatus = "Pausada · controle manual"; publish()
    }
    func pauseForBackground() {
        if backgroundExperiment.active && running {
            activityStatus = "Teste experimental em segundo plano"
            publish()
            return
        }
        pause()
        activityStatus = "Teste pausado · volte ao app"
        message = "Teste pausado ao deixar o app. Volte e toque em Iniciar letra; ajuste o tempo se o áudio continuou."
        publish()
    }
    func seek(_ value: Double) {
        estimatedStart = nil
        position = max(0, min(limit, value)); anchor = ProcessInfo.processInfo.systemUptime - position; publish()
    }
    func publish() {
        guard let activity, content != lastState else { return }
        let snapshot = content
        lastState = snapshot
        Task { await activity.update(ActivityContent(state: snapshot, staleDate: Date().addingTimeInterval(30))) }
    }
    func startActivity() {
        guard !lines.isEmpty else { message = "Carregue uma letra primeiro."; return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { message = "Atividades ao Vivo estão desativadas nos Ajustes do iPhone."; return }
        if activity != nil { publish(); return }
        do {
            for old in Activity<LyricsAttributes>.activities { Task { await old.end(nil, dismissalPolicy: .immediate) } }
            let snapshot = content
            activity = try Activity.request(attributes: LyricsAttributes(song: title, artist: artist), content: ActivityContent(state: snapshot, staleDate: Date().addingTimeInterval(30)), pushType: nil)
            lastState = snapshot; activityOn = true
            message = "Atividade iniciada. Verifique a tela bloqueada e o CarPlay com o carro parado."
        } catch { message = "Falha ao iniciar atividade: \(error.localizedDescription)" }
    }
    func endActivity() {
        if experimentStarted != nil || backgroundExperiment.active { stopBackgroundExperiment() }
        let existing = activity
        activity = nil; lastState = nil; activityOn = false
        if let existing { Task { await existing.end(nil, dismissalPolicy: .immediate) } }
    }
}
