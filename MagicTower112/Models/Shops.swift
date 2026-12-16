//
//  Shops.swift
//  对应原版 com.mymt.util.ShopUtil —— 6 个商店 / 每个 3 个商品 + 离开
//
//  原版靠键盘 W/S 移动光标、空格确认；手机上改成直接点某一行。
//  数值逐条照抄 ShopUtil.java，未做改动。
//

import Foundation

/// 购买时消耗的资源
enum ShopCost {
    case money(Int)
    case exp(Int)
    case key(KeyKind, Int)     // 卖钥匙：消耗一把钥匙换钱
    case free
}

enum KeyKind {
    case yellow, blue, red
}

/// 买到的东西，可叠加多个效果（提升等级那条同时加血加攻加防）
struct ShopGain {
    var hp = 0
    var atk = 0
    var def = 0
    var level = 0
    var money = 0
    var keys: [(KeyKind, Int)] = []
}

struct ShopItem {
    let title: String
    let cost: ShopCost
    let gain: ShopGain

    /// 资源够不够
    func affordable(_ p: Player) -> Bool {
        switch cost {
        case .free: return true
        case .money(let m): return p.money >= m
        case .exp(let e): return p.exp >= e
        case .key(let kind, let n):
            switch kind {
            case .yellow: return p.yKey >= n
            case .blue: return p.bKey >= n
            case .red: return p.rKey >= n
            }
        }
    }
}

struct Shop {
    let title: String
    let iconTile: Int
    let items: [ShopItem]

    /// 结算：先扣代价再加收益，返回一句提示
    func purchase(_ index: Int, player: inout Player) -> String {
        guard items.indices.contains(index) else { return "" }
        let item = items[index]
        guard item.affordable(player) else {
            return "资源不够，买不了「\(item.title)」"
        }
        // 防卡死：卖钥匙时每色至少留 1 把，免得把后面的门卖没了
        if case .key(let kind, let n) = item.cost {
            let owned = kind == .yellow ? player.yKey : (kind == .blue ? player.bKey : player.rKey)
            if owned - n < 1 {
                return "这是最后一把\(kind == .yellow ? "黄" : (kind == .blue ? "蓝" : "红"))钥匙了，先留着 —— 万一前面还有门要用"
            }
        }

        switch item.cost {
        case .free:
            break
        case .money(let m):
            player.money -= m
        case .exp(let e):
            player.exp -= e
        case .key(let kind, let n):
            switch kind {
            case .yellow: player.yKey -= n
            case .blue: player.bKey -= n
            case .red: player.rKey -= n
            }
        }

        let g = item.gain
        player.hp += g.hp
        player.atk += g.atk
        player.def += g.def
        player.level += g.level
        player.money += g.money
        for (kind, n) in g.keys {
            switch kind {
            case .yellow: player.yKey += n
            case .blue: player.bKey += n
            case .red: player.rKey += n
            }
        }
        return "已购买「\(item.title)」"
    }
}

enum Shops {
    private static func money(_ v: Int) -> ShopCost { .money(v) }
    private static func exp(_ v: Int) -> ShopCost { .exp(v) }

    /// 0：第 3 层商店
    static let floor3 = Shop(
        title: "商店",
        iconTile: 22,
        items: [
            ShopItem(title: "增加 800 点生命（25 金币）", cost: money(25), gain: ShopGain(hp: 800)),
            ShopItem(title: "增加 4 点攻击（25 金币）", cost: money(25), gain: ShopGain(atk: 4)),
            ShopItem(title: "增加 4 点防御（25 金币）", cost: money(25), gain: ShopGain(def: 4)),
        ]
    )

    /// 1：第 5 层 神秘老人
    static let elder5 = Shop(
        title: "神秘老人",
        iconTile: 26,
        items: [
            ShopItem(title: "提升一级（需要 100 点经验）", cost: exp(100),
                     gain: ShopGain(hp: 1000, atk: 7, def: 7, level: 1)),
            ShopItem(title: "增加攻击 5（需要 30 点经验）", cost: exp(30), gain: ShopGain(atk: 5)),
            ShopItem(title: "增加防御 5（需要 30 点经验）", cost: exp(30), gain: ShopGain(def: 5)),
        ]
    )

    /// 2：第 5 层 商人
    static let merchant5 = Shop(
        title: "商人",
        iconTile: 27,
        items: [
            ShopItem(title: "购买 1 把黄钥匙（10 金币）", cost: money(10), gain: ShopGain(keys: [(.yellow, 1)])),
            ShopItem(title: "购买 1 把蓝钥匙（50 金币）", cost: money(50), gain: ShopGain(keys: [(.blue, 1)])),
            ShopItem(title: "购买 1 把红钥匙（100 金币）", cost: money(100), gain: ShopGain(keys: [(.red, 1)])),
        ]
    )

    /// 3：第 11 层商店
    static let floor11 = Shop(
        title: "商店",
        iconTile: 22,
        items: [
            ShopItem(title: "增加 4000 点生命（100 金币）", cost: money(100), gain: ShopGain(hp: 4000)),
            ShopItem(title: "增加 20 点攻击（100 金币）", cost: money(100), gain: ShopGain(atk: 20)),
            ShopItem(title: "增加 20 点防御（100 金币）", cost: money(100), gain: ShopGain(def: 20)),
        ]
    )

    /// 4：第 12 层商人（卖钥匙换钱）
    /// 原版这三行文案是复制粘贴的，都写成「卖出 1 把黄钥匙」，这里按实际效果改回黄/蓝/红
    static let merchant12 = Shop(
        title: "商人",
        iconTile: 27,
        items: [
            ShopItem(title: "卖出 1 把黄钥匙（得 7 金币）", cost: .key(.yellow, 1), gain: ShopGain(money: 7)),
            ShopItem(title: "卖出 1 把蓝钥匙（得 35 金币）", cost: .key(.blue, 1), gain: ShopGain(money: 35)),
            ShopItem(title: "卖出 1 把红钥匙（得 70 金币）", cost: .key(.red, 1), gain: ShopGain(money: 70)),
        ]
    )

    /// 5：第 13 层 神秘老人
    static let elder13 = Shop(
        title: "神秘老人",
        iconTile: 26,
        items: [
            ShopItem(title: "提升三级（需要 270 点经验）", cost: exp(270),
                     gain: ShopGain(hp: 3000, atk: 21, def: 21, level: 3)),
            ShopItem(title: "增加攻击 17（需要 95 点经验）", cost: exp(95), gain: ShopGain(atk: 17)),
            ShopItem(title: "增加防御 17（需要 95 点经验）", cost: exp(95), gain: ShopGain(def: 17)),
        ]
    )

    /// 6：塔顶商人 —— 21 层之后的单向段没有商店，打怪攒的金币和经验会白攒，
    /// 所以做成可随时召唤的店（HUD 上的「商人 B」），22 层地图上那格也用同一份价目。
    static let rooftop = Shop(
        title: "塔顶商人",
        iconTile: 22,
        items: [
            ShopItem(title: "增加 20 点攻击（100 金币）", cost: money(100), gain: ShopGain(atk: 20)),
            ShopItem(title: "增加 20 点防御（100 金币）", cost: money(100), gain: ShopGain(def: 20)),
            ShopItem(title: "增加 17 点攻击（95 点经验）", cost: exp(95), gain: ShopGain(atk: 17)),
            ShopItem(title: "增加 17 点防御（95 点经验）", cost: exp(95), gain: ShopGain(def: 17)),
        ]
    )

    /// 按楼层 + 格子类型挑商店，对应原版 MTGame 的分发逻辑
    static func shop(floor: Int, tile: Int) -> Shop? {
        switch (tile, floor) {
        case (22, 3): return floor3
        case (22, 11): return floor11
        case (22, 22): return rooftop
        case (26, 5): return elder5
        case (27, 5): return merchant5
        case (27, 12): return merchant12
        case (26, 13): return elder13
        default: return nil
        }
    }
}
