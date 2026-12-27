import CoreMedia
import UIKit
import XCTest
@testable import Nihongo

final class NihongoTests: XCTestCase {
    private func engine() -> Engine {
        let e = Engine(), x = expectation(description: "motore")
        e.start(root: Bundle.main.url(forResource: "web", withExtension: nil)!) { ok in XCTAssertTrue(ok); x.fulfill() }
        wait(for: [x], timeout: 20)
        return e
    }

    private func send(_ e: Engine, _ type: String, _ json: String) -> Effects {
        var out: Effects?
        let x = expectation(description: type)
        e.send(type, json) { out = $0; x.fulfill() }
        wait(for: [x], timeout: 10)
        return out!
    }

    private let subtitle = Study.json([ScreenLine(t: "絶対に諦めない！", x: 0.3, y: 0.85, w: 0.4, h: 0.05)])

    func testLineGoesFromScreenToExplanation() {
        let e = engine(), s = send(e, "start", "null")
        XCTAssertEqual(s.read, ReadConfig())
        XCTAssertFalse(s.options!.isEmpty)
        XCTAssertEqual(send(e, "lines", subtitle).translate, "絶対に諦めない！")
        XCTAssertNil(send(e, "lines", subtitle).scene, "la stessa battuta non va ridisegnata")
        XCTAssertNotNil(send(e, "translated", Study.json(["jp": "絶対に諦めない！", "it": "Non mi arrenderò mai!"])).scene)
        let p = send(e, "play", "false")
        XCTAssertEqual(p.save?.it, "Non mi arrenderò mai!")
        XCTAssertNotNil(p.scene)
    }

    func testOverlayIsDrawn() {
        let e = engine()
        _ = send(e, "start", "null")
        for (name, s) in [("dal-vivo", send(e, "demo", "null")), ("spiegazione", send(e, "play", "false"))] {
            let i = OverlayRenderer.image(s.scene!)
            XCTAssertEqual(i.size.width / i.size.height, OverlayRenderer.aspect, accuracy: 0.01)
            XCTAssertNotNil(OverlayWindow.sample(i.cgImage!))
            let a = XCTAttachment(image: i)
            a.name = name
            a.lifetime = .keepAlways
            add(a)
        }
    }

    @MainActor
    func testUpdatesWithoutReinstalling() async throws {
        let fm = FileManager.default, tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString), site = tmp.appendingPathComponent("sito"), store = tmp.appendingPathComponent("archivio")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        try fm.copyItem(at: Content.bundled, to: site)
        func publish(_ css: String, add n: Int, api: Int = 1, hash: String? = nil) throws {
            var m = try JSONDecoder().decode(Content.Manifest.self, from: Data(contentsOf: Content.bundled.appendingPathComponent("versione.json")))
            m.n += n
            m.api = api
            m.files["style.css"] = hash ?? Content.sha(Data(css.utf8))
            try Data(css.utf8).write(to: site.appendingPathComponent("style.css"))
            try JSONEncoder().encode(m).write(to: site.appendingPathComponent("versione.json"))
        }
        func css(_ c: Content) throws -> String { try String(contentsOf: c.root.appendingPathComponent("style.css"), encoding: .utf8) }
        func outcome(_ c: Content) async throws -> Content.Outcome { try await c.check() }

        let c = Content(base: site, folder: store)
        let same = try await outcome(c)
        XCTAssertEqual(same, .none)
        try publish("uno", add: 1)
        let one = try await outcome(c)
        XCTAssertEqual(one, .ready)
        XCTAssertEqual(c.root, Content.bundled, "cambia solo quando si applica")
        c.activate()
        XCTAssertEqual(try css(c), "uno")
        XCTAssertEqual(try css(Content(base: site, folder: store)), "uno", "resta dopo la riapertura")

        try publish("rotto", add: 2, hash: "00")
        do { _ = try await outcome(c); XCTFail("un file alterato va rifiutato") } catch {}
        try publish("futuro", add: 3, api: 99)
        let future = try await outcome(c)
        XCTAssertEqual(future, .needsApp)
        XCTAssertEqual(try css(c), "uno")

        try publish("due", add: 4)
        _ = try await outcome(c)
        c.activate()
        XCTAssertEqual(try css(c), "due")
        XCTAssertTrue(c.reject())
        XCTAssertNotEqual(try css(c), "due")
        let again = try await outcome(c)
        XCTAssertEqual(again, .none, "una versione scartata non torna")
    }

    func testExtensionTalksToApp() {
        let s = LinkServer(), c = LinkClient(), got = expectation(description: "righe"), config = expectation(description: "zona")
        got.assertForOverFulfill = false
        config.assertForOverFulfill = false
        let line = ScreenLine(t: "海賊王", x: 0, y: 0, w: 1, h: 1)
        s.onLines = { if $0 == [line] { got.fulfill() } }
        let wanted = ReadConfig(rects: [[0.5, 0, 0.5, 1]], interval: 0.5)
        c.onConfig = { if $0 == wanted { config.fulfill() } }
        s.setConfig(wanted)
        s.start(port: 49218)
        c.start(port: 49218)
        c.send(LinkMessage(lines: [line]))
        wait(for: [got, config], timeout: 15)
        c.stop()
    }

    func testReadsJapaneseSubtitle() throws {
        let size = CGSize(width: 1920, height: 1080), f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let img = UIGraphicsImageRenderer(size: size, format: f).image { c in
            UIColor.black.setFill()
            c.fill(CGRect(origin: .zero, size: size))
            ("絶対に諦めない" as NSString).draw(at: CGPoint(x: 560, y: 900), withAttributes: [.font: UIFont.systemFont(ofSize: 72, weight: .semibold), .foregroundColor: UIColor.white])
        }
        let buffer = CMSampleBufferGetImageBuffer(OverlayWindow.sample(img.cgImage!)!)!, r = FrameReader()
        let crops = r.crops(buffer, orientation: .up, config: ReadConfig())
        XCTAssertEqual(crops.count, 2)
        XCTAssertFalse(FrameReader.changed(crops, crops.map(\.print)))
        let lines = r.read(crops, config: ReadConfig())
        // sui simulatori il riconoscimento del giapponese può mancare: in quel caso il test si dichiara saltato
        try XCTSkipIf(lines.isEmpty, "Riconoscimento del testo non disponibile su questo simulatore")
        XCTAssertTrue(lines.contains { $0.t.contains("諦") && $0.y > 0.68 }, "\(lines)")
    }
}
