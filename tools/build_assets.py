#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
从 gdut-yy/MagicTower 的 Java 源码抽取数据，生成：
  1) MagicTower112/Resources/*.png   扁平化且全局唯一的贴图
  2) MagicTower112/Data/MapData.swift  27 层地图 + 上下楼落点表
  3) MagicTower112/Data/MonsterTable.swift  33 种怪物

用法：  python3 tools/build_assets.py
"""
import hashlib
import os
import re
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "素材源")
RES = os.path.join(ROOT, "MagicTower112", "Resources")
DATA = os.path.join(ROOT, "MagicTower112", "Data")


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return re.sub(r"//[^\n]*", "", text)


def brace_block(text, anchor):
    """从 anchor 之后的第一个 '{' 开始，返回配平的整段。"""
    start = text.index("{", text.index(anchor))
    depth = 0
    for i in range(start, len(text)):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    raise ValueError("unbalanced braces for " + anchor)


def parse_nested(block):
    """把 {..,..} 字面量解析成嵌套 list（数字与子列表）。"""
    tokens = re.findall(r"[{}]|[-]?\d+", block)
    pos = 0

    def parse():
        nonlocal pos
        assert tokens[pos] == "{"
        pos += 1
        out = []
        while tokens[pos] != "}":
            if tokens[pos] == "{":
                out.append(parse())
            else:
                out.append(int(tokens[pos]))
                pos += 1
        pos += 1
        return out

    return parse()


# ---------------------------------------------------------------- 地图
def load_map():
    src = strip_comments(open(os.path.join(SRC, "src/com/mymt/data/MapData.java"), encoding="utf-8").read())
    floors = parse_nested(brace_block(src, "LvMap = new short"))
    assert len(floors) == 27, len(floors)
    for i, f in enumerate(floors):
        assert len(f) == 11 and all(len(r) == 11 for r in f), i
    init_pos = parse_nested(brace_block(src, "initPos ="))
    fin_pos = parse_nested(brace_block(src, "finPos ="))
    # finPos 末尾有一个空项 {}，Java 里会越界，这里直接丢掉
    init_pos = [p for p in init_pos if len(p) == 2]
    fin_pos = [p for p in fin_pos if len(p) == 2]
    return floors, init_pos, fin_pos


# ---------------------------------------------------------------- 怪物
def load_monsters():
    text = open(os.path.join(SRC, "src/com/mymt/data/MonsterData.java"), encoding="utf-8").read()
    out = []
    for line in text.splitlines():
        if "monsterMap.put" not in line:
            continue
        tile_id = int(re.search(r"monsterMap\.put\((\d+)", line).group(1))
        args = line[line.index("MonsterBean(") + len("MonsterBean("):]
        args = args[: args.rindex(")")]
        f = [x.strip() for x in args.split(",")]
        out.append({
            "tileId": tile_id,
            "name": f[6].strip(' ")'),
            "hp": int(f[1]), "atk": int(f[2]), "def": int(f[3]),
            "money": int(f[4]), "exp": int(f[5]),
        })
    assert len(out) == 33, len(out)
    return out


# ---------------------------------------------------------------- 贴图
def md5(path):
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def copy_textures():
    os.makedirs(RES, exist_ok=True)
    for f in os.listdir(RES):
        os.remove(os.path.join(RES, f))

    n1 = n2 = 0
    ids0 = {int(f[:-4]) for f in os.listdir(os.path.join(SRC, "res/map0")) if f.endswith(".png")}
    ids1 = {int(f[:-4]) for f in os.listdir(os.path.join(SRC, "res/map1")) if f.endswith(".png")}
    for tid in sorted(ids0):
        a = os.path.join(SRC, "res/map0", f"{tid}.png")
        shutil.copy(a, os.path.join(RES, f"t{tid}.png"))
        n1 += 1
        if tid in ids1:
            b = os.path.join(SRC, "res/map1", f"{tid}.png")
            if md5(a) != md5(b):          # 只有真的不同才存第二帧
                shutil.copy(b, os.path.join(RES, f"t{tid}b.png"))
                n2 += 1

    for d in ("up", "down", "left", "right"):
        shutil.copy(os.path.join(SRC, "res/player", f"{d}.png"), os.path.join(RES, f"p_{d}.png"))
    for src_name, dst in (("GameBg.png", "bg_game.png"),
                          ("BattleBg.png", "bg_battle.png"),
                          ("BlankBg.png", "bg_blank.png")):
        shutil.copy(os.path.join(SRC, "res", src_name), os.path.join(RES, dst))
    return n1, n2


# ---------------------------------------------------------------- Swift 输出
def emit_map(floors, init_pos, fin_pos):
    rows = []
    for layer, grid in enumerate(floors):
        body = ",\n".join(
            "            [" + ", ".join(str(v) for v in row) + "]" for row in grid
        )
        rows.append(f"        [ // 第 {layer} 层\n{body}\n        ]")
    floors_lit = ",\n".join(rows)

    def pairs(p):
        return ",\n".join(f"        ({x}, {y})" for x, y in p)

    swift = f'''//
//  MapData.swift
//  由 tools/build_assets.py 从 Java 源码 (MapData.java) 自动生成，请勿手改。
//
//  坐标约定与原版一致：map[layer][row][col]，row 向下增大，col 向右增大。
//  原作者注释写「26 层」，实际是 27 层（索引 0…26），第 0 层是序章仙子房。
//

import Foundation

enum MapData {{
    /// 27 层 × 11 行 × 11 列 = 3267 格
    static let floors: [[[Int]]] = [
{floors_lit}
    ]

    /// 上到第 n 层后站的位置 (col, row)
    static let initPos: [(col: Int, row: Int)] = [
{pairs(init_pos)}
    ]

    /// 下到第 n 层后站的位置 (col, row)
    static let finPos: [(col: Int, row: Int)] = [
{pairs(fin_pos)}
    ]

    static let tileSize: CGFloat = 72
    static let columns = 11
    static let rows = 11
    /// 设计分辨率 = GameBg.png 原始尺寸 = 18×72 与 13×72
    static let designSize = CGSize(width: 1296, height: 936)
}}
'''
    os.makedirs(DATA, exist_ok=True)
    open(os.path.join(DATA, "MapData.swift"), "w", encoding="utf-8").write(swift)
    return len(floors), sum(len(r) for f in floors for r in f)


def emit_monsters(monsters):
    body = ",\n".join(
        f'        .init(tileID: {m["tileId"]}, name: "{m["name"]}", hp: {m["hp"]}, '
        f'atk: {m["atk"]}, def: {m["def"]}, money: {m["money"]}, exp: {m["exp"]})'
        for m in monsters
    )
    swift = f'''//
//  MonsterTable.swift
//  由 tools/build_assets.py 从 Java 源码 (MonsterData.java) 自动生成，请勿手改。
//

import Foundation

/// 怪物静态属性。数值完全沿用原版 v1.12。
struct Monster {{
    let tileID: Int
    let name: String
    let hp: Int
    let atk: Int
    let def: Int
    let money: Int
    let exp: Int

    static let all: [Monster] = [
{body}
    ]

    /// 地图 tile id → 怪物。原版 188 只在表里、地图没用到；198 是魔龙。
    static let byTile: [Int: Monster] = Dictionary(uniqueKeysWithValues: all.map {{ ($0.tileID, $0) }})
}}
'''
    open(os.path.join(DATA, "MonsterTable.swift"), "w", encoding="utf-8").write(swift)
    return len(monsters)


def main():
    floors, init_pos, fin_pos = load_map()
    monsters = load_monsters()
    n1, n2 = copy_textures()
    nf, cells = emit_map(floors, init_pos, fin_pos)
    nm = emit_monsters(monsters)

    used = {v for f in floors for r in f for v in r}
    have = {int(f[1:-4]) for f in os.listdir(RES) if f.startswith("t") and not f.endswith("b.png")}
    print(f"地图      : {nf} 层 / {cells} 格 / {len(used)} 种 tile")
    print(f"落点表    : 上楼 {len(init_pos)} 项, 下楼 {len(fin_pos)} 项")
    print(f"怪物      : {nm} 种")
    print(f"贴图      : 首帧 {n1} 张, 次帧 {n2} 张")
    print(f"缺图 tile : {sorted(used - have)}  -> 运行时用 fallback 贴图代替")


if __name__ == "__main__":
    main()
