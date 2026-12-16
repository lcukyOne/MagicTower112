# 魔塔 112 · Swift + SpriteKit 版

把 [gdut-yy/MagicTower](https://github.com/gdut-yy/MagicTower)（Java Swing 写的经典《魔塔 v1.12》复刻）**逐条翻译**成 Swift + SpriteKit，一套代码编出 macOS 和 iOS 两个 target。关卡、数值、素材 1:1，不含任何重制内容。

不是引擎移植，也不是重做美术：素材直接复用原包，逻辑一行行对着 Java 源码搬，UI 用 SpriteKit 重画。

> ⚠️ 先说清楚：**美术和音频素材版权不属于本仓库**，详见文末「素材与版权」。代码 MIT，素材是原版魔塔的，仅供学习存档，不可商用。

---

## 截图

| | |
|---|---|
| ![第 0 层](docs/01-第0层.png) | ![仙子对话](docs/02-仙子对话.png) |
| ![怪物手册](docs/05-怪物手册.png) | ![商店](docs/04-商店.png) |
| ![战斗页](docs/07-战斗页.png) | ![最终战](docs/13-最终战.png) |

## 它有什么

- **27 层**（0–26）关卡，81 种地图格、33 种怪物、6 个商店、17 段剧情对话，含四灵杖、圣水/炸弹、三色钥匙、楼层跳跃、怪物手册、塔顶结界与完整结局链
- 战斗**逐回合演出**（怪物前冲 / 勇士红闪 / 伤害飘字 / 血量读数递减），打之前先算清输赢，打不过给预警并说明差多少
- **自动存档**：整份状态编码成 JSON 塞进 `UserDefaults`（键 `MagicTower112.save.v1`），切后台、退出、重开都接得上
- 三套输入：
  - 键盘方向键走位，`F` 怪物手册 / `J` 楼层跳跃 / `B` 商人 / 速度按钮
  - macOS 鼠标点格子找路（BFS 自动寻路）
  - iPhone 点远处格子自动寻路，按住拖动连续走，抬手即停
- BGM + 音效（可静音），`速度 ×1/×2/×4` 全局倍速，战斗动画和走路一起加速
- **108 条 XCTest 断言**，覆盖数值、战斗、地图交互、寻路、存档往返

## 环境要求

- Xcode 16+（工程用 `objectVersion 77` + `PBXFileSystemSynchronizedRootGroup`，源码目录下新增文件会自动进 target）
- macOS 13.0+ / iOS 15.0+（部署目标已压到 15.0，老机器能装）
- 无第三方依赖，不联网

## 跑起来

```bash
# macOS 版
xcodebuild -project MagicTower112.xcodeproj -scheme MagicTower112Mac \
  -configuration Release -derivedDataPath build build
open build/Build/Products/Release/MagicTower112Mac.app

# 逻辑测试
xcodebuild test -project MagicTower112.xcodeproj -scheme MagicTower112Mac -destination 'platform=macOS'

# iOS 真机包（免签名，TrollStore 之类可直接装）
xcodebuild -project MagicTower112.xcodeproj -scheme MagicTower112 -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
mkdir -p /tmp/mt/Payload && cp -R build/Build/Products/Release-iphoneos/MagicTower112.app /tmp/mt/Payload/
(cd /tmp/mt && zip -qry MagicTower112.ipa Payload)
```

或者直接用 Xcode 打开 `MagicTower112.xcodeproj`，选 `MagicTower112Mac` / `MagicTower112` 跑。

调试用启动参数（仅 `DEBUG` 构建里有，见 `MagicTower112/Debug/AutoPlay.swift`）：`-autoplay -shop`、`-autoplay -forecast`、`-autoplay -battle`、`-autoplay -boss`、`-autoplay -clear` 等，能直接摆到某一层、某个面板，方便出验证截图。

## 操作

| | 键盘（Mac） | 鼠标 / 触屏 |
|---|---|---|
| 走一格 | 方向键 | 点相邻格 |
| 连续走 | 按住方向键 | 按住拖动（手机）/ 点远处格子自动寻路 |
| 交互 | 走向目标格 | 点怪物/道具/门，先停在旁边，再点一次才动手 |
| 怪物手册 | `F` | 底部「怪物手册」 |
| 楼层跳跃 | `J` | 底部「跳跃」（21 层后禁用） |
| 商人 | `B` | 底部「商人」（21 层后开放） |
| 对话推进 | 空格 / 回车 | 点屏幕 |

## 目录

```
MagicTower112/
├── MagicTower112/
│   ├── App/          入口、SpriteView 容器、macOS 原生窗口
│   ├── Models/       Player、GameItems、Monster、Shops
│   ├── Engine/       GameState（状态机 + 存档）、Battle（伤害预测）、TileInteraction（81 格交互）、Pathfinder（BFS 寻路）
│   ├── Data/         27 层地图、对话表、怪物表
│   ├── Scene/        GameScene、各类面板、TextureStore
│   ├── Support/      TextFit（按真实字宽换行缩字号）、音效
│   ├── Debug/        仅 DEBUG：自动摆盘出截图
│   ├── Resources/    156 张 PNG + BGM + 音效
│   └── Assets.xcassets/  App 图标
├── MagicTower112Tests/  108 条断言（单方法汇总，末尾一次 XCTAssertTrue）
├── docs/            截图 + 开发笔记（数值核算、踩坑）
└── tools/           素材切图、对话生成、数值体检、地图打印等 Python 脚本
```

## 几个实现上的点

- **坐标系**：设计分辨率就用原包的 1296×936，原版 Java 里写死的坐标能 1:1 搬过来。只有一处换算：Java 左上原点 + 向下为正 → SpriteKit 左下原点 + 向上为正，`centerOf(col:row:)` 里一个减法搞定。
- **战斗**：先算完再演。`Battle` 按「能不能破防 / 需要几回合 / 损失多少血」给出一份 `BattleRecord`，动画只是把这份结果分几段播出来，播完才关页——所以演出快慢、是否倍速都不影响结果。
- **寻路**：11×11 图上跑 BFS，可穿过空地和平躺的道具，墙/门/怪/商店/楼梯一律不踩，停在目标前一格，再点一次才交互。
- **文字**：原版靠固定字号 + 固定行宽，中文长句在窄屏会溢出。`TextFit` 用 `NSAttributedString` 量真实字宽再挑字号，最长的一段台词（仙子讲十字架那段）也不出框。
- **数值可通关性**：全图金币 15095、经验 13524，极限加点 5439，终局大约需要 2349 点；唯一的紧口是 19 层冥灵魔王（需要 2777 对 2631 的攻防），其余都能刷出来。核算过程在 `docs/开发笔记.md`。

## 已知问题

- **iPhone 横屏左右有黑边**：原版画布 1.38:1，手机横屏约 2.16:1，等比缩放必然留边。竖版布局在 `feature/portrait-layout` 分支上实验过（地图能铺满，但商店/战斗面板挤到 8–12pt），评估后没合入。
- 面板（商店、怪物手册）字号是给桌面写死的，手机上偏小。
- 存档只有一份，没有多槽位；重开即覆盖。

## 素材与版权

- **代码**：MIT，见 [LICENSE](LICENSE)。
- **美术、地图、音效、剧情文本**：来自《魔塔 v1.12》及 [gdut-yy/MagicTower](https://github.com/gdut-yy/MagicTower) 的 Java 复刻包，**版权归原作者/原发行方，本仓库不主张任何权利**。该上游仓库没有附 License，本仓库出于学习、存档目的收录这些素材，**不得用于商业用途**。
- 想商用或公开发布：请自行替换 `MagicTower112/Resources/` 下的全部图片与音频，并核对原版授权。代码部分可放心按 MIT 使用。
- 如果你是有权方且不希望这些素材出现，提个 issue，我会立刻移除。

## 致谢

- 原版《魔塔》作者与国内魔塔社区
- [gdut-yy/MagicTower](https://github.com/gdut-yy/MagicTower)：Java 复刻版，本项目的逻辑与素材来源
- [五十岚魔塔 / 魔塔样板](https://h5mota.com/) 等社区资料，帮助核对了大量数值
