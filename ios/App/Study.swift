import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// La parte di studio: la stessa pagina web, servita dai file dentro l'app.
@MainActor
final class Study: NSObject, WKURLSchemeHandler, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    var onKnown: ((String) -> Void)?
    var onBroken: (() -> Void)?
    private var loaded = false, pending: [String] = [], root = Content.bundled, visit = 0
    private nonisolated static let store = URL.applicationSupportDirectory.appendingPathComponent("progressi.json")

    lazy var web: WKWebView = {
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(self, forURLScheme: "nihongo")
        // la copia su file protegge i progressi se il sistema svuota la memoria del browser interno
        let saved = (try? String(contentsOf: Self.store, encoding: .utf8)) ?? ""
        let bridge = """
        (() => { const p = (k, o) => webkit.messageHandlers[k].postMessage(o);
          window.nihongoNative = {copy: t => p('copy', t), save: (n, t) => p('save', {n, t}), state: (s, k) => p('state', {s, k})};
          try { const K = 'nihongo-puntate-1', S = \(Self.json(saved)); if (S && !localStorage.getItem(K)) localStorage.setItem(K, S); } catch {} })();
        """
        c.userContentController.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        for n in ["copy", "save", "state"] { c.userContentController.add(self, name: n) }
        let w = WKWebView(frame: .zero, configuration: c)
        w.navigationDelegate = self
        w.uiDelegate = self
        w.scrollView.contentInsetAdjustmentBehavior = .never
        return w
    }()

    /// Apre la pagina dai file indicati. Se entro 45 secondi di attività non dà segni di vita, quella versione viene scartata.
    func show(_ r: URL) {
        root = r
        loaded = false
        visit += 1
        let v = visit
        web.load(URLRequest(url: URL(string: "nihongo://app/index.html")!, cachePolicy: .reloadIgnoringLocalCacheData))
        Task {
            for _ in 0..<45 { // a passi, così il tempo in sospensione conta al massimo come un secondo
                try? await Task.sleep(for: .seconds(1))
                if loaded || visit != v { return }
            }
            onBroken?()
        }
    }

    nonisolated static func json<T: Encodable>(_ v: T) -> String { (try? JSONEncoder().encode(v)).flatMap { String(data: $0, encoding: .utf8) } ?? "null" }

    func add(_ jp: String, _ it: String, open: Bool) {
        let js = "window.nihongoLine?.(\(Self.json(jp)), \(Self.json(it)), \(open))"
        loaded ? run(js) : pending.append(js)
    }

    private func run(_ js: String) { web.evaluateJavaScript(js, completionHandler: nil) }

    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        switch m.name {
        case "copy": UIPasteboard.general.string = m.body as? String
        case "save":
            guard let b = m.body as? [String: String], let n = b["n"], let t = b["t"] else { return }
            let f = FileManager.default.temporaryDirectory.appendingPathComponent((n as NSString).lastPathComponent)
            try? t.write(to: f, atomically: true, encoding: .utf8)
            let s = UIActivityViewController(activityItems: [f], applicationActivities: nil)
            s.popoverPresentationController?.sourceView = web
            s.popoverPresentationController?.sourceRect = CGRect(x: web.bounds.midX, y: web.bounds.midY, width: 1, height: 1)
            web.window?.rootViewController?.present(s, animated: true)
        case "state":
            guard let b = m.body as? [String: String], let s = b["s"] else { return }
            if !loaded { // la pagina è pronta quando manda il primo stato
                loaded = true
                pending.forEach(run)
                pending = []
            }
            onKnown?(b["k"] ?? "{}")
            DispatchQueue.global(qos: .utility).async {
                try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
                try? s.write(to: Self.store, atomically: true, encoding: .utf8)
            }
        default: break
        }
    }

    func webView(_ w: WKWebView, start task: WKURLSchemeTask) {
        guard let u = task.request.url, case let name = u.lastPathComponent, u.path == "/" + name,
              let d = (try? Data(contentsOf: root.appendingPathComponent(name))) ?? (try? Data(contentsOf: Content.bundled.appendingPathComponent(name))) else { return task.didFailWithError(URLError(.fileDoesNotExist)) }
        let types = ["html": "text/html", "js": "text/javascript", "css": "text/css", "json": "application/json", "png": "image/png", "webmanifest": "application/manifest+json"]
        let r = HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": (types[u.pathExtension] ?? "text/plain") + "; charset=utf-8", "Content-Length": "\(d.count)", "Cache-Control": "no-store"])!
        task.didReceive(r)
        task.didReceive(d)
        task.didFinish()
    }
    func webView(_ w: WKWebView, stop task: WKURLSchemeTask) {}

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler done: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        guard let u = a.request.url, u.scheme != "nihongo", u.scheme != "about" else { return done(.allow) }
        if a.navigationType == .linkActivated { UIApplication.shared.open(u) }
        done(.cancel)
    }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url, u.scheme == "https" { UIApplication.shared.open(u) }
        return nil
    }
}

struct StudyView: UIViewRepresentable {
    let study: Study
    func makeUIView(context: Context) -> WKWebView { study.web }
    func updateUIView(_ v: WKWebView, context: Context) {}
}
