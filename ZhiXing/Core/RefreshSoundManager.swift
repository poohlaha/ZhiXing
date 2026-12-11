//
//  RefreshSoundManager.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import AVFoundation
import Foundation

/// 网页刷新音效管理器
/// 负责读取/保存开关状态，并合成播放清澈柔和的双音水晶刷新提示音
final class RefreshSoundManager {
    static let shared = RefreshSoundManager()

    /// 本地保存键（与通用设置页保持一致）
    private let refreshSoundKey = "refreshSoundEnabled"

    /// 音频播放器缓存
    private var audioPlayer: AVAudioPlayer?

    private init() {}

    /// 刷新音效是否开启（默认开启）
    var isEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: refreshSoundKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: refreshSoundKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: refreshSoundKey)
        }
    }

    /// 若已开启刷新音效，则播放清澈柔和的双音刷新提示音
    func playIfEnabled() {
        guard isEnabled else {
            return
        }

        playRefreshSound()
    }

    /// 直接播放刷新提示音（使用 .ambient 类别，遵守静音键且不打断背景音乐）
    func playRefreshSound() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, options: [.mixWithOthers])
            try session.setActive(true)

            if audioPlayer == nil {
                let wavData = Self.makeCrystalRefreshWavData()
                let player = try AVAudioPlayer(data: wavData)
                player.volume = 0.85
                player.prepareToPlay()
                audioPlayer = player
            }

            audioPlayer?.currentTime = 0
            audioPlayer?.play()
        } catch {
            // 音频会话不可用时静默忽略，不影响刷新流程
        }
    }

    // MARK: - 内存合成双音水晶提示音（44.1kHz, 16-bit PCM WAV）

    private static func makeCrystalRefreshWavData() -> Data {
        let sampleRate = 44100
        let duration = 0.28
        let frameCount = Int(Double(sampleRate) * duration)

        var pcmSamples = [Int16](repeating: 0, count: frameCount)

        // 双音纯五度上行（G5 -> D6），轻盈清澈、无刺耳高频
        let note1Start = 0.0
        let note1Freq = 783.99 // G5

        let note2Start = 0.068
        let note2Freq = 1174.66 // D6

        for i in 0 ..< frameCount {
            let t = Double(i) / Double(sampleRate)
            var sample = 0.0

            // 第一音：柔和起音 + 自然指数衰减
            if t >= note1Start {
                let dt = t - note1Start
                let attack = min(1.0, dt / 0.005)
                let decay = exp(-dt * 18.0)
                let env = attack * decay

                let fundamental = sin(2.0 * .pi * note1Freq * dt)
                let harmonic = 0.20 * sin(2.0 * .pi * note1Freq * 2.0 * dt)
                sample += (fundamental + harmonic) * env * 0.26
            }

            // 第二音：纯五度上行点亮，余韵更清澈通透
            if t >= note2Start {
                let dt = t - note2Start
                let attack = min(1.0, dt / 0.006)
                let decay = exp(-dt * 14.5)
                let env = attack * decay

                let fundamental = sin(2.0 * .pi * note2Freq * dt)
                let harmonic = 0.16 * sin(2.0 * .pi * note2Freq * 2.0 * dt)
                sample += (fundamental + harmonic) * env * 0.30
            }

            // 末尾 15ms 线性淡出，确保绝对无爆音
            let remaining = duration - t
            if remaining < 0.015 {
                sample *= max(0.0, remaining / 0.015)
            }

            let clamped = max(-1.0, min(1.0, sample))
            pcmSamples[i] = Int16(clamped * Double(Int16.max))
        }

        return encodeWav(samples: pcmSamples, sampleRate: sampleRate)
    }

    private static func encodeWav(samples: [Int16], sampleRate: Int) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = 36 + dataSize

        var data = Data()
        data.reserveCapacity(44 + Int(dataSize))

        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendLittleEndian(chunkSize, to: &data)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"

        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendLittleEndian(UInt32(16), to: &data) // PCM subchunk size
        appendLittleEndian(UInt16(1), to: &data) // AudioFormat = 1 (PCM)
        appendLittleEndian(numChannels, to: &data)
        appendLittleEndian(UInt32(sampleRate), to: &data)
        appendLittleEndian(byteRate, to: &data)
        appendLittleEndian(blockAlign, to: &data)
        appendLittleEndian(bitsPerSample, to: &data)

        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendLittleEndian(dataSize, to: &data)

        samples.withUnsafeBufferPointer { buffer in
            if let baseAddress = buffer.baseAddress {
                data.append(
                    UnsafeBufferPointer(
                        start: UnsafeRawPointer(baseAddress).assumingMemoryBound(to: UInt8.self),
                        count: Int(dataSize)
                    )
                )
            }
        }

        return data
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var littleEndianValue = value.littleEndian
        withUnsafeBytes(of: &littleEndianValue) { bytes in
            data.append(contentsOf: bytes)
        }
    }
}
