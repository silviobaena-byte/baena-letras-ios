import SwiftUI

struct ContentView: View {
    @ObservedObject var model: LyricsModel
    @State private var clean = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if !clean {
                        Text("Versão 0.8 · widget Letras no CarPlay").font(.caption).foregroundStyle(.mint)
                        TextField("Música", text: $model.title).textFieldStyle(.roundedBorder)
                        TextField("Artista", text: $model.artist).textFieldStyle(.roundedBorder)
                        Button(model.busy ? "Buscando…" : "Buscar letra no LRCLIB") { Task { await model.search() } }
                            .buttonStyle(.borderedProminent).disabled(model.busy)
                        if model.usingSavedVersion {
                            Button("Escolher outra versão da letra") { Task { await model.chooseAnotherVersion() } }
                                .buttonStyle(.bordered)
                        }
                        ForEach(model.results) { track in
                            Button { model.choose(track) } label: {
                                VStack(alignment: .leading) {
                                    Text(track.trackName).bold()
                                    Text("\(track.albumName) · \(track.durationLabel)").font(.caption)
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }.buttonStyle(.bordered)
                        }
                        Text(model.message).font(.caption).foregroundStyle(.secondary)
                    }
                    VStack(spacing: 24) {
                        Text(model.title).font(.headline).foregroundStyle(.mint)
                        Text(model.current).font(.largeTitle.bold()).multilineTextAlignment(.center).frame(minHeight: 130)
                        Text(model.next).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity).padding(24).background(.mint.opacity(0.08), in: RoundedRectangle(cornerRadius: 24))
                    Text(model.synchronizationMessage).font(.caption).foregroundStyle(.mint).multilineTextAlignment(.center)
                    Text(model.clock).monospacedDigit()
                    HStack {
                        Button("−5 s") { model.seek(model.position - 5) }
                        Button(model.running ? "Pausar" : "Iniciar CarPlay") {
                            if model.running { model.pause() } else { model.startCarPlay() }
                        }.buttonStyle(.borderedProminent).disabled(model.lines.isEmpty)
                        Button("+5 s") { model.seek(model.position + 5) }
                    }.buttonStyle(.bordered)
                    Text(model.backgroundMessage).font(.caption).foregroundStyle(.secondary)
                    Slider(value: Binding(get: { model.position }, set: { model.seek($0) }), in: 0...model.limit)
                    Text("Compensação: \(model.compensation, specifier: "%.1f") s")
                    Slider(value: $model.compensation, in: -10...10, step: 0.1).onChange(of: model.compensation) { _, _ in model.publish() }
                    if !clean {
                        DisclosureGroup("Widget Letras no CarPlay") {
                            Text("No iPhone: Ajustes → Geral → CarPlay → seu carro → Widgets. Adicione Baena Letras. Na central, deslize até a área de widgets e toque em Letras para iniciar ou retomar a letra já carregada.")
                                .font(.caption).foregroundStyle(.secondary)
                            Text("Os botões controlam somente a letra. Não abrem o YouTube Music nem reconhecem uma nova música. A execução com tela bloqueada depende do aceite do iOS.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Toggle("Iniciar CarPlay ao receber do atalho", isOn: $model.autoStartFromShortcut)
                        Text("Com a opção ligada, a letra salva começa ao chegar pelo atalho. Em uma busca nova, começa após escolher a gravação. Com trecho recebido, tenta estimar o ponto inicial. Sem correspondência única, ajuste o tempo manualmente.")
                            .font(.caption).foregroundStyle(.secondary)
                        Toggle("Manter tela acesa durante a letra", isOn: $model.keepScreenAwake)
                        Text("Impede o bloqueio automático enquanto a letra avança. Para bloquear, aguarde o aviso de segundo plano aceito pelo iOS.")
                            .font(.caption).foregroundStyle(.secondary)
                        Text("Positivo adianta; negativo atrasa. Pause também no YouTube Music.").font(.caption).foregroundStyle(.secondary)
                        Button("Iniciar Atividade ao Vivo / testar CarPlay") { model.startActivity() }.buttonStyle(.bordered)
                        if model.activityOn { Button("Encerrar atividade") { model.endActivity() } }
                        DisclosureGroup("Teste experimental com tela bloqueada") {
                            Text("Teste opcional de uma faixa, até 5 minutos. O iOS pode recusar ou interromper. Não acompanha o YouTube Music automaticamente e não garante execução contínua.")
                                .font(.caption).foregroundStyle(.orange)
                            Text(model.backgroundMessage).font(.caption)
                            Button("Solicitar teste em segundo plano") { model.startBackgroundExperiment() }
                            Button("Encerrar experimento") { model.stopBackgroundExperiment() }
                        }
                        Text("No modo normal, este teste pausa ao deixar o app. Não acompanha pausas ou trocas no YouTube Music. CarPlay testado neste aparelho; o experimento pode ser interrompido pelo iOS.").font(.caption).foregroundStyle(.orange)
                        DisclosureGroup("Colar letra LRC") {
                            TextEditor(text: $model.lrc).frame(height: 160).font(.system(.caption, design: .monospaced))
                            Button("Aplicar letra") { model.apply() }
                        }
                        Button("Carregar demonstração sem áudio") { model.demo() }
                    }
                }.padding()
            }
            .navigationTitle("Baena Letras")
            .toolbar { Button(clean ? "Controles" : "Tela limpa") { clean.toggle() } }
            .tint(.mint)
        }
    }
}
