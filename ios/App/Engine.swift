import Foundation
import JavaScriptCore

/// Istruzioni restituite da web/live.js. Ogni campo assente significa "nessun cambiamento".
struct Effects: Decodable {
    struct Save: Decodable { var jp, it: String }
    var scene: Drawing?
    var translate: String?
    var save: Save?
    var pause: Bool?
    var lines: [LineRow]?
    var options: [LiveOption]?
    var read: ReadConfig?
    var store: String?
}

struct LineRow: Decodable, Identifiable { var id: Int; var jp, it: String }

struct LiveOption: Decodable, Identifiable {
    struct Choice: Decodable, Identifiable { var id, label: String }
    var id, label: String
    var on: Bool?
    var value: String?
    var choices: [Choice]?
}

/// Esegue la logica della finestrella, la stessa usata dalla pagina di studio.
final class Engine {
    private let queue = DispatchQueue(label: "nihongo.engine", qos: .userInitiated)
    private var live: JSValue?, js: JSContext?

    func start(root: URL, _ done: @escaping (Bool) -> Void) {
        queue.async {
            func text(_ n: String) -> String { (try? String(contentsOf: root.appendingPathComponent(n), encoding: .utf8)) ?? "" }
            let c = JSContext()
            c?.exceptionHandler = { _, e in NSLog("motore: %@", e?.toString() ?? "") }
            c?.evaluateScript(text("core.js"))
            c?.evaluateScript(text("live.js"))
            self.js = c
            self.live = c?.evaluateScript("Live")
            let ok = self.live?.invokeMethod("init", withArguments: [text("words.json"), text("grammar.json")])
            let good = ok?.isBoolean == true && ok?.toBool() == true
            DispatchQueue.main.async { done(good) }
        }
    }

    func send(_ type: String, _ json: String, _ done: @escaping (Effects) -> Void) {
        queue.async {
            guard let v = self.live?.invokeMethod("event", withArguments: [type, json]), v.isString, let s = v.toString() else { return }
            do {
                let e = try JSONDecoder().decode(Effects.self, from: Data(s.utf8))
                DispatchQueue.main.async { done(e) }
            } catch { NSLog("istruzioni non valide: %@", "\(error)") }
        }
    }
}
