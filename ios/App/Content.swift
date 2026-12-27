import CryptoKit
import Foundation

/// I file scaricabili: pagina di studio, parole, regole, aspetto e comportamento della finestrella.
/// Si aggiornano da soli dal ramo "contenuti" del repository; se una versione non funziona si torna a quella inclusa nell'app.
@MainActor
final class Content {
    struct Manifest: Codable, Equatable { var n: Int; var api: Int; var files: [String: String] }
    enum Outcome { case none, ready, needsApp }
    enum Failure: Error { case download, invalid }

    /// Da aumentare solo quando i file scaricati richiedono funzioni native nuove (vedi tools/versione.js).
    static let api = 1
    static let bundled = Bundle.main.url(forResource: "web", withExtension: nil)!
    static let shared = Content(
        base: URL(string: "https://raw.githubusercontent.com/Mattia-Colbertaldo/nihongo-ipad/contenuti/web/")!,
        folder: .applicationSupportDirectory.appendingPathComponent("contenuti"))

    private(set) var root = Content.bundled
    private let base: URL, folder: URL, fm = FileManager.default
    private var bad: URL { folder.appendingPathComponent("scartate.json") }

    init(base: URL, folder: URL) {
        self.base = base
        self.folder = folder
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        activate()
    }

    private func manifest(_ dir: URL) -> Manifest? { (try? Data(contentsOf: dir.appendingPathComponent("versione.json"))).flatMap { try? JSONDecoder().decode(Manifest.self, from: $0) } }
    private func rejected() -> [Int] { (try? Data(contentsOf: bad)).flatMap { try? JSONDecoder().decode([Int].self, from: $0) } ?? [] }
    private var inside: Int { manifest(Self.bundled)?.n ?? 0 }

    /// La versione scaricata più recente e valida, se supera quella inclusa nell'app.
    private func newest() -> (n: Int, dir: URL)? {
        let no = rejected()
        return ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).compactMap { d -> (n: Int, dir: URL)? in
            guard d.lastPathComponent.hasPrefix("v"), let m = manifest(d), m.n > inside, m.api <= Self.api, !no.contains(m.n) else { return nil }
            return (m.n, d)
        }.max { $0.n < $1.n }
    }

    /// Passa alla versione migliore disponibile ed elimina le precedenti scaricate.
    func activate() {
        root = newest()?.dir ?? Self.bundled
        for d in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
            let name = d.lastPathComponent
            if name.hasPrefix("tmp-") || (name.hasPrefix("v") && name != root.lastPathComponent) { try? fm.removeItem(at: d) }
        }
    }

    /// Scarta la versione in uso perché non parte. Falso se è già quella inclusa nell'app.
    func reject() -> Bool {
        guard root != Self.bundled, let m = manifest(root) else { return false }
        try? JSONEncoder().encode(rejected() + [m.n]).write(to: bad)
        activate()
        return true
    }

    func check() async throws -> Outcome {
        let raw = try await fetch("versione.json"), m = try JSONDecoder().decode(Manifest.self, from: raw)
        guard m.n > max(inside, newest()?.n ?? 0), !rejected().contains(m.n) else { return newest().map { $0.dir != root } == true ? .ready : .none }
        guard m.api <= Self.api else { return .needsApp }
        let tmp = folder.appendingPathComponent("tmp-" + UUID().uuidString)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        do {
            for (name, hash) in m.files {
                guard name.range(of: "^[a-z0-9-]+\\.[a-z]+$", options: .regularExpression) != nil else { throw Failure.invalid }
                var d = (try? Data(contentsOf: root.appendingPathComponent(name))) ?? Data()
                if Self.sha(d) != hash { d = try await fetch(name) }
                guard Self.sha(d) == hash else { throw Failure.invalid } // file a metà o non ancora allineati: si riprova la prossima volta
                try d.write(to: tmp.appendingPathComponent(name))
            }
            try raw.write(to: tmp.appendingPathComponent("versione.json"))
            let dir = folder.appendingPathComponent("v\(m.n)")
            try? fm.removeItem(at: dir)
            try fm.moveItem(at: tmp, to: dir)
        } catch {
            try? fm.removeItem(at: tmp)
            throw error
        }
        return .ready
    }

    private func fetch(_ name: String) async throws -> Data {
        let (d, r) = try await URLSession.shared.data(for: URLRequest(url: base.appendingPathComponent(name), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20))
        if let h = r as? HTTPURLResponse, h.statusCode != 200 { throw Failure.download }
        return d
    }

    nonisolated static func sha(_ d: Data) -> String { SHA256.hash(data: d).map { String(format: "%02x", $0) }.joined() }
}
