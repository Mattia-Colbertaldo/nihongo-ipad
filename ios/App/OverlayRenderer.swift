import UIKit

struct OverlayStyle: Equatable {
    var furigana = true, romaji = false, translation = true, words = true
}

/// Disegna la scheda mostrata nella finestrella.
enum OverlayRenderer {
    static let size = CGSize(width: 1280, height: 660)
    private static let bg = UIColor(red: 0.09, green: 0.07, blue: 0.07, alpha: 1), soft = UIColor(white: 0.76, alpha: 1)
    private static let colors: [String: UIColor] = [
        "v": UIColor(red: 1, green: 0.58, blue: 0.54, alpha: 1), "p": UIColor(red: 0.5, green: 0.75, blue: 1, alpha: 1), "a": UIColor(red: 0.95, green: 0.78, blue: 0.4, alpha: 1),
    ]

    static func font(_ s: CGFloat, bold: Bool = true) -> UIFont { UIFont(name: bold ? "HiraginoSans-W6" : "HiraginoSans-W3", size: s) ?? .systemFont(ofSize: s, weight: bold ? .bold : .regular) }

    static func image(_ card: Card?, explain: Bool, position: String, style: OverlayStyle) -> UIImage {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: size, format: f).image { ctx in
            bg.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let box = CGRect(origin: .zero, size: size).insetBy(dx: 44, dy: 26)
            guard let card else {
                text("Aspetto i sottotitoli in giapponese", in: CGRect(x: box.minX, y: box.midY - 60, width: box.width, height: 120), size: 48, color: soft)
                return
            }
            if explain { drawExplain(card, box, position) } else { drawLive(card, box, style) }
        }
    }

    private static func drawLive(_ c: Card, _ box: CGRect, _ st: OverlayStyle) {
        let words = st.words ? c.words.filter { $0.s != "k" }.prefix(3) : []
        let rows = CGFloat(words.count) * 58, it: CGFloat = st.translation ? 132 : 0, rom: CGFloat = st.romaji ? 48 : 0
        var y = box.minY
        let top = box.height - rows - it - rom - 12
        y += ruby(c.segs, in: CGRect(x: box.minX, y: y, width: box.width, height: top), furigana: st.furigana, max: 104)
        if st.romaji { text(c.rom, in: CGRect(x: box.minX, y: y, width: box.width, height: rom), size: 34, color: soft); y += rom }
        if st.translation { text(c.it ?? "…", in: CGRect(x: box.minX, y: y + 4, width: box.width, height: it - 8), size: 50, color: .white); y += it }
        for (i, w) in words.enumerated() {
            row(w, CGRect(x: box.minX, y: box.maxY - rows + CGFloat(i) * 58, width: box.width, height: 56), size: 38)
        }
    }

    private static func drawExplain(_ c: Card, _ box: CGRect, _ position: String) {
        var y = box.minY
        y += ruby(c.segs, in: CGRect(x: box.minX, y: y, width: box.width - 130, height: 150), furigana: true, max: 58)
        text(position, in: CGRect(x: box.maxX - 120, y: box.minY, width: 120, height: 40), size: 28, color: soft, right: true)
        if let it = c.it { text(it, in: CGRect(x: box.minX, y: y, width: box.width, height: 50), size: 36, color: .white); y += 58 }
        let out = NSMutableAttributedString()
        func add(_ s: String, _ color: UIColor, _ bold: Bool) { out.append(NSAttributedString(string: s, attributes: [.foregroundColor: color, .font: font(30, bold: bold)])) }
        for w in c.words.prefix(5) {
            add(w.f, .white, true)
            if !w.l.isEmpty { add("  \(w.l), da \(w.w)", soft, false) }
            add((w.r.isEmpty ? "  " : " (\(w.r))  ") + w.g + "\n", w.s == "k" ? soft : colors["a"]!, false)
        }
        for r in c.rules.prefix(2) { add(r.t + ". ", colors["p"]!, true); add(r.e + "\n", soft, false) }
        fit(out, CGRect(x: box.minX, y: y + 6, width: box.width, height: box.maxY - y - 6))
    }

    private static func row(_ w: Card.Word, _ r: CGRect, size: CGFloat) {
        let s = NSMutableAttributedString(string: w.w, attributes: [.font: font(size), .foregroundColor: UIColor.white])
        if !w.r.isEmpty { s.append(NSAttributedString(string: "  " + w.r, attributes: [.font: font(size * 0.78, bold: false), .foregroundColor: soft])) }
        s.append(NSAttributedString(string: "  " + w.g, attributes: [.font: font(size * 0.92, bold: false), .foregroundColor: colors["a"]!]))
        fit(s, r)
    }

    private static func text(_ t: String, in r: CGRect, size: CGFloat, color: UIColor, right: Bool = false) {
        let p = NSMutableParagraphStyle()
        p.alignment = right ? .right : .left
        fit(NSAttributedString(string: t, attributes: [.font: font(size), .foregroundColor: color, .paragraphStyle: p]), r)
    }

    /// Riduce il carattere finché il testo entra nel riquadro.
    private static func fit(_ s: NSAttributedString, _ r: CGRect) {
        var k: CGFloat = 1
        var cur = s
        while k > 0.45 {
            let h = cur.boundingRect(with: CGSize(width: r.width, height: 5000), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height
            if h <= r.height { break }
            k -= 0.06
            let m = NSMutableAttributedString(attributedString: s)
            s.enumerateAttribute(.font, in: NSRange(location: 0, length: s.length)) { v, range, _ in
                if let f = v as? UIFont { m.addAttribute(.font, value: f.withSize(f.pointSize * k), range: range) }
            }
            cur = m
        }
        cur.draw(with: r, options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine], context: nil)
    }

    /// Testo giapponese con furigana e colori per ruolo. Restituisce l'altezza usata.
    @discardableResult
    private static func ruby(_ segs: [Card.Seg], in r: CGRect, furigana: Bool, max: CGFloat) -> CGFloat {
        var units: [(s: String, r: String, o: String)] = []
        for g in segs {
            if furigana, !g.r.isEmpty { units.append((g.s, g.r, g.o)) } else { g.s.forEach { units.append((String($0), "", g.o)) } }
        }
        var size = max
        while true {
            let main = font(size), small = font(size * 0.4, bold: false), lineH = size * (furigana ? 1.72 : 1.3)
            func width(_ u: (s: String, r: String, o: String)) -> (CGFloat, CGFloat, CGFloat) {
                let a = (u.s as NSString).size(withAttributes: [.font: main]).width, b = u.r.isEmpty ? 0 : (u.r as NSString).size(withAttributes: [.font: small]).width
                return (a, b, Swift.max(a, b))
            }
            var lines: [[(Int, CGFloat)]] = [[]], x: CGFloat = 0
            for (i, u) in units.enumerated() {
                let w = width(u).2
                if x + w > r.width, x > 0, !"。、！？」…".contains(u.s) { lines.append([]); x = 0 }
                lines[lines.count - 1].append((i, x))
                x += w
            }
            let h = CGFloat(lines.count) * lineH
            if h > r.height, size > 26 { size -= 4; continue }
            for (n, line) in lines.enumerated() {
                let y = r.minY + CGFloat(n) * lineH + (furigana ? size * 0.46 : 0)
                for (i, x) in line {
                    let u = units[i], w = width(u)
                    (u.s as NSString).draw(at: CGPoint(x: r.minX + x + (w.2 - w.0) / 2, y: y), withAttributes: [.font: main, .foregroundColor: colors[u.o] ?? .white])
                    if !u.r.isEmpty { (u.r as NSString).draw(at: CGPoint(x: r.minX + x + (w.2 - w.1) / 2, y: y - size * 0.44), withAttributes: [.font: small, .foregroundColor: soft]) }
                }
            }
            return Swift.min(h, r.height)
        }
    }
}
