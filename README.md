# 魔塔 v1.12 · Swift/SpriteKit 复刻（练手工程）

把 [gdut-yy/MagicTower](https://github.com/gdut-yy/MagicTower)（Java Swing 版，仿原版魔塔 v1.12）的**素材资源 + 核心逻辑**搬到 iOS 上。
仅用于学习练手，不上架、不发布。

---

## 一、为什么不能直接打包，只能翻译

| 原版 | 问题 |
| --- | --- |
| Java 8 + Swing（JFrame / JPanel / AWT Graphics2D） | iOS 没有 JVM；RoboVM、Multi-OS Engine 均已停止维护；GraalVM 无 iOS 后端 |
| `KeyListener` 接收方向键 | 手机没有键盘 |
| 资源从工作目录 `res/` 读 | iOS 是只读 bundle |
| 画面写死 1920×1080 | 需要换成场景坐标系 |

所以做法是：**素材直接复用，逻辑逐条翻译**，UI 用 SpriteKit 重画。

统计下来原版 2156 行有效代码里，UI 相关只有 237 行（11%），剩下 89% 是纯数值和分支，属于翻译成本低、收益高的情况。

---

## 二、工程结构

```
MagicTower112/
├── MagicTower112.xcodeproj
├── MagicTower112/
│   ├── App/
│   │   ├── MagicTowerApp.swift      @main
│   │   └── GameRootView.swift       SpriteView 容器 + 存档恢复 + 切后台落盘
│   ├── Models/
│   │   ├── Player.swift             玩家数值 + Direction 枚举 + GameItems 四开关
│   │   └── Shops.swift              6 个商店 / 36 个选项 + 购买结算
│   ├── Engine/
│   │   ├── GameState.swift          全局状态：地图、楼层、modal、战斗、对话、计时、存档
│   │   ├── Battle.swift             战斗预测（已修正向上取整）
│   │   ├── TileInteraction.swift    handleTile()：81 个 case 的地图交互总表
│   │   └── TileInteraction+NPC.swift 小偷 / 老人 / 商人 / 公主按楼层分发
│   ├── Support/
│   │   ├── Platform.swift           iOS / macOS 类型对齐（PlatformImage / PlatformFont）
│   │   └── Sfx.swift                音效池（AVAudioPlayer × 4 轮转 + 限流）+ BGM 循环
│   ├── Scene/
│   │   ├── GameScene.swift          画面：地图、HUD、对话面板、面板层、底部工具按钮
│   │   ├── Panels.swift             列表面板 / 怪物手册 / 战斗页三个 SKNode
│   │   └── TextureStore.swift       贴图加载 + 缺图 fallback
│   ├── Data/                        ← 脚本生成，勿手改
│   │   ├── MapData.swift            27 层 × 11×11 网格 + 上下楼落点表
│   │   ├── MonsterTable.swift       33 种怪物数值
│   │   └── DialogueTable.swift      17 段 / 90 句 NPC 对话
│   ├── Resources/                   156 张 PNG + 9 个音效 mp3 + 1 段 BGM（两个 target 各打一份，2.8MB）
│   └── Debug/
│       ├── AutoPlay.swift           仅 DEBUG：按启动参数摆状态做截图
│       └── DebugHooks.swift         仅 DEBUG：debugSetup / debugShowBattle / debugSetAttack
├── MagicTower112Tests/
│   └── LogicChecksTests.swift       72 项逻辑断言（XCTest，宿主是 Mac app）
├── tools/
│   ├── build_assets.py              素材转换 + 地图/怪物数据生成
│   ├── gen_dialogue.py              从 DialoguesBean.java 抽对话表
│   ├── gen_sfx_fallback.py          合成音兜底（正式用的是 mota-js 的真实音效）
│   ├── mtmap/main.swift              楼层结构核查（楼梯/传送门/灵杖可达性）
│   └── mtbot/main.swift              自动打塔 bot（观察整局能推到第几层）
├── docs/                            模拟器截图
└── 素材源/                           git clone 的原始 Java 工程（对照用）
    └── audio/mota-js/               搬过来的音效原文件 + LICENSE + 来源.txt
```

约 2800 行 Swift，替换原版 2156 行 Java。

### 素材处理

原版 `res/map0/`、`res/map1/` 里同名文件很多（两帧动画），不能直接丢进 bundle 根目录，所以脚本做了三件事：

1. **扁平化 + 唯一前缀**：`map0/44.png → t44.png`，`map1/44.png → t44b.png`，背景 `bg_game.png` / `bg_battle.png` / `bg_blank.png`，角色 `p_up.png` / `p_down.png` / `p_left.png` / `p_right.png`。
2. **只导出真的不一样的第二帧**：两套 92 张里哈希比对后只有 57 张不同，其余 35 张完全相同（静态格子）不做冗余导出，运行时回落到第一帧。
3. **缺图兜底**：地图用到但素材包里没有图的 8 个 tile（`115`、`119`、`129`、`301`~`305`），原版 Java 会画 null 直接 NPE，这里映射到外观最接近的格子（护栏 / 砖墙 / 楼梯）。

重新生成：`python3 tools/build_assets.py`、`python3 tools/gen_dialogue.py`。

### 对话表为什么用脚本抽

`DialoguesBean.java` 的对话是大量 `"a" + "b" + ...` 拼接写的，手抄一定出错。
`gen_dialogue.py` 的做法：先整行丢掉以 `//` 开头的注释行（作者把废弃分支全注释了），再按 `case N:` 切块，正则抓 `new String[]{...}`，按 Java 的 `+` 规则拼回整句，处理 `\n` 转义，输出 `DialogueTable.all: [Int: [String]]`。
实测 **17 段 / 90 句**——注释掉的分支本来就不算有效数据。

### 坐标系

设计分辨率直接用 **1296×936**，正好等于 `GameBg.png` 的原始尺寸，也等于 72×18 × 72×13。
这么定之后，原版 Java 里所有 `setBounds` 和 `drawImage` 的硬编码坐标可以 1:1 搬过来，只做一次「左上原点 → 左下原点」的翻转：

```swift
let x = 432 + 72 * (col + 0.5)          // 原版 x
let y = 936 - (72 + 72 * (row + 0.5))   // y 轴翻转
```

### 手机化改造

原版靠 W/S 移动光标、空格确认。这里改成：

- 四向滑动手势移动（iOS）、轻点推进对话、点选列表项；点与玩家正交相邻的格子也走一步（两端都支持）
- 底部两个按钮「怪物手册」「楼层跳跃」，拿到圣光徽 / 风之罗盘后才出现
- 面板统一走 `GameState.Modal`，`refreshModal()` 按 modal 值重建面板层

---

## 三、已经跑通的部分

- 27 层地图全部渲染（3267 格），0.5 秒双帧流动动画（火海、水面）
- 81 个 tile 交互分支全部翻译：门（黄/蓝/红）、钥匙、药水、宝石、宝剑/盾牌、NPC、商店、传送门、圣光徽/风之罗盘/幸运十字架/圣水瓶/飞羽、怪物战斗结算
- **商店面板**：6 家店（3 层 HP+800、11 层 HP+4000/攻+20/防+20、5 层、12 层卖钥匙、5 层/13 层老人卖攻防、15 层圣光剑盾前面兑换）+ 离开选项，资源不足时选项自动变灰
- **NPC 对话**：17 段 90 句全部接上，商店型 NPC（5/12/13 层）格子保留可反复购买，剧情型 NPC 讲完话清格子走进去
- **怪物手册**：列出当前层所有怪物 + 生命/攻防 + 用当前角色算出的损血
- **楼层跳跃**：只列去过的楼层，选中后关面板并传送到该层楼梯口
- **战斗页**：`bg_battle` 底图 + 左格怪物立绘 + 两张属性卡，逐回合演打斗（怪物前冲、勇士那格红闪、伤害数字上浮、生命读数往下掉），最多演 6 下
- **打不过的拦截**：进战斗前先算，打不穿防御 / 打完会倒下都拦在一页「打不过」上，不扣血也不让格子消失
- **音效 + BGM**：9 个真实音效（脚步、开门、钥匙、拿道具、受击、胜利、失败、翻页、上下楼）+ 循环背景乐，`AVAudioPlayer` 池 + 限流，切后台自动暂停
- **存档**：楼层、最高层、玩家数值、道具、地图被改过的格子、计时、剧情开关，JSON 存 `UserDefaults`（1 秒节流 + 切后台强制落盘）
- **通关结局**：塔顶 3×3 大魔王 → 灵杖结界 → 最终战 → 魔王临终 + 公主道谢 → 结算页（原版没有这段，设计见「六点五、结局」）
- 仙子开场白：18 句对话 + 说完让开 (8,5) 并挪到 (8,4) + 给三色钥匙各 1 把
- 上下楼、楼层落点表、计时、HUD 实时刷新

---

## 四、修正的原版 bug

1. **战斗回合数取整方向错了**。Java 里 `e.getHp() / (atk - def)` 是整除向下取整，HP 50 / 每下 9 点实际要 6 下，原版算成 5 下，显示损耗比真实掉血少。这里改成向上取整 `(hp + dmg - 1) / dmg`。
2. **战斗结算文案金币和经验写反**：`"获得金币数 " + getExp() + " 经验值 " + getMoney()`。
3. **8 个 tile 没有对应图片**，原版直接 NPE。
4. `finPos` 数组末尾有个空的 `{}`，Java 里会越界，这里做了长度保护。
5. **小偷「打开第二层的门」语义反了**：原版写 `LvMap[2][6][1] = 1`，而 tile 1 是砖墙（不可通行），等于把门砌上。这里改成清成 0。
6. **第 12 层商人文案是复制粘贴的**：三个选项都写「卖出 1 把黄钥匙」，按实际效果改回黄/蓝/红。
7. NPC 对话在 `MTGame.java` 里其实是**死代码**：`case 25/26/27/28` 只做「清格子 + 走进去」，所有 `talk(...)` 调用都被作者注释掉了。这里按楼层把对话接了回去。
8. **战斗页穿模（自己搬的时候踩的）**：底图左格是怪物位、右格已经画好勇士，原来把怪物画到了右边、又叠了一个玩家立绘，结果两边都穿。现在改成"左格放怪物、右格用底图自带的勇士"，坐标全部按底图 1242×541 的像素量，见 `Panels.swift` 里的 `artSize` / `P(x,y)`。
9. 怪物 `188` 是死代码、`ForecastUtil` 只扫 40~70 所以魔龙查不到，都保留原样未动。

---

## 五、macOS 版（同一个工程，多一个 target）

这台机器的 Xcode 27.2 里**没有 Simulator.app**（`Contents/Developer/Applications` 整个目录都不存在，`SimulatorKit.framework` 也没有），
所以模拟器只能 headless 跑截图，点不了。为了能真上手玩，工程里加了第二个 target：

| | iOS target | macOS target |
| --- | --- | --- |
| 名字 | `MagicTower112` | `MagicTower112Mac` |
| Bundle ID | `com.local.magictower112` | `com.local.magictower112.mac` |
| 源码 | 共用同一个同步文件夹 `MagicTower112/` | 同左，一行没分叉 |
| 签名 | 自己填 `DEVELOPMENT_TEAM` | `CODE_SIGN_IDENTITY = "-"`，本地跑不用账号 |

跨平台的差别只有三处，都用 `#if` 包着，iOS 走原来的代码路径：

```swift
// 1. 图形/字体类型
typealias PlatformImage = UIImage / NSImage
typealias PlatformFont  = UIFont  / NSFont

// 2. 输入入口
#if canImport(UIKit)
override func touchesBegan(...)          // 手指
#else
installKeyMonitor()                      // 方向键 / WASD / 空格
#endif

// 3. 状态栏、窗口默认尺寸
#if os(iOS) .statusBarHidden(true) #else .defaultSize(width: 1080, height: 780) #endif
```

**Mac 上的操作**：方向键或 WASD 走位，空格推进对话 / 关面板，鼠标点相邻的格子也能走一步。
（SwiftUI 的 `SpriteView` 不会把点击转给 `SKScene`，所以用 `NSEvent.addLocalMonitorForEvents` 在窗口层接，
再用 `convertPoint(fromView:)` 把坐标翻到场景里。）

```bash
# 构建并直接开窗
xcodebuild -project MagicTower112.xcodeproj -scheme MagicTower112Mac \
  -configuration Debug -derivedDataPath build_mac build
open build_mac/Build/Products/Debug/MagicTower112Mac.app

# 带调试参数（摆状态）
open -n build_mac/Build/Products/Debug/MagicTower112Mac.app --args -autoplay -battle
```

顺带踩到的坑：窗口默认会在**副屏**打开，`screencapture -x` 只抓主屏，会拍成一张空桌面；
要按窗口抓才行——`screencapture -x -o -l$(window id)`。

---

## 六、音效 / 打不过 / 逐回合动画

### 音效：原版没有，从别的开源魔塔里搬

gdut-yy 这份 Java 版全仓库 `find . -iname "*.wav" -o -iname "*.mp3" ...` 是 **0 个文件**——Java Swing 版从头到尾没声音。
`120910383/mota`（cocos2d-x 重写版）也没有：488MB 里只有 1 个 `upomp_bypay_click.ogg`，那是 payment SDK 的点击音，跟游戏无关。

真正有音效的是 **`ckcz123/mota-js`**（HTML5 魔塔，BSD 3-Clause，2018）：`project/sounds/` 下 21 个 mp3 加 `project/bgms/bgm.mp3`。
原始文件归档在 `素材源/audio/mota-js/`（含 LICENSE.md 和 来源.txt），打包进 `Resources/` 的是改过名的副本：

| 我们的名字 | 原文件 | 触发时机 | 时长 |
| --- | --- | --- | --- |
| `sfx_step.mp3` | `cursor` | 走一步（撞墙不响） | 0.16s |
| `sfx_door.mp3` | `door` | 开黄/蓝/红门 | 0.68s |
| `sfx_key.mp3` | `item` | 捡钥匙 | 0.68s |
| `sfx_pick.mp3` | `gem` | 药水 / 宝石 / 剑盾 | 0.91s |
| `sfx_hit.mp3` | `attack` | 每次挨打 | 0.47s |
| `sfx_win.mp3` | `equip` | 打完 | 0.39s |
| `sfx_fail.mp3` | `error` | 打不过 | 0.37s |
| `sfx_page.mp3` | `confirm` | 对话翻页 | 0.31s |
| `sfx_floor.mp3` | `floor` | 上 / 下楼 | 0.47s |
| `bgm.mp3` | `bgms/bgm` | 循环背景乐 | 57.6s |

没搬的：`bomb`/`pickaxe`/`icePickaxe`/`jump`/`shop`/`open_ui`/`zone`/`centerFly`/`recovery`/`save`/`load`/`cancel` —— 我们的玩法里没有对应用法（没有飞行、没有十字镐、没有开门动画）。
归档目录里都留着，以后要加直接复制改名即可，代码不用动（`Sfx` 会按名字在 Bundle 里找 mp3）。

播放器在 `Support/Sfx.swift`，没用 `SKAction.playSoundFileNamed`，原因有两个：
它每次调用都新建播放器（连按方向键会叠一堆），也没法限流、没法调音量、更管不了 BGM。改成自己维护播放器池：

```swift
// 每个音效 4 个 AVAudioPlayer 轮转，最小间隔 0.07s（脚步声）/ 0.09s（受击）
Sfx.shared.play("sfx_step")

// BGM 单开一个播放器，numberOfLoops = -1，切后台由 scenePhase 暂停
Sfx.shared.startMusic()   // 音量 0.26，别盖住音效
```

> **许可**：mota-js 是 BSD 3-Clause，要求保留版权声明。`素材源/audio/mota-js/LICENSE.md` 就是原样保留的那份，
> 练手自己玩没问题；万一以后要发布，得在「关于」里带上 `Copyright (c) 2018, ckcz123`。
>
> 合成音那版留着当兜底：`tools/gen_sfx_fallback.py`（`Sfx` 优先找 mp3，所以跑它不会盖掉现有音效）。

iOS 上 `AVAudioSession` 用 `.ambient`：跟着媒体音量走、按静音键也能静音，不打断用户正在听的音乐。
逻辑层不依赖 SpriteKit，`GameState.sound(_:)` 一行转过去，`TileInteraction` 里直接调。

### 打不过：从"弹一行字"升级成一页数值对比

`TileInteraction.fight()` 现在先预判再决定进不进门：

```swift
guard let loss, loss < player.hp else {
    sound("sfx_fail")
    openWarning(WarningRecord(monster: monster,
                              loss: player.atk > monster.def ? loss : nil,
                              hits: hits, player: player))
    return   // 不扣血、不清格子、玩家不进门
}
```

两种拦法，文案不同：

- **攻击打不穿防御**（`Battle.forecast` 返回 nil）→「攻击 1 打不穿防御 1，一个回合都磨不动」
- **打得动但会死**（`loss >= hp`）→「打完要掉 60 生命，你只剩 5，会直接倒下」

界面复用战斗页那套版式（`BattlePanelStyle` 两个 case：`.result` / `.cannotBeat`），换成红框、生命数值标红、怪物摇头、右下角「轻点任意处返回」。
原版这里只 `message()` 一行字，玩家经常没看清就点了第二下。

### 逐回合动画：没有攻击帧图，就自己排动作

`bg_battle.png` 里没有逐帧攻击图（整包美术只有地图 tile 的双帧动画），所以用 `SKAction` 排：

```swift
// 一回合：怪物前冲 30px 回位 → 勇士那格红闪 → "-10" 从勇士胸口浮起 → 生命读数改成 1010
monster.run(.sequence([.moveBy(x: 30 * k, y: 0, duration: 0.06),
                       .moveBy(x: -30 * k, y: 0, duration: 0.10)]))
heroFlash.run(.sequence([.fadeAlpha(to: 0.45, duration: 0.04),
                         .fadeAlpha(to: 0, duration: 0.12)]))
```

几个细节：

- 回合数最多演 6 下（`min(hits, 6)`），不然打个大怪要演半分钟；损血按比例摊到每一回合
- 整页轻微横向抖动（`content` 节点晃，不动面板本身，不然定位会漂）
- 收页不再写死 1.5 秒，改成面板播完回调 `onFinished`，大怪多演几回合也不会被截断
- 底图里的勇士是画死的、动不了，所以"受击"是给勇士那格盖一层红，不叠第二个立绘（穿模就是这么来的）

| 打不过 | 打起来（Mac） | 打起来（iOS 模拟器） |
| --- | --- | --- |
| `docs/10-打不过.png` | `docs/07-战斗页.png` | `docs/11-ios-战斗页.png` |

---

## 六点五、结局（原版没有，自己补的）

先说清楚事实：**原版 v1.12 没有结局**。`DialoguesBean.java` 结尾那段

```java
// JOptionPane.showMessageDialog(null, "恭喜通关！您的通关时间是：" + MTGame.gameMin + " 分, ...");
// PRINT("通关记录.txt", ...);
```

整段被作者注释掉了；`MTGame.java` 里 tile 202 / 203 两把灵杖只做了 `setFlag` + 清格子，全文再没有第二处读取；第 26 层 (1~3 行, 4~6 列) 那 9 格 `t191~t199` 拼出来的 3×3 大魔王，因为 tile 分支里没有 `191~199`，走到跟前只是一块挡路的装饰。

所以这段是这次自己设计的，只加了三步、不引入新系统：

1. **结界**：`case 198` 撞上魔王中间格时，先查 `hasFireStaff && hasHeartStaff`。不齐就一句提示「结界把你弹了回去 —— 少了灵杖，靠不近它」，不扣血、不清格子、也不开战。
2. **最终战**：两把灵杖齐了，把 `MonsterData` 里 `tile 198` 的占位数值 `99999 / 9999 / 5000`（跟 188 血影一样属于"打不动"的死数据）换成削弱后的真身 `15000 / 1100 / 700 / 400 金币 / 400 经验`，走正常战斗流程 —— 包括「打不过」那一页拦截，打不动照样不让进。
3. **收尾**：打赢清掉 3×3 九格 → 战斗页放完接两段对话（魔龙临终 4 句、公主道谢 3 句，各带自己的名字和头像）→ 弹结算页（通关用时 + 等级/生命/攻防/金币/经验 + 到达层数）。

结算页两个去处：`再玩一次`（就地重置：数值、地图、道具、计时、flag 全部还原，并抹掉存档）和 `留在这里`（关掉面板继续逛塔）。Mac 上也能用键盘：`回车` = 再玩一次，`空格 / Esc` = 留在这里。

代码位置：

| 文件 | 作用 |
| --- | --- |
| `Data/EndingTable.swift` | 手写台词 + 魔龙真身/封印两套数值（脚本生成的表不碰，避免被 `tools/*.py` 覆盖） |
| `Engine/EndingFlow.swift` | `challengeDragon`（结界判定 + 最终战）、`clearDragonBody`（清 3×3） |
| `Engine/GameState.swift` | `Modal.ending`、`EndingRecord`、`pendingEnding`（等战斗页放完再进对话）、`finishGame`、`restart` |
| `Scene/EndingPanel.swift` | 结算页版式（沿用深底 + 橙边，底部两个按钮用命中矩形，和商店面板同一套做法） |

顺带把对话面板做成可换说话人：`startDialogue(lines, speaker:portrait:)`，仙子 / 魔龙 / 公主 各用自己的名字和头像，不再是所有人一律"仙子"。

![塔顶结界](docs/12-塔顶结界.png)
![最终战](docs/13-最终战.png)
![结局对话](docs/14-结局对话.png)
![通关结算](docs/15-通关结算.png)

调试参数：`-autoplay -boss`（站塔顶看结界）、`-autoplay -ending`（给灵杖 + 够打的数值，直接开最终战）、`-autoplay -clear`（跳过战斗直接看结算页）。

---

## 六点六、通关后按实机反馈补的五条

用户实机打通一遍（97 分 34 秒、11 级、攻 3248 防 3482、第 26 层）之后提了五个问题，逐条处理：

| 问题 | 原因 | 改法 |
| --- | --- | --- |
| 对话框文字顶出右边框 | 断行时用系统字体量宽度，系统字体比 `PingFangSC-Regular` 窄，量着塞得下、渲染就溢出 | 抽 `Support/TextFit.swift`：用同一款 PingFang 量宽度，字号从 25 逐级降到 17，按"行数 × 字号 × 1.28 ≤ 可用高度"挑一个能塞下的；盒子从 860×320 抬到 880×380 |
| 21 层之后回不去，楼层跳跃却还能用 | 21 层可达范围内没有下行楼梯（22 层能下来、21 层下不去），罗盘成了唯一例外 | `openJump()` / `jump(to:)` 都加 `floor < 21` 闸门，点跳跃给一句「风之罗盘在第 21 层之后失效了」，HUD 上的「楼层跳跃 J」在 21 层起直接隐藏；走上 21 层时补一句单程提示 |
| 22～25 层打怪攒的金币和经验没处花 | 21 层往上没有商店，塔顶金币能攒到 3000+、经验 2600 | 不做地图塞 NPC，直接把「塔顶商人」做成 HUD 按钮（`商人 B`，21 层起显示、随时可开）：100 金换 20 攻/防、95 经验换 17 攻/防，与 11 层、13 层同价，不引入新数值 |
| 第 0 层仙子交完十字架还在，能重复对话 | 原版只 `setFlag("fairyBoost")`，格子留在原地 | 给完三分之一加成后 `clearTile` 让她散作光点消失，文案补一句"随后化作光点消失了" |
| 最终 boss 的怪物手册不显示 | `monstersOnCurrentFloor()` 只扫 tile 40…70，魔龙是特殊格 198 | 单独判断当前层有没有 198，有就补进手册：灵杖不全显示封印数值（99999/9999/5000），凑齐两把显示真身（15000/1100/700） |

顺带：`tools/audit.py` / `tools/count.py` 因为地图数据改成 `rawFloors + patches` 结构而失效，已改成读 `rawFloors`。测试从 77 条加到 94 条（新增的覆盖这五条 + 商店购买结算）。

## 六点七、手机端怎么走：点格子自动寻路 + 按住拖方向连续走

原来 iPhone 上挂了四个 `UISwipeGestureRecognizer`，**一次滑动只走一格**，一层楼要划上百次，实际没法玩。现在改成两套：

| 操作 | 行为 |
| --- | --- |
| **点远处的格子** | 自动寻路走过去。`Engine/Pathfinder.swift` 用 BFS 在 11×11 图上求最短路，逐格 0.09 秒（跟「速度 ×1/×2/×4」联动） |
| **按住拖动 / 甩一下** | 识别成一个 pan，按住某个方向不放就一格一格连续走，抬手即停；位移不足 12pt 不算拖动 |
| **点相邻格 / 方向键** | 还是原来的走一步，Mac 键盘完全没动 |

寻路的通行规则跟键盘一步一格完全一致，只走「站上去不会弹面板」的格子：

- **可穿过**：空地（0）、可通过护栏/砖墙（115/119/129）、所有可拾取道具（钥匙、宝石、药水、飞羽、十字架、圣水、剑盾、灵杖、金块等）——路过顺手捡，不打断
- **停在它前一格**：墙、门、楼梯、商店、NPC、怪物、传送阵、Boss。想交互就再点同一个格子，那时它已经变成相邻格，按一步走处理

几个实现上的坑，顺手处理了：

- 寻路不逐格落盘（`move()` 每步都会 `persist()`，走 20 步写 20 次太浪费），整段走完或被打断时写一次；`persist` 本身还有 1 秒节流
- 脚步音效隔一步响一次，否则走十格像打字机
- 任何点击 / 按键 / 滑动都会立刻打断寻路，随时能接管
- pan 设了 `cancelsTouchesInView = false`，否则 touchesBegan 被吞，HUD 按钮和对话推进就点不动了；从按钮上起手的拖动直接忽略，不会误走位

测试从 94 条加到 108 条（新增 14 条覆盖寻路：直走廊步数、绕墙不踩墙、怪物格只走到旁边、道具格可穿过、封死返回空路径）。

## 七、还没做的

| 项 | 说明 |
| --- | --- |
| 战斗页质感 | 属性卡是纯色块 + 橙描边，跟底图的噪点石墙还没完全融到一起 |
| 攻击帧 | 原版就没有攻击帧图，现在是位移 + 闪红模拟；要真逐帧得自己画或找素材 |
| 音乐层次 | 只有一首 BGM 无限循环，没有按楼层/战斗切曲，也没有淡入淡出 |
| 多语言 / 适配 | 锁横屏、固定 1296×936 设计分辨率，没做 iPad 和多尺寸适配 |
| 结局演出 | 现在是"清图 → 两段对话 → 结算页"，没有专门的龙倒下动画，也没有通关记录榜 |
| 整局平衡 | 逻辑断言与楼层结构都过了，但还没有一次从第 0 层真打到第 26 层。`tools/mtbot` 的贪心 bot「见怪就打」，第 3 层就把血烧光（策略问题，不等于不可通关）——数值能不能撑住，得靠人肉完整打一遍 |

---

## 八、构建与运行

仓库已在本地 `git init`，首个提交打进 214 个文件（源码 + 资源 + docs 截图）。`.gitignore` 排除了 `build*/`、`DerivedData/`、`xcuserdata/` 和对照用的 `素材源/`（第三方 Java 源码，本地参考，不入库）。

```bash
# 构建
xcodebuild -project MagicTower112.xcodeproj -scheme MagicTower112 \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -configuration Debug -derivedDataPath build build CODE_SIGNING_ALLOWED=NO

# 装进模拟器并启动
xcrun simctl install <UDID> build/Build/Products/Debug-iphonesimulator/MagicTower112.app
xcrun simctl launch <UDID> com.local.magictower112
```

真机运行需要自己改 `DEVELOPMENT_TEAM` 和 Bundle ID；工程锁定横屏，最低 iOS 16。

调试用启动参数（仅 DEBUG 生效，用来在无 GUI 的模拟器里截图）：

| 参数 | 效果 |
| --- | --- |
| `-autoplay` | 启动就撞仙子，停在对话面板 |
| `-autoplay -finish` | 连对话和上楼一起跑完 |
| `-autoplay -shop` | 传送到第 3 层，直接开商店面板 |
| `-autoplay -forecast` | 第 1 层开怪物手册 |
| `-autoplay -jump` | 第 12 层开楼层跳跃 |
| `-autoplay -battle` | 摆一页绿头怪战斗（会逐回合演） |
| `-autoplay -warn` | 攻击压到 1，摆一页「打不过」 |
| `-autoplay -boss` | 站到第 26 层塔顶，看 3×3 大魔王与灵杖结界 |
| `-autoplay -ending` | 给两把灵杖 + 够打的数值，直接开最终战 |
| `-autoplay -clear` | 跳过战斗，直接摆通关结算页 |

> 截图要等首帧，`sleep 3` 之后再 `simctl io screenshot`，否则会拍到纯黑。

### 跑测试

72 项逻辑断言在 `MagicTower112Tests/LogicChecksTests.swift`，`@testable import MagicTower112` 直接调真代码，不是副本：

```bash
xcodebuild test -project MagicTower112.xcodeproj -scheme MagicTower112Mac \
  -destination 'platform=macOS' -derivedDataPath build_test
```

一条用例 `testAllLogicChecks` 里串了 72 条 `check(条件, 说明)`，每条都会打印 ✅/❌，最后汇总成一条断言——哪条挂了，日志里一眼能看到（Xcode 里点开这条用例的 output 也是同样内容）。

覆盖：仙子 18 句、商店数值与没钱拒买、12 层卖钥匙、15 层经验/金币兑换、小偷清石块、楼层跳跃、存档往返、打不过拦截 15 项、塔顶结局 30 项（结界 / 单灵杖 / 打不穿 / 清 3×3 / 结局对话 / 结算 / 重开 / 公主台词）。

> 测试 bundle 是 **macOS 单元测试，宿主是 `MagicTower112Mac.app`**（`TEST_HOST` + `BUNDLE_LOADER`），所以要跑在 `MagicTower112Mac` scheme 上；iOS scheme 没挂测试。工程里两个 app target 的 `PRODUCT_MODULE_NAME` 都设成 `MagicTower112`，测试才能用同一个模块名 import。跑测试时会短暂拉起 Mac 窗口，跑完自己退出。

---

## 九、想继续往下做的话，从这里入手

- **换成真实的 SPM 结构**：现在是一个同步文件夹打天下，练手的话可以拆成 `Core`（纯逻辑，无 SpriteKit）/ `Scene` / `UI` 三个 local package，把 `Engine` 那层彻底和渲染解耦。
- **把逻辑层彻底抽出来**：断言已经进了 XCTest，但测试还是靠 `TEST_HOST` 挂在 Mac app 上；下一步可以把 `Engine`/`Models`/`Data` 拆成不依赖 SpriteKit 的 local package，测试就不必拉起窗口，还能顺便把 `GameState` 的存档换成 `Codable` 协议注入。
- **战斗动画上真帧**：`TextureStore` 已经支持 `tile(_:frame:)` 双帧，攻击图可以按 `t<id>_a1/_a2` 命名塞进 `Resources`，动画那段换 texture 就行。
- **手感**：现在是点一格走一格，可以加长按连走、走路缓动（`SKAction.move(to:duration:0.08)`）——注意别让动画跟逻辑位置打架。
- **Metal / SpriteKit 进阶**：底图那层石墙噪点很适合写个 `SKShader` 做动态光照，或者干脆用 Metal 重画一遍地图渲染层，跟这个工程并行练。
