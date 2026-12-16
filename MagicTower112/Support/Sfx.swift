//
//  Sfx.swift
//  音效 + BGM 播放。
//
//  素材来源：https://github.com/ckcz123/mota-js （BSD 3-Clause, ckcz123）
//  原始文件归档在 素材源/audio/mota-js/，打包进 Resources 的是改过名的副本：
//    cursor → sfx_step   door → sfx_door    item → sfx_key    gem → sfx_pick
//    attack → sfx_hit    equip → sfx_win    error → sfx_fail  confirm → sfx_page
//    floor  → sfx_floor  bgms/bgm → bgm
//
//  为什么不用 SKAction.playSoundFileNamed：
//  - 它每次调用都新建播放器，连按方向键会叠一堆；
//  - 没法限流、没法调音量、也没法管 BGM。
//  这里自己维护播放器池：每个音效 4 个 AVAudioPlayer 轮转，按最小间隔限流。
//

import Foundation
import AVFoundation

#if os(iOS)
import UIKit
#endif

final class Sfx {

    static let shared = Sfx()

    /// 总开关 / 音乐开关（以后接设置界面就挂这两个）
    var isEnabled = true
    var musicEnabled = true

    var volume: Float = 0.85 { didSet { applyVolume() } }
    var musicVolume: Float = 0.26 { didSet { music?.volume = musicVolume } }

    private var players: [String: [AVAudioPlayer]] = [:]
    private var cursor: [String: Int] = [:]
    private var lastPlayed: [String: TimeInterval] = [:]
    private var music: AVAudioPlayer?
    private var didLoad = false

    /// 每个音效自身的相对音量（mota-js 那套原始响度不统一，这里拉平一下）
    private static let gains: [String: Float] = [
        "sfx_step": 0.40,
        "sfx_door": 0.75,
        "sfx_key": 0.70,
        "sfx_pick": 0.65,
        "sfx_hit": 0.85,
        "sfx_fail": 0.75,
        "sfx_win": 0.70,
        "sfx_page": 0.45,
        "sfx_floor": 0.65,
    ]

    /// 最小间隔（秒）。走路最密，给 0.07 秒。
    private static let throttles: [String: TimeInterval] = [
        "sfx_step": 0.07,
        "sfx_hit": 0.09,
    ]

    private init() {
        #if os(iOS)
        // 跟着媒体音量走、静音键也能静音，不打断用户正在听的音乐
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
    }

    // MARK: - 资源查找

    /// 先找 mp3 再找 wav：换成别的音源时不用改代码
    private func url(for name: String) -> URL? {
        for ext in ["mp3", "wav", "m4a", "caf"] {
            if let url = Bundle.main.url(forResource: name, withExtension: ext) { return url }
        }
        return nil
    }

    /// 懒加载：命令行跑逻辑测试时没有 Bundle 资源，也不会刷一屏警告
    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        for name in Self.gains.keys {
            guard let url = url(for: name) else {
                print("[Sfx] 缺少音频资源：\(name)")
                continue
            }
            for _ in 0..<4 {
                guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
                player.volume = volume * Self.gains[name]!
                player.prepareToPlay()
                players[name, default: []].append(player)
            }
        }
    }

    private func applyVolume() {
        for (name, pool) in players {
            let gain = Self.gains[name] ?? 1
            for player in pool { player.volume = volume * gain }
        }
    }

    // MARK: - 音效

    func play(_ name: String) {
        guard isEnabled else { return }
        loadIfNeeded()
        guard let pool = players[name], !pool.isEmpty else { return }

        let now = CACurrentMediaTime()
        let gap = Self.throttles[name] ?? 0.02
        if let last = lastPlayed[name], now - last < gap { return }
        lastPlayed[name] = now

        let index = (cursor[name] ?? 0) % pool.count
        cursor[name] = index + 1

        let player = pool[index]
        if player.isPlaying { player.currentTime = 0 }
        player.play()
    }

    // MARK: - BGM

    func startMusic(_ name: String = "bgm") {
        guard musicEnabled else { return }
        if let music, music.isPlaying { return }
        if music == nil {
            guard let url = url(for: name), let player = try? AVAudioPlayer(contentsOf: url) else {
                print("[Sfx] 缺少 BGM：\(name)")
                return
            }
            player.numberOfLoops = -1      // 无限循环
            player.volume = musicVolume
            player.prepareToPlay()
            music = player
        }
        music?.play()
    }

    func pauseMusic() {
        music?.pause()
    }

    func stopMusic() {
        music?.stop()
        music?.currentTime = 0
    }
}
