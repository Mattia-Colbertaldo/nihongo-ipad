import Foundation
import Network

/// Una riga di testo letta sullo schermo. Coordinate in frazioni dello schermo, origine in alto a sinistra.
struct ScreenLine: Codable, Equatable {
    var t: String
    var x, y, w, h: Double
}

/// Dove cercare i sottotitoli.
enum Area: String, Codable, CaseIterable {
    case auto, bottom, right, full
    var rects: [CGRect] {
        let low = CGRect(x: 0, y: 0.68, width: 1, height: 0.32), side = CGRect(x: 0.76, y: 0.04, width: 0.24, height: 0.64)
        switch self {
        case .auto: return [low, side]
        case .bottom: return [low]
        case .right: return [CGRect(x: 0.72, y: 0, width: 0.28, height: 1)]
        case .full: return [CGRect(x: 0, y: 0, width: 1, height: 1)]
        }
    }
}

struct LinkMessage: Codable {
    var lines: [ScreenLine]?
    var area: Area?
}

/// Messaggi JSON separati da a capo su una connessione interna all'iPad (127.0.0.1).
/// Serve perché con un Apple ID gratuito app ed estensione non possono contare su un App Group condiviso.
final class LinkPipe {
    static let port: NWEndpoint.Port = 49217
    let connection: NWConnection
    var onMessage: ((LinkMessage) -> Void)?
    private var buffer = Data()

    init(_ c: NWConnection) { connection = c }

    func send(_ m: LinkMessage) {
        guard var d = try? JSONEncoder().encode(m) else { return }
        d.append(10)
        connection.send(content: d, completion: .contentProcessed { _ in })
    }

    func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, error in
            guard let self else { return }
            if let data { self.buffer.append(data) }
            while let i = self.buffer.firstIndex(of: 10) {
                let line = Data(self.buffer[self.buffer.startIndex..<i])
                self.buffer = Data(self.buffer[self.buffer.index(after: i)...])
                if let m = try? JSONDecoder().decode(LinkMessage.self, from: line) { self.onMessage?(m) }
            }
            if self.buffer.count > 262_144 { self.buffer.removeAll() }
            if done || error != nil { self.connection.cancel() } else { self.receive() }
        }
    }
}

/// Lato estensione: si collega all'app e riprova finché non risponde.
final class LinkClient {
    var onArea: ((Area) -> Void)?
    private let queue = DispatchQueue(label: "nihongo.link.client")
    private var pipe: LinkPipe?
    private var ready = false, stopped = false, port = LinkPipe.port
    private var last: LinkMessage?

    func start(port: NWEndpoint.Port = LinkPipe.port) { queue.async { self.port = port; self.stopped = false; self.connect() } }
    func stop() { queue.async { self.stopped = true; self.pipe?.connection.cancel() } }
    func send(_ m: LinkMessage) { queue.async { self.last = m; if self.ready { self.pipe?.send(m) } } }

    private func connect() {
        guard !stopped else { return }
        let c = NWConnection(host: "127.0.0.1", port: port, using: .tcp), p = LinkPipe(c)
        pipe = p
        p.onMessage = { [weak self] in if let a = $0.area { self?.onArea?(a) } }
        c.stateUpdateHandler = { [weak self, weak p] state in
            guard let self, let p, self.pipe === p else { return }
            switch state {
            case .ready:
                self.ready = true
                p.receive()
                if let l = self.last { p.send(l) }
            case .waiting, .failed, .cancelled:
                self.ready = false
                self.pipe = nil
                c.cancel()
                self.queue.asyncAfter(deadline: .now() + 1) { self.connect() }
            default: break
            }
        }
        c.start(queue: queue)
    }
}

/// Lato app: riceve le righe lette dall'estensione.
final class LinkServer {
    var onLines: (([ScreenLine]) -> Void)?
    var onConnected: ((Bool) -> Void)?
    private let queue = DispatchQueue(label: "nihongo.link.server")
    private var listener: NWListener?
    private var pipe: LinkPipe?
    private var area: Area = .auto, port = LinkPipe.port

    func start(port: NWEndpoint.Port = LinkPipe.port) { queue.async { self.port = port; self.listen() } }

    func setArea(_ a: Area) { queue.async { self.area = a; self.pipe?.send(LinkMessage(area: a)) } }

    private func listen() {
        if let l = listener, case .ready = l.state { return }
        listener?.cancel()
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: port)
        guard let l = try? NWListener(using: params) else { return retry() }
        listener = l
        l.newConnectionHandler = { [weak self] c in self?.accept(c) }
        l.stateUpdateHandler = { [weak self] s in if case .failed = s { self?.retry() } }
        l.start(queue: queue)
    }

    private func retry() { queue.asyncAfter(deadline: .now() + 2) { self.listen() } }

    private func accept(_ c: NWConnection) {
        pipe?.connection.cancel()
        let p = LinkPipe(c)
        pipe = p
        p.onMessage = { [weak self] in if let l = $0.lines { self?.onLines?(l) } }
        c.stateUpdateHandler = { [weak self, weak p] s in
            guard let self, let p, self.pipe === p else { return }
            switch s {
            case .ready:
                p.receive()
                p.send(LinkMessage(area: self.area))
                self.onConnected?(true)
            case .failed, .cancelled:
                self.pipe = nil
                self.onConnected?(false)
            default: break
            }
        }
        c.start(queue: queue)
    }
}
