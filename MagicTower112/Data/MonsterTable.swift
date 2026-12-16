//
//  MonsterTable.swift
//  由 tools/build_assets.py 从 Java 源码 (MonsterData.java) 自动生成，请勿手改。
//

import Foundation

/// 怪物静态属性。数值完全沿用原版 v1.12。
struct Monster {
    let tileID: Int
    let name: String
    let hp: Int
    let atk: Int
    let def: Int
    let money: Int
    let exp: Int

    static let all: [Monster] = [
        .init(tileID: 40, name: "绿头怪", hp: 50, atk: 20, def: 1, money: 1, exp: 1),
        .init(tileID: 41, name: "红头怪", hp: 70, atk: 15, def: 2, money: 2, exp: 2),
        .init(tileID: 42, name: "小蝙蝠", hp: 100, atk: 20, def: 5, money: 3, exp: 3),
        .init(tileID: 43, name: "青头怪", hp: 200, atk: 35, def: 10, money: 5, exp: 5),
        .init(tileID: 44, name: "骷髅人", hp: 110, atk: 25, def: 5, money: 5, exp: 4),
        .init(tileID: 45, name: "骷髅士兵", hp: 150, atk: 40, def: 20, money: 8, exp: 6),
        .init(tileID: 46, name: "兽面人", hp: 300, atk: 75, def: 45, money: 13, exp: 10),
        .init(tileID: 47, name: "初级卫兵", hp: 450, atk: 150, def: 90, money: 22, exp: 19),
        .init(tileID: 48, name: "大蝙蝠", hp: 150, atk: 65, def: 30, money: 10, exp: 8),
        .init(tileID: 49, name: "红蝙蝠", hp: 550, atk: 160, def: 90, money: 25, exp: 20),
        .init(tileID: 50, name: "白衣武士", hp: 1300, atk: 300, def: 150, money: 40, exp: 35),
        .init(tileID: 51, name: "怪王", hp: 700, atk: 250, def: 125, money: 32, exp: 30),
        .init(tileID: 52, name: "红衣法师", hp: 500, atk: 400, def: 260, money: 47, exp: 45),
        .init(tileID: 53, name: "红衣魔王", hp: 15000, atk: 1000, def: 1000, money: 100, exp: 100),
        .init(tileID: 54, name: "金甲卫士", hp: 850, atk: 350, def: 200, money: 45, exp: 40),
        .init(tileID: 55, name: "金甲队长", hp: 900, atk: 750, def: 650, money: 77, exp: 70),
        .init(tileID: 56, name: "骷髅队长", hp: 400, atk: 90, def: 50, money: 15, exp: 12),
        .init(tileID: 57, name: "灵法师", hp: 1500, atk: 830, def: 730, money: 80, exp: 70),
        .init(tileID: 58, name: "灵武士", hp: 1200, atk: 980, def: 900, money: 88, exp: 75),
        .init(tileID: 59, name: "冥灵魔王", hp: 30000, atk: 1700, def: 1500, money: 250, exp: 220),
        .init(tileID: 60, name: "麻衣法师", hp: 250, atk: 120, def: 70, money: 20, exp: 17),
        .init(tileID: 61, name: "冥战士", hp: 2000, atk: 680, def: 590, money: 70, exp: 65),
        .init(tileID: 62, name: "冥队长", hp: 2500, atk: 900, def: 850, money: 84, exp: 75),
        .init(tileID: 63, name: "初级法师", hp: 125, atk: 50, def: 25, money: 10, exp: 7),
        .init(tileID: 64, name: "高级法师", hp: 100, atk: 200, def: 110, money: 30, exp: 25),
        .init(tileID: 65, name: "石头怪人", hp: 500, atk: 115, def: 65, money: 15, exp: 15),
        .init(tileID: 66, name: "兽面战士", hp: 900, atk: 450, def: 330, money: 50, exp: 50),
        .init(tileID: 67, name: "双手剑士", hp: 1200, atk: 620, def: 520, money: 65, exp: 75),
        .init(tileID: 68, name: "冥卫兵", hp: 1250, atk: 500, def: 400, money: 55, exp: 55),
        .init(tileID: 69, name: "高级卫兵", hp: 1500, atk: 560, def: 460, money: 60, exp: 60),
        .init(tileID: 70, name: "影子战士", hp: 3100, atk: 1150, def: 1050, money: 92, exp: 80),
        .init(tileID: 188, name: "血影", hp: 99999, atk: 5000, def: 4000, money: 0, exp: 0),
        .init(tileID: 198, name: "魔龙", hp: 99999, atk: 9999, def: 5000, money: 0, exp: 0)
    ]

    /// 地图 tile id → 怪物。原版 188 只在表里、地图没用到；198 是魔龙。
    static let byTile: [Int: Monster] = Dictionary(uniqueKeysWithValues: all.map { ($0.tileID, $0) })
}
