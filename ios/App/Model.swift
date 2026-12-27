import SwiftUI

@MainActor
final class Model: ObservableObject {
    @Published var lines: [LineRow] = []
    @Published var options: [LiveOption] = []
    @Published var reading = false
    @Published var tab = 0
    @Published var update = Content.Outcome.none
    let window = OverlayWindow(), translator = Translator(), study = Study()
    private let engine = Engine(), server = LinkServer(), content = Content.shared
    private var known = "{}", checked = Date.distantPast, cold = true, inFront = true

    init() {
        study.onKnown = { [weak self] in self?.known = $0; self?.send("known", $0) }
        study.onBroken = { [weak self] in self?.fallBack() }
        server.onConnected = { ok in Task { @MainActor [weak self] in self?.reading = ok } }
        server.onLines = { l in Task { @MainActor [weak self] in self?.send("lines", Study.json(l)) } }
        translator.onResult = { [weak self] jp, it in self?.send("translated", Study.json(["jp": jp, "it": it])) }
        window.onPlaying = { [weak self] p in self?.send("play", "\(p)") }
        window.onSkip = { [weak self] d in self?.send("skip", "\(d)") }
        server.start()
        load()
    }

    private func load() {
        study.show(content.root)
        engine.start(root: content.root) { [weak self] ok in
            guard let self else { return }
            guard ok else { return self.fallBack() }
            self.send("start", UserDefaults.standard.string(forKey: "live") ?? "null")
            self.send("known", self.known)
            self.send("front", "\(self.inFront)")
            if ProcessInfo.processInfo.arguments.contains("-demo") { self.send("demo", "null") }
        }
    }

    private func fallBack() { if content.reject() { load() } }

    /// Cerca una versione nuova. All'apertura la usa subito, più tardi la propone per non interrompere.
    func checkForUpdate() async {
        guard Date().timeIntervalSince(checked) > 60 else { return }
        checked = Date()
        let first = cold
        cold = false
        guard let r = try? await content.check() else { return }
        if r == .ready, first, !window.active { applyUpdate() } else { update = r }
    }

    func applyUpdate() {
        update = .none
        content.activate()
        load()
    }

    /// Con l'app a tutto schermo non si leggono sottotitoli: si leggerebbe la nostra stessa pagina.
    func front(_ on: Bool) { inFront = on; send("front", "\(on)") }

    func set(_ o: LiveOption, _ value: String) { send("option", Study.json(["id": o.id, "value": value])) }

    func open(_ r: LineRow) { study.add(r.jp, r.it, open: true); tab = 1 }

    private func send(_ type: String, _ json: String) { engine.send(type, json) { [weak self] in self?.apply($0) } }

    private func apply(_ e: Effects) {
        if let s = e.scene { window.show(OverlayRenderer.image(s)) }
        if let l = e.lines { lines = l }
        if let o = e.options { options = o }
        if let r = e.read { server.setConfig(r) }
        if let s = e.store { UserDefaults.standard.set(s, forKey: "live") }
        if e.pause == true { window.setPaused(true) }
        if let s = e.save { study.add(s.jp, s.it, open: false) }
        if let t = e.translate { translator.translate(t) }
    }
}
