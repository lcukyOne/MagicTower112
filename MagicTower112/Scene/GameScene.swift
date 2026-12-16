//
//  GameScene.swift
//  对应原版 com.mymt.MTGame.paintComponent() + Main.java 的键盘处理
//
//  设计分辨率直接用 1296×936 —— 等于 GameBg.png 的原始尺寸，
//  也等于 72×18 与 72×13，所以原版 Java 里所有写死的坐标都能 1:1 搬过来。
//

import SpriteKit

/// 全局播放速度：战斗演出、地图帧动画、连续走路的间隔都跟着它走
enum GameSpeed {
    private static let key = "MagicTower112.speed.v1"

    static var multiplier: Double = {
        let v = UserDefaults.standard.double(forKey: key)
        return v <= 0 ? 1 : v
    }()

    static func cycle() {
        multiplier = multiplier >= 4 ? 1 : (multiplier < 2 ? 2 : 4)
        UserDefaults.standard.set(multiplier, forKey: key)
    }

    static func scale(_ t: TimeInterval) -> TimeInterval { t / multiplier }

    static var title: String { "速度 ×\(Int(multiplier))" }
}
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

final class GameScene: SKScene {

    // MARK: - 常量（与原版对齐）

    private let tileSize = MapData.tileSize          // 72
    private let mapOffsetX = MapData.tileSize * 6    // 432
    private let mapOffsetY = MapData.tileSize        // 72（从屏幕顶部量）
    private let sceneHeight = MapData.designSize.height

    // MARK: - 状态

    let state: GameState
    private var tileNodes: [[SKSpriteNode]] = []
    private var playerNode = SKSpriteNode()
    private var labels: [String: SKLabelNode] = [:]
    private var timeLabel = SKLabelNode()
    private var toastLabel = SKLabelNode()

    private var frameIndex = 1
    private var lastTileIDs: [Int] = []
    private var lastTilesFrame = 0
    private var frameAccumulator: TimeInterval = 0
    private var lastUpdate: TimeInterval = 0
    private var toastGeneration = 0

#if !canImport(UIKit)
    private var keyMonitorToken: Any?
    private var mouseMonitor: Any?
#endif

    // MARK: - 模态面板（商店 / 跳跃 / 怪物手册 / 战斗页）

    private let modalLayer = SKNode()
    private var shopPanel: ListPanel?
    private var jumpPanel: ListPanel?
    private var endingPanel: EndingPanel?
    private var battleNode: BattlePanel?
    private let toolLayer = SKNode()
    private var toolForecast: SKNode?
    private var toolJump: SKNode?
    private var toolShop: SKNode?
    #if os(macOS)
    #endif
    private var toolRestart: SKNode?
    private var toolSpeed: SKNode?
    private var toolSpeedLabel: SKLabelNode?
    private var restartArmedUntil: TimeInterval = 0

    /// 键盘按住 / 手指按住拖动的补步节流（两个平台共用）
    private var lastStepAt: TimeInterval = 0

    // MARK: - 自动寻路（两端共用）

    private var pathQueue: [Direction] = []   // 点远处一格后待走的格子序列
    private var pathStepClock: TimeInterval = 0
    private var pathStepsWalked = 0

#if !canImport(UIKit)
    /// 按住方向键连续走：记下按住的键，update 里按固定间隔补步
    private var heldDirections: [UInt16] = []
    private var keyUpMonitor: Any?
#else
    /// 手指按住某个方向不放时连续走；从按钮上起手的拖动不算走位
    private var panDirection: Direction?
    private var panIgnored = false
#endif

    // MARK: - 对话面板

    private let dialogueBox = SKNode()
    private let dialogueText = SKLabelNode()
    private let dialogueName = SKLabelNode()
    private let dialoguePortrait = SKSpriteNode()

    // MARK: - Init

    init(state: GameState) {
        self.state = state
        super.init(size: MapData.designSize)
        scaleMode = .aspectFit
        backgroundColor = .black
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    // MARK: - 建场景

    override func didMove(to view: SKView) {
        buildBackground()
        buildTiles()
        buildPlayer()
        buildHUD()
        buildDialogueBox()
        buildModalLayer()
        buildToolButtons()
        Sfx.shared.startMusic()          // BGM 进来就loop，切后台由 scenePhase 暂停
#if canImport(UIKit)
        buildGestures(on: view)
#else
        isUserInteractionEnabled = true
#endif
        refreshAll()
#if DEBUG
        runAutoPlayScriptIfNeeded()
#endif
#if !canImport(UIKit)
        installKeyMonitor()
#endif
    }

#if !canImport(UIKit)
    /// SKView 在 macOS 上默认不是 first responder，直接在窗口层挂本地监听最省事。
    private func installKeyMonitor() {
        guard keyMonitorToken == nil else { return }
        // SwiftUI 的 SpriteView 不会把点击转给场景，这里自己转坐标
        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            guard let self, let view = self.view, event.window === view.window else { return event }
            let inView = view.convert(event.locationInWindow, from: nil)
            // 只接管落在游戏画面里的点击。标题栏上的点击必须原样返回给系统，
            // 否则窗口 sendEvent 收不到，红黄绿三键就点不动。
            guard view.bounds.contains(inView) else { return event }
            self.handleTap(at: self.convertPoint(fromView: inView))
            return nil
        }
        keyMonitorToken = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handleHardwareKey(event) ? nil : event
        }
        keyUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyUp) { [weak self] event in
            self?.heldDirections.removeAll { $0 == event.keyCode }
            return event
        }
    }
#endif

    private func buildBackground() {
        guard let texture = TextureStore.named("bg_game") else { return }
        let bg = SKSpriteNode(texture: texture, size: MapData.designSize)
        bg.position = CGPoint(x: size.width / 2, y: size.height / 2)
        bg.zPosition = 0
        addChild(bg)
    }

    private func buildTiles() {
        tileNodes = (0..<MapData.rows).map { row in
            (0..<MapData.columns).map { col in
                let node = SKSpriteNode()
                node.size = CGSize(width: tileSize, height: tileSize)
                node.position = centerOf(col: col, row: row)
                node.zPosition = 1
                addChild(node)
                return node
            }
        }
    }

    private func buildPlayer() {
        playerNode.size = CGSize(width: tileSize, height: tileSize)
        playerNode.zPosition = 5
        addChild(playerNode)
    }

    // MARK: - HUD

    private func buildHUD() {
        // 原版 paintComponent 里的坐标（左上角原点，y 向下）
        makeLabel("level", size: 30, javaX: 230, javaY: 150)
        makeLabel("hp", size: 30, javaX: 220, javaY: 215)
        makeLabel("atk", size: 30, javaX: 220, javaY: 270)
        makeLabel("def", size: 30, javaX: 220, javaY: 325)
        makeLabel("money", size: 30, javaX: 220, javaY: 385)
        makeLabel("exp", size: 30, javaX: 220, javaY: 440)
        makeLabel("yKey", size: 30, javaX: 240, javaY: 530)
        makeLabel("bKey", size: 30, javaX: 240, javaY: 605)
        makeLabel("rKey", size: 30, javaX: 240, javaY: 680)
        makeLabel("floor", size: 30, javaX: 200, javaY: 750)

        timeLabel = makeLabel("time", size: 25, javaX: 80, javaY: 855)

        toastLabel.fontName = "PingFangSC-Semibold"
        toastLabel.fontSize = 26
        toastLabel.fontColor = .white
        toastLabel.horizontalAlignmentMode = .center
        toastLabel.verticalAlignmentMode = .center
        toastLabel.position = CGPoint(x: mapOffsetX + tileSize * 5.5, y: 112)
        toastLabel.zPosition = 20
        toastLabel.alpha = 0
        addChild(toastLabel)
    }

    @discardableResult
    private func makeLabel(_ key: String, size fontSize: CGFloat, javaX: CGFloat, javaY: CGFloat) -> SKLabelNode {
        let node = SKLabelNode(fontNamed: "Arial")
        node.fontSize = fontSize
        node.fontColor = .white
        node.horizontalAlignmentMode = .left
        node.verticalAlignmentMode = .center
        // Java drawString 是基线对齐；换算成中心对齐再翻转 y 轴
        node.position = CGPoint(x: javaX, y: sceneHeight - javaY + fontSize * 0.35)
        node.zPosition = 10
        addChild(node)
        labels[key] = node
        return node
    }

    // MARK: - 对话面板

    private func buildDialogueBox() {
        let boxSize = CGSize(width: TextFit.boxWidth, height: TextFit.boxHeight)

        dialogueBox.position = CGPoint(x: mapOffsetX + tileSize * 5.5, y: 250)
        dialogueBox.zPosition = 30
        dialogueBox.isHidden = true
        addChild(dialogueBox)

        let panel = SKShapeNode(rectOf: boxSize, cornerRadius: 12)
        panel.fillColor = SKColor(white: 0.045, alpha: 1.0)
        panel.strokeColor = SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 1)
        panel.lineWidth = 4
        dialogueBox.addChild(panel)

        dialoguePortrait.size = CGSize(width: 92, height: 92)
        dialoguePortrait.texture = TextureStore.named("t24")
        dialoguePortrait.position = CGPoint(x: -boxSize.width / 2 + 64, y: boxSize.height / 2 - 62)
        dialogueBox.addChild(dialoguePortrait)

        dialogueName.fontName = "PingFangSC-Semibold"
        dialogueName.fontSize = 24
        dialogueName.fontColor = SKColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)
        dialogueName.horizontalAlignmentMode = .left
        dialogueName.verticalAlignmentMode = .center
        dialogueName.position = CGPoint(x: -boxSize.width / 2 + 124, y: boxSize.height / 2 - 34)
        dialogueBox.addChild(dialogueName)

        dialogueText.fontName = "PingFangSC-Regular"
        dialogueText.fontSize = 25
        dialogueText.fontColor = .white
        dialogueText.numberOfLines = 0
        dialogueText.horizontalAlignmentMode = .left
        dialogueText.verticalAlignmentMode = .top
        dialogueText.position = CGPoint(x: -boxSize.width / 2 + 124, y: boxSize.height / 2 - 76)
        dialogueBox.addChild(dialogueText)

        let hint = SKLabelNode(fontNamed: "PingFangSC-Regular")
        hint.text = "轻点继续 ▸"
        hint.fontSize = 20
        hint.fontColor = SKColor(white: 0.75, alpha: 1)
        hint.horizontalAlignmentMode = .right
        hint.verticalAlignmentMode = .bottom
        hint.position = CGPoint(x: boxSize.width / 2 - 28, y: -boxSize.height / 2 + 18)
        hint.run(.repeatForever(.sequence([
            .fadeAlpha(to: 0.35, duration: 0.7),
            .fadeAlpha(to: 1.0, duration: 0.7),
        ])))
        dialogueBox.addChild(hint)
    }

    private func refreshDialogue() {
        guard state.isDialogueActive, let line = state.currentDialogueLine else {
            dialogueBox.isHidden = true
            dialogueText.text = ""
            return
        }
        dialogueBox.isHidden = false
        dialogueName.text = state.dialogueSpeakerName
        dialoguePortrait.texture = TextureStore.named("t\(state.dialogueSpeakerTile)")
        // 换行 + 字号自适应交给 TextFit（用 PingFang 真实字体量宽度，长台词自动缩字号）
        let fitted = TextFit.fit(line)
        dialogueText.fontSize = fitted.size
        dialogueText.text = fitted.text
    }

    // MARK: - 坐标换算

    /// 原版：格子 (col,row) 画在 (72*col+432, 72*row+72)，尺寸 72×72（左上角原点）
    private func centerOf(col: Int, row: Int) -> CGPoint {
        let x = mapOffsetX + tileSize * (CGFloat(col) + 0.5)
        let topY = mapOffsetY + tileSize * (CGFloat(row) + 0.5)
        return CGPoint(x: x, y: sceneHeight - topY)
    }

    /// 点击位置落在哪一格；不在 11×11 地图范围内返回 nil
    private func cell(at point: CGPoint) -> (col: Int, row: Int)? {
        let col = Int(((point.x - mapOffsetX) / tileSize).rounded(.down))
        let row = Int(((sceneHeight - point.y - mapOffsetY) / tileSize).rounded(.down))
        guard (0..<MapData.columns).contains(col), (0..<MapData.rows).contains(row) else { return nil }
        return (col, row)
    }

    // MARK: - 自动寻路

    private func startPath(toCol col: Int, row: Int) {
        let directions = state.pathDirections(toCol: col, row: row)
        guard !directions.isEmpty else { return }
        pathQueue = directions
        pathStepClock = 0
        pathStepsWalked = 0
    }

    /// 走寻路的一格：不逐格落盘、脚步隔一步响一次，免得走十格像打字机
    private func walkAlongPath(_ direction: Direction) {
        guard !state.isInteracting else { stopPath(); return }
        let before = state.player
        state.step(direction)
        let moved = state.player.col != before.col || state.player.row != before.row
        pathStepsWalked += 1
        if moved, pathStepsWalked % 2 == 1 { Sfx.shared.play("sfx_step") }
        refreshAll()
        // 撞墙（理论上不该发生）、走上触发格、走到终点都停
        if !moved || state.isInteracting || pathQueue.isEmpty { stopPath() }
    }

    private func stopPath() {
        guard !pathQueue.isEmpty else { return }
        pathQueue.removeAll()
        pathStepClock = 0
        state.persist()
    }

    /// 点击位置落在与玩家正交相邻的格子上时，返回走向那一格的方向
    private func adjacentDirection(at point: CGPoint) -> Direction? {
        guard let cell = cell(at: point) else { return nil }
        let col = cell.col
        let row = cell.row

        let dc = col - state.player.col
        let dr = row - state.player.row
        switch (dc, dr) {
        case (0, -1): return .up
        case (0, 1):  return .down
        case (-1, 0): return .left
        case (1, 0):  return .right
        default:      return nil
        }
    }

    // MARK: - 刷新

    func refreshAll() {
        refreshTiles()
        refreshPlayer()
        refreshHUD()
        refreshDialogue()
        refreshModal()
        refreshBattle()
        refreshToolButtons()
        if let toast = state.consumeToast() { showToast(toast) }
    }

    /// 只在格子的 tile 真的变了才换贴图。
    /// 原来每走一步都给 121 个节点重设一次 texture，Debug 下会肉眼可见地拖。
    /// 换层、以及每 0.5s 的 map0/map1 帧切换仍走整层刷新。
    private func refreshTiles() {
        let n = MapData.rows * MapData.columns
        if lastTileIDs.count != n || lastTilesFrame != frameIndex {
            var ids = [Int](repeating: -1, count: n)
            for row in 0..<MapData.rows {
                for col in 0..<MapData.columns {
                    let id = state.tile(col: col, row: row)
                    ids[row * MapData.columns + col] = id
                    tileNodes[row][col].texture = TextureStore.tile(id, frame: frameIndex)
                }
            }
            lastTileIDs = ids
            lastTilesFrame = frameIndex
            return
        }
        for row in 0..<MapData.rows {
            for col in 0..<MapData.columns {
                let i = row * MapData.columns + col
                let id = state.tile(col: col, row: row)
                if lastTileIDs[i] != id {
                    lastTileIDs[i] = id
                    tileNodes[row][col].texture = TextureStore.tile(id, frame: frameIndex)
                }
            }
        }
    }

    private func refreshPlayer() {
        playerNode.texture = TextureStore.named(state.player.toward.textureName)
        playerNode.position = centerOf(col: state.player.col, row: state.player.row)
    }

    private func refreshHUD() {
        let p = state.player
        setLabel("level", "\(p.level)")
        setLabel("hp", "\(p.hp)")
        setLabel("atk", "\(p.atk)")
        setLabel("def", "\(p.def)")
        setLabel("money", "\(p.money)")
        setLabel("exp", "\(p.exp)")
        setLabel("yKey", "\(p.yKey)")
        setLabel("bKey", "\(p.bKey)")
        setLabel("rKey", "\(p.rKey)")
        setLabel("floor", "\(state.floor)")

        let total = Int(state.elapsed)
        setText(timeLabel, "游戏时间：\(total / 60) 分 \(total % 60) 秒")
    }

    /// 文本没变就别重设，省掉一次 SKLabelNode 重新排版
    private func setLabel(_ key: String, _ text: String) {
        if let node = labels[key] { setText(node, text) }
    }

    private func setText(_ node: SKLabelNode, _ text: String) {
        if node.text != text { node.text = text }
    }

    private func showToast(_ text: String) {
        toastGeneration += 1
        let generation = toastGeneration
        toastLabel.removeAllActions()
        toastLabel.text = text
        toastLabel.alpha = 1
        toastLabel.run(.sequence([
            .wait(forDuration: 2.2),
            .fadeOut(withDuration: 0.4),
        ])) { [weak self] in
            // 期间又弹了新消息就别管
            guard let self, self.toastGeneration == generation else { return }
            self.toastLabel.text = ""
        }
    }

    // MARK: - 每帧

    override func update(_ currentTime: TimeInterval) {
        if lastUpdate == 0 { lastUpdate = currentTime }
        let dt = currentTime - lastUpdate
        lastUpdate = currentTime

        state.tick(dt)
#if !canImport(UIKit)
        if let code = heldDirections.last,
           CACurrentMediaTime() - lastStepAt >= GameSpeed.scale(0.10) {
            switch code {
            case 126, 13: move(.up)
            case 125, 1:  move(.down)
            case 123, 0:  move(.left)
            case 124, 2:  move(.right)
            default: break
            }
            lastStepAt = CACurrentMediaTime()
        }
#else
        // 手机上按住某个方向不放就一格一格连续走，抬手即停
        if let dir = panDirection,
           CACurrentMediaTime() - lastStepAt >= GameSpeed.scale(0.10) {
            move(dir)
            lastStepAt = CACurrentMediaTime()
        }
#endif

        // 点远处格子后的自动寻路，步频跟速度档位走
        if !pathQueue.isEmpty {
            pathStepClock += dt
            if pathStepClock >= GameSpeed.scale(0.09) {
                pathStepClock = 0
                walkAlongPath(pathQueue.removeFirst())
            }
        }

        // 原版：每 0.5s 在 map0 / map1 两套贴图之间整体切换，做出火海、水面的流动感
        frameAccumulator += dt
        let framePeriod = GameSpeed.scale(0.5)
        if frameAccumulator >= framePeriod {
            frameAccumulator -= framePeriod
            frameIndex = frameIndex == 1 ? 2 : 1
            refreshTiles()
        }
        refreshHUD()
    }

    // MARK: - 输入

#if canImport(UIKit)
    private func buildGestures(on view: SKView) {
        // 原来挂了四个 UISwipeGestureRecognizer，一次滑动只走一格，走一层楼要划上百次。
        // 换成一个 pan：滑动/按住某个方向就一格一格连续走，抬手即停；轻点仍然走一步或自动寻路。
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.cancelsTouchesInView = false   // 别把点击吞了，按钮和对话推进还要靠 touchesBegan
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)
        isUserInteractionEnabled = true
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        switch recognizer.state {
        case .began:
            // 从 HUD 按钮上起手的拖动不算走位（手势坐标是视图坐标，先换成场景坐标）
            let viewPoint = recognizer.location(in: recognizer.view)
            let point = convertPoint(fromView: viewPoint)
            panIgnored = nodes(at: point).contains { ($0.name ?? "").hasPrefix("btn_") }
            panDirection = nil
            if !panIgnored { stopPath() }
        case .changed:
            guard !panIgnored else { return }
            let offset = recognizer.translation(in: recognizer.view)
            guard max(abs(offset.x), abs(offset.y)) >= 12 else { return }
            panDirection = abs(offset.x) > abs(offset.y)
                ? (offset.x > 0 ? .right : .left)
                : (offset.y > 0 ? .down : .up)
        default:
            panDirection = nil
            panIgnored = false
        }
    }

#endif

    /// 点击推进对话（也供调试脚本调用）
    func advanceDialogue() {
        guard state.isDialogueActive else { return }
        Sfx.shared.play("sfx_page")
        state.advanceDialogue()
        refreshAll()
        if !state.isDialogueActive { state.persist() }
    }

    /// 供 SwiftUI / 调试按钮调用
    func move(_ direction: Direction) {
        stopPath()
        guard !state.isInteracting else { return }
        let before = state.player
        state.step(direction)
        // 只有真的挪了位置才响脚步，撞墙不响
        if state.player.col != before.col || state.player.row != before.row {
            Sfx.shared.play("sfx_step")
        }
        refreshAll()
        state.persist()
    }

    // MARK: - 模态面板

    private func buildModalLayer() {
        modalLayer.zPosition = 40
        addChild(modalLayer)
    }

    /// 面板每次刷新都重建：买卖之后数值要立刻反映在面板上
    private func refreshModal() {
        modalLayer.removeAllChildren()
        shopPanel = nil
        jumpPanel = nil
        endingPanel = nil

        let center = CGPoint(x: mapOffsetX + tileSize * 5.5, y: 468)

        switch state.modal {
        case .none:
            return

        case .shop(let shop):
            var rows = shop.items.map { $0.title }
            rows.append("离开商店")
            var enabled = shop.items.map { $0.affordable(state.player) }
            enabled.append(true)
            let panel = ListPanel(title: shop.title, rows: rows, enabled: enabled,
                                  size: CGSize(width: 780, height: 520),
                                  iconTexture: TextureStore.named("t\(shop.iconTile)"),
                                  footnote: "金币 \(state.player.money)   经验 \(state.player.exp)   轻点选项购买")
            panel.position = center
            modalLayer.addChild(panel)
            panel.activate()
            shopPanel = panel

        case .jump:
            let top = min(20, state.maxFloor)
            let rows = (0...top).map { "第 \($0) 层" }
            let panel = ListPanel(title: "风之罗盘 · 楼层跳跃", rows: rows,
                                  columns: 3, size: CGSize(width: 780, height: 560),
                                  iconTexture: TextureStore.named("t35"),
                                  footnote: "只去过 \(state.maxFloor) 层，轻点前往")
            panel.position = center
            modalLayer.addChild(panel)
            panel.activate()
            jumpPanel = panel

        case .forecast:
            let panel = ForecastPanel(monsters: state.monstersOnCurrentFloor(),
                                      player: state.player,
                                      size: CGSize(width: 780, height: 560))
            panel.position = center
            modalLayer.addChild(panel)

        case .warning(let warning):
            let panel = BattlePanel(style: .cannotBeat(warning),
                                    size: CGSize(width: 880, height: 383))
            panel.position = CGPoint(x: mapOffsetX + tileSize * 5.5, y: 468)
            modalLayer.addChild(panel)

        case .ending:
            guard let record = state.ending else { return }
            let panel = EndingPanel(record: record)
            panel.position = center
            modalLayer.addChild(panel)
            panel.activate()
            endingPanel = panel
        }
    }

    /// 战斗页：放完自己消失
    private func refreshBattle() {
        guard let record = state.battle else {
            battleNode?.removeFromParent()
            battleNode = nil
            return
        }
        guard battleNode == nil else { return }

        let panel = BattlePanel(style: .result(record), size: CGSize(width: 880, height: 383))
        panel.position = CGPoint(x: mapOffsetX + tileSize * 5.5, y: 468)
        panel.zPosition = 45
        addChild(panel)
        battleNode = panel

        // 逐回合演完才收页（面板自己算时长，不写死）
        panel.onFinished = { [weak self, weak panel] in
            guard let self else { return }
            let finish = { [weak self] in
                guard let self else { return }
                self.battleNode = nil
                self.state.clearBattle()
                self.refreshAll()
            }
            guard let panel else { finish(); return }
            panel.run(.sequence([.fadeOut(withDuration: 0.22), .removeFromParent()])) {
                finish()
            }
        }
    }

    // MARK: - 底部工具按钮（圣光徽 / 风之罗盘）

    private func buildToolButtons() {
        toolLayer.zPosition = 25
        addChild(toolLayer)

        func makeButton(_ name: String, _ title: String, x: CGFloat, y: CGFloat = 38) -> SKNode {
            let node = SKNode()
            node.name = name
            node.position = CGPoint(x: x, y: y)
            node.zPosition = 25

            let background = SKShapeNode(rectOf: CGSize(width: 128, height: 50), cornerRadius: 10)
            background.fillColor = SKColor(white: 0.08, alpha: 0.9)
            background.strokeColor = SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 1)
            background.lineWidth = 2
            node.addChild(background)

            let label = SKLabelNode(fontNamed: "PingFangSC-Medium")
            label.text = title
            label.fontSize = 21
            label.fontColor = .white
            label.horizontalAlignmentMode = .center
            label.verticalAlignmentMode = .center
            node.addChild(label)

            node.isHidden = true
            toolLayer.addChild(node)
            return node
        }

        toolForecast = makeButton("btn_forecast", "怪物手册 F", x: 952)
        toolJump = makeButton("btn_jump", "楼层跳跃 J", x: 1096)
        toolShop = makeButton("btn_shop", "商人 B", x: 808)
        toolRestart = makeButton("btn_restart", "重新开始", x: 150, y: 26)
        toolSpeed = makeButton("btn_speed", GameSpeed.title, x: 300, y: 26)
        toolSpeedLabel = toolSpeed?.children.compactMap { $0 as? SKLabelNode }.first
    }

    private func refreshToolButtons() {
        toolForecast?.isHidden = !state.items.hasForecast
        toolJump?.isHidden = !state.items.hasJump || state.floor >= 21
        // 21 层之后没有商店可走，给一个随时能开的塔顶商人（钱和经验不白攒）
        toolShop?.isHidden = state.floor < 21
        toolRestart?.isHidden = false
        toolSpeed?.isHidden = false
        toolSpeedLabel?.text = GameSpeed.title
    }

    /// 21 层之后随时开塔顶商人；面板开着再按一次就关掉
    private func toggleShop() {
        guard state.floor >= 21 else { return }
        if case .shop = state.modal {
            state.closeModal()
        } else {
            state.openShop(Shops.rooftop)
        }
        refreshAll()
    }

    private func cycleSpeed() {
        GameSpeed.cycle()
        toolSpeedLabel?.text = GameSpeed.title
        showToast("战斗速度 ×\(Int(GameSpeed.multiplier))")
    }

    /// 重新开始要问一句，免得手滑把进度清了：先按一次「上膛」，4 秒内再确认才真的重来
#if !canImport(UIKit)
    /// 按下方向键：立刻走一步，同时记下来，按住就一直走
    private func stepFromKey(_ code: UInt16, _ direction: Direction) {
        if heldDirections.last != code { heldDirections.removeAll { $0 == code } }
        heldDirections.append(code)
        move(direction)
        lastStepAt = CACurrentMediaTime()
    }
#endif

    private func confirmRestart() {
        guard state.battle == nil else { return }
        let now = CACurrentMediaTime()
        if now < restartArmedUntil {
            restartArmedUntil = 0
            startOver()
            return
        }
        restartArmedUntil = now + 4
        showToast("再按一次 R（或再点一次按钮）确认重新开始")
    }

    private func startOver() {
        state.restart()
        refreshAll()
        state.persist(force: true)
    }

    private func toggleForecast() {
        guard state.battle == nil, !state.isDialogueActive else { return }
        if case .forecast = state.modal {
            state.closeModal()
            refreshAll()
            return
        }
        guard state.isModalNone, state.items.hasForecast else {
            showToast("还没拿到圣光徽，怪物手册打不开")
            return
        }
        state.openForecast()
        refreshAll()
    }

    private func toggleJump() {
        guard state.battle == nil, !state.isDialogueActive else { return }
        if case .jump = state.modal {
            state.closeModal()
            refreshAll()
            return
        }
        guard state.isModalNone, state.items.hasJump else {
            showToast("还没拿到楼层传送器")
            return
        }
        state.openJump()
        refreshAll()
    }

    // MARK: - 触摸

#if canImport(UIKit)
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let point = touches.first?.location(in: self) else { return }
        handleTap(at: point)
    }
#else
    override func keyDown(with event: NSEvent) {
        _ = handleHardwareKey(event)
    }

    /// Mac 上把原版的键盘手感还原回来：方向键 / WASD 走位，空格推进对话或关面板。
    /// 返回 true 表示这个按键被游戏吃掉了，窗口级监听器据此拦截事件。
    func handleHardwareKey(_ event: NSEvent) -> Bool {
        guard !event.modifierFlags.contains(.command) else { return false }
        // 系统自带的按键重复不要：连续走由 update 里的定时器负责，否则会走两倍速
        if event.isARepeat { return true }

        // 结局页：回车 = 再玩一次，空格 / Esc = 留在这里
        if case .ending = state.modal {
            switch event.keyCode {
            case 36, 76:
                state.restart()
                refreshAll()
                return true
            case 49, 53:
                state.closeModal()
                refreshAll()
                return true
            default:
                return false
            }
        }

        // 快捷键：F 怪物手册、J 楼层跳跃、R 重新开始、Esc 关面板
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "f": toggleForecast(); return true
        case "j": toggleJump();    return true
        case "b": toggleShop();    return true
        case "r": confirmRestart(); return true
        case "p": cycleSpeed();    return true
        default: break
        }

        switch event.keyCode {
        case 53:
            if case .ending = state.modal { return true }
            if !state.isModalNone {
                state.closeModal()
                refreshAll()
            }
            return true
        case 126: stepFromKey(126, .up);    return true
        case 125: stepFromKey(125, .down);  return true
        case 123: stepFromKey(123, .left);  return true
        case 124: stepFromKey(124, .right); return true
        case 49:
            if state.isDialogueActive {
                advanceDialogue()
            } else if !state.isModalNone {
                state.closeModal()
                refreshAll()
            }
            return true
        default:
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "w": stepFromKey(13, .up);    return true
            case "s": stepFromKey(1, .down);   return true
            case "a": stepFromKey(0, .left);   return true
            case "d": stepFromKey(2, .right);  return true
            default: return false
            }
        }
    }
#endif

    /// 点选逻辑两端共用（手机上是指尖，Mac 上是鼠标左键）
    private func handleTap(at point: CGPoint) {
        // 战斗页期间不接受任何输入，等它自己放完
        if state.battle != nil { return }
        // 任何点击都先打断正在进行的自动寻路
        stopPath()

        switch state.modal {
        case .shop(let shop):
            if let index = shopPanel?.index(at: point), index < shop.items.count {
                state.buy(index, in: shop)
            } else {
                state.closeModal()
            }
            refreshAll()
            state.persist()
            return

        case .jump:
            if let index = jumpPanel?.index(at: point), index <= min(20, state.maxFloor) {
                state.jump(to: index)
            } else {
                state.closeModal()
            }
            refreshAll()
            state.persist()
            return

        case .forecast:
            state.closeModal()
            refreshAll()
            return

        case .warning:
            state.closeModal()
            refreshAll()
            return

        case .ending:
            // 先读按钮，点面板以外的地方不关（结局页不该被误点掉）
            if let index = endingPanel?.buttonIndex(at: point) {
                if index == 0 {
                    state.restart()
                } else {
                    state.closeModal()
                }
                refreshAll()
            }
            return

        case .none:
            break
        }

        if state.isDialogueActive {
            advanceDialogue()
            return
        }

        // 点相邻格就走一步（Mac 上鼠标没有滑动手势，靠这个走位最顺手）
        if let dir = adjacentDirection(at: point) {
            move(dir)
            return
        }

        let name = nodes(at: point).compactMap(\.name).first { $0.hasPrefix("btn_") }
        if name == "btn_forecast" {
            state.openForecast()
            refreshAll()
        } else if name == "btn_shop" {
            toggleShop()
        } else if name == "btn_jump" {
            state.openJump()
            refreshAll()
        } else if name == "btn_restart" {
            confirmRestart()
        } else if name == "btn_speed" {
            cycleSpeed()
        }

        // 点地图上远处的格子：自动寻路走过去。
        // 相邻格上面已经按「走一步」处理了，这里只接远处；目标不可站人时停在它前一格。
        if let cell = cell(at: point) {
            startPath(toCol: cell.col, row: cell.row)
        }
    }
}
