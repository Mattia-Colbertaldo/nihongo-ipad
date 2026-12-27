import UIKit

/// Che cosa disegnare nella finestrella, deciso da web/live.js.
struct Drawing: Decodable {
    struct Run: Decodable { var s: String; var z: CGFloat; var c: String; var b: Bool? }
    struct Seg: Decodable { var s, r, c: String }
    struct Item: Decodable {
        var k: String
        var x, w, h: CGFloat
        var y, dy: CGFloat?
        var right: Bool?
        var runs: [Run]?
        var segs: [Seg]?
        var size, one: CGFloat?
        var furi: Bool?
    }
    var w, h: CGFloat
    var bg: String
    var items: [Item]
}

enum OverlayRenderer {
    static let aspect: CGFloat = 1280 / 660

    /// Gli elementi senza "y" seguono il precedente; un'altezza 0 arriva al bordo inferiore.
    static func image(_ s: Drawing) -> UIImage {
        let size = CGSize(width: min(1920, max(320, s.w)), height: min(1920, max(160, s.h))), f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: size, format: f).image { ctx in
            color(s.bg).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            var cursor: CGFloat = 0
            for i in s.items {
                let y = (i.y ?? cursor) + (i.dy ?? 0), r = CGRect(x: i.x, y: y, width: i.w, height: i.h > 0 ? i.h : max(0, size.height - y - 26))
                if let g = i.segs { cursor = y + ruby(g, in: r, furigana: i.furi ?? true, max: i.size ?? 60, one: i.one ?? 1) }
                else if let t = i.runs { text(t, in: r, right: i.right ?? false); cursor = r.maxY }
            }
        }
    }

    private static func color(_ hex: String) -> UIColor {
        let v = UInt32(hex.dropFirst(), radix: 16) ?? 0xffffff
        return UIColor(red: CGFloat(v >> 16 & 255) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }

    private static func font(_ s: CGFloat, bold: Bool) -> UIFont { UIFont(name: bold ? "HiraginoSans-W6" : "HiraginoSans-W3", size: s) ?? .systemFont(ofSize: s, weight: bold ? .bold : .regular) }

    /// Riduce il carattere finché il testo entra nel riquadro.
    private static func text(_ runs: [Drawing.Run], in r: CGRect, right: Bool) {
        let p = NSMutableParagraphStyle()
        p.alignment = right ? .right : .left
        func build(_ k: CGFloat) -> NSAttributedString {
            let out = NSMutableAttributedString()
            for t in runs { out.append(NSAttributedString(string: t.s, attributes: [.font: font(t.z * k, bold: t.b ?? false), .foregroundColor: color(t.c), .paragraphStyle: p])) }
            return out
        }
        var k: CGFloat = 1, cur = build(1)
        while k > 0.45, cur.boundingRect(with: CGSize(width: r.width, height: 5000), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height > r.height {
            k -= 0.06
            cur = build(k)
        }
        cur.draw(with: r, options: [.usesLineFragmentOrigin, .usesFontLeading, .truncatesLastVisibleLine], context: nil)
    }

    /// Testo giapponese con furigana. Prova a stare su una riga riducendosi fino a "one"; restituisce l'altezza usata.
    private static func ruby(_ segs: [Drawing.Seg], in r: CGRect, furigana: Bool, max: CGFloat, one: CGFloat) -> CGFloat {
        var units: [Drawing.Seg] = []
        for g in segs {
            if furigana, !g.r.isEmpty { units.append(g) } else { g.s.forEach { units.append(Drawing.Seg(s: String($0), r: "", c: g.c)) } }
        }
        var size = max, first = true
        while true {
            let main = font(size, bold: true), small = font(size * 0.4, bold: false), lineH = size * (furigana ? 1.72 : 1.3)
            let widths: [(CGFloat, CGFloat)] = units.map { u in
                ((u.s as NSString).size(withAttributes: [.font: main]).width, u.r.isEmpty ? 0 : (u.r as NSString).size(withAttributes: [.font: small]).width)
            }
            let total = widths.reduce(CGFloat(0)) { $0 + Swift.max($1.0, $1.1) }
            if first {
                first = false
                if total > r.width, total * one <= r.width { size = (max * r.width / total * 0.99).rounded(.down); continue }
            }
            var lines: [[(Int, CGFloat)]] = [[]], x: CGFloat = 0
            for (i, u) in units.enumerated() {
                let w = Swift.max(widths[i].0, widths[i].1)
                if x + w > r.width, x > 0, !"。、！？」…".contains(u.s) { lines.append([]); x = 0 }
                lines[lines.count - 1].append((i, x))
                x += w
            }
            let h = CGFloat(lines.count) * lineH
            if h > r.height, size > 26 { size -= 4; continue }
            for (n, line) in lines.enumerated() {
                let y = r.minY + CGFloat(n) * lineH + (furigana ? size * 0.46 : 0)
                for (i, x) in line {
                    let u = units[i], a = widths[i].0, b = widths[i].1, w = Swift.max(a, b)
                    (u.s as NSString).draw(at: CGPoint(x: r.minX + x + (w - a) / 2, y: y), withAttributes: [.font: main, .foregroundColor: color(u.c)])
                    if !u.r.isEmpty { (u.r as NSString).draw(at: CGPoint(x: r.minX + x + (w - b) / 2, y: y - size * 0.44), withAttributes: [.font: small, .foregroundColor: color("#c2c2c2")]) }
                }
            }
            return Swift.min(h, r.height)
        }
    }
}
