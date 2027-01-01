import CoreAudio
import Foundation
import os

struct CaptureError: LocalizedError {
    let stage: String
    let code: OSStatus
    var errorDescription: String? { "\(stage)失败（\(code)）" }
}

// The render callback only copies samples into a fixed-size, nonblocking ring.
final class Ring: Sendable {
    static let count: Int = 2048
    private struct Frame: Sendable {
        var values: [Float] = .init(repeating: 0, count: Ring.count)
        var head: Int = 0
        var fresh: Bool = false
    }
    private let storage: OSAllocatedUnfairLock<Frame> = OSAllocatedUnfairLock(initialState: Frame())

    func push(_ input: UnsafePointer<Float>, count: Int) {
        let n: Int = min(count, Ring.count)
        guard n > 0 else { return }
        _ = storage.withLockIfAvailableUnchecked { (frame: inout Frame) in
            let first: Int = min(Ring.count - frame.head, n)
            frame.values.withUnsafeMutableBufferPointer { (target: inout UnsafeMutableBufferPointer<Float>) in
                let src: UnsafePointer<Float> = input.advanced(by: count - n)
                target.baseAddress!.advanced(by: frame.head).update(from: src, count: first)
                if n > first { target.baseAddress!.update(from: src.advanced(by: first), count: n - first) }
            }
            frame.head = (frame.head + n) % Ring.count
            frame.fresh = true
        }
    }

    func read(into result: inout [Float]) -> Bool {
        precondition(result.count == Ring.count)
        return storage.withLockUnchecked { (frame: inout Frame) in
            guard frame.fresh else { return false }
            let tail: Int = Ring.count - frame.head
            frame.values.withUnsafeBufferPointer { (src: UnsafeBufferPointer<Float>) in
                result.withUnsafeMutableBufferPointer { (dest: inout UnsafeMutableBufferPointer<Float>) in
                    dest.baseAddress!.update(from: src.baseAddress!.advanced(by: frame.head), count: tail)
                    dest.baseAddress!.advanced(by: tail).update(from: src.baseAddress!, count: frame.head)
                }
            }
            frame.fresh = false
            return true
        }
    }
}

final class SystemAudio {
    private var tap: AudioObjectID = 0
    private var aggregate: AudioObjectID = 0
    private var io: AudioDeviceIOProcID?
    private var started: Bool = false
    let ring: Ring = Ring()
    private let queue: DispatchQueue = DispatchQueue(label: "SoundStrip.audio", qos: .userInteractive)

    private func check(_ status: OSStatus, _ stage: String) throws {
        if status != noErr { throw CaptureError(stage: stage, code: status) }
    }

    func start() throws -> Double {
        precondition(tap == 0 && aggregate == 0)
        defer { if !started { stop() } }
        let description: CATapDescription = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        description.name = "SoundStrip"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try check(AudioHardwareCreateProcessTap(description, &tap), "访问系统声音")

        var key: AudioObjectPropertyAddress = .init(
            mSelector: kAudioTapPropertyFormat, mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var format: AudioStreamBasicDescription = .init()
        var size: UInt32 = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        try check(AudioObjectGetPropertyData(tap, &key, 0, nil, &size, &format), "读取音频格式")
        guard format.mFormatID == kAudioFormatLinearPCM, format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
            format.mChannelsPerFrame == 1, format.mBitsPerChannel == 32, format.mSampleRate > 0
        else {
            throw CaptureError(stage: "识别单声道浮点音频格式", code: -1)
        }
        let spec: [String: Any] = [
            kAudioAggregateDeviceNameKey: "SoundStrip",
            kAudioAggregateDeviceUIDKey: "app.menubartools.SoundStrip." + UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: description.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey: true,
                ]
            ],
        ]
        try check(AudioHardwareCreateAggregateDevice(spec as CFDictionary, &aggregate), "创建音频输入")
        let buffer: Ring = ring
        let handler: AudioDeviceIOBlock = { _, data, _, _, _ in
            let channel: AudioBuffer = data.pointee.mBuffers
            guard channel.mNumberChannels == 1, let raw: UnsafeMutableRawPointer = channel.mData else {
                return
            }
            buffer.push(
                raw.assumingMemoryBound(to: Float.self),
                count: Int(channel.mDataByteSize) / MemoryLayout<Float>.stride)
        }
        try check(AudioDeviceCreateIOProcIDWithBlock(&io, aggregate, queue, handler), "创建音频回调")
        try check(AudioDeviceStart(aggregate, io), "启动频谱")
        started = true
        return format.mSampleRate
    }

    func stop() {
        if let proc: AudioDeviceIOProcID = io {
            if started { AudioDeviceStop(aggregate, proc) }
            AudioDeviceDestroyIOProcID(aggregate, proc)
            io = nil
        }
        started = false
        if aggregate != 0 {
            AudioHardwareDestroyAggregateDevice(aggregate)
            aggregate = 0
        }
        if tap != 0 {
            AudioHardwareDestroyProcessTap(tap)
            tap = 0
        }
    }
    deinit { stop() }
}
