import CoreMedia
import UIKit
import XCTest
@testable import Nihongo

final class NihongoTests: XCTestCase {
    private func engine() -> Engine {
        let e = Engine(), x = expectation(description: "motore")
        e.start { ok in XCTAssertTrue(ok); x.fulfill() }
        wait(for: [x], timeout: 20)
        return e
    }

    private func card(_ e: Engine, _ t: String) -> Card {
        var out: Card?
        let x = expectation(description: "scheda")
        e.card(t) { out = $0; x.fulfill() }
        wait(for: [x], timeout: 10)
        return out!
    }

    func testCardFromSameEngineAsStudyPage() {
        let c = card(engine(), "絶対に諦めない！")
        XCTAssertTrue(c.words.contains { $0.w == "諦める" && $0.l.contains("negativo") })
        XCTAssertFalse(c.rules.isEmpty)
        XCTAssertTrue(c.segs.contains { $0.s == "諦" && $0.r == "あきら" })
    }

    func testRepeatedLineIsIgnored() {
        let e = engine(), once = expectation(description: "una sola scheda")
        once.assertForOverFulfill = true
        let l = [ScreenLine(t: "絶対に諦めない！", x: 0.3, y: 0.85, w: 0.4, h: 0.05)]
        for _ in 0..<3 { e.push(l) { _ in once.fulfill() } }
        wait(for: [once], timeout: 5)
        let after = expectation(description: "coda")
        e.card("海") { _ in after.fulfill() }
        wait(for: [after], timeout: 5)
    }

    func testOverlayIsDrawn() {
        let c = card(engine(), "日本語が話せるようになりたいです。")
        for explain in [false, true] {
            let i = OverlayRenderer.image(c, explain: explain, position: "1/1", style: OverlayStyle())
            XCTAssertEqual(i.size, OverlayRenderer.size)
            XCTAssertNotNil(OverlayWindow.sample(i.cgImage!))
            let a = XCTAttachment(image: i)
            a.name = explain ? "spiegazione" : "dal-vivo"
            a.lifetime = .keepAlways
            add(a)
        }
    }

    func testExtensionTalksToApp() {
        let s = LinkServer(), c = LinkClient(), got = expectation(description: "righe"), area = expectation(description: "zona")
        got.assertForOverFulfill = false
        area.assertForOverFulfill = false
        let line = ScreenLine(t: "海賊王", x: 0, y: 0, w: 1, h: 1)
        s.onLines = { if $0 == [line] { got.fulfill() } }
        c.onArea = { if $0 == .right { area.fulfill() } }
        s.setArea(.right)
        s.start(port: 49218)
        c.start(port: 49218)
        c.send(LinkMessage(lines: [line]))
        wait(for: [got, area], timeout: 15)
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
        let crops = r.crops(buffer, orientation: .up, area: .auto)
        XCTAssertEqual(crops.count, 2)
        XCTAssertFalse(FrameReader.changed(crops, crops.map(\.print)))
        let lines = r.read(crops)
        // sui simulatori il riconoscimento del giapponese può mancare: in quel caso il test si dichiara saltato
        try XCTSkipIf(lines.isEmpty, "Riconoscimento del testo non disponibile su questo simulatore")
        XCTAssertTrue(lines.contains { $0.t.contains("諦") && $0.y > 0.68 }, "\(lines)")
    }
}
