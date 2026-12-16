//
//  mtbot5 —— 带路线规划（Dijkstra）的 bot：目标是真打到 26 层通关
//
//  每回合用 Dijkstra 在 11×11 的格子上算「走到每个有价值目标的代价」：
//    空地 0，怪物 = 预计掉血（掉不起就当天堑），门 = 有钥匙 0 / 没钥匙天堑，墙天堑。
//  然后按 收益 - 代价 挑一个目标，走到路上第一个挡路的东西（怪/门/目标本身）为止。
//  这样它会自己去找「藏在怪后面的剑和盾」，而不是只啃身边最软的怪。
//

import Foundation

setvbuf(stdout, nil, _IONBF, 0)

struct Rng {
    var s: UInt64
    init(_ seed: UInt64) { s = (seed &* 6364136223846793005 &+ 1442695040888963407) | 1 }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
    mutating func int(_ n: Int) -> Int { n <= 0 ? 0 : Int(next() % UInt64(n)) }
    mutating func dbl() -> Double { Double(next() % 10000) / 10000.0 }
}

let lootSet: Set<Int> = [6, 7, 8, 9, 10, 11, 12, 30, 31, 32, 33, 34, 35, 36, 38, 39,
                         71, 73, 75, 76, 78, 80, 115, 119, 129, 202, 203]
let wallSet: Set<Int> = [1, 5, 15, 19, 20, 191, 192, 193, 194, 195, 196, 197, 199]
let INF = 1e9

// 每种道具折算成「多少血的价值」，剑盾最值钱
func tileValue(_ id: Int) -> Double {
    switch id {
    case 39: return 900          // 金块 +300 金
    case 71: return 1400         // 铁剑 +10 攻
    case 73: return 3000         // 钢剑 +30 攻
    case 75: return 9000         // 圣光剑 +120 攻
    case 76: return 1400         // 铁盾 +10 防
    case 78: return 3000         // 钢盾 +30 防
    case 80: return 9000         // 星光盾 +120 防
    case 30: return 1600         // 小飞羽
    case 31: return 3600         // 大飞羽
    case 33: return 1600         // 圣水
    case 36: return 600          // 钥匙盒
    case 9, 10: return 300       // 宝石 +3
    case 11: return 250          // 血瓶 +200
    case 12: return 600          // 血瓶 +500
    case 6: return 150
    case 7: return 300
    case 8: return 500
    case 202, 203: return 2500
    case 115, 119, 129: return 900
    default: return 400
    }
}


struct Params {
    var rewardWeight: Double   // 1 点金币+经验值多少血
    var lootValue: Double      // 一件道具值多少血
    var reserve: Int           // 打完怪至少剩多少血
    var noise: Int             // 前几名里随机挑
    var defFirst: Bool
    var healAt: Double
}

struct Result {
    var maxFloor = 0
    var hp = 0, atk = 0, def = 0, money = 0, exp = 0, level = 0
    var cleared = false
    var rounds = 0
    var trace: [String] = []
    var score: Double {
        cleared ? 1e9 : Double(maxFloor) * 1e6 + Double(atk + def) * 1000 + Double(hp) / 10 + Double(money + exp)
    }
}

func run(seed: UInt64, p: Params, verbose: Bool) -> Result {
    var rng = Rng(seed)
    let st = GameState()
    var out = Result()
    var ignored: Set<Int> = []
    var ignoredFloor = -1
    var tries: [Int: Int] = [:]
    var shopCells: Set<Int> = []
    var visits: [Int: Int] = [:]
    var visitedFloor = -1
    var rounds = 0
    var hpPeak = 1000
    var kills = 0
    var history: [String] = []

    func tileID(_ c: Int, _ r: Int) -> Int { st.tile(col: c, row: r) }
    func cellKey(_ c: Int, _ r: Int) -> Int { st.floor * 10000 + r * 11 + c }
    func note(_ s: String) { if verbose { out.trace.append(s) } }

    func expPerPoint(_ item: ShopItem) -> Double {
        guard case .exp(let e) = item.cost else { return -1 }
        let pts = item.gain.atk + item.gain.def
        guard pts > 0 else { return -1 }
        return Double(e) / Double(pts)
    }
    func buyOne(_ shop: Shop, _ kw: String) -> Bool {
        for i in shop.items.indices where shop.items[i].title.contains(kw) {
            let item = shop.items[i]
            if case .exp = item.cost, expPerPoint(item) > 5.7 { continue }
            let before = st.player
            _ = st.buy(i, in: shop)
            if st.player != before { return true }
        }
        return false
    }
    func buyAtShop(_ shop: Shop) {
        if shop.items.contains(where: { $0.title.contains("购买 1 把") }) {
            var g = 0
            while g < 12 {
                g += 1
                if st.player.rKey == 0, buyOne(shop, "红钥匙") { continue }
                if st.player.bKey == 0, buyOne(shop, "蓝钥匙") { continue }
                if st.player.yKey == 0, buyOne(shop, "黄钥匙") { continue }
                break
            }
        }
        if Double(st.player.hp) < Double(hpPeak) * max(p.healAt, 0.65) { _ = buyOne(shop, "生命") }
        var g = 0
        while g < 400 {
            g += 1
            let first = p.defFirst ? "防御" : "攻击"
            if buyOne(shop, first) { continue }
            if buyOne(shop, p.defFirst ? "攻击" : "防御") { continue }
            break
        }
    }
    func settle() {
        for _ in 0..<800 {
            if st.isDialogueActive { st.advanceDialogue(); continue }
            if st.battle != nil { st.clearBattle(); continue }
            switch st.modal {
            case .shop(let shop): buyAtShop(shop); st.closeModal(); continue
            case .none: return
            default: st.closeModal(); continue
            }
        }
    }
    /// 沿着 Dijkstra 的 parent 回溯出「从人到目标」的路径（含目标）
    func path(to target: (Int, Int)) -> [(Int, Int)]? {
        let start = (st.player.col, st.player.row)
        if start == target { return [] }
        var queue: [(Int, Int)] = [start]
        var seen: Set<Int> = [start.1 * 11 + start.0]
        var parent: [Int: Int] = [:]
        func key(_ q: (Int, Int)) -> Int { q.1 * 11 + q.0 }
        func point(_ k: Int) -> (Int, Int) { (k % 11, k / 11) }
        var i = 0
        while i < queue.count {
            let cur = queue[i]; i += 1
            for n in [(cur.0 + 1, cur.1), (cur.0 - 1, cur.1), (cur.0, cur.1 + 1), (cur.0, cur.1 - 1)] {
                guard (0..<11).contains(n.0), (0..<11).contains(n.1) else { continue }
                let k = key(n)
                if seen.contains(k) { continue }
                parent[k] = key(cur)
                if n == target {
                    var walk: [(Int, Int)] = []
                    var cursor = key(cur)
                    let startKey = key(start)
                    while cursor != startKey {
                        walk.append(point(cursor))
                        guard let pp = parent[cursor] else { return nil }
                        cursor = pp
                    }
                    return walk.reversed()
                }
                guard tileID(n.0, n.1) == 0 else { continue }
                seen.insert(k); queue.append(n)
            }
        }
        return nil
    }
    func act(on target: (Int, Int)) -> Bool {
        guard let walk = path(to: target) else { return false }
        let beforeTile = tileID(target.0, target.1)
        let beforeFloor = st.floor
        let beforeHP = st.player.hp
        let beforeMoney = st.player.money
        for step in walk { st.handleTile(0, col: step.0, row: step.1); settle() }
        let id = tileID(target.0, target.1)
        st.handleTile(id, col: target.0, row: target.1)
        settle()
        let changed = tileID(target.0, target.1) != beforeTile || st.floor != beforeFloor
            || st.player.hp != beforeHP || st.player.money != beforeMoney
        if st.player.hp < beforeHP && st.floor == beforeFloor { kills += 1 }
        tries[cellKey(target.0, target.1), default: 0] += 1
        if !changed { ignored.insert(cellKey(target.0, target.1)) }
        if tries[cellKey(target.0, target.1)]! >= 3 { ignored.insert(cellKey(target.0, target.1)) }
        if st.player.money != beforeMoney { ignored = ignored.filter { !shopCells.contains($0) } }
        return true
    }

    // MARK: 单格代价
    func cellCost(_ c: Int, _ r: Int) -> Double {
        let id = tileID(c, r)
        let pl = st.player
        if wallSet.contains(id) { return INF }
        if id == 0 { return 0 }
        if lootSet.contains(id) { return 0 }
        if id == 198 {
            guard st.bothStaffsReady else { return INF }
            guard let loss = Battle.forecast(player: pl, monster: .dragonBody) else { return INF }
            return Double(loss) + 1 < Double(pl.hp) ? Double(loss) : INF
        }
        if (40...70).contains(id), let m = Monster.byTile[id] {
            if let loss = Battle.forecast(player: pl, monster: m) {
                let d = Double(loss)
                if d + Double(p.reserve) >= Double(pl.hp) { return INF }
                return d
            }
            return INF
        }
        switch id {
        case 2: return pl.yKey > 0 ? 0 : INF
        case 3: return pl.bKey > 0 ? 0 : INF
        case 4: return pl.rKey > 0 ? 0 : INF
        case 13, 14, 22, 24, 25, 26, 27, 28, 301...305: return 0
        default: return INF
        }
    }

    // MARK: 规划一步
    func planNext() -> ((Int, Int), String)? {
        let pl = st.player
        let start = (pl.col, pl.row)
        var dist = [Double](repeating: INF, count: 121)
        var parent = [Int](repeating: -1, count: 121)
        var done = [Bool](repeating: false, count: 121)
        let sk = start.1 * 11 + start.0
        dist[sk] = 0
        for _ in 0..<121 {
            var u = -1
            var best = INF
            for k in 0..<121 where !done[k] && dist[k] < best { best = dist[k]; u = k }
            if u < 0 { break }
            done[u] = true
            let uc = u % 11, ur = u / 11
            for n in [(uc + 1, ur), (uc - 1, ur), (uc, ur + 1), (uc, ur - 1)] {
                guard (0..<11).contains(n.0), (0..<11).contains(n.1) else { continue }
                let nk = n.1 * 11 + n.0
                if done[nk] || ignored.contains(cellKey(n.0, n.1)) { continue }
                let c = cellCost(n.0, n.1)
                if c >= INF { continue }
                let nd = dist[u] + c
                if nd < dist[nk] { dist[nk] = nd; parent[nk] = u }
            }
        }

        // 目标收益
        var bestGain = -INF
        var bestKey = -1
        var actions: [(key: Int, gain: Double, label: String)] = []
        for k in 0..<121 {
            guard dist[k] < INF, k != sk else { continue }
            let c = k % 11, r = k / 11
            let id = tileID(c, r)
            if ignored.contains(cellKey(c, r)) { continue }
            var gain = -INF
            var label = ""
            if lootSet.contains(id) {
                gain = p.lootValue * tileValue(id) / 400.0 - dist[k]; label = "道具\(id)"
            } else if (40...70).contains(id), let m = Monster.byTile[id] {
                gain = Double(m.money + m.exp) * p.rewardWeight - dist[k]; label = m.name
            } else if id == 198 {
                gain = 1e8 - dist[k]; label = "魔龙"
            } else if id == 22 {
                if pl.money >= 25 { gain = 500 - dist[k]; label = "商店" }
                shopCells.insert(cellKey(c, r))
            } else if (24...28).contains(id) {
                gain = 200 - dist[k]; label = "NPC"
                shopCells.insert(cellKey(c, r))
            } else if (301...305).contains(id) {
                gain = 40 - dist[k]; label = "传送"
            } else if id == 13 {
                gain = 5 - dist[k] * 0.01; label = "上楼"
            } else if id == 14 {
                gain = 4 - dist[k] * 0.01; label = "下楼"
            }
            actions.append((k, gain, label))
            if gain > bestGain { bestGain = gain; bestKey = k }
        }
        guard bestKey >= 0, bestGain > 0 else { return nil }

        // 在前几名里随机挑，制造策略多样性
        var pool = actions.filter { $0.gain > 0 }.sorted { $0.gain > $1.gain }
        if p.noise > 0, pool.count > 1 {
            pool = Array(pool.prefix(min(pool.count, 3)))
            let pickIdx = rng.int(min(p.noise + 1, pool.count))
            bestKey = pool[pickIdx].key
        }
        let label = pool.first(where: { $0.key == bestKey })?.label ?? "?"

        // 沿路径往前，停在第一个「代价 > 0」的格子（怪 / 门）或目标本身
        var chain: [Int] = []
        var cursor = bestKey
        while cursor >= 0 && cursor != sk {
            chain.append(cursor)
            cursor = parent[cursor]
            if chain.count > 200 { break }
        }
        chain.reverse()
        for k in chain {
            let c = k % 11, r = k / 11
            let id = tileID(c, r)
            let isBarrier = cellCost(c, r) > 0 || id != 0
            if isBarrier {
                return ((c, r), id == 0 ? label : "\(label)→t\(id)@(\(c),\(r))")
            }
        }
        return nil
    }

    while rounds < 30000 {
        rounds += 1
        settle()
        hpPeak = max(hpPeak, st.player.hp)
        if st.floor != ignoredFloor { ignored.removeAll(); ignoredFloor = st.floor }
        if st.floor != visitedFloor {
            visitedFloor = st.floor
            let q = st.player
            note(String(format: "第 %2d 层  Lv%-2d 生命%-6d 攻%-4d 防%-4d 金%-5d 经%-5d 钥匙 %d/%d/%d",
                        st.floor, q.level, q.hp, q.atk, q.def, q.money, q.exp, q.yKey, q.bKey, q.rKey))
        }
        if st.isCleared { break }

        if let (cell, label) = planNext() {
            note("  \(label) 血\(st.player.hp) 攻\(st.player.atk) 防\(st.player.def) 金\(st.player.money)")
            let h = "\(st.floor)-s\(cell.0),\(cell.1)-t\(tileID(cell.0, cell.1))"
            history.append(h)
            if history.count > 40 {
                history.removeFirst()
                if Set(history).count <= 4 {
                    note("死循环：\(Set(history))")
                    break
                }
            }
            let beforeFloor = st.floor
            let ok = act(on: cell)
            if !ok { ignored.insert(cellKey(cell.0, cell.1)) }
            if st.floor != beforeFloor { continue }
            continue
        }
        // 没事做：换层
        visits[st.floor, default: 0] += 1
        let stairs = (0..<11).flatMap { r in (0..<11).map { ($0, r) } }
        if visits[st.floor]! <= 6, let up = stairs.first(where: { tileID($0.0, $0.1) == 13 }), path(to: up) != nil {
            let before = st.floor
            act(on: up)
            if st.floor == before + 1 { continue }
        }
        if st.floor > 0, visits[st.floor]! <= 12, let down = stairs.first(where: { tileID($0.0, $0.1) == 14 }), path(to: down) != nil {
            let before = st.floor
            act(on: down)
            if st.floor == before - 1 { continue }
        }
        note("卡住：第 \(st.floor) 层 血\(st.player.hp) 攻\(st.player.atk) 防\(st.player.def) 金\(st.player.money) 经\(st.player.exp)")
        break
    }

    let pl = st.player
    out.maxFloor = st.maxFloor
    out.hp = pl.hp; out.atk = pl.atk; out.def = pl.def
    out.money = pl.money; out.exp = pl.exp; out.level = pl.level
    out.cleared = st.isCleared
    out.rounds = rounds
    out.level = st.player.level
    return out
}

// MARK: - 多局搜索

if CommandLine.arguments.contains("-one") {
    let v = run(seed: 12345, p: Params(rewardWeight: 30, lootValue: 400, reserve: 40, noise: 0, defFirst: false, healAt: 0.35), verbose: true)
    for line in v.trace.prefix(120) { print(line) }
    print("结果：第 \(v.maxFloor) 层 血\(v.hp) 攻\(v.atk) 防\(v.def) 金\(v.money) 经\(v.exp) 轮\(v.rounds)")
    exit(0)
}

var best: Result? = nil
var bestSeed: UInt64 = 0
var bestParams = Params(rewardWeight: 30, lootValue: 400, reserve: 40, noise: 0, defFirst: false, healAt: 0.35)
let total = CommandLine.arguments.contains("-quick") ? 100 : 600
var cleared = 0
var floorHist: [Int: Int] = [:]

for i in 0..<total {
    let seed = UInt64(i) &* 2654435761 &+ 12345
    var rng = Rng(seed)
    let params = Params(
        rewardWeight: 15 + rng.dbl() * 55,
        lootValue: 200 + rng.dbl() * 600,
        reserve: 20 + rng.int(80),
        noise: rng.int(2),
        defFirst: rng.dbl() < 0.5,
        healAt: 0.2 + rng.dbl() * 0.4
    )
    let r = run(seed: seed, p: params, verbose: false)
    if r.cleared { cleared += 1 }
    floorHist[r.maxFloor, default: 0] += 1
    if best == nil || r.score > best!.score { best = r; bestSeed = seed; bestParams = params }
    if i % 100 == 0 {
        print("已跑 \(i) 局，最好：第 \(best!.maxFloor) 层 攻\(best!.atk) 防\(best!.def) 血\(best!.hp)")
    }
}

print("--- 共 \(total) 局，通关 \(cleared) 局")
print("最远层分布：" + floorHist.keys.sorted().map { "第\($0)层×\(floorHist[$0]!)" }.joined(separator: " "))
if let b = best {
    print("最好：seed=\(bestSeed) \(bestParams) 第 \(b.maxFloor) 层 Lv\(b.level) 血\(b.hp) 攻\(b.atk) 防\(b.def) 金\(b.money) 经\(b.exp) 轮\(b.rounds)")
    if CommandLine.arguments.contains("-trace") {
        let v = run(seed: bestSeed, p: bestParams, verbose: true)
        for line in v.trace.prefix(500) { print(line) }
    }
}
