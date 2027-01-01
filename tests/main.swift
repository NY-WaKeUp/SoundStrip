import Foundation
import SwiftUI

let ring: Ring = Ring()
var frame: [Float] = .init(repeating: 0, count: Ring.count)
let ramp: [Float] = (0..<4096).map { Float($0) }
ramp.withUnsafeBufferPointer { (b: UnsafeBufferPointer<Float>) in
    ring.push(b.baseAddress!, count: 2600)
    ring.push(b.baseAddress! + 2600, count: 1496)
}
assert(ring.read(into: &frame))
assert(frame == Array(ramp.suffix(Ring.count)))
assert(!ring.read(into: &frame))
let rate: Double = 48000
let low: Double = 93.75
let medium: Double = 1007.8125
let high: Double = 9000
for frequency: Double in [low, medium, high] {
    let analyzer: Spectrum = Spectrum(rate: rate)
    let data: [Float] = (0..<Ring.count).map { (i: Int) in
        Float(0.1 * sin(2 * .pi * frequency * Double(i) / rate))
    }
    let bars: [Float] = analyzer.analyze(data, count: 32, gain: 0)
    let peak: Int = bars.firstIndex(of: bars.max()!)!
    print(frequency, "Hz peaks at", peak, "of 32")
    assert(analyzer.audible && bars.max()! > 0.45)
    assert(frequency == low ? peak < 7 : frequency == medium ? (13...17).contains(peak) : peak > 25)
    let silent: [Float] = .init(repeating: 0, count: Ring.count)
    for _: Int in 0..<35 { _ = analyzer.analyze(silent, count: 32, gain: 0) }
    assert(!analyzer.audible && analyzer.analyze(silent, count: 32, gain: 0).max()! < 0.01)
}
var envelope: Activity = Activity()
envelope.update(now: 3, audible: true)
assert(!envelope.collapsed(now: 6.99))
assert(envelope.collapsed(now: 7))
envelope.update(now: 8, audible: true)
assert(!envelope.collapsed(now: 8))
for rgb: Int in [0, 0xFFFFFF, 0x00F2A7, 0xCC7799, 0x327FFF] {
    assert(Ink(Ink(rgb).color)?.rgb == rgb)
}
print("PASS ring, frequencies, silence, collapse")

let app: NSApplication = NSApplication.shared
app.setActivationPolicy(.prohibited)
let player: Player = Player()
player.running = true
player.playing = true
player.ink = Ink(0xCBBDE0)
assert(Player().ink == player.ink)
player.ink = Ink(0xA8D5C4)
player.levels = (0..<55).map { (i: Int) in 0.28 + abs(sin(Float(i) * 0.17) * cos(Float(i) * 0.31)) * 0.66 }
let view: NSHostingView<AnyView> = NSHostingView(
    rootView: AnyView(Controls(engine: player).background(Color(nsColor: .windowBackgroundColor))))
view.frame.size = view.fittingSize
let bounds: NSRect = view.bounds
assert(bounds.width == 330)
let bitmap: NSBitmapImageRep = view.bitmapImageRepForCachingDisplay(in: bounds)!
view.cacheDisplay(in: bounds, to: bitmap)
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "preview.png"))
print("PASS palette, saved selection and controls", bounds.size)
