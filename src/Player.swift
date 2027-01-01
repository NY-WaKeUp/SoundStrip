import OSLog
import SwiftUI

struct Ink: Equatable, Sendable {
    let rgb: Int
    var color: NSColor {
        NSColor(
            srgbRed: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
            blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
    init(_ value: Int) { rgb = value }
    init?(_ source: NSColor) {
        guard let s: NSColor = source.usingColorSpace(.sRGB) else { return nil }
        func byte(_ x: CGFloat) -> Int { Int((255 * min(1, max(0, x))).rounded()) }
        rgb = (byte(s.redComponent) << 16) | (byte(s.greenComponent) << 8) | byte(s.blueComponent)
    }
}

@MainActor
final class Player: ObservableObject {
    @Published var width: Double = 140 { didSet { UserDefaults.standard.set(width, forKey: "width") } }
    @Published var gain: Double = 0 { didSet { UserDefaults.standard.set(gain, forKey: "gain") } }
    @Published var ink: Ink = Ink(0xA8D5C4) {
        didSet { UserDefaults.standard.set(ink.rgb, forKey: "inkRGB") }
    }
    @Published var running: Bool = false
    @Published var error: String?
    @Published var playing: Bool = false
    @Published var levels: [Float] = []
    var paint: ((NSImage) -> Void)?
    var preview: Bool = false { didSet { render(force: true) } }
    private var capture: SystemAudio?
    private var analyzer: Spectrum?
    private var frame: [Float] = .init(repeating: 0, count: Ring.count)
    private var activity: Activity = Activity()
    private var timer: Timer?
    private var quiet: Bool = false
    private var seen: Bool = false
    private var signaled: Bool = false
    private var idleShown: Bool = false
    private let log: Logger = Logger(subsystem: "app.menubartools.SoundStrip", category: "engine")

    init() {
        let d: UserDefaults = .standard
        d.register(defaults: ["width": 140.0, "inkRGB": 0xA8D5C4])
        width = max(44, min(d.double(forKey: "width"), 220))
        gain = max(-12, min(12, d.double(forKey: "gain")))
        ink = Ink(d.integer(forKey: "inkRGB"))
    }

    func showPalette() {
        let panel: NSColorPanel = .shared
        panel.showsAlpha = false
        panel.isContinuous = true
        panel.color = ink.color
        panel.setTarget(self)
        panel.setAction(#selector(pickColor(_:)))
        panel.makeKeyAndOrderFront(nil)
    }

    @objc private func pickColor(_ panel: NSColorPanel) {
        if let selected: Ink = Ink(panel.color), selected != ink { ink = selected }
    }

    func start() {
        stop()
        error = nil
        let source: SystemAudio = SystemAudio()
        do {
            let rate: Double = try source.start()
            capture = source
            analyzer = Spectrum(rate: rate)
            running = true
            seen = false
            signaled = false
            log.info("Core Audio started at \(rate, privacy: .public) Hz")
            schedule(idle: true)
            render(force: true)
        } catch let failure {
            error = failure.localizedDescription
            log.error("Start failed: \(failure.localizedDescription, privacy: .public)")
            idleImage()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        capture?.stop()
        capture = nil
        analyzer = nil
        running = false
        playing = false
        activity = Activity()
        levels = []
        frame = .init(repeating: 0, count: Ring.count)
        idleImage()
    }

    private func schedule(idle: Bool) {
        timer?.invalidate()
        quiet = idle
        let interval: TimeInterval = idle ? 0.125 : 1.0 / 30
        let t: Timer = Timer(
            timeInterval: interval, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        t.tolerance = interval * 0.1
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    @objc private func tick() { render(force: false) }

    private func idleImage() {
        let symbol: String =
            error != nil ? "exclamationmark.triangle" : (running ? "waveform" : "waveform.slash")
        if let icon: NSImage = NSImage(systemSymbolName: symbol, accessibilityDescription: "SoundStrip") {
            paint?(icon)
        }
    }

    private func render(force: Bool) {
        guard let source: SystemAudio = capture, let fft: Spectrum = analyzer else { return }
        let now: TimeInterval = ProcessInfo.processInfo.systemUptime
        let fresh: Bool = source.ring.read(into: &frame)
        if fresh && !seen {
            seen = true
            log.info("Receiving audio frames")
        }
        if !fresh { frame.withUnsafeMutableBufferPointer { $0.update(repeating: 0) } }
        let count: Int = max(8, Int(width / 4))
        let bars: [Float] = fft.analyze(frame, count: count, gain: Float(gain))
        activity.update(now: now, audible: fft.audible)
        if fft.audible && !signaled {
            signaled = true
            log.info("Spectrum active")
        }
        let resting: Bool = activity.collapsed(now: now)
        if resting != quiet { schedule(idle: resting) }
        if playing == resting { playing = !resting }
        if preview && levels != bars { levels = bars }
        if resting {
            if force || !idleShown {
                idleImage()
                idleShown = true
            }
            return
        }
        idleShown = false
        paint?(makeImage(bars))
    }

    private func makeImage(_ bars: [Float]) -> NSImage {
        let color: NSColor = ink.color
        let canvas: NSSize = NSSize(width: width, height: 17)
        let output: NSImage = NSImage(size: canvas, flipped: false) { (rect: NSRect) in
            let step: CGFloat = rect.width / CGFloat(bars.count)
            let path: NSBezierPath = NSBezierPath()
            for index: Int in bars.indices {
                let size: CGFloat = 1.5 + CGFloat(bars[index]) * (rect.height - 1.5)
                let block: NSRect = NSRect(
                    x: CGFloat(index) * step + 0.6, y: 0, width: step - 1.2, height: size)
                path.appendRoundedRect(block, xRadius: 1.3, yRadius: 1.3)
            }
            color.setFill()
            path.fill()
            return true
        }
        return output
    }
}
