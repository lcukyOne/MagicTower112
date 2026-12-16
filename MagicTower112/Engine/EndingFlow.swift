//
//  EndingFlow.swift
//  通关结局 —— 原版没有这段，是这次自己设计并补上的
//
//  原版事实（对照素材源/src/com/mymt/）：
//    · DialoguesBean.java 结尾那段「恭喜通关！您的通关时间是…… + 写 通关记录.txt」
//      整段被作者注释掉了 —— 也就是说 v1.12 打到塔顶什么都没有。
//    · tile 202 炎之灵杖（23 层 4,5）、tile 203 心之灵杖（25 层 6,5）
//      只做了 setFlag + 清格子，全文再没有第二处读取，属于没做完的伏笔。
//    · 第 26 层 (1~3 行, 4~6 列) 是 t191~t199 九格拼出来的 3×3 大魔王图，
//      中间格正好是 tile 198（MonsterData 里的「魔龙」），
//      但原版 tile 分支里没有 191~199，走到跟前就是一块挡路的装饰。
//
//  这里的设计（三步，尽量少加机制）：
//    1. 结界：两把灵杖没集齐，靠近 (3,5) 会被弹回来，只给一句提示，不扣血不清格。
//    2. 最终战：集齐了就把魔龙从 99999/9999/5000 的占位数值
//       换成削弱后的真身（Monster.dragonBody），走正常战斗流程（含「打不过」拦截）。
//    3. 收尾：打完清掉 3×3、播魔王临终 + 公主道谢、再弹结算页。
//

import Foundation

extension GameState {

    /// 两把灵杖都在身上
    var bothStaffsReady: Bool { flag("hasFireStaff") && flag("hasHeartStaff") }

    /// 顶层魔龙中间格（第 26 层 第 3 行 第 5 列 = tile 198）
    func challengeDragon(col: Int, row: Int) {
        guard bothStaffsReady else {
            sound("sfx_fail")
            message(EndingTable.sealedByBarrier)
            return
        }

        let boss = Monster.dragonBody
        let damagePerHit = max(1, player.atk - boss.def)
        let hits = (boss.hp + damagePerHit - 1) / damagePerHit
        let loss = Battle.forecast(player: player, monster: boss)

        guard let loss, loss < player.hp else {
            sound("sfx_fail")
            openWarning(WarningRecord(monster: boss,
                                      loss: player.atk > boss.def ? loss : nil,
                                      hits: hits,
                                      player: player))
            return
        }

        sound("sfx_hit")
        let before = player
        modifyPlayer {
            $0.hp -= loss
            $0.money += boss.money
            $0.exp += boss.exp
        }
        clearDragonBody()
        movePlayer(toCol: col, toRow: row)

        pendingEnding = true
        startBattle(BattleRecord(monster: boss, loss: loss, hits: hits,
                                 money: boss.money, exp: boss.exp,
                                 player: before))
    }

    /// 3×3 的魔龙图一起清掉，塔顶才真的空出来
    func clearDragonBody() {
        for row in 1...3 {
            for col in 4...6 {
                setTile(0, col: col, row: row)
            }
        }
    }

    /// 调试/测试用：不经过战斗直接进结局
    func debugForceEnding() {
        guard !isCleared else { return }
        clearDragonBody()
        finishGame()
    }
}
