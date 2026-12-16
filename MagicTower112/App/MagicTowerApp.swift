//
//  MagicTowerApp.swift
//  iOS 的 SwiftUI 入口；macOS 走 App/MacApp.swift（AppKit 自建窗口）
//

import SwiftUI

#if !os(macOS)
@main
struct MagicTowerApp: App {
    var body: some Scene {
        WindowGroup {
            GameRootView()
        }
    }
}
#endif
