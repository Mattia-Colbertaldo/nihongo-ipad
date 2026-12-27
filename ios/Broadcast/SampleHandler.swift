import CoreMedia
import ImageIO
import QuartzCore
import ReplayKit

/// Riceve lo schermo mentre la trasmissione è attiva, ne legge i sottotitoli e manda solo il testo all'app.
/// Nessuna immagine viene salvata o inviata fuori dall'iPad.
final class SampleHandler: RPBroadcastSampleHandler {
    private let reader = FrameReader(), link = LinkClient(), lock = NSLock()
    private let queue = DispatchQueue(label: "nihongo.ocr", qos: .userInitiated)
    private var config = ReadConfig(), busy = false, lastTime = 0.0, lastRead = 0.0, prints: [[UInt8]] = [], again = false, sent: [ScreenLine]?

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        link.onConfig = { [weak self] c in
            guard let self else { return }
            self.lock.lock(); self.config = c; self.prints = []; self.lock.unlock()
        }
        link.start()
    }

    override func broadcastFinished() { link.stop() }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with type: RPSampleBufferType) {
        guard type == .video, let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let now = CACurrentMediaTime()
        lock.lock()
        guard !busy, now - lastTime > config.pace else { lock.unlock(); return }
        lastTime = now
        busy = true
        let cfg = config, old = prints, repeatRead = again, stale = now - lastRead > cfg.stale
        lock.unlock()
        autoreleasepool {
            let n = (CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil) as? NSNumber)?.uint32Value ?? 1
            let crops = reader.crops(frame, orientation: CGImagePropertyOrientation(rawValue: n) ?? .up, config: cfg)
            let changed = FrameReader.changed(crops, old)
            // dopo un cambiamento rileggo una seconda volta: il testo potrebbe essere stato ancora in dissolvenza
            guard changed || repeatRead || stale else { lock.lock(); busy = false; lock.unlock(); return }
            lock.lock(); prints = crops.map(\.print); again = changed; lastRead = now; lock.unlock()
            queue.async { [self] in
                autoreleasepool {
                    let lines = reader.read(crops, config: cfg)
                    if lines != sent { sent = lines; link.send(LinkMessage(lines: lines)) }
                }
                lock.lock(); busy = false; lock.unlock()
            }
        }
    }
}
