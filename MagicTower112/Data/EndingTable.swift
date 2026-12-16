//
//  EndingTable.swift
//  手写文件（不是脚本生成的，不会被 tools/*.py 覆盖）
//
//  为什么手写：gdut-yy 原版的 202/203 灵杖只是 setFlag，公主对话虽然写了
//  「杀掉顶层大恶魔」，但 DialoguesBean 里通关那段整段被作者注释掉了
//  （只留下 "// JOptionPane 恭喜通关" 的残影）。所以结局台词这里自己写，
//  语气对齐原有 NPC 对话：短句、带一点老式 RPG 的直白。
//

import Foundation

enum EndingTable {

    /// 二十二层往上、灵杖不全时撞结界的提示（不是对话，是一行 toast）
    static let sealedByBarrier = "结界把你弹了回去 —— 少了灵杖，靠不近它"

    /// 魔王临死（打赢魔龙后立刻播）
    static let dragonDeath: [String] = [
        "唔……两把灵杖……竟然真的凑齐了……",
        "我在这座塔顶站了三百年，等的就是一个能走到我面前的人。",
        "可惜你看不到我烧掉的那座城了。",
        "……火，要灭了。",
    ]

    /// 公主的收尾（通关结算之前）
    static let princessThankYou: [String] = [
        "你真的把它杀了……",
        "整座塔安静下来了，连石头都不再发烫。",
        "英雄，我们回家吧。",
    ]

    /// 通关之后再去 18 层找公主
    static let princessAfterClear: [String] = [
        "塔顶的火灭了，我梦里的那些哭声也没了。",
        "你还在塔里转？……那我陪你再走一会儿。",
    ]

    /// 灵杖的剧情提示（拿到第二把时提醒一句）
    static let bothStaffsReady = "两把灵杖都在身上了 —— 塔顶的结界应该能过了"
}

extension Monster {
    /// 顶层大魔王「魔龙」的真身。
    ///
    /// 原版 MonsterData 里 tile 198 是 `hp 99999 / atk 9999 / def 5000`，
    /// 那是「永远打不动」的占位值（跟 188 血影一样属于死数据），
    /// 而且原版根本没有通关流程，碰到它只会被当成装饰挡住。
    /// 这里改成两把灵杖削弱之后的真身数值：打得动，但很疼。
    static let dragonBody = Monster(tileID: 198, name: "魔龙",
                                    hp: 15000, atk: 1100, def: 700, money: 400, exp: 400)

    /// 没有灵杖时给它看的原始数值（只用于「打不过」页的展示）
    static let dragonSealed = Monster(tileID: 198, name: "魔龙",
                                      hp: 99999, atk: 9999, def: 5000, money: 0, exp: 0)
}
