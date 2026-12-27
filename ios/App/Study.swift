import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// La parte di studio: la stessa pagina web, servita dai file dentro l'app.
@MainActor
final class Study: NSObject, WKURLSchemeHandler, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    var onKnown: ((String) -> Void)?
    private var loaded = false, pending: [String] = []
    private nonisolated static let store = URL.applicationSupportDirectory.appendingPathComponent("progressi.json")

    lazy var web: WKWebView = {
        let c = WKWebViewConfiguration()
        c.setURLSchemeHandler(self, forURLScheme: "nihongo")
        // la copia su file protegge i progressi se il sistema svuota la memoria del browser interno
        let saved = (try? String(contentsOf: Self.store, encoding: .utf8)) ?? ""
        let bridge = """
        (() => { const p = (k, o) => webkit.messageHandlers[k].postMessage(o);
          window.nihongoNative = {copy: t => p('copy', t), save: (n, t) => p('save', {n, t}), state: (s, k) => p('state', {s, k})};
          try { const K = 'nihongo-puntate-1', S = \(Self.literal(saved)); if (S && !localStorage.getItem(K)) localStorage.setItem(K, S); } catch {} })();
        """
        c.userContentController.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        for n in ["copy", "save", "state"] { c.userContentController.add(self, name: n) }
        let w = WKWebView(frame: .zero, configuration: c)
        w.navigationDelegate = self
        w.uiDelegate = self
        w.scrollView.contentInsetAdjustmentBehavior = .never
        w.load(URLRequest(url: URL(string: "nihongo://app/index.html")!))
        return w
    }()

    nonisolated static func literal(_ s: String) -> String { (try? JSONEncoder().encode(s)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\"" }

    func add(_ c: Card, open: Bool) {
        let js = "window.nihongoLine?.(\(Self.literal(c.jp)), \(Self.literal(c.it ?? "")), \(open))"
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
        guard let u = task.request.url, let root = Engine.web(""), case let f = root.appendingPathComponent(u.path).standardizedFileURL,
              f.path.hasPrefix(root.standardizedFileURL.path), let d = try? Data(contentsOf: f) else { return task.didFailWithError(URLError(.fileDoesNotExist)) }
        let types = ["html": "text/html", "js": "text/javascript", "css": "text/css", "json": "application/json", "png": "image/png", "webmanifest": "application/manifest+json"]
        let r = HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": (types[f.pathExtension] ?? "text/plain") + "; charset=utf-8", "Content-Length": "\(d.count)"])!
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
