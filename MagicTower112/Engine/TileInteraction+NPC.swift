//
//  TileInteraction+NPC.swift
//  原版 MTGame 里 case 25/26/27/28 只做了「清格子 + 走进去」，对话从未接上
//  （DialoguesBean 里那些文本的调用全被作者注释掉了）。
//  这里按楼层把它们接回去，并且区分两类 NPC：
//    · 商店型（第 5 / 12 / 13 层）：开面板，格子保留，可以反复来买
//    · 剧情型：讲完话清格子走进去，与其它道具一致
//

import Foundation

extension GameState {

    /// 讲完话再走进去（剧情 NPC 用）
    func stepInWhenDone(col: Int, row: Int) {
        clearTile(col: col, row: row)
        movePlayer(toCol: col, toRow: row)
    }

    // MARK: - 神秘老人

    func visitElder(col: Int, row: Int) {
        switch floor {
        case 5, 13:
            // 这两个是商店型，格子不动
            if let shop = Shops.shop(floor: floor, tile: 26) {
                openShop(shop)
            }

        case 2:
            // 原版 case 21 被注释，没有正文，这里补一段最短的过场
            startDialogue([
                "您已经得救了！",
                "哦，我的孩子，真是太感谢你了！这个地方又脏又坏，我真的是快待不下去了。",
                "快走吧，我还得去救被关在这里的公主。",
                "哦，你是来救公主的，为了表示对你的感谢，这个东西就送给你吧。\n这还是我年轻的时候用过的，拿着它去解救公主吧！",
            ]) { [weak self] in
                self?.modifyPlayer { $0.atk += 30 }
                self?.message("老人送了你一把 钢剑，攻击加 30 ！")
                self?.stepInWhenDone(col: col, row: row)
            }

        case 15:
            // 原版 case 3 / 4：500 点经验换圣光剑（攻击 +120）
            if player.exp >= 500 {
                startDialogue(DialogueTable.lines(4)) { [weak self] in
                    self?.modifyPlayer { p in
                        p.exp -= 500
                        p.atk += 120
                    }
                    self?.message("用 500 点经验换到了 圣光剑，攻击加 120 ！")
                    self?.stepInWhenDone(col: col, row: row)
                }
            } else {
                startDialogue(DialogueTable.lines(3))
            }

        case 16:
            // 原版 case 5：把一个东西托付给你，交给 22 层的彩蝶仙子
            startDialogue(DialogueTable.lines(5)) { [weak self] in
                self?.setFlag("hasIceStaff")
                self?.message("得到 冰之灵杖 —— 拿去给第 22 层的彩蝶仙子看")
                self?.stepInWhenDone(col: col, row: row)
            }

        default:
            message("老人没有理你。")
        }
    }

    // MARK: - 商人

    func visitMerchant(col: Int, row: Int) {
        switch floor {
        case 5, 12:
            if let shop = Shops.shop(floor: floor, tile: 27) {
                openShop(shop)
            }

        case 2:
            // 原版 case 22：给钢盾，防御 +30
            startDialogue(DialogueTable.lines(22)) { [weak self] in
                self?.modifyPlayer { $0.def += 30 }
                self?.message("商人送了你一面 钢盾，防御加 30 ！")
                self?.stepInWhenDone(col: col, row: row)
            }

        case 15:
            // 原版 case 7 / 8：500 金币换圣光盾（防御 +120）
            if player.money >= 500 {
                startDialogue(DialogueTable.lines(8)) { [weak self] in
                    self?.modifyPlayer { p in
                        p.money -= 500
                        p.def += 120
                    }
                    self?.message("用 500 金币换到了 圣光盾，防御加 120 ！")
                    self?.stepInWhenDone(col: col, row: row)
                }
            } else {
                startDialogue(DialogueTable.lines(7))
            }

        default:
            message("商人没有好东西卖给你。")
        }
    }

    // MARK: - 小偷（第 4 层）

    func visitThief(col: Int, row: Int) {
        if !flag("thiefFirst") {
            startDialogue(DialogueTable.lines(12)) { [weak self] in
                guard let self else { return }
                self.setFlag("thiefFirst")
                // 原版写的是 LvMap[2][6][1] = 1（砖墙），语义反了；这里按「打开通路」清成空地
                self.setTile(0, onLayer: 2, col: 1, row: 6)
                self.message("小偷帮你把第 2 层的路打开了。")
            }
            return
        }

        if items.hasHammer && !flag("thiefPath18") {
            startDialogue(DialogueTable.lines(26)) { [weak self] in
                guard let self else { return }
                self.setFlag("thiefPath18")
                self.setTile(0, onLayer: 18, col: 5, row: 8)
                self.setTile(0, onLayer: 18, col: 5, row: 9)
                self.message("小偷用星光神榔打通了第 18 层的路。")
            }
            return
        }

        if flag("thiefPath18") {
            message("小偷：路我都给你打通了，去吧。")
        } else {
            message("小偷：你要是找到嵌了红宝石的铁榔头，我还能帮你打通第 18 层。")
        }
    }
}
