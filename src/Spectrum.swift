import Accelerate
import Foundation

final class Spectrum {
    private let n: Int = Ring.count
    private let setup: FFTSetup
    private let order: vDSP_Length
    private let rate: Double
    private let window: [Float]
    private var input: [Float] = .init(repeating: 0, count: Ring.count)
    private var real: [Float] = .init(repeating: 0, count: Ring.count / 2)
    private var imag: [Float] = .init(repeating: 0, count: Ring.count / 2)
    private var power: [Float] = .init(repeating: 0, count: Ring.count / 2)
    private var levels: [Float] = []
    private var bins: [Range<Int>] = []
    private var reference: Float = -38
    private(set) var audible: Bool = false

    init(rate: Double) {
        self.rate = rate
        order = vDSP_Length(Ring.count.trailingZeroBitCount)
        setup = vDSP_create_fftsetup(order, FFTRadix(kFFTRadix2))!
        window = vDSP.window(
            ofType: Float.self, usingSequence: .hanningNormalized, count: Ring.count, isHalfWindow: false)
    }
    deinit { vDSP_destroy_fftsetup(setup) }

    // Log spacing above the bass range, with each band covering at least one FFT bin.
    private func resize(_ count: Int) {
        let high: Double = min(16000, rate * 0.46)
        let cuts: [Int] = (0...count).map { (i: Int) -> Int in
            let frequency: Double = 80 * pow(1 + high / 80, Double(i) / Double(count)) - 80
            return min(n / 2, max(1, Int((frequency * Double(n) / rate).rounded())))
        }
        bins = zip(cuts, cuts.dropFirst()).map { (a: Int, b: Int) -> Range<Int> in a..<max(a + 1, b) }
        levels = .init(repeating: 0, count: count)
    }

    func analyze(_ frame: [Float], count: Int, gain: Float) -> [Float] {
        if count != levels.count { resize(count) }
        let rms: Float = vDSP.rootMeanSquare(frame)
        audible = rms.isFinite && rms > 0.00013
        if audible {
            vDSP.multiply(frame, window, result: &input)
            real.withUnsafeMutableBufferPointer { (r: inout UnsafeMutableBufferPointer<Float>) in
                imag.withUnsafeMutableBufferPointer { (i: inout UnsafeMutableBufferPointer<Float>) in
                    var split: DSPSplitComplex = DSPSplitComplex(realp: r.baseAddress!, imagp: i.baseAddress!)
                    input.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
                        vDSP_ctoz(
                            bytes.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1,
                            vDSP_Length(n / 2))
                    }
                    vDSP_fft_zrip(setup, &split, 1, order, FFTDirection(FFT_FORWARD))
                    vDSP_zvmags(&split, 1, &power, 1, vDSP_Length(n / 2))
                }
            }
            let peak: Float = 10 * log10(max(power.dropFirst().max() ?? 0, 1e-14)) - 20 * log10(Float(n))
            reference = max(-54, peak, reference - 0.22)
        }
        let scale: Float = 20 * log10(Float(n))
        for index: Int in bins.indices {
            var target: Float = 0
            if audible {
                let band: Float = power[bins[index]].max() ?? 0
                let db: Float = 10 * log10(max(band, 1e-14)) - scale
                let tilt: Float = 9 * Float(index) / Float(count)
                target = min(1, max(0, 0.88 + (db - reference + tilt + gain) / 46))
            }
            let speed: Float = target > levels[index] ? 0.63 : 0.17
            levels[index] += speed * (target - levels[index])
        }
        return levels
    }
}

struct Activity {
    private(set) var lastMusic: TimeInterval = -.infinity
    mutating func update(now: TimeInterval, audible: Bool) {
        if audible { lastMusic = now }
    }
    func collapsed(now: TimeInterval) -> Bool { now - lastMusic >= 4 }
}
