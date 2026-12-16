//
//  AutoPlay.swift
//  仅 DEBUG：带启动参数时，在首帧前同步摆好状态，用来出验证截图。
//  发布构建里不存在这段代码。
//
//  用法：
//    -autoplay                 第 0 层撞仙子，停在对话
//    -autoplay -finish         连对话和上楼一起跑完
//    -autoplay -shop           摆到第 3 层并打开商店面板
//    -autoplay -forecast       摆到第 1 层打开怪物手册
//    -autoplay -jump           摆到第 12 层打开风之罗盘
//    -autoplay -battle         直接放一次战斗页（会逐回合演）
//    -autoplay -warn           摆到第 1 层，攻击 2 打不动史莱姆，弹「打不过」页
//    -autoplay -boss           摆到第 26 层塔顶，看 3×3 大魔王与结界提示
//    -autoplay -ending         塔顶 + 两把灵杖 + 够打的数值，直接开最终战
//    -autoplay -clear          跳过战斗，直接看通关结算页
//

#if DEBUG
import SpriteKit

extension GameScene {
    func runAutoPlayScriptIfNeeded() {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-autoplay") else { return }

        if args.contains("-longline") {
            // 最长的一段台词（十字架交给仙子那段，含多行 + 超长单行）
            state.startDialogue(DialogueTable.lines(1))
            for _ in 0..<1 { state.advanceDialogue() }
            refreshAll()
            return
        }

        if args.contains("-dragon") {
            // 26 层最终 boss：验证怪物手册里能看到魔龙
            state.debugSetup(floor: 26, col: 5, row: 7, giveItems: true)
            state.setFlag("hasFireStaff")
            state.setFlag("hasHeartStaff")
            state.openForecast()
            refreshAll()
            return
        }

        if args.contains("-roof") {
            // 塔顶：站到 22 层入口，验证「塔顶商人」摆位与 21 层后禁跳跃
            state.debugSetup(floor: 22, col: 5, row: 2, money: 3200, exp: 2600, giveItems: true)
            state.debugSetAttack(2848)
            state.debugSetDef(3007)
            state.debugSetHp(15848)
            refreshAll()
            return
        }

        if args.contains("-shop") {
            state.debugSetup(floor: 3, col: 5, row: 1, money: 260)
            state.openShop(Shops.floor3)
            refreshAll()
            return
        }

        if args.contains("-forecast") {
            state.debugSetup(floor: 1, col: 5, row: 9, giveItems: true)
            state.openForecast()
            refreshAll()
            return
        }

        if args.contains("-jump") {
            state.debugSetup(floor: 12, col: 5, row: 9, giveItems: true)
            state.openJump()
            refreshAll()
            return
        }

        if args.contains("-warn") {
            // 攻击压到 1（= 史莱姆防御），一点都打不穿
            state.debugSetup(floor: 1, col: 5, row: 9)
            state.debugSetAttack(1)
            let monster = Monster.byTile[40]
            if let monster {
                state.openWarning(WarningRecord(monster: monster, loss: nil, hits: nil,
                                                player: state.player))
            }
            refreshAll()
            return
        }

        if args.contains("-boss") {
            state.debugSetup(floor: 26, col: 5, row: 4)
            state.message(EndingTable.sealedByBarrier)
            refreshAll()
            return
        }

        if args.contains("-ending") {
            state.debugSetup(floor: 26, col: 5, row: 4)
            state.setFlag("hasFireStaff")
            state.setFlag("hasHeartStaff")
            state.debugSetAttack(1500)
            state.debugSetDef(900)
            state.debugSetHp(8000)
            state.challengeDragon(col: 5, row: 3)
            refreshAll()
            return
        }

        if args.contains("-clear") {
            state.debugSetup(floor: 26, col: 5, row: 3)
            state.clearDragonBody()
            state.debugShowEnding()
            refreshAll()
            return
        }

        if args.contains("-battle") {
            state.debugSetup(floor: 1, col: 5, row: 9)
            state.debugShowBattle()
            refreshAll()
            return
        }

        // 撞上仙子：只弹对话，人不移动
        move(.up)

        guard args.contains("-finish") else { return }

        while state.isDialogueActive {
            advanceDialogue()
        }
        // 第 0 层 (5,9) 一路向上 9 步踩到楼梯
        for _ in 0..<9 {
            move(.up)
        }
    }
}
#endif
