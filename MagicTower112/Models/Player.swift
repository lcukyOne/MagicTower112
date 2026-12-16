//
//  Player.swift
//  对应原版 com.mymt.bean.PlayerBean
//

import Foundation

enum Direction: String, Codable {
    case left, down, right, up

    /// 对应原版 toward: 0 左 / 1 下 / 2 右 / 3 上
    var toward: Int {
        switch self {
        case .left: return 0
        case .down: return 1
        case .right: return 2
        case .up: return 3
        }
    }

    var textureName: String {
        switch self {
        case .left: return "p_left"
        case .down: return "p_down"
        case .right: return "p_right"
        case .up: return "p_up"
        }
    }

    var delta: (dCol: Int, dRow: Int) {
        switch self {
        case .left: return (-1, 0)
        case .down: return (0, 1)
        case .right: return (1, 0)
        case .up: return (0, -1)
        }
    }
}

/// 玩家属性。初始值与原版完全一致（1 级 / 1000 血 / 10 攻 / 10 防）。
struct Player: Codable, Equatable {
    var level = 1
    var hp = 1000
    var atk = 10
    var def = 10
    var money = 0
    var exp = 0
    var yKey = 0
    var bKey = 0
    var rKey = 0

    var toward: Direction = .down
    var col = 5
    var row = 9
}

/// 对应原版 com.mymt.bean.ItemsBean —— 四个剧情开关
struct GameItems: Codable, Equatable {
    var hasCross = false      // 幸运十字架
    var hasForecast = false   // 圣光徽：怪物手册
    var hasJump = false       // 风之罗盘：楼层跳跃
    var hasHammer = false     // 星光神榔
}
