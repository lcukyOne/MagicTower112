//
//  mtbot —— 从第 0 层自动打到塔顶，用来回答「这游戏现在真的能通关吗」
//
//  做法：不写另一套规则，直接调用工程里的 GameState.handleTile —— 
//  和玩家点下去走的是同一条路径。bot 只负责「选目标 + 走位 + 收面板」。
//

import Foundation

setvbuf(stdout, nil, _IONBF, 0)

let state = GameState()

// MARK: - 面板 / 对话 / 战斗 的收尾

func buyAll(_ shop: Shop) {
    // 攻击、防御优先，血瓶最后；买到买不动为止
    var order = Array(0..<shop.items.count)
    order.sort { a, b in
        func rank(_ s: String) -> Int {
            if s.contains("攻击") { return 0 }
            if s.contains("防御") { return 1 }
            return 2
        }
        return rank(shop.items[a].title) < rank(shop.items[b].title)
    }
    var progress = true
    var rounds = 0
    while progress && rounds < 200 {
        rounds += 1
        progress = false
        for i in order {
            let before = state.player
            _ = state.buy(i, in: shop)
            if state.player != before { progress = true }
        }
    }
}

func settle() {
    for _ in 0..<400 {
        if state.isDialogueActive { state.advanceDialogue(); continue }
        if state.battle != nil { state.clearBattle(); continue }
        switch state.modal {
        case .shop(let shop):
            buyAll(shop)
            state.closeModal()
            continue
        case .none:
            return
        default:
            state.closeModal()
            continue
        }
    }
}

// MARK: - 走位

func tileID(_ c: Int, _ r: Int) -> Int { state.tile(col: c, row: r) }

/// 从当前位置走到 target 的邻格，返回路径（不含 target）
func path(to target: (Int, Int)) -> [(Int, Int)]? {
    let start = (state.player.col, state.player.row)
    if start == target { return [] }
    var queue: [(Int, Int)] = [start]
    var seen: Set<Int> = [start.1 * 11 + start.0]
    var parent: [Int: Int] = [:]

    func key(_ p: (Int, Int)) -> Int { p.1 * 11 + p.0 }
    func point(_ k: Int) -> (Int, Int) { (k % 11, k / 11) }

    var index = 0
    while index < queue.count {
        let cur = queue[index]
        index += 1
        for n in [(cur.0 + 1, cur.1), (cur.0 - 1, cur.1), (cur.0, cur.1 + 1), (cur.0, cur.1 - 1)] {
            guard (0..<11).contains(n.0), (0..<11).contains(n.1) else { continue }
            let k = key(n)
            if seen.contains(k) { continue }
            parent[k] = key(cur)
            if n == target {
                var walk: [(Int, Int)] = []
                var cursor = k
                let startKey = key(start)
                while cursor != startKey {
                    walk.append(point(cursor))
                    guard let p = parent[cursor] else { return nil }
                    cursor = p
                }
                return walk.reversed()
            }
            guard tileID(n.0, n.1) == 0 else { continue }
            seen.insert(k)
            queue.append(n)
        }
    }
    return nil
}

/// 走过去并把目标格处理掉；返回是否真的动了手
@discardableResult
func act(on target: (Int, Int)) -> Bool {
    let beforeTile = tileID(target.0, target.1)
    let beforeFloor = state.floor
    let beforePos = (state.player.col, state.player.row)
    defer {
        let unchanged = tileID(target.0, target.1) == beforeTile
            && state.floor == beforeFloor
            && state.player.col == beforePos.0 && state.player.row == beforePos.1
        if unchanged { ignored.insert(cellKey(target.0, target.1)) }
    }
    guard let walk = path(to: target) else { return false }
    for step in walk {
        state.handleTile(0, col: step.0, row: step.1)
        settle()
        if state.battle != nil { settle() }
    }
    let id = tileID(target.0, target.1)
    state.handleTile(id, col: target.0, row: target.1)
    settle()
    return true
}

// MARK: - 目标筛选

let pickup: Set<Int> = [6, 7, 8, 9, 10, 11, 12, 30, 31, 32, 33, 34, 35, 36, 38, 39,
                        71, 73, 75, 76, 78, 80, 115, 119, 129, 202, 203]
let wall: Set<Int> = [1, 5, 15, 19, 20, 191, 192, 193, 194, 195, 196, 197, 199]

/// risky=false 时只打「掉血不超过当前生命 30%」的怪，逼 bot 先把血和攻防攒起来
func priority(_ id: Int, risky: Bool) -> Int? {
    if wall.contains(id) || id == 0 { return nil }
    if pickup.contains(id) { return 0 }
    if (40...70).contains(id) {
        guard let m = Monster.byTile[id],
              let loss = Battle.forecast(player: state.player, monster: m),
              loss < state.player.hp else { return nil }
        if !risky && loss * 10 > state.player.hp * 3 { return nil }
        return 1
    }
    if id == 198 {
        guard state.bothStaffsReady, Battle.canWin(player: state.player, monster: .dragonBody) else { return nil }
        return 1
    }
    switch id {
    case 2: return state.player.yKey > 0 ? 2 : nil
    case 3: return state.player.bKey > 0 ? 2 : nil
    case 4: return state.player.rKey > 0 ? 2 : nil
    case 24, 25, 26, 27, 28: return 3
    case 22: return 4
    default: return nil
    }
}

var ignored: Set<Int> = []      // 这一层「已经处理过、再点也没反应」的格子
var ignoredFloor = -1

func cellKey(_ c: Int, _ r: Int) -> Int { state.floor * 10000 + r * 11 + c }

func pickTarget(risky: Bool) -> (Int, Int)? {
    if ignoredFloor != state.floor { ignored.removeAll(); ignoredFloor = state.floor }
    let pc = state.player.col, pr = state.player.row
    var candidates: [(Int, Int, Int, Int)] = []   // prio, dist, c, r
    for r in 0..<11 {
        for c in 0..<11 {
            let id = tileID(c, r)
            guard !ignored.contains(cellKey(c, r)) else { continue }
            guard let p = priority(id, risky: risky) else { continue }
            candidates.append((p, abs(c - pc) + abs(r - pr), c, r))
        }
    }
    candidates.sort { a, b in a.0 != b.0 ? a.0 < b.0 : a.1 < b.1 }
    for cand in candidates where path(to: (cand.2, cand.3)) != nil {
        return (cand.2, cand.3)
    }
    return nil
}

// MARK: - 楼层切换

var usedTeleports: Set<Int> = []

func teleportCandidates() -> [Int] {
    var ids: [Int] = []
    for r in 0..<11 { for c in 0..<11 {
        let id = tileID(c, r)
        if id == 13 || (301...305).contains(id) { ids.append(id) }
    } }
    return ids
}

func switchFloor() -> Bool {
    let ids = teleportCandidates()
    // 24 层先去 26 层；22 层先去 25 层拿心之灵杖，再回 22 去 24；25 层回 22
    var ordered: [Int] = []
    if state.floor == 24 { ordered = [305, 13] }
    else if state.floor == 22 { ordered = [302, 301] }
    else if state.floor == 25 { ordered = [304] }
    else { ordered = [13] }
    for want in ordered where ids.contains(want) {
        // 找到这个 tile 的位置
        for r in 0..<11 { for c in 0..<11 where tileID(c, r) == want {
            let key = state.floor * 1000 + want
            if usedTeleports.contains(key) && want != 13 { continue }
            let before = state.floor
            if act(on: (c, r)) {
                usedTeleports.insert(key)
                if state.floor != before { return true }
            }
        } }
    }
    return false
}

// MARK: - 主循环

var logLayers: Set<Int> = []
var rounds = 0
let limit = 4000

while rounds < limit {
    rounds += 1
    settle()

    if !logLayers.contains(state.floor) {
        logLayers.insert(state.floor)
        let p = state.player
        print("第 \(state.floor) 层  Lv\(p.level) 生命\(p.hp) 攻\(p.atk) 防\(p.def) 金\(p.money) 经\(p.exp) 钥匙\(p.yKey)/\(p.bKey)/\(p.rKey) 灵杖\(state.bothStaffsReady ? "齐" : "缺")")
    }

    if state.isCleared { break }

    var chosen = pickTarget(risky: false)
    if chosen == nil {
        chosen = pickTarget(risky: true)
        if let c = chosen { print("  ~ 只能硬打 \(c) tile=\(tileID(c.0, c.1))") }
    }
    if let target = chosen {
        if !act(on: target) {
            print("!! 到不了 (\(target.0),\(target.1))")
            break
        }
        continue
    }

    if state.bothStaffsReady, state.floor == 26 {
        // 塔顶：中间的 198
        if act(on: (5, 3)) { continue }
    }

    if switchFloor() { continue }

    print("卡住：第 \(state.floor) 层没有可做的事了")
    break
}

let p = state.player
print("---")
print("结束：第 \(state.floor) 层  Lv\(p.level) 生命\(p.hp) 攻\(p.atk) 防\(p.def) 金\(p.money) 经\(p.exp)")
print(state.isCleared ? "结果：通关 ✅" : "结果：没通关 ❌")
