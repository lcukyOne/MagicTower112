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
