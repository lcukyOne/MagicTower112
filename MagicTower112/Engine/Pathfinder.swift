//
//  Pathfinder.swift
//  MagicTower112
//
//  手机端点格子自动寻路：给「点远处一格」找一个最短路径。
//
//  规则跟键盘/滑动一步一格完全一致 —— 只在能站人的格子上走：
//  - 空地、可通行护栏/砖墙、各种可拾取道具：走过去（道具顺手捡掉，不打断）
//  - 墙、门、楼梯、商店、NPC、怪物、传送阵、Boss：一律不踩，路径停在它前一格，
//    想交互就再点同一个格子（那时它已经变成相邻格，按一步走处理）
//

import Foundation

enum Pathfinder {

    /// 能走上去、且走上去不会弹面板/开战的格子
    static func isPassable(_ id: Int) -> Bool {
        if isPlainFloor(id) { return true }
        return isPickUp(id)
    }

    /// 纯空地（走上去什么都不发生）
    static func isPlainFloor(_ id: Int) -> Bool {
        switch id {
        case 0, 115, 119, 129:      // 空地 / 可通过护栏 / 可通行砖墙
            return true
        default:
            return false
        }
    }

    /// 踩上去就消失、进包的道具（路过就捡，不打断寻路）
    static func isPickUp(_ id: Int) -> Bool {
        switch id {
        case 6, 7, 8:                       // 黄/蓝/红钥匙
            return true
        case 9, 10:                         // 蓝宝石 / 红宝石
            return true
        case 11, 12:                        // 红药水 / 蓝药水
            return true
        case 30, 31:                        // 小飞羽 / 大飞羽
            return true
        case 32, 33, 34, 35, 36, 38, 39:    // 十字架 / 圣水 / 圣光徽 / 罗盘 / 钥匙盒 / 神榔 / 金块
            return true
        case 71, 73, 75:                    // 铁剑 / 钢剑 / 圣光剑
            return true
        case 76, 78, 80:                    // 铁盾 / 钢盾 / 星光盾
            return true
        case 202, 203:                      // 炎之灵杖 / 心之灵杖
            return true
        default:
            return false
        }
    }

    /// 走到 (goalCol, goalRow) 需要的方向序列。
    /// 目标本身不能站人时，走到它旁边最近的一格就停（返回的序列不包含踩进目标格的那一步）。
    static func directions(grid: [[Int]],
                           start: (col: Int, row: Int),
                           goal: (col: Int, row: Int)) -> [Direction] {
        guard !grid.isEmpty else { return [] }
        let rows = grid.count
        let cols = grid[0].count
        func inside(_ c: Int, _ r: Int) -> Bool { c >= 0 && c < cols && r >= 0 && r < rows }
        func id(_ c: Int, _ r: Int) -> Int { grid[r][c] }

        guard inside(start.col, start.row), inside(goal.col, goal.row) else { return [] }
        if start.col == goal.col && start.row == goal.row { return [] }

        // 目标本身能站人就以它为目标；否则找它四周能站人、且离玩家最近的一格
        var aims: [(col: Int, row: Int)] = []
        if isPassable(id(goal.col, goal.row)) {
            aims = [goal]
        } else {
            let neighbors = [(0, -1), (0, 1), (-1, 0), (1, 0)]
            aims = neighbors.compactMap { d in
                let c = goal.col + d.0, r = goal.row + d.1
                return inside(c, r) && isPassable(id(c, r)) ? (c, r) : nil
            }
        }
        guard !aims.isEmpty else { return [] }

        // BFS：11×11 的图，逐格遍历足够快
        var cameFrom: [Int: (col: Int, row: Int)] = [:]
        var visited: Set<Int> = [start.row * cols + start.col]
        var queue: [(col: Int, row: Int)] = [start]
        var head = 0
        var hit: (col: Int, row: Int)?

        while head < queue.count {
            let cur = queue[head]; head += 1
            if aims.contains(where: { $0.col == cur.col && $0.row == cur.row }) { hit = cur; break }
            for d in [(0, -1), (0, 1), (-1, 0), (1, 0)] {
                let c = cur.col + d.0, r = cur.row + d.1
                guard inside(c, r), isPassable(id(c, r)) else { continue }
                let key = r * cols + c
                guard !visited.contains(key) else { continue }
                visited.insert(key)
                cameFrom[key] = cur
                queue.append((c, r))
            }
        }
        guard let end = hit else { return [] }

        // 回溯成方向序列
        var reversed: [Direction] = []
        var node = end
        while !(node.col == start.col && node.row == start.row) {
            guard let prev = cameFrom[node.row * cols + node.col] else { return [] }
            let dc = node.col - prev.col, dr = node.row - prev.row
            switch (dc, dr) {
            case (-1, 0): reversed.append(.left)
            case (1, 0):  reversed.append(.right)
            case (0, -1): reversed.append(.up)
            case (0, 1):  reversed.append(.down)
            default:      return []
            }
            node = prev
        }
        return reversed.reversed()
    }
}

extension GameState {
    /// 当前楼层从玩家位置到 (col,row) 的方向序列
    func pathDirections(toCol col: Int, row: Int) -> [Direction] {
        guard map.indices.contains(floor) else { return [] }
        return Pathfinder.directions(grid: map[floor],
                                     start: (player.col, player.row),
                                     goal: (col, row))
    }
}
