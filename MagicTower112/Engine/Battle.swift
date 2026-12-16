//
//  Battle.swift
//  对应原版 com.mymt.util.ForecastUtil.forecast() 与 BattleUtil.attack()
//
//  原版公式（v1.12 经典）：
//    击杀所需回合数 = ceil(怪物HP / (我方攻击 - 怪物防御))
//    我方损失       = 回合数 × (怪物攻击 - 我方防御)
//
//  注意：Java 版这里用的是整除（向下取整），会少算一个回合，
//  导致「显示损耗」比实际掉血少。本实现按原版魔塔修正为向上取整。
//

import Foundation

enum Battle {
    /// 预计损失血量。nil 表示打不动（攻击力不足以破防），原版显示 "???"。
    static func forecast(player: Player, monster: Monster) -> Int? {
        let damagePerHit = player.atk - monster.def
        guard damagePerHit > 0 else { return nil }
        guard player.def < monster.atk else { return 0 }   // 完全免伤

        let hits = (monster.hp + damagePerHit - 1) / damagePerHit
        return hits * (monster.atk - player.def)
    }

    /// 敌人能否被击败：判定条件与原版一致——预计损失必须严格小于当前血量。
    static func canWin(player: Player, monster: Monster) -> Bool {
        guard let loss = forecast(player: player, monster: monster) else { return false }
        return loss < player.hp
    }
}
