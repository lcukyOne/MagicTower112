# tools

| 脚本 | 用途 |
| --- | --- |
| `build_assets.py` | 从 Java 工程抽地图/怪物表，生成 `Data/MapData.swift`、`Data/MonsterTable.swift` |
| `gen_dialogue.py` | 从 `DialoguesBean.java` 抽 17 段对话，生成 `Data/DialogueTable.swift` |
| `gen_sfx_fallback.py` | 合成音兜底（`Resources/` 里有真 mp3 时不会被用到） |
| `mtmap/main.swift` | 楼层结构核查：逐层打印上行楼梯、传送门、灵杖/魔龙位置与「只把墙当障碍」时的可达性；带一个层号参数可打印整层地图 |
| `mtbot/main.swift` | 自动打塔：直接调 `GameState.handleTile`（和玩家点下去同一条路径），贪心选目标、自动收面板/买东西，用来观察整局能不能推进、卡在哪一层 |

两个 Swift 工具都不进 app，单独编译：

```bash
cd MagicTower112
swiftc -O -sdk "$(xcrun --sdk macosx --show-sdk-path)" Data/MapData.swift ../tools/mtmap/main.swift -o /tmp/mtmap
swiftc -O -DDEBUG -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
  Models/*.swift Engine/*.swift Data/*.swift Support/Sfx.swift ../tools/mtbot/main.swift -o /tmp/mtbot
```

## 数值体检脚本

- `audit.py`：解析 `Data/MapData.swift` + `Data/MonsterTable.swift`，算出逐层累计金币/经验/可得点数/需求/余量，并给出极限点数。
- `count.py`：全图 tile 统计（钥匙 / 门 / 道具 / 怪物数量），用来核对钥匙收支。
- 结论写在 `docs/数值体检.md`。

## mtbot5 —— 带路线规划的自动打塔（实验）

`mtbot5/main.swift`：用 Dijkstra 在 11×11 格子上算「走到每个有价值目标的代价」
（空地 0 / 怪物=预计掉血 / 门=有钥匙 0 否���天堑 / 墙天堑），再按「收益 − 代价」挑目标，
所以它会主动去找藏在怪后面的剑和盾。参数（奖励权重、道具价值、保留血量）随机重启搜索。

编译：

```
swiftc -O -DDEBUG -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
  Models/*.swift Engine/*.swift Data/*.swift Support/Sfx.swift \
  ../tools/mtbot5/main.swift -o /tmp/mtbot5
/tmp/mtbot5          # 600 局随机重启，打印最远层分布
/tmp/mtbot5 -one     # 单局逐回合 trace
```

现状（2026-12-16）：最好能到第 7 层（攻 69 / 防 35），600 局里 546 局死在第 3 层。
第 3 层是真实的紧口：进层时攻 10 / 防 10 / 金 4，铁剑在 (0,0) 要穿过骷髅人（330 血换 5 金），
商店要 25 金——顺序错一步血就烧光。这不是数值崩，是 bot 不会做「先买攻还是先拿剑」这种取舍。
