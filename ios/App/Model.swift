import SwiftUI

@MainActor
final class Model: ObservableObject {
    @Published var lines: [Card] = []
    @Published var reading = false
    @Published var engineReady = false
    @Published var tab = 0
    @Published var area = Area(rawValue: UserDefaults.standard.string(forKey: "area") ?? "") ?? .auto { didSet { UserDefaults.standard.set(area.rawValue, forKey: "area"); server.setArea(area) } }
    @Published var style = OverlayStyle() { didSet { saveStyle(); draw() } }
    let window = OverlayWindow(), translator = Translator(), study = Study()
    private let engine = Engine(), server = LinkServer()
    private var cursor: Int? // battuta spiegata; nil = dal vivo

    init() {
        let d = UserDefaults.standard
        if let s = d.array(forKey: "style") as? [Bool], s.count == 4 { style = OverlayStyle(furigana: s[0], romaji: s[1], translation: s[2], words: s[3]) }
        study.onKnown = { [weak self] in self?.engine.setKnown($0) }
        server.onConnected = { ok in Task { @MainActor [weak self] in self?.reading = ok } }
        server.onLines = { l in Task { @MainActor [weak self] in self?.received(l) } }
        translator.onResult = { [weak self] jp, it in self?.translated(jp, it) }
        window.onPlaying = { [weak self] playing in Task { @MainActor in self?.explain(!playing) } }
        window.onSkip = { [weak self] d in Task { @MainActor in self?.step(d) } }
        server.setArea(area)
        server.start()
        engine.start { [weak self] ok in self?.engineReady = ok; self?.draw() }
        draw()
    }

    private func saveStyle() { UserDefaults.standard.set([style.furigana, style.romaji, style.translation, style.words], forKey: "style") }

    private func received(_ l: [ScreenLine]) { engine.push(l) { [weak self] c in self?.add(c) } }

    func add(_ c: Card) {
        if c.up == true, lines.last?.id == c.id { lines[lines.count - 1] = c } else { lines.append(c) }
        if lines.count > 200 { lines.removeFirst(); if let i = cursor { cursor = max(0, i - 1) } }
        translator.translate(c.jp)
        if cursor == nil { draw() }
    }

    private func translated(_ jp: String, _ it: String) {
        guard let i = lines.lastIndex(where: { $0.jp == jp }) else { return }
        lines[i].it = it
        if cursor == nil || cursor == i { draw() }
    }

    private func explain(_ on: Bool) {
        cursor = on && !lines.isEmpty ? lines.count - 1 : nil
        if let i = cursor { study.add(lines[i], open: false) } // ciò che ti fermi a capire finisce tra le tue battute
        draw()
    }

    private func step(_ d: Int) {
        guard !lines.isEmpty else { return }
        cursor = min(lines.count - 1, max(0, (cursor ?? lines.count - 1) + d))
        window.setPaused(true)
        draw()
    }

    func draw() {
        let i = cursor ?? lines.count - 1, c = lines.indices.contains(i) ? lines[i] : nil
        window.show(OverlayRenderer.image(c, explain: cursor != nil, position: "\(i + 1)/\(lines.count)", style: style))
        if let c { engine.onScreen(c) }
    }

    func open(_ c: Card) { study.add(c, open: true); tab = 1 }

    func demo() {
        for (i, t) in ["絶対に諦めない！", "お前はもう死んでいる。", "日本語が話せるようになりたいです。"].enumerated() {
            engine.card(t) { [weak self] c in
                var c = c
                c.id = 1000 + i
                c.it = ["Non mi arrenderò mai!", "Tu sei già morto.", "Voglio arrivare a parlare giapponese."][i]
                self?.lines.append(c)
                self?.draw()
            }
        }
    }
}
