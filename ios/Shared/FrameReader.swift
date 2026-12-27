import CoreImage
import CoreVideo
import Vision

/// Ritaglia le zone dei sottotitoli e ne legge il testo giapponese, tutto sull'iPad.
final class FrameReader {
    struct Crop { let area: CGRect; let buffer: CVPixelBuffer; let print: [UInt8] }
    /// Lato massimo del ritaglio: l'estensione ha circa 50 MB di memoria in tutto.
    static let maxSide: CGFloat = 1280
    private let ci = CIContext(options: [.cacheIntermediates: false, .workingColorSpace: NSNull()])

    /// Da chiamare subito: il fotogramma originale viene riutilizzato dal sistema.
    func crops(_ frame: CVPixelBuffer, orientation: CGImagePropertyOrientation, area: Area) -> [Crop] {
        let image = CIImage(cvPixelBuffer: frame).oriented(orientation)
        let e = image.extent
        return area.rects.compactMap { r in
            let box = CGRect(x: e.minX + r.minX * e.width, y: e.minY + (1 - r.maxY) * e.height, width: r.width * e.width, height: r.height * e.height).integral
            let k = min(1, Self.maxSide / max(box.width, box.height))
            let w = Int(box.width * k), h = Int(box.height * k)
            guard w > 16, h > 16 else { return nil }
            var out: CVPixelBuffer?
            CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary, &out)
            guard let out else { return nil }
            let moved = image.cropped(to: box).transformed(by: CGAffineTransform(translationX: -box.minX, y: -box.minY)).transformed(by: CGAffineTransform(scaleX: k, y: k))
            ci.render(moved, to: out, bounds: CGRect(x: 0, y: 0, width: w, height: h), colorSpace: nil)
            return Crop(area: r, buffer: out, print: Self.fingerprint(out))
        }
    }

    /// Campione di luminosità: se non cambia, inutile rileggere.
    private static func fingerprint(_ b: CVPixelBuffer) -> [UInt8] {
        CVPixelBufferLockBaseAddress(b, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(b, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(b)?.assumingMemoryBound(to: UInt8.self) else { return [] }
        let w = CVPixelBufferGetWidth(b), h = CVPixelBufferGetHeight(b), row = CVPixelBufferGetBytesPerRow(b)
        var out = [UInt8]()
        out.reserveCapacity(96 * 48)
        for y in 0..<48 { for x in 0..<96 { out.append(base[(y * h / 48) * row + (x * w / 96) * 4 + 1]) } }
        return out
    }

    static func changed(_ a: [Crop], _ b: [[UInt8]]) -> Bool {
        guard a.count == b.count else { return true }
        return zip(a, b).contains { c, old in
            guard c.print.count == old.count else { return true }
            return zip(c.print, old).reduce(0) { $0 + (abs(Int($1.0) - Int($1.1)) > 40 ? 1 : 0) } > 6
        }
    }

    func read(_ crops: [Crop]) -> [ScreenLine] {
        crops.flatMap { c -> [ScreenLine] in
            let req = VNRecognizeTextRequest()
            req.recognitionLanguages = ["ja-JP"]
            req.recognitionLevel = .accurate
            req.usesLanguageCorrection = true
            req.minimumTextHeight = 0.02
            try? VNImageRequestHandler(cvPixelBuffer: c.buffer, options: [:]).perform([req])
            return (req.results ?? []).compactMap { o in
                guard let t = o.topCandidates(1).first, t.confidence >= 0.25 else { return nil }
                let b = o.boundingBox
                return ScreenLine(t: t.string, x: c.area.minX + b.minX * c.area.width, y: c.area.minY + (1 - b.maxY) * c.area.height, w: b.width * c.area.width, h: b.height * c.area.height)
            }
        }
    }
}
