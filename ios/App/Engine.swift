import Foundation
import JavaScriptCore

struct Card: Codable, Equatable {
    struct Seg: Codable, Equatable { var s, r, o: String }
    struct Word: Codable, Equatable { var w, r, g, f, l, s: String }
    struct Rule: Codable, Equatable { var t, e: String }
    var id: Int?
    var up: Bool?
    var jp, rom: String
    var segs: [Seg]
    var words: [Word]
    var rules: [Rule]
    var it: String?
}

/// Usa lo stesso motore della parte di studio (web/core.js e web/live.js), così analisi e regole coincidono.
final class Engine {
    private let queue = DispatchQueue(label: "nihongo.engine", qos: .userInitiated)
    private var live: JSValue?, js: JSContext?

    static func web(_ name: String) -> URL? { Bundle.main.url(forResource: "web", withExtension: nil)?.appendingPathComponent(name) }

    func start(_ done: @escaping (Bool) -> Void) {
        queue.async {
            func text(_ n: String) -> String { Self.web(n).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "" }
            let c = JSContext()
            c?.exceptionHandler = { _, e in NSLog("motore: %@", e?.toString() ?? "") }
            c?.evaluateScript(text("core.js"))
            c?.evaluateScript(text("live.js"))
            self.js = c
            self.live = c?.evaluateScript("Live")
            let ok = self.live?.invokeMethod("init", withArguments: [text("words.json"), text("grammar.json")])?.toBool() ?? false
            DispatchQueue.main.async { done(ok) }
        }
    }

    func setKnown(_ json: String) { queue.async { self.live?.invokeMethod("setKnown", withArguments: [json]) } }
    func reset() { queue.async { self.live?.invokeMethod("reset", withArguments: []) } }

    func push(_ lines: [ScreenLine], _ done: @escaping (Card) -> Void) {
        queue.async {
            guard let d = try? JSONEncoder().encode(lines), let s = String(data: d, encoding: .utf8) else { return }
            self.finish(self.live?.invokeMethod("push", withArguments: [s]), done)
        }
    }

    func card(_ text: String, _ done: @escaping (Card) -> Void) {
        queue.async { self.finish(self.live?.invokeMethod("card", withArguments: [text]), done) }
    }

    /// Comunica che cosa mostra la finestrella, per non rileggere sé stessi.
    func onScreen(_ c: Card) {
        queue.async {
            let t = [c.jp] + c.words.flatMap { [$0.w, $0.r, $0.f] }.filter { !$0.isEmpty }
            guard let d = try? JSONEncoder().encode(t), let s = String(data: d, encoding: .utf8) else { return }
            self.live?.invokeMethod("onScreen", withArguments: [s])
        }
    }

    private func finish(_ v: JSValue?, _ done: @escaping (Card) -> Void) {
        guard let s = v?.toString(), !s.isEmpty, let c = try? JSONDecoder().decode(Card.self, from: Data(s.utf8)) else { return }
        DispatchQueue.main.async { done(c) }
    }
}
