//
//  MagicTowerApp.swift
//

import SwiftUI

@main
struct MagicTowerApp: App {
    var body: some Scene {
        WindowGroup {
            GameRootView()
        }
        #if os(macOS)
        .defaultSize(width: 1080, height: 780)
        #endif
    }
}
