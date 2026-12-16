//
//  GameState.swift
//  对应原版 com.mymt.MTGame 里的全局状态部分
//

import Foundation

/// 覆盖在场景上的模态面板（原版靠键盘开的面板，手机上都变成点击）
enum Modal {
    case none
    case shop(Shop)
    case jump
    case forecast
    /// 打不过：先拦下来，让玩家自己决定要不要去练级
    case warning(WarningRecord)
    /// 通关结算（原版没有，这里自己设计的一页）
    case ending
}

/// 通关结算页要展示的数据。原版注释里只留了「恭喜通关」和通关时间，
/// 这里把关键数值一起列出来，方便回看这一局走成什么样。
struct EndingRecord {
    let seconds: Double
    let floor: Int
    let player: Player

    var timeText: String {
        let total = Int(seconds)
        return "\(total / 60) 分, \(String(format: "%02d", total % 60)) 秒"
    }
}

/// 一场战斗给界面看的数据（原版 BattleUtil 的战斗页面）
struct BattleRecord {
    let monster: Monster
    let loss: Int
    let hits: Int
    let money: Int
    let exp: Int
    /// 开打之前的数值（战斗页要显示「战前」的生命/攻击/防御）
    let player: Player
}

/// 「打不过」页的数据。loss / hits 为 nil 表示攻击力打不穿对方防御，一个回合都打不动。
struct WarningRecord {
    let monster: Monster
    let loss: Int?
    let hits: Int?
    let player: Player

    /// 为什么打不过，给玩家一句人话
    var reason: String {
        if loss == nil {
            return "攻击 \(player.atk) 打不穿防御 \(monster.def)，一个回合都磨不动 —— 回上一层把攻击练上去再来"
        }
        if let loss {
            return "打完要掉 \(loss) 生命，你只剩 \(player.hp)，会直接倒下"
        }
        return "现在还打不过"
    }
}

final class GameState: ObservableObject {
    @Published private(set) var player = Player()
    @Published private(set) var floor = 0
    @Published private(set) var maxFloor = 0
    @Published private(set) var items = GameItems()
    @Published private(set) var elapsed: Double = 0
    /// 对话进行中
    @Published private(set) var isBusy = false
    /// 商店 / 跳跃 / 怪物手册 面板
    @Published private(set) var modal: Modal = .none
    /// 战斗页（放完就清）
    @Published private(set) var battle: BattleRecord?
    /// 通关结算（nil 表示这一局还没通）
    @Published private(set) var ending: EndingRecord?
    /// 打赢最终战后，要等战斗页放完再进结局对话
    var pendingEnding = false

    /// 地图是可变的：开门、吃药、杀怪都会把格子改成 0
    private(set) var map: [[[Int]]] = MapData.floors
    private var toastBuffer: String?

    // MARK: - 对话状态（对应原版 DialogUtil + DialoguesBean）

    @Published private(set) var dialogueLines: [String] = []
    @Published private(set) var dialogueIndex = 0
    var isDialogueActive: Bool { !dialogueLines.isEmpty }
    var currentDialogueLine: String? {
        dialogueLines.indices.contains(dialogueIndex) ? dialogueLines[dialogueIndex] : nil
    }
    private var dialogueCompletion: (() -> Void)?
    /// 当前这段对话是谁在说（决定对话框上的名字与头像）
    @Published private(set) var dialogueSpeakerName = "仙 子"
    @Published private(set) var dialogueSpeakerTile = 24

    /// 剧情开关：小偷讲过话没有、15 层的剑和盾换过没有……
    private(set) var flags: [String: Bool] = [:]

    // MARK: - 查询

    var isModalNone: Bool {
        if case .none = modal { return true }
        return false
    }

    var isInteracting: Bool { isBusy || isDialogueActive || battle != nil || !isModalNone }

    func tile(col: Int, row: Int) -> Int {
        guard map.indices.contains(floor) else { return 0 }
        let layer = map[floor]
        guard layer.indices.contains(row), layer[row].indices.contains(col) else { return 0 }
        return layer[row][col]
    }

    func consumeToast() -> String? {
        defer { toastBuffer = nil }
        return toastBuffer
    }

    func flag(_ key: String) -> Bool { flags[key] ?? false }
    func setFlag(_ key: String) { flags[key] = true }

    /// 当前楼层出现过的怪物（按 id 去重），对应原版 ForecastUtil 只扫 40…70
    func monstersOnCurrentFloor() -> [Monster] {
        var seen = Set<Int>()
        var result: [Monster] = []
        guard map.indices.contains(floor) else { return [] }
        for row in map[floor] {
            for id in row where (40...70).contains(id) && !seen.contains(id) {
                seen.insert(id)
                if let monster = Monster.byTile[id] { result.append(monster) }
            }
        }
        // 最终 boss 是特殊格子（198），不在 40…70 里，单独补进手册
        if map[floor].contains(where: { $0.contains(198) }) {
            result.append(bothStaffsReady ? Monster.dragonBody : Monster.dragonSealed)
        }
        return result.sorted { $0.tileID < $1.tileID }
    }

    // MARK: - 对外操作

    func tick(_ delta: Double) {
        elapsed += delta
    }

    func step(_ direction: Direction) {
        guard !isInteracting else { return }
        let nc = player.col + direction.delta.dCol
        let nr = player.row + direction.delta.dRow
        guard (0..<MapData.columns).contains(nc), (0..<MapData.rows).contains(nr) else { return }

        player.toward = direction
        handleTile(tile(col: nc, row: nr), col: nc, row: nr)
    }

    // MARK: - 内部修改入口（供 TileInteraction 使用）

    func message(_ text: String) {
        toastBuffer = text
    }

    func setBusy(_ busy: Bool) {
        isBusy = busy
    }

    func modifyPlayer(_ body: (inout Player) -> Void) {
        body(&player)
    }

    func modifyItems(_ body: (inout GameItems) -> Void) {
        body(&items)
    }

    /// 清空某格（拿到道具、杀掉怪物、开门之后都要清）
    func clearTile(col: Int, row: Int) {
        map[floor][row][col] = 0
    }

    /// 直接改写某格（仙子挪位这类特殊逻辑用）
    func setTile(_ id: Int, col: Int, row: Int) {
        map[floor][row][col] = id
    }

    /// 改写指定楼层的格子（小偷打通第 2 / 18 层这条路用）
    func setTile(_ id: Int, onLayer layer: Int, col: Int, row: Int) {
        guard map.indices.contains(layer),
              map[layer].indices.contains(row),
              map[layer][row].indices.contains(col) else { return }
        map[layer][row][col] = id
    }

    func movePlayer(toCol col: Int, toRow row: Int) {
        player.col = col
        player.row = row
    }

    func goUpstairs() {
        let target = floor + 1
        guard map.indices.contains(target) else { return }
        floor = target
        maxFloor = max(maxFloor, floor)
        land(at: MapData.initPos, layer: floor, fallbackFrom: MapData.finPos)
        if floor == 18 && !flag("thiefPath18") {
            message("公主的房间被隐藏地面封住 —— 第 4 层的小偷也许能帮你（需要星光神榔）。")
        }
        // 21 层往上是单程：再上一层就没有下楼的楼梯了，跳跃也一起失效
        if floor == 21 {
            message("第 21 层是最后一处能回头的地方 —— 再往上，罗盘和楼梯都回不去了。")
        }
        // 第 8 层入口是个只有一条出路的小房间：红蝙蝠（防御 90）挡着
        if floor == 8 {
            message("第 8 层只有一条出路：红蝙蝠防御 90 —— 攻不上去就先回第 7 层补属性。")
        }
    }

    func goDownstairs() {
        let target = floor - 1
        guard map.indices.contains(target) else { return }
        floor = target
        land(at: MapData.finPos, layer: floor, fallbackFrom: MapData.initPos)
    }

    /// 301…305 这类跨层传送门
    func teleport(toLayer target: Int, col: Int, row: Int) {
        guard map.indices.contains(target) else { return }
        floor = target
        maxFloor = max(maxFloor, floor)
        movePlayer(toCol: col, toRow: row)
    }

    /// 落点表只覆盖 0…23 层（原版后面几层只能靠传送门进），越界时退回到对面表再不行就留在原地。
    private func land(at table: [(col: Int, row: Int)],
                      layer: Int,
                      fallbackFrom other: [(col: Int, row: Int)]) {
        if table.indices.contains(layer) {
            movePlayer(toCol: table[layer].col, toRow: table[layer].row)
        } else if other.indices.contains(layer) {
            movePlayer(toCol: other[layer].col, toRow: other[layer].row)
        }
    }

    // MARK: - 对话

    func startDialogue(_ lines: [String], speaker: String = "仙 子", portrait: Int = 24,
                       completion: (() -> Void)? = nil) {
        guard !lines.isEmpty else { return }
        dialogueSpeakerName = speaker
        dialogueSpeakerTile = portrait
        dialogueLines = lines
        dialogueIndex = 0
        dialogueCompletion = completion
        setBusy(true)
    }

    /// 点击推进一句；最后一句之后再点则关闭并执行收尾
    func advanceDialogue() {
        guard isDialogueActive else { return }
        if dialogueIndex + 1 < dialogueLines.count {
            dialogueIndex += 1
        } else {
            let done = dialogueCompletion
            dialogueLines = []
            dialogueIndex = 0
            dialogueCompletion = nil
            setBusy(false)
            done?()
        }
    }

    /// 原版 DialoguesBean case 24 收尾：
    /// (row 8, col 5) 清空、仙子挪到 (row 8, col 4)、三色钥匙各 +1
    func completeFairyIntro() {
        setFlag("fairyIntro")
        setTile(0, col: 5, row: 8)
        setTile(24, col: 4, row: 8)
        modifyPlayer { player in
            player.yKey += 1
            player.bKey += 1
            player.rKey += 1
        }
    }

    // MARK: - 面板：商店 / 跳跃 / 怪物手册

    func openShop(_ shop: Shop) {
        modal = .shop(shop)
    }

    func openJump() {
        guard items.hasJump else { return }
        // 21 层之后是单向的：楼梯回不去，罗盘也不该例外
        guard floor < 21 else {
            message("风之罗盘在第 21 层之后失效了 —— 这一段只能往前。")
            return
        }
        modal = .jump
    }

    func openForecast() {
        guard items.hasForecast else { return }
        modal = .forecast
    }

    func closeModal() {
        modal = .none
    }

    /// 打不过的战前拦截（原版是直接弹一行字，这里升级成一页数值对比）
    func openWarning(_ record: WarningRecord) {
        modal = .warning(record)
    }

    /// 音效统一入口。逻辑层不依赖 SpriteKit，直接交给 Sfx 单例。
    func sound(_ name: String) {
        Sfx.shared.play(name)
    }

    /// 买一件，返回提示语（买不起也要给反馈）
    @discardableResult
    func buy(_ index: Int, in shop: Shop) -> String {
        var copy = player
        let text = shop.purchase(index, player: &copy)
        if copy != player { player = copy }
        message(text)
        return text
    }

    /// 风之罗盘跳层：原版 JumpUtil 跳到目标层后落在 initPos
    func jump(to target: Int) {
        guard map.indices.contains(target), floor < 21, target <= 20 else { return }
        floor = target
        maxFloor = max(maxFloor, floor)
        if MapData.initPos.indices.contains(target) {
            movePlayer(toCol: MapData.initPos[target].col, toRow: MapData.initPos[target].row)
        }
        modal = .none
    }

    func startBattle(_ record: BattleRecord) {
        battle = record
    }

    func clearBattle() {
        battle = nil
        // 最终战的收尾：战斗页放完之后再走结局对话，避免两层面板打架
        if pendingEnding {
            pendingEnding = false
            // 魔王临终一段、公主道谢一段，各自有自己的名字和头像
            startDialogue(EndingTable.dragonDeath, speaker: "魔 龙", portrait: 198) { [weak self] in
                guard let self else { return }
                self.startDialogue(EndingTable.princessThankYou, speaker: "公 主", portrait: 28) {
                    self.finishGame()
                }
            }
        }
    }

    /// 是否已经通关（存档里靠 flag 记住，不需要改存档结构）
    var isCleared: Bool { flag("dragonSlain") }

    /// 结局：记一条结算、标通关、落盘
    func finishGame() {
        setFlag("dragonSlain")
        ending = EndingRecord(seconds: elapsed, floor: floor, player: player)
        modal = .ending
        sound("sfx_win")
        persist(force: true)
    }

    /// 调试用：不管存档里是不是已经通关，都把结算页摆出来（截图/联调用）
    func debugShowEnding() {
        ending = EndingRecord(seconds: elapsed, floor: floor, player: player)
        modal = .ending
    }

    /// 通关页上的「再玩一次」：就地重置，不重建 GameState（场景还拿着它）
    func restart() {
        GameState.wipeSave()
        player = Player()
        floor = 0
        maxFloor = 0
        items = GameItems()
        elapsed = 0
        flags = [:]
        map = MapData.floors
        dialogueLines = []
        dialogueIndex = 0
        dialogueCompletion = nil
        battle = nil
        ending = nil
        pendingEnding = false
        isBusy = false
        modal = .none
        message("新的一局，从第 0 层开始")
    }

    // MARK: - 存档

    private struct SaveData: Codable {
        var floor: Int
        var maxFloor: Int
        var player: Player
        var items: GameItems
        var map: [[[Int]]]
        var elapsed: Double
        var flags: [String: Bool]
    }

    private static let saveKey = "MagicTower112.save.v1"
    private var lastPersist: Date = .distantPast

    /// 节流落盘：连续走路时不必每次都写
    func persist(force: Bool = false) {
        let now = Date()
        guard force || now.timeIntervalSince(lastPersist) > 1.0 else { return }
        lastPersist = now
        let data = SaveData(floor: floor, maxFloor: maxFloor, player: player,
                            items: items, map: map, elapsed: elapsed, flags: flags)
        guard let encoded = try? JSONEncoder().encode(data) else { return }
        UserDefaults.standard.set(encoded, forKey: Self.saveKey)
    }

    static func restore() -> GameState? {
        guard let data = UserDefaults.standard.data(forKey: saveKey),
              let save = try? JSONDecoder().decode(SaveData.self, from: data),
              save.map.count == MapData.floors.count else { return nil }
        let state = GameState()
        state.floor = save.floor
        state.maxFloor = save.maxFloor
        state.player = save.player
        state.items = save.items
        state.map = save.map
        state.elapsed = save.elapsed
        state.flags = save.flags
        return state
    }

    static func wipeSave() {
        UserDefaults.standard.removeObject(forKey: saveKey)
    }
}
