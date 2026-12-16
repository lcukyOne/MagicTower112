//
//  mtbot —— 从第 0 层自动打塔，观察「数值能撑到第几层」
//
//  不写第二套规则：直接调工程里的 GameState.handleTile，和玩家点下去同一条路径。
//  策略：优先白拿的道具 → 便宜的怪 → 商店（买攻防）→ 钥匙开门 → 挖路 → 上楼 → 回退。
//  已知短板（见 README「七、还没做的」）：会走进只有硬怪才能出的死角，也不会按资源规划路线，
//  所以它卡住的层数只能说明「bot 打不过」，不能直接当「游戏不可通关」的证据。
//

import Foundation

setvbuf(stdout, nil, _IONBF, 0)

let state = GameState()

// MARK: - 商店：只买攻防

func buyAtShop(_ shop: Shop) {
    // 反复买「攻击」「防御」，两者轮流，买到都买不起为止
    var rounds = 0
    while rounds < 400 {
        rounds += 1
        var bought = false
        for key in ["攻击", "防御", "生命"] {
            for i in shop.items.indices where shop.items[i].title.contains(key) {
                let before = state.player
                _ = state.buy(i, in: shop)
                if state.player != before {
                    bought = true
                    // 生命只在血很薄的时候买
                    if key == "生命" && state.player.hp * 2 > 4000 { break }
                }
            }
        }
        if !bought { break }
    }
}

func settle() {
    for _ in 0..<400 {
        if state.isDialogueActive { state.advanceDialogue(); continue }
        if state.battle != nil { state.clearBattle(); continue }
        switch state.modal {
        case .shop(let shop):
            buyAtShop(shop)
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
        let cur = queue[index]; index += 1
        for n in [(cur.0 + 1, cur.1), (cur.0 - 1, cur.1), (cur.0, cur.1 + 1), (cur.0, cur.1 - 1)] {
            guard (0..<11).contains(n.0), (0..<11).contains(n.1) else { continue }
            let k = key(n)
            if seen.contains(k) { continue }
            parent[k] = key(cur)
            if n == target {
                // 只走到目标前面一格：目标格本身留给 handleTile 处理，别踩上去
                var walk: [(Int, Int)] = []
                var cursor = key(cur)
                let startKey = key(start)
                while cursor != startKey {
                    walk.append(point(cursor))
                    guard let p = parent[cursor] else { return nil }
                    cursor = p
                }
                return walk.reversed()
            }
            guard tileID(n.0, n.1) == 0 else { continue }
            seen.insert(k); queue.append(n)
        }
    }
    return nil
}

var ignored: Set<Int> = []
var ignoredFloor = -1
var tries: [Int: Int] = [:]
func cellKey(_ c: Int, _ r: Int) -> Int { state.floor * 10000 + r * 11 + c }

@discardableResult
func act(on target: (Int, Int)) -> Bool {
    let beforeTile = tileID(target.0, target.1)
    let beforeFloor = state.floor
    let beforePos = (state.player.col, state.player.row)
    guard let walk = path(to: target) else { return false }
    for step in walk {
        state.handleTile(0, col: step.0, row: step.1)
        settle()
    }
    let id = tileID(target.0, target.1)
    state.handleTile(id, col: target.0, row: target.1)
    settle()
    let unchanged = tileID(target.0, target.1) == beforeTile
        && state.floor == beforeFloor
        && state.player.col == beforePos.0 && state.player.row == beforePos.1
    tries[cellKey(target.0, target.1), default: 0] += 1
    if unchanged || tries[cellKey(target.0, target.1)]! >= 2 {
        ignored.insert(cellKey(target.0, target.1))
    }
    return true
}

// MARK: - 目标评分

let wall: Set<Int> = [1, 5, 15, 19, 20, 191, 192, 193, 194, 195, 196, 197, 199]

/// 白拿的东西：钥匙、宝石、剑盾、飞羽、十字架、灵杖、可穿护栏
let freeLoot: Set<Int> = [6, 7, 8, 9, 10, 11, 12, 30, 31, 32, 33, 34, 35, 36, 38, 39,
                          71, 73, 75, 76, 78, 80, 115, 119, 129, 202, 203]

let maxHpRef = 0  // 占位，实际用 state.player.hp 的历史峰值
var hpPeak = 1000

func monsterLoss(_ m: Monster) -> Int? {
    Battle.forecast(player: state.player, monster: m)
}

/// 返回 (优先级, 说明)；nil = 这一层不值得做
func score(_ id: Int) -> (Double, String)? {
    if wall.contains(id) || id == 0 { return nil }
    if freeLoot.contains(id) { return (0, "道具") }

    if (40...70).contains(id), let m = Monster.byTile[id], let loss = monsterLoss(m) {
        guard loss < state.player.hp else { return nil }
        let share = Double(loss) / Double(max(hpPeak, 1))
        if share <= 0.12 { return (1, "便宜怪") }
        if share <= 0.30 { return (2.5, "中等怪") }
        return (4, "贵怪")
    }
    if id == 198 {
        guard state.bothStaffsReady, Battle.canWin(player: state.player, monster: .dragonBody) else { return nil }
        return (1, "魔龙")
    }
    if id == 22 {   // 商店：有钱就去
        return state.player.money >= 20 ? (1.5, "商店") : nil
    }
    switch id {
    case 2: return state.player.yKey > 0 ? (1.8, "黄门") : nil
    case 3: return state.player.bKey > 0 ? (3.2, "蓝门") : nil
    case 4: return state.player.rKey > 0 ? (3.5, "红门") : nil
    case 24, 25, 26, 27, 28: return (2.0, "NPC")
    case 13: return nil     // 楼梯单独处理
    case 301...305: return (2.2, "传送")
    default: return nil
    }
}

func pickTarget() -> ((Int, Int), String)? {
    if ignoredFloor != state.floor { ignored.removeAll(); ignoredFloor = state.floor }
    let pc = state.player.col, pr = state.player.row
    var best: (Double, Int, Int, Int, String)? = nil
    for r in 0..<11 {
        for c in 0..<11 {
            let id = tileID(c, r)
            guard !ignored.contains(cellKey(c, r)) else { continue }
            guard let (prio, note) = score(id) else { continue }
            let dist = abs(c - pc) + abs(r - pr)
            if let b = best {
                if prio > b.0 || (prio == b.0 && dist >= b.1) { continue }
            }
            guard path(to: (c, r)) != nil else { continue }
            best = (prio, dist, c, r, note)
        }
    }
    guard let b = best else { return nil }
    return ((b.2, b.3), b.4)
}

// MARK: - 可达区域 / 挖路

/// 只走空地能到的地方
func reachableCells() -> Set<Int> {
    let start = (state.player.col, state.player.row)
    var seen: Set<Int> = [start.1 * 11 + start.0]
    var queue = [start]
    var i = 0
    while i < queue.count {
        let cur = queue[i]; i += 1
        for n in [(cur.0 + 1, cur.1), (cur.0 - 1, cur.1), (cur.0, cur.1 + 1), (cur.0, cur.1 - 1)] {
            guard (0..<11).contains(n.0), (0..<11).contains(n.1) else { continue }
            let k = n.1 * 11 + n.0
            if seen.contains(k) { continue }
            guard tileID(n.0, n.1) == 0 else { continue }
            seen.insert(k); queue.append(n)
        }
    }
    return seen
}

/// 挡在可达区域边上、需要「花代价打开」的格子，按代价从小到大
func frontierBlockers() -> [((Int, Int), Double, String)] {
    let area = reachableCells()
    var out: [((Int, Int), Double, String)] = []
    var seen: Set<Int> = []
    for k in area {
        let c = k % 11, r = k / 11
        for n in [(c + 1, r), (c - 1, r), (c, r + 1), (c, r - 1)] {
            guard (0..<11).contains(n.0), (0..<11).contains(n.1) else { continue }
            let id = tileID(n.0, n.1)
            if id == 0 || wall.contains(id) { continue }
            let nk = n.1 * 11 + n.0
            if seen.contains(nk) { continue }
            if ignored.contains(nk) { continue }
            seen.insert(nk)
            switch id {
            case 40...70:
                guard let m = Monster.byTile[id], let loss = Battle.forecast(player: state.player, monster: m) else { continue }
                guard loss < state.player.hp else { continue }
                out.append(((n.0, n.1), Double(loss), "打怪 \(m.name)"))
            case 2: if state.player.yKey > 0 { out.append(((n.0, n.1), Double(hpPeak) * 0.10, "黄门")) }
            case 3: if state.player.bKey > 0 { out.append(((n.0, n.1), Double(hpPeak) * 0.20, "蓝门")) }
            case 4: if state.player.rKey > 0 { out.append(((n.0, n.1), Double(hpPeak) * 0.25, "红门")) }
            case 22: if state.player.money >= 20 { out.append(((n.0, n.1), Double(hpPeak) * 0.05, "商店")) }
            // NPC 不算障碍：绕过去就行，别为了说话在原地打转
            case 13, 301...305: out.append(((n.0, n.1), Double(hpPeak) * 0.05, "楼梯"))
            default: break
            }
        }
    }
    return out.sorted { $0.1 < $1.1 }
}

// MARK: - 下楼

func goDown() -> Bool {
    for r in 0..<11 { for c in 0..<11 where tileID(c, r) == 14 {
        let before = state.floor
        if path(to: (c, r)) != nil {
            act(on: (c, r))
            if state.floor == before - 1 { return true }
        }
    } }
    return false
}

// MARK: - 上楼

func stairsHere() -> [(Int, Int)] {
    var out: [(Int, Int)] = []
    for r in 0..<11 { for c in 0..<11 where tileID(c, r) == 13 { out.append((c, r)) } }
    return out
}

func goUp() -> Bool {
    for pos in stairsHere() {
        let before = state.floor
        if path(to: pos) != nil {
            act(on: pos)
            if state.floor == before + 1 { return true }
        }
    }
    return false
}

/// 22/24/25 层之间的传送
var usedTeleport: Set<String> = []
func useTeleport() -> Bool {
    var order: [Int] = []
    switch state.floor {
    case 22: order = [302, 301]   // 先去 25 拿灵杖，再去 24
    case 24: order = [305, 303]
    case 25: order = [304]
    default: order = []
    }
    for want in order {
        for r in 0..<11 { for c in 0..<11 where tileID(c, r) == want {
            let k = "\(state.floor)-\(want)"
            guard !usedTeleport.contains(k) else { continue }
            let before = state.floor
            act(on: (c, r))
            usedTeleport.insert(k)
            if state.floor != before { return true }
        } }
    }
    return false
}

// MARK: - 主循环

var visits: [Int: Int] = [:]
var visitedFloor = -1
var rounds = 0
while rounds < 6000 {
    rounds += 1
    settle()
    hpPeak = max(hpPeak, state.player.hp)

    if state.floor != visitedFloor {
        visitedFloor = state.floor
        let p = state.player
        print(String(format: "第 %2d 层  Lv%-2d 生命%-6d 攻%-4d 防%-4d 金%-5d 经%-5d 钥匙 %d/%d/%d %@",
                     state.floor, p.level, p.hp, p.atk, p.def, p.money, p.exp,
                     p.yKey, p.bKey, p.rKey, state.bothStaffsReady ? "灵杖齐" : ""))
    }

    if state.isCleared { break }

    if let (target, note) = pickTarget() {
        if rounds < 40 { print("  #\(rounds) 第\(state.floor)层 去(\(target.0),\(target.1)) t\(tileID(target.0, target.1)) \(note) 玩家\(state.player.col),\(state.player.row)") }
        guard act(on: target) else { print("!! 到不了 \(target) \(note)"); break }
        continue
    }

    if state.bothStaffsReady, state.floor == 26, act(on: (5, 3)) { continue }

    // 这一层剩下的东西被怪/门挡住了：挑最便宜的障碍挖过去
    if let blocker = frontierBlockers().first {
        if rounds < 30 { print("  ~#\(rounds) 挖路 (\(blocker.0.0),\(blocker.0.1)) t\(tileID(blocker.0.0, blocker.0.1)) \(blocker.2) floor=\(state.floor)") }
        let beforeFloor = state.floor
        if act(on: blocker.0) {
            if state.floor == beforeFloor && rounds < 30 { print("     ↳ 没换层，玩家在 \(state.player.col),\(state.player.row) tile=\(tileID(state.player.col, state.player.row))") }
            continue
        }
    }

    if useTeleport() { continue }

    // 上楼：新楼层优先，能把路走通就先上去看看
    visits[state.floor, default: 0] += 1
    if visits[state.floor]! <= 3, goUp() { continue }
    // 实在没得做，退回下一层翻翻有没有漏的
    if state.floor > 0, visits[state.floor]! <= 6, goDown() { continue }
    do {
        let pc = state.player.col, pr = state.player.row
        print("玩家所在格的 tile=\(state.tile(col: pc, row: pr))，四周：")
        for (dc, dr) in [(1,0),(-1,0),(0,1),(0,-1)] {
            let c = pc + dc, r = pr + dr
            if (0..<11).contains(c), (0..<11).contains(r) {
                print("   (\(c),\(r)) t\(state.tile(col: c, row: r))")
            }
        }
        print("frontier 数量=\(frontierBlockers().count)")
    }
    print("卡住：第 \(state.floor) 层没得做了（玩家在 \(state.player.col),\(state.player.row)）")
    for r in 0..<11 {
        print(MapData.floors[state.floor][r].map { String(format: "%3d", $0) }.joined())
    }
    for r in 0..<11 { for c in 0..<11 {
        let id = state.tile(col: c, row: r)
        if let (prio, note) = score(id) {
            print("  可做 (\(c),\(r)) t\(id) \(note) prio=\(prio) path=\(path(to: (c, r)) != nil)")
        }
    } }
    break
}

let p = state.player
print("--- 循环 \(rounds) 轮")
print("结束：第 \(p.level) 级 生命\(p.hp) 攻\(p.atk) 防\(p.def) 金\(p.money) 经\(p.exp)，在 \(state.floor) 层")
print(state.isCleared ? "结果：通关 ✅" : "结果：没通关 ❌")
