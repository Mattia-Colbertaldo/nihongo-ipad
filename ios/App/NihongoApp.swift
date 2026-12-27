import ReplayKit
import SwiftUI
import Translation

@main
struct NihongoApp: App {
    @StateObject private var model = Model()
    var body: some Scene { WindowGroup { RootView(model: model, translator: model.translator, window: model.window) } }
}

struct RootView: View {
    @ObservedObject var model: Model
    @ObservedObject var translator: Translator
    @ObservedObject var window: OverlayWindow

    var body: some View {
        VStack(spacing: 0) {
            Picker("Sezione", selection: $model.tab) { Text("Guarda").tag(0); Text("Studia").tag(1) }
                .pickerStyle(.segmented).frame(maxWidth: 420).padding(10)
            // le due sezioni restano entrambe vive: la finestrella ha bisogno della sua vista sempre presente
            ZStack {
                WatchView(model: model, translator: translator, window: window).opacity(model.tab == 0 ? 1 : 0).allowsHitTesting(model.tab == 0).accessibilityHidden(model.tab != 0)
                StudyView(study: model.study).ignoresSafeArea(edges: .bottom).opacity(model.tab == 1 ? 1 : 0).allowsHitTesting(model.tab == 1).accessibilityHidden(model.tab != 1)
            }
        }
        .tint(Color(red: 0.84, green: 0.16, blue: 0.16))
        .task { await translator.begin() }
        .translationTask(translator.config) { await translator.serve($0) }
        .onAppear {
            let a = ProcessInfo.processInfo.arguments
            if a.contains("-demo") { model.demo() }
            if a.contains("-studia") { model.tab = 1 }
        }
    }
}

struct WatchView: View {
    @ObservedObject var model: Model
    @ObservedObject var translator: Translator
    @ObservedObject var window: OverlayWindow

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                LayerHost(view: window.view).aspectRatio(OverlayRenderer.size.width / OverlayRenderer.size.height, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 14)).frame(maxWidth: 760)
                    .accessibilityLabel("Anteprima della finestrella")
                if translator.status == .download {
                    HStack { Text("Per la traduzione servono le lingue giapponese e italiano di Apple.").frame(maxWidth: .infinity, alignment: .leading); Button("Scarica") { translator.askDownload() }.buttonStyle(.bordered) }
                } else if translator.status == .unsupported {
                    Text("Su questo iPad manca la traduzione dal giapponese all'italiano: restano lettura, parole e regole.")
                }
                step(1, model.reading ? "Lettura dello schermo attiva" : "Attiva la lettura dello schermo", "Tocca il pulsante, scegli Nihongo e avvia la trasmissione. Il testo viene letto sull'iPad e nessuna immagine esce da qui.") {
                    BroadcastButton().frame(width: 60, height: 60).background(model.reading ? Color.green : Color(red: 0.84, green: 0.16, blue: 0.16), in: Circle())
                }
                step(2, window.active ? "Finestrella aperta" : "Apri la finestrella", "Poi passa a Netflix o Telegram con i sottotitoli in giapponese. Spostala dove non copre il testo.") {
                    Button(window.active ? "Chiudi" : "Apri") { window.active ? window.stop() : window.start() }.buttonStyle(.borderedProminent).controlSize(.large)
                }
                if let p = window.problem { Text(p).foregroundStyle(.red) }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Mentre guardi").font(.headline)
                    Text("Pausa sulla finestrella: spiega la battuta parola per parola, con le regole, e la salva tra le tue. Indietro e avanti: battute vicine. Play: torna dal vivo. Il video si ferma solo dai comandi di Netflix o Telegram.")
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Dove sono i sottotitoli").font(.headline)
                    Picker("Dove sono i sottotitoli", selection: $model.area) { Text("Automatico").tag(Area.auto); Text("In basso").tag(Area.bottom); Text("A destra").tag(Area.right); Text("Ovunque").tag(Area.full) }.pickerStyle(.segmented)
                    Text("Che cosa mostrare").font(.headline).padding(.top, 8)
                    Toggle("Furigana", isOn: $model.style.furigana)
                    Toggle("Romaji", isOn: $model.style.romaji)
                    Toggle("Traduzione italiana", isOn: $model.style.translation)
                    Toggle("Parole che non sai ancora", isOn: $model.style.words)
                }
                if !model.lines.isEmpty {
                    Text("Battute lette").font(.headline)
                    ForEach(model.lines.suffix(40).reversed(), id: \.id) { c in
                        Button { model.open(c) } label: {
                            VStack(alignment: .leading, spacing: 3) { Text(c.jp).font(.title3.bold()); Text(c.it ?? "").foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Divider()
                    }
                }
            }.padding(20).frame(maxWidth: 800).frame(maxWidth: .infinity)
        }
    }

    private func step(_ n: Int, _ title: String, _ text: String, @ViewBuilder _ control: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) { Text("\(n). \(title)").font(.title3.bold()); Text(text).foregroundStyle(.secondary) }.frame(maxWidth: .infinity, alignment: .leading)
            control()
        }
    }
}

struct LayerHost: UIViewRepresentable {
    let view: LayerView
    func makeUIView(context: Context) -> LayerView { view }
    func updateUIView(_ v: LayerView, context: Context) {}
}

struct BroadcastButton: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let v = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 60, height: 60))
        // chi installa l'app può cambiarne l'identificativo: lo leggo dall'estensione inclusa
        let ext = Bundle.main.builtInPlugInsURL.flatMap { try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil) }?.first { $0.pathExtension == "appex" }
        v.preferredExtension = ext.flatMap { Bundle(url: $0)?.bundleIdentifier }
        v.showsMicrophoneButton = false
        for case let b as UIButton in v.subviews { b.imageView?.tintColor = .white; b.accessibilityLabel = "Avvia la lettura dello schermo" }
        return v
    }
    func updateUIView(_ v: RPSystemBroadcastPickerView, context: Context) {}
}
