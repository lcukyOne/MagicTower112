//
//  Panels.swift
//  原版用键盘打开的三种面板（商店 ShopUtil / 跳跃 JumpUtil / 怪物手册 ForecastUtil），
//  在手机上一律改成点选。这三个面板共用同一套版式，所以抽了一个 ListPanel。
//

import SpriteKit

/// 竖向 / 多列的可点选列表面板
final class ListPanel: SKNode {
    private var sceneRects: [CGRect] = []
    private(set) var rowCount = 0

    init(title: String, rows: [String], enabled: [Bool] = [], columns: Int = 1,
         size: CGSize, iconTexture: SKTexture? = nil, footnote: String? = nil) {
        super.init()

        let panel = SKShapeNode(rectOf: size, cornerRadius: 10)
        panel.fillColor = SKColor(white: 0.05, alpha: 1.0)
        panel.strokeColor = SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 1)
        panel.lineWidth = 4
        addChild(panel)

        let titleLabel = SKLabelNode(fontNamed: "PingFangSC-Semibold")
        titleLabel.text = title
        titleLabel.fontSize = 30
        titleLabel.fontColor = SKColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)
        titleLabel.horizontalAlignmentMode = .left
        titleLabel.verticalAlignmentMode = .center
        var titleX = -size.width / 2 + 34
        if let icon = iconTexture {
            let iconNode = SKSpriteNode(texture: icon)
            iconNode.size = CGSize(width: 64, height: 64)
            iconNode.position = CGPoint(x: -size.width / 2 + 52, y: size.height / 2 - 52)
            addChild(iconNode)
            titleX = -size.width / 2 + 96
        }
        titleLabel.position = CGPoint(x: titleX, y: size.height / 2 - 42)
        addChild(titleLabel)

        rowCount = rows.count
        let top = size.height / 2 - 110
        let spacing: CGFloat = 62
        let rowsPerColumn = max(1, Int(ceil(Double(rows.count) / Double(max(1, columns)))))
        let columnWidth = (size.width - 60) / CGFloat(max(1, columns))

        for (index, text) in rows.enumerated() {
            let column = index / rowsPerColumn
            let line = index % rowsPerColumn
            let isOn = enabled.indices.contains(index) ? enabled[index] : true

            let label = SKLabelNode(fontNamed: "PingFangSC-Regular")
            label.text = "▶ " + text
            label.fontSize = 24
            label.fontColor = isOn
                ? .white
                : SKColor(white: 0.55, alpha: 1)
            label.horizontalAlignmentMode = .left
            label.verticalAlignmentMode = .center
            let x = -size.width / 2 + 34 + CGFloat(column) * columnWidth
            let y = top - CGFloat(line) * spacing
            label.position = CGPoint(x: x, y: y)
            addChild(label)

            let rect = CGRect(x: x - 12, y: y - spacing / 2,
                              width: columnWidth - 12, height: spacing)
            sceneRects.append(rect)
        }

        if let footnote {
            let note = SKLabelNode(fontNamed: "PingFangSC-Regular")
            note.text = footnote
            note.fontSize = 19
            note.fontColor = SKColor(white: 0.7, alpha: 1)
            note.horizontalAlignmentMode = .center
            note.verticalAlignmentMode = .bottom
            note.position = CGPoint(x: 0, y: -size.height / 2 + 20)
            addChild(note)
        }
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    /// 面板摆到场景里之后调用，把行矩形换算成场景坐标
    func activate() {
        sceneRects = sceneRects.enumerated().map { _, rect in
            CGRect(x: rect.minX + position.x, y: rect.minY + position.y,
                   width: rect.width, height: rect.height)
        }
    }

    func index(at scenePoint: CGPoint) -> Int? {
        sceneRects.firstIndex { $0.contains(scenePoint) }
    }
}

/// 怪物手册（原版 ForecastUtil）：列出本层出现的怪物与预计损失
final class ForecastPanel: SKNode {
    private let size: CGSize

    init(monsters: [Monster], player: Player, size: CGSize) {
        self.size = size
        super.init()

        let panel = SKShapeNode(rectOf: size, cornerRadius: 10)
        panel.fillColor = SKColor(white: 0.04, alpha: 1.0)
        panel.strokeColor = SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 1)
        panel.lineWidth = 4
        addChild(panel)

        let title = SKLabelNode(fontNamed: "PingFangSC-Semibold")
        title.text = "怪物手册"
        title.fontSize = 30
        title.fontColor = SKColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)
        title.horizontalAlignmentMode = .left
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: -size.width / 2 + 34, y: size.height / 2 - 42)
        addChild(title)

        if monsters.isEmpty {
            let empty = SKLabelNode(fontNamed: "PingFangSC-Regular")
            empty.text = "这一层没有怪物。"
            empty.fontSize = 24
            empty.fontColor = .white
            empty.horizontalAlignmentMode = .center
            empty.verticalAlignmentMode = .center
            addChild(empty)
        }

        let top = size.height / 2 - 110
        let spacing: CGFloat = 66
        let columnWidth = (size.width - 60) / 2
        let rowsPerColumn = max(1, Int(ceil(Double(monsters.count) / 2.0)))

        for (index, monster) in monsters.enumerated() {
            let column = index / rowsPerColumn
            let line = index % rowsPerColumn
            let x = -size.width / 2 + 34 + CGFloat(column) * columnWidth
            let y = top - CGFloat(line) * spacing

            let icon = SKSpriteNode(texture: TextureStore.named("t\(monster.tileID)"))
            icon.size = CGSize(width: 52, height: 52)
            icon.position = CGPoint(x: x + 26, y: y)
            addChild(icon)

            let loss = Battle.forecast(player: player, monster: monster)
            let lossText = loss == nil ? "???" : "\(loss!)"

            let line1 = SKLabelNode(fontNamed: "PingFangSC-Regular")
            line1.text = monster.name
            line1.fontSize = 21
            line1.fontColor = .white
            line1.horizontalAlignmentMode = .left
            line1.verticalAlignmentMode = .center
            line1.position = CGPoint(x: x + 60, y: y + 13)
            addChild(line1)

            let line2 = SKLabelNode(fontNamed: "PingFangSC-Regular")
            line2.text = "生命\(monster.hp) 攻\(monster.atk) 防\(monster.def) 损失\(lossText)"
            line2.fontSize = 16
            line2.fontColor = SKColor(white: 0.78, alpha: 1)
            line2.horizontalAlignmentMode = .left
            line2.verticalAlignmentMode = .center
            line2.position = CGPoint(x: x + 60, y: y - 13)
            addChild(line2)
        }

        let hint = SKLabelNode(fontNamed: "PingFangSC-Regular")
        hint.text = "轻点关闭"
        hint.fontSize = 19
        hint.fontColor = SKColor(white: 0.7, alpha: 1)
        hint.horizontalAlignmentMode = .center
        hint.verticalAlignmentMode = .bottom
        hint.position = CGPoint(x: 0, y: -size.height / 2 + 20)
        addChild(hint)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    /// 手册是只读的，点哪都关
    func index(at scenePoint: CGPoint) -> Int? { 0 }
}

/// 战斗页（原版 BattleUtil 的简化版）：底图自带左右两个空格子，
/// 左格放怪物、右格直接是画好的勇士，数值放进底图那三行空线里。
/// 战斗页的两种形态：打赢了 / 根本打不过
enum BattlePanelStyle {
    case result(BattleRecord)
    case cannotBeat(WarningRecord)
}

/// 战斗页。底图 bg_battle.png 是 1242×541：
/// 左格 (23,65)-(247,288) 是留给怪物的空位，右格已经把勇士画死了，
/// 所以这里只画怪物，勇士直接用底图自带的。
final class BattlePanel: SKNode {

    private static let artSize = CGSize(width: 1242, height: 541)

    /// 动画播完（result 用它来通知场景关页；cannotBeat 等玩家点）
    var onFinished: (() -> Void)?

    private let k: CGFloat
    private let content = SKNode()

    /// 底图像素坐标（左上原点）→ 面板坐标（中心原点）
    private func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: (x - BattlePanel.artSize.width / 2) * k,
                y: (BattlePanel.artSize.height / 2 - y) * k)
    }

    init(style: BattlePanelStyle, size: CGSize) {
        k = size.width / BattlePanel.artSize.width
        super.init()
        addChild(content)

        let record: BattleRecord
        let player: Player
        let isWarning: Bool

        switch style {
        case .result(let r):
            record = r
            player = r.player   // 用「打完之前」的数值展示，出战前那一刻
            isWarning = false
        case .cannotBeat(let w):
            record = BattleRecord(monster: w.monster, loss: w.loss ?? 0, hits: w.hits ?? 0,
                                  money: 0, exp: 0, player: w.player)
            player = w.player
            isWarning = true
        }

        let background = SKSpriteNode(texture: TextureStore.named("bg_battle"))
        background.size = size
        content.addChild(background)

        let border = SKShapeNode(rectOf: size, cornerRadius: 6)
        border.fillColor = .clear
        border.strokeColor = isWarning
            ? SKColor(red: 0.85, green: 0.22, blue: 0.22, alpha: 1)
            : SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 1)
        border.lineWidth = 4
        content.addChild(border)

        // 底图里「生命值：___」那三行是画死的空标签，各盖一张属性卡挡住
        for centerX in [CGFloat(360), CGFloat(880)] {
            let card = SKShapeNode(rectOf: CGSize(width: 232 * k, height: 322 * k), cornerRadius: 8 * k)
            card.fillColor = SKColor(white: 0.235, alpha: 1)
            card.strokeColor = SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 0.55)
            card.lineWidth = 2
            card.position = P(centerX, 220)
            content.addChild(card)
        }

        // 右格的勇士受击时盖一层红，别去动底图
        let heroFlash = SKShapeNode(rectOf: CGSize(width: 232 * k, height: 322 * k), cornerRadius: 8 * k)
        heroFlash.fillColor = SKColor(red: 1, green: 0.15, blue: 0.1, alpha: 1)
        heroFlash.strokeColor = .clear
        heroFlash.alpha = 0
        heroFlash.position = P(880, 220)
        content.addChild(heroFlash)

        // 左格放怪物立绘
        let monsterNode = SKSpriteNode(texture: TextureStore.named("t\(record.monster.tileID)"))
        monsterNode.size = CGSize(width: 200 * k, height: 200 * k)
        monsterNode.position = P(135, 176)
        content.addChild(monsterNode)

        func label(_ text: String, _ point: CGPoint, size fontSize: CGFloat,
                   color: SKColor = .white,
                   align: SKLabelHorizontalAlignmentMode = .left) -> SKLabelNode {
            let node = SKLabelNode(fontNamed: "PingFangSC-Semibold")
            node.text = text
            node.fontSize = fontSize * k
            node.fontColor = color
            node.horizontalAlignmentMode = align
            node.verticalAlignmentMode = .center
            node.position = point
            content.addChild(node)
            return node
        }

        let gold = SKColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)
        let red = SKColor(red: 1, green: 0.45, blue: 0.45, alpha: 1)
        let green = SKColor(red: 0.7, green: 1, blue: 0.7, alpha: 1)
        let rows: [CGFloat] = [128, 222, 316]

        label(record.monster.name, P(258, 60), size: 30, color: gold)

        for (i, text) in ["生命 \(record.monster.hp)",
                          "攻击 \(record.monster.atk)",
                          "防御 \(record.monster.def)"].enumerated() {
            label(text, P(262, rows[i]), size: 27)
        }

        let hpLabel = label("生命 \(player.hp)", P(978, rows[0]), size: 27,
                            color: isWarning ? red : .white, align: .right)
        label("攻击 \(player.atk)", P(978, rows[1]), size: 27, align: .right)
        label("防御 \(player.def)", P(978, rows[2]), size: 27, align: .right)

        if isWarning, case .cannotBeat(let w) = style {
            label("打不过，先别进去", P(262, 452), size: 24, color: red)
            label(w.reason, P(262, 498), size: 20,
                  color: SKColor(red: 1, green: 0.72, blue: 0.42, alpha: 1))
            label("轻点任意处返回", P(978, 498), size: 19,
                  color: SKColor(white: 0.72, alpha: 1), align: .right)
            // 怪物摇头：左右轻微摆两下
            monsterNode.run(.repeat(.sequence([
                .rotate(byAngle: -0.10, duration: 0.12),
                .rotate(byAngle: 0.20, duration: 0.16),
                .rotate(byAngle: -0.10, duration: 0.12),
            ]), count: 2))
            Sfx.shared.play("sfx_fail")
            return
        }

        label("战斗 \(record.hits) 回合", P(262, 470), size: 24, color: SKColor(white: 0.88, alpha: 1))
        label("损失 \(record.loss) 生命", P(978, 470), size: 26, color: red, align: .right)
        label("+\(record.money) 金币   +\(record.exp) 经验", P(978, 508), size: 24,
              color: green, align: .right)

        playRoundAnimation(record: record, before: player, monster: monsterNode,
                           heroFlash: heroFlash, hpLabel: hpLabel, heroAt: P(1108, 232))
    }

    /// 逐回合的打斗：怪物前冲 → 勇士那格红闪 + 跳伤害数字 + 血条读数往下掉
    /// 回合数最多演 6 下，否则大怪要演半分钟
    private func playRoundAnimation(record: BattleRecord, before: Player,
                                    monster: SKSpriteNode, heroFlash: SKShapeNode,
                                    hpLabel: SKLabelNode, heroAt: CGPoint) {
        let rounds = max(1, min(record.hits, GameSpeed.multiplier >= 4 ? 2 : (GameSpeed.multiplier >= 2 ? 3 : 6)))
        var chunks: [Int] = Array(repeating: record.loss / rounds, count: rounds)
        if record.loss % rounds != 0 { chunks[rounds - 1] += record.loss % rounds }

        var actions: [SKAction] = []
        // record.loss 在开战那一刻就已经从生命里扣掉了（见 TileInteraction.fight），
        // 这里的 before 是战前快照，所以直接从快照往下减，不能再加上 loss，
        // 否则读数会先跳到「战前 + 损失」再从高处往下掉。
        var hp = before.hp

        for round in 0..<rounds {
            let hit = chunks[round]
            hp -= hit
            let text = "生命 \(max(0, hp))"
            actions.append(.run { [weak self] in
                guard let self else { return }
                Sfx.shared.play("sfx_hit")

                monster.run(.sequence([
                    .moveBy(x: 30 * self.k, y: 0, duration: GameSpeed.scale(0.06)),
                    .moveBy(x: -30 * self.k, y: 0, duration: GameSpeed.scale(0.10)),
                ]))

                heroFlash.run(.sequence([.fadeAlpha(to: 0.45, duration: GameSpeed.scale(0.04)),
                                         .fadeAlpha(to: 0, duration: GameSpeed.scale(0.12))]))

                let damage = SKLabelNode(fontNamed: "PingFangSC-Heavy")
                damage.text = "-\(hit)"
                damage.fontSize = 30 * self.k
                damage.fontColor = SKColor(red: 1, green: 0.32, blue: 0.32, alpha: 1)
                damage.position = heroAt
                damage.zPosition = 10
                self.content.addChild(damage)
                damage.run(.sequence([
                    .group([.moveBy(x: 0, y: 34 * self.k, duration: GameSpeed.scale(0.34)),
                            .sequence([.wait(forDuration: 0.18), .fadeOut(withDuration: 0.16)])]),
                    .removeFromParent(),
                ]))
            })
            actions.append(.wait(forDuration: GameSpeed.scale(0.24)))
            actions.append(.run { hpLabel.text = text })
        }

        actions.append(.wait(forDuration: GameSpeed.scale(0.15)))
        actions.append(.run { [weak self] in
            Sfx.shared.play("sfx_win")
            self?.onFinished?()
        })

        run(.sequence(actions))
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }
}
