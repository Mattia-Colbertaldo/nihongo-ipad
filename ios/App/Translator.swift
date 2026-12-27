import SwiftUI
import Translation

/// Traduzione giapponese → italiano fatta sull'iPad, senza internet e senza chiavi.
@MainActor
final class Translator: ObservableObject {
    enum Status { case checking, ready, download, unsupported }
    @Published var config: TranslationSession.Configuration?
    @Published var status = Status.checking
    var onResult: ((String, String) -> Void)?
    private var cache: [String: String] = [:], feed: AsyncStream<String>.Continuation?, waiting: String?
    private let ja = Locale.Language(identifier: "ja"), it = Locale.Language(identifier: "it")

    func begin() async {
        await check()
        if status != .unsupported, config == nil { config = .init(source: ja, target: it) }
    }

    func check() async {
        switch await LanguageAvailability().status(from: ja, to: it) {
        case .installed: status = .ready
        case .supported: status = .download
        default: status = .unsupported
        }
    }

    func askDownload() { if config == nil { config = .init(source: ja, target: it) } else { config?.invalidate() } }

    func translate(_ t: String) {
        if let c = cache[t] { onResult?(t, c) } else { waiting = t; feed?.yield(t) }
    }

    func serve(_ session: TranslationSession) async {
        let (stream, c) = AsyncStream.makeStream(of: String.self, bufferingPolicy: .bufferingNewest(2))
        feed = c
        do { try await session.prepareTranslation() } catch { await check(); return }
        await check()
        if let w = waiting { c.yield(w) } // battuta arrivata prima che la traduzione fosse pronta
        for await t in stream {
            guard let r = try? await session.translate(t) else { continue }
            if cache.count > 400 { cache.removeAll() }
            cache[t] = r.targetText
            if waiting == t { waiting = nil }
            onResult?(t, r.targetText)
        }
    }
}
