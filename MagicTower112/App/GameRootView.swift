//
//  GameRootView.swift
//  SwiftUI 只负责把 SpriteKit 场景放进窗口，所有布局仍在 SKScene 里做，
//  这样坐标系和原版 Java 的 1296×936 完全一致。
//

import SwiftUI
import SpriteKit

/// 保证 GameState / GameScene 只被创建一次；有存档就接着上次的进度
private final class GameHolder: ObservableObject {
    let state = GameState.restore() ?? GameState()
    lazy var scene: GameScene = {
        let scene = GameScene(state: state)
        scene.scaleMode = .aspectFit
        return scene
    }()
}

struct GameRootView: View {
    @StateObject private var holder = GameHolder()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        #if os(iOS)
        sceneView.statusBarHidden(true)
        #else
        sceneView
        #endif
    }

    private var sceneView: some View {
        SpriteView(scene: holder.scene, preferredFramesPerSecond: 60)
            .ignoresSafeArea()
            .preferredColorScheme(.dark)
            .onChange(of: scenePhase) { phase in
                // 切后台、被打断时落盘，BGM 也先停
                if phase != .active {
                    holder.state.persist(force: true)
                    Sfx.shared.pauseMusic()
                } else {
                    Sfx.shared.startMusic()
                }
            }
    }
}
