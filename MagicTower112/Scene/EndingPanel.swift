r//
//  EndingPanel.swift
//  通关结算页。原版只在注释里留了一句「恭喜通关」，这里补成一页可看的东西：
//  通关用时 + 这一局的关键数值 + 两个去处（重开 / 留在这里逛）。
//
//  版式沿用 ListPanel 的深底 + 橙边，底部两个按钮用命中矩形判定，
//  和商店面板的 index(at:) 是同一套做法。
//

import SpriteKit

final class EndingPanel: SKNode {
    private var buttonRects: [CGRect] = []
    private let size: CGSize

    init(record: EndingRecord, size: CGSize = CGSize(width: 780, height: 560)) {
        self.size = size
        super.init()

        let panel = SKShapeNode(rectOf: size, cornerRadius: 10)
        panel.fillColor = SKColor(white: 0.05, alpha: 1.0)
        panel.strokeColor = SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 1)
        panel.lineWidth = 4
        addChild(panel)

        let title = SKLabelNode(fontNamed: "PingFangSC-Semibold")
        title.text = "通　关"
        title.fontSize = 46
        title.fontColor = SKColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)
        title.horizontalAlignmentMode = .center
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: 0, y: size.height / 2 - 62)
        addChild(title)

        let subtitle = SKLabelNode(fontNamed: "PingFangSC-Regular")
        subtitle.text = "大魔王已经倒下，塔顶的火灭了"
        subtitle.fontSize = 22
        subtitle.fontColor = SKColor(white: 0.78, alpha: 1)
        subtitle.horizontalAlignmentMode = .center
        subtitle.verticalAlignmentMode = .center
        subtitle.position = CGPoint(x: 0, y: size.height / 2 - 104)
        addChild(subtitle)

        // 通关用时单独放大一点，这是原版本来想记录的那一条
        let time = SKLabelNode(fontNamed: "PingFangSC-Semibold")
        time.text = record.timeText
        time.fontSize = 40
        time.fontColor = .white
        time.horizontalAlignmentMode = .center
        time.verticalAlignmentMode = .center
        time.position = CGPoint(x: 0, y: size.height / 2 - 162)
        addChild(time)

        let timeNote = SKLabelNode(fontNamed: "PingFangSC-Regular")
        timeNote.text = "通关用时"
        timeNote.fontSize = 18
        timeNote.fontColor = SKColor(white: 0.62, alpha: 1)
        timeNote.horizontalAlignmentMode = .center
        timeNote.verticalAlignmentMode = .center
        timeNote.position = CGPoint(x: 0, y: size.height / 2 - 196)
        addChild(timeNote)

        let p = record.player
        let stats: [(String, String)] = [
            ("等级", "\(p.level)"),
            ("生命", "\(p.hp)"),
            ("攻击", "\(p.atk)"),
            ("防御", "\(p.def)"),
            ("金币", "\(p.money)"),
            ("经验", "\(p.exp)"),
        ]
        // 两列三行
        let columnWidth = (size.width - 120) / 2
        for (index, item) in stats.enumerated() {
            let column = index % 2
            let line = index / 2
            let x = -size.width / 2 + 60 + CGFloat(column) * columnWidth
            let y = size.height / 2 - 246 - CGFloat(line) * 40

            let key = SKLabelNode(fontNamed: "PingFangSC-Regular")
            key.text = item.0
            key.fontSize = 22
            key.fontColor = SKColor(white: 0.66, alpha: 1)
            key.horizontalAlignmentMode = .left
            key.verticalAlignmentMode = .center
            key.position = CGPoint(x: x, y: y)
            addChild(key)

            let value = SKLabelNode(fontNamed: "PingFangSC-Semibold")
            value.text = item.1
            value.fontSize = 24
            value.fontColor = .white
            value.horizontalAlignmentMode = .right
            value.verticalAlignmentMode = .center
            // 值右对齐到本列 2/3 处，两列之间留出看得见的空隙
            value.position = CGPoint(x: x + columnWidth * 0.66, y: y)
            addChild(value)
        }

        let floorNote = SKLabelNode(fontNamed: "PingFangSC-Regular")
        floorNote.text = "打到第 \(record.floor) 层"
        floorNote.fontSize = 19
        floorNote.fontColor = SKColor(white: 0.7, alpha: 1)
        floorNote.horizontalAlignmentMode = .center
        floorNote.verticalAlignmentMode = .center
        floorNote.position = CGPoint(x: 0, y: -size.height / 2 + 158)
        addChild(floorNote)

        addButton(title: "再玩一次", index: 0, x: -size.width / 4 + 10)
        addButton(title: "留在这里", index: 1, x: size.width / 4 - 10)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    private func addButton(title: String, index: Int, x: CGFloat) {
        let box = CGSize(width: 300, height: 62)
        let y = -size.height / 2 + 78

        let shape = SKShapeNode(rectOf: box, cornerRadius: 8)
        shape.fillColor = SKColor(red: 0.16, green: 0.11, blue: 0.05, alpha: 1)
        shape.strokeColor = SKColor(red: 0.80, green: 0.45, blue: 0.10, alpha: 0.9)
        shape.lineWidth = 3
        shape.position = CGPoint(x: x, y: y)
        addChild(shape)

        let label = SKLabelNode(fontNamed: "PingFangSC-Semibold")
        label.text = title
        label.fontSize = 26
        label.fontColor = SKColor(red: 1, green: 0.82, blue: 0.35, alpha: 1)
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        label.position = CGPoint(x: x, y: y)
        addChild(label)

        buttonRects.append(CGRect(x: x - box.width / 2, y: y - box.height / 2,
                                  width: box.width, height: box.height))
    }

    /// 面板摆进场景后调用，把按钮矩形换成场景坐标
    func activate() {
        buttonRects = buttonRects.map {
            CGRect(x: $0.minX + position.x, y: $0.minY + position.y,
                   width: $0.width, height: $0.height)
        }
    }

    /// 0 = 再玩一次，1 = 留在这里
    func buttonIndex(at scenePoint: CGPoint) -> Int? {
        buttonRects.firstIndex { $0.contains(scenePoint) }
    }
}
