import Foundation

let walls: Set<Int> = [1, 5, 15, 19, 20, 191, 192, 193, 194, 195, 196, 197, 199]

func find(_ f: Int, _ ids: Set<Int>) -> [(Int, Int)] {
    var out: [(Int, Int)] = []
    for r in 0..<11 { for c in 0..<11 where ids.contains(MapData.floors[f][r][c]) { out.append((c, r)) } }
    return out
}

func reachable(_ f: Int, from start: (Int, Int)) -> Set<Int> {
    var seen: Set<Int> = [start.1 * 11 + start.0]
    var queue = [start]
    var i = 0
    while i < queue.count {
        let (c, r) = queue[i]; i += 1
        for (nc, nr) in [(c+1,r),(c-1,r),(c,r+1),(c,r-1)] {
            guard (0..<11).contains(nc), (0..<11).contains(nr) else { continue }
            let k = nr * 11 + nc
            if seen.contains(k) { continue }
            if walls.contains(MapData.floors[f][nr][nc]) { continue }
            seen.insert(k); queue.append((nc, nr))
        }
    }
    return seen
}

for f in 0..<27 {
    // 26 层没有 initPos（只能从 24 层 305 传送进来，落点 5,10）
    let start = MapData.initPos.indices.contains(f) ? MapData.initPos[f] : (col: 5, row: 10)
    let seen = reachable(f, from: (start.col, start.row))
    let ups = find(f, [13])
    let downs = find(f, [14])
    let upOK = ups.contains { seen.contains($0.1 * 11 + $0.0) }
    let portal = find(f, [301, 302, 303, 304, 305])
    var line = "第\(f)层 入口(\(start.col),\(start.row)) 上行楼梯\(ups)可达=\(upOK) 下楼\(downs)"
    if !portal.isEmpty {
        let detail = portal.map { "t\(MapData.floors[f][$0.1][$0.0])@(\($0.0),\($0.1))可达=\(seen.contains($0.1*11+$0.0))" }
        line += " 传送门" + detail.joined(separator: " ")
    }
    for (tid, name) in [(202, "炎之灵杖"), (203, "心之灵杖"), (28, "公主"), (198, "魔龙")] {
        let ps = find(f, [tid])
        if !ps.isEmpty {
            line += " \(name)\(ps)可达=\(ps.contains { seen.contains($0.1*11+$0.0) })"
        }
    }
    print(line)

    // 单独看一眼「公主所在的那一片」都包含什么，避免把 BFS 起点问题当成不可达
    if f == 18 {
        let zone = reachable(f, from: (5, 4))
        var marks: [String] = []
        for r in 0..<11 { for c in 0..<11 where zone.contains(r*11+c) {
            let id = MapData.floors[f][r][c]
            if id == 13 || id == 14 || [2,3,4].contains(id) { marks.append("t\(id)@(\(c),\(r))") }
        } }
        print("   18 层公主那一片：\(zone.count) 格，含 " + marks.joined(separator: " "))
    }
}

// 打印某一层（参数 = 层号）
if CommandLine.arguments.count > 1, let f = Int(CommandLine.arguments[1]), (0..<27).contains(f) {
    print("\n第\(f)层：")
    for r in 0..<11 {
        print(MapData.floors[f][r].map { String(format: "%3d", $0) }.joined())
    }
}
