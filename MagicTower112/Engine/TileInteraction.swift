//
//  TileInteraction.swift
//  对应原版 com.mymt.MTGame.interaction(int x, int y) —— 全游戏的大脑
//
//  原版是一个 81 个 case 的 switch。这里逐条对照翻译，
//  注释里的编号即地图 tile id（与 Resources/t<id>.png 对应）。
//

import Foundation

extension GameState {

    /// 玩家要走进 (col,row) 这一格时调用。参数 id 是该格当前 tile id。
    func handleTile(_ id: Int, col: Int, row: Int) {

        // 通用「吃掉这一格并走进去」动作
        func stepIn() {
            clearTile(col: col, row: row)
            movePlayer(toCol: col, toRow: row)
        }

        switch id {
        case 0:                         // 空地
            movePlayer(toCol: col, toRow: row)

        case 1, 5, 15, 19, 20:          // 砖墙 / 石块 / 护栏 / 火海 / 星空：挡路
            break

        case 2:                         // 黄门
            guard player.yKey > 0 else { message("没有黄钥匙，这扇门打不开。"); break }
            modifyPlayer { $0.yKey -= 1 }
            stepIn()
            sound("sfx_door")

        case 3:                         // 蓝门
            guard player.bKey > 0 else { message("没有蓝钥匙，这扇门打不开。"); break }
            modifyPlayer { $0.bKey -= 1 }
            stepIn()
            sound("sfx_door")

        case 4:                         // 红门
            guard player.rKey > 0 else { message("没有红钥匙，这扇门打不开。"); break }
            modifyPlayer { $0.rKey -= 1 }
            stepIn()
            sound("sfx_door")

        case 6:                         // [道具] 黄钥匙
            modifyPlayer { $0.yKey += 1 }
            stepIn()
            sound("sfx_key")
            message("得到一把 黄钥匙 ！")

        case 7:                         // [道具] 蓝钥匙
            modifyPlayer { $0.bKey += 1 }
            stepIn()
            sound("sfx_key")
            message("得到一把 蓝钥匙 ！")

        case 8:                         // [道具] 红钥匙
            modifyPlayer { $0.rKey += 1 }
            stepIn()
            sound("sfx_key")
            message("得到一把 红钥匙 ！")

        case 9:                         // [道具] 蓝宝石
            modifyPlayer { $0.def += 3 }
            stepIn()
            sound("sfx_pick")
            message("得到一个蓝宝石 防御力加 3 ！")

        case 10:                        // [道具] 红宝石
            modifyPlayer { $0.atk += 3 }
            stepIn()
            sound("sfx_pick")
            message("得到一个红宝石 攻击力加 3 ！")

        case 11:                        // [道具] 红药水
            modifyPlayer { $0.hp += 200 }
            stepIn()
            sound("sfx_pick")
            message("得到一个小血瓶 生命加 200 ！")

        case 12:                        // [道具] 蓝药水
            modifyPlayer { $0.hp += 500 }
            stepIn()
            sound("sfx_pick")
            message("得到一个大血瓶 生命加 500 ！")

        case 13:                        // 上楼
            goUpstairs()
            sound("sfx_floor")

        case 14:                        // 下楼
            goDownstairs()
            sound("sfx_floor")

        case 22:                        // 商店（第 3 层 / 第 11 层）
            if let shop = Shops.shop(floor: floor, tile: 22) {
                openShop(shop)
            } else {
                message("这个商店在这里没货。")
            }

        case 24:                        // [对话] 仙子（第 0 层序章 / 第 22 层彩蝶仙子）
            if floor == 22 {
                if flag("hasIceStaff") {
                    startDialogue(DialogueTable.lines(2))
                } else {
                    message("彩蝶仙子：等你拿到灵之杖再来找我。")
                }
            } else if !flag("fairyIntro") {
                // 原版：首次对话讲完 → 仙子让开通路并给三把钥匙
                startDialogue(DialogueTable.lines(24)) { [weak self] in
                    self?.completeFairyIntro()
                }
            } else if items.hasCross && !flag("fairyBoost") {
                // 原版 DialoguesBean case 1：交十字架后生命/攻击/防御各提升三分之一
                startDialogue(DialogueTable.lines(1)) { [weak self] in
                    self?.setFlag("fairyBoost")
                    self?.modifyPlayer { p in
                        p.hp = p.hp * 4 / 3
                        p.atk = p.atk * 4 / 3
                        p.def = p.def * 4 / 3
                    }
                    // 仙子把力量给完就散作光点离开，免得留一个「十字架在七楼」的过时台词
                    self?.clearTile(col: col, row: row)
                    self?.message("仙子把力量借给了你：生命、攻击、防御各提升三分之一，随后化作光点消失了")
                }
            } else {
                message("仙子：十字架在七楼，去把它带回来。")
            }

        case 25:                        // [对话] 小偷（第 4 层）
            visitThief(col: col, row: row)

        case 26:                        // [对话/商店] 神秘老人
            visitElder(col: col, row: row)

        case 27:                        // [对话/商店] 商人
            visitMerchant(col: col, row: row)

        case 28:                        // [对话] 公主（第 18 层）
            // 通关之后再去找她，换成另一段（EndingTable 里手写）
            let lines = isCleared ? EndingTable.princessAfterClear : DialogueTable.lines(19)
            startDialogue(lines, speaker: "公 主", portrait: 28) { [weak self] in
                self?.stepInWhenDone(col: col, row: row)
            }

        case 30:                        // [道具] 小飞羽
            modifyPlayer { $0.level += 1; $0.hp += 1000; $0.atk += 7; $0.def += 7 }
            stepIn()
            message("得到 小飞羽 等级提升一级 ！")

        case 31:                        // [道具] 大飞羽
            modifyPlayer { $0.level += 3; $0.hp += 3000; $0.atk += 21; $0.def += 21 }
            stepIn()
            message("得到 大飞羽 等级提升三级 ！")

        case 32:                        // [宝物] 幸运十字架
            modifyItems { $0.hasCross = true }
            stepIn()
            message("【幸运十字架】把它交给序章中的仙子，可以提升攻击、防御和生命值。")

        case 33:                        // [宝物] 圣水瓶
            modifyPlayer { $0.hp *= 2 }
            stepIn()
            message("【圣水瓶】生命值加倍。")

        case 34:                        // [宝物] 圣光徽
            modifyItems { $0.hasForecast = true }
            stepIn()
            message("【圣光徽】可以查看怪物基本情况。")

        case 35:                        // [宝物] 风之罗盘
            modifyItems { $0.hasJump = true }
            stepIn()
            message("【风之罗盘】可以在走过的楼层间跳跃。")

        case 36:                        // [道具] 钥匙盒
            modifyPlayer { $0.yKey += 1; $0.bKey += 1; $0.rKey += 1 }
            stepIn()
            message("得到 钥匙盒 各种钥匙数加 1 ！")

        case 38:                        // [宝物] 星光神榔
            modifyItems { $0.hasHammer = true }
            stepIn()
            message("【星光神榔】把它交给第四层的小偷，可以打开第十八层的隐藏地面。")

        case 39:                        // [道具] 金块
            modifyPlayer { $0.money += 300 }
            stepIn()
            message("得到 金块 金币数加 300 ！")

        case 40...70, 188:              // [怪物] 33 种怪物中的各个 tile
            fight(tileID: id, col: col, row: row)

        case 71:                        // [宝物] 铁剑
            modifyPlayer { $0.atk += 10 }
            stepIn()
            message("得到 铁剑 攻击加 10 ！")

        case 73:                        // [宝物] 钢剑
            modifyPlayer { $0.atk += 30 }
            stepIn()
            message("得到 钢剑 攻击加 30 ！")

        case 75:                        // [宝物] 圣光剑
            modifyPlayer { $0.atk += 120 }
            stepIn()
            message("得到 圣光剑 攻击加 120 ！")

        case 76:                        // [宝物] 铁盾
            modifyPlayer { $0.def += 10 }
            stepIn()
            message("得到 铁盾 防御加 10 ！")

        case 78:                        // [宝物] 钢盾
            modifyPlayer { $0.def += 30 }
            stepIn()
            message("得到 钢盾 防御加 30 ！")

        case 80:                        // [宝物] 星光盾
            modifyPlayer { $0.def += 120 }
            stepIn()
            message("得到 星光盾 防御加 120 ！")

        case 115, 119, 129:             // 可通过的护栏 / 可通行砖墙
            stepIn()

        case 202:                       // [宝物] 炎之灵杖
            setFlag("hasFireStaff")
            stepIn()
            message(bothStaffsReady ? EndingTable.bothStaffsReady : "得到 炎之灵杖")

        case 203:                       // [宝物] 心之灵杖
            setFlag("hasHeartStaff")
            stepIn()
            message(bothStaffsReady ? EndingTable.bothStaffsReady : "得到 心之灵杖")

        case 191, 192, 193, 194, 195, 196, 197, 199:
            // 塔顶 3×3 大魔王图的其余八格：只是身体，走过去是不可能的，
            // 真正能触发战斗的是中间那格 198（见下面的 case 198 与 EndingFlow.swift）
            break

        case 198:                       // [BOSS] 顶层大魔王「魔龙」
            challengeDragon(col: col, row: row)

        case 301:                       // 22 层 → 24 层
            teleport(toLayer: floor + 2, col: 5, row: 1)

        case 302:                       // 22 层 → 25 层
            teleport(toLayer: floor + 3, col: 1, row: 5)

        case 303:                       // 24 层 → 22 层
            teleport(toLayer: floor - 2, col: 5, row: 9)

        case 304:                       // 25 层 → 22 层
            teleport(toLayer: floor - 3, col: 9, row: 5)

        case 305:                       // 24 层 → 26 层
            teleport(toLayer: floor + 2, col: 5, row: 10)

        default:
            break
        }
    }

    /// 战斗结算。原版要求「预计损失 < 当前血量」才允许开打，否则原地不动。
    private func fight(tileID: Int, col: Int, row: Int) {
        guard let monster = Monster.byTile[tileID] else { return }

        let damagePerHit = max(1, player.atk - monster.def)
        let hits = (monster.hp + damagePerHit - 1) / damagePerHit
        let loss = Battle.forecast(player: player, monster: monster)

        // 战前预判：打不动 / 打完会倒下，都先拦在门外，不扣血也不让格子消失。
        // 原版这里只 message() 一行字，玩家往往没看清就已经点了第二下。
        guard let loss, loss < player.hp else {
            sound("sfx_fail")
            openWarning(WarningRecord(monster: monster,
                                      loss: player.atk > monster.def ? loss : nil,
                                      hits: hits,
                                      player: player))
            return
        }

        sound("sfx_hit")
        let before = player
        modifyPlayer {
            $0.hp -= loss
            $0.money += monster.money
            $0.exp += monster.exp
        }
        clearTile(col: col, row: row)
        movePlayer(toCol: col, toRow: row)

        startBattle(BattleRecord(monster: monster, loss: loss, hits: hits,
                                 money: monster.money, exp: monster.exp,
                                 player: before))
        message("击败 \(monster.name) 损失 \(loss) 生命，获得 \(monster.money) 金币 \(monster.exp) 经验")
    }
}
