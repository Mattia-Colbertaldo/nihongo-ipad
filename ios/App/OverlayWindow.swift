import AVKit
import UIKit

final class LayerView: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
    var samples: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
}

/// La finestrella che resta sopra Netflix e Telegram: è un Picture in Picture in cui disegniamo noi i fotogrammi.
/// Pausa = spiegazione, avanti e indietro = battute vicine.
@MainActor
final class OverlayWindow: NSObject, ObservableObject {
    @Published private(set) var active = false
    @Published var problem: String?
    let view = LayerView()
    var onPlaying: ((Bool) -> Void)?, onSkip: ((Int) -> Void)?
    nonisolated(unsafe) private var paused = false
    private var pip: AVPictureInPictureController?, timer: Timer?, last: UIImage?
    private let audio = AVAudioEngine(), node = AVAudioPlayerNode()
    private nonisolated let origin = CMClockGetTime(CMClockGetHostTimeClock())

    override init() {
        super.init()
        view.samples.videoGravity = .resizeAspect
        var tb: CMTimebase?
        CMTimebaseCreateWithSourceClock(allocator: nil, sourceClock: CMClockGetHostTimeClock(), timebaseOut: &tb)
        if let tb {
            CMTimebaseSetTime(tb, time: origin)
            CMTimebaseSetRate(tb, rate: 1)
            view.samples.controlTimebase = tb
        }
    }

    func show(_ image: UIImage) {
        last = image
        enqueue()
    }

    func setPaused(_ p: Bool) {
        paused = p
        pip?.invalidatePlaybackState()
    }

    func start() {
        problem = nil
        guard AVPictureInPictureController.isPictureInPictureSupported() else { problem = "Questo dispositivo non supporta la finestrella."; return }
        keepAlive()
        if pip == nil {
            let c = AVPictureInPictureController(contentSource: .init(sampleBufferDisplayLayer: view.samples, playbackDelegate: self))
            c.delegate = self
            pip = c
        }
        enqueue()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in Task { @MainActor in self?.enqueue() } }
        attempt(8)
    }

    private func attempt(_ n: Int) {
        guard let pip else { return }
        if pip.isPictureInPicturePossible { pip.startPictureInPicture() }
        else if n > 0 { Task { try? await Task.sleep(for: .milliseconds(250)); attempt(n - 1) } }
        else { problem = "La finestrella non è partita. Riprova tra un istante." }
    }

    func stop() { pip?.stopPictureInPicture() }

    private func ended() {
        active = false
        timer?.invalidate()
        node.stop()
        audio.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// Audio muto mescolato agli altri: tiene viva la finestrella senza fermare il video.
    private func keepAlive() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .default, options: .mixWithOthers)
        try? s.setActive(true)
        guard !audio.isRunning, let f = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1), let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: 44100) else { return }
        b.frameLength = 44100
        if node.engine == nil { audio.attach(node); audio.connect(node, to: audio.mainMixerNode, format: f) }
        guard (try? audio.start()) != nil else { return }
        node.scheduleBuffer(b, at: nil, options: .loops)
        node.play()
    }

    private func enqueue() {
        guard let cg = last?.cgImage, let b = Self.sample(cg) else { return }
        if view.samples.status == .failed { view.samples.flush() }
        view.samples.enqueue(b)
    }

    nonisolated static func sample(_ cg: CGImage) -> CMSampleBuffer? {
        var pb: CVPixelBuffer?
        CVPixelBufferCreate(nil, cg.width, cg.height, kCVPixelFormatType_32BGRA, [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary, &pb)
        guard let pb else { return nil }
        CVPixelBufferLockBaseAddress(pb, [])
        CGContext(data: CVPixelBufferGetBaseAddress(pb), width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        CVPixelBufferUnlockBaseAddress(pb, [])
        var fd: CMVideoFormatDescription?
        CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: pb, formatDescriptionOut: &fd)
        guard let fd else { return nil }
        var t = CMSampleTimingInfo(duration: .invalid, presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid), out: CMSampleBuffer?
        CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: pb, formatDescription: fd, sampleTiming: &t, sampleBufferOut: &out)
        if let out, let a = CMSampleBufferGetSampleAttachmentsArray(out, createIfNecessary: true) as? [NSMutableDictionary] { a.first?[kCMSampleAttachmentKey_DisplayImmediately] = true }
        return out
    }
}

extension OverlayWindow: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ c: AVPictureInPictureController) { Task { @MainActor in active = true } }
    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ c: AVPictureInPictureController) { Task { @MainActor in ended() } }
    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
        let why = error.localizedDescription
        Task { @MainActor in
            problem = "La finestrella non è partita: \(why)"
            ended()
        }
    }
}

extension OverlayWindow: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController, setPlaying playing: Bool) {
        paused = !playing
        Task { @MainActor in
            setPaused(!playing)
            onPlaying?(playing)
        }
    }
    // un intervallo finito fa comparire i pulsanti avanti e indietro
    nonisolated func pictureInPictureControllerTimeRangeForPlayback(_ c: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: origin - CMTime(seconds: 3600, preferredTimescale: 600), duration: CMTime(seconds: 86400, preferredTimescale: 600))
    }
    nonisolated func pictureInPictureControllerIsPlaybackPaused(_ c: AVPictureInPictureController) -> Bool { paused }
    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController, didTransitionToRenderSize size: CMVideoDimensions) {}
    nonisolated func pictureInPictureController(_ c: AVPictureInPictureController, skipByInterval i: CMTime, completion done: @escaping () -> Void) {
        let d = i.seconds < 0 ? -1 : 1
        Task { @MainActor in onSkip?(d) }
        done()
    }
}
