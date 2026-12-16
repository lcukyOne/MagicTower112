//
//  DebugHooks.swift
//  仅 DEBUG：给自动截图脚本用的状态注入入口。
//  发布构建里整份文件都不会编进去。
//

#if DEBUG
import Foundation

extension GameState {
    /// 直接把玩家摆到某层某格，并可选给钱、给道具
    func debugSetup(floor target: Int, col: Int? = nil, row: Int? = nil, money: Int? = nil,
                    exp: Int? = nil, giveItems: Bool = false) {
        // teleport 会顺手更新 floor 与 maxFloor（这两个属性的 setter 是文件私有的）
        teleport(toLayer: target, col: col ?? player.col, row: row ?? player.row)
        if let money { modifyPlayer { $0.money = money } }
        if let exp { modifyPlayer { $0.exp = exp } }
        if giveItems {
            modifyItems {
                $0.hasForecast = true
                $0.hasJump = true
            }
        }
    }

    /// 把攻击压到指定值（用来演示「打不动」）
    func debugSetAttack(_ value: Int) {
        modifyPlayer { $0.atk = value }
    }

    /// 直接改防御（塔顶最终战要够硬才打得过）
    func debugSetDef(_ value: Int) {
        modifyPlayer { $0.def = value }
    }

    /// 把生命压到指定值（用来演示「打完会死」）
    func debugSetHp(_ value: Int) {
        modifyPlayer { $0.hp = value }
    }

    /// 触发一次假的战斗页，纯看画面
    func debugShowBattle(tileID: Int = 40, loss: Int = 60) {
        guard let monster = Monster.byTile[tileID] else { return }
        let dmg = max(1, player.atk - monster.def)
        startBattle(BattleRecord(monster: monster,
                                 loss: loss,
                                 hits: (monster.hp + dmg - 1) / dmg,
                                 money: monster.money,
                                 exp: monster.exp,
                                 player: player))
    }
}
#endif
