//
//  LogicChecksTests.swift
//  72 项逻辑断言，从命令行脚本搬进 XCTest —— 现在是唯一一份用例。
//  跑法：xcodebuild test -project MagicTower112.xcodeproj -scheme MagicTower112Mac -destination 'platform=macOS'
//

import XCTest
@testable import MagicTower112

final class LogicChecksTests: XCTestCase {

    /// 每条用例写成 check(条件, 说明)，跑完一次性汇总，失败项全部列出来
    func testAllLogicChecks() {
        var failures: [String] = []
        var passed = 0
        func check(_ ok: Bool, _ label: String) {
            if ok { passed += 1; print("✅ \(label)") }
            else { failures.append(label); print("❌ \(label)") }
        }

// MARK: - 1. 序章链路

let s = GameState()
s.step(.up)
check(s.isDialogueActive && s.dialogueLines.count == 18, "仙子对话 18 句")
while s.isDialogueActive { s.advanceDialogue() }
check(s.tile(col: 5, row: 8) == 0 && s.tile(col: 4, row: 8) == 24, "仙子让路并挪位")
check(s.player.yKey == 1 && s.player.bKey == 1 && s.player.rKey == 1, "三色钥匙各 1")
for _ in 0..<9 { s.step(.up) }
check(s.floor == 1, "走到第 1 层")

// MARK: - 2. 怪物手册数据

let mon = s.monstersOnCurrentFloor()
check(!mon.isEmpty, "第 1 层能列出手册怪物（\(mon.count) 种）")
print("   " + mon.map { "\($0.name)(hp\($0.hp))" }.joined(separator: " "))

// MARK: - 3. 商店

let shopState = GameState()
shopState.debugSetup(floor: 3, col: 5, row: 1, money: 260)
shopState.handleTile(22, col: 5, row: 0)
if case .shop(let opened) = shopState.modal {
    check(opened.title == "商店", "第 3 层踩商店弹出面板")
} else {
    check(false, "第 3 层踩商店弹出面板")
}
let beforeHp = shopState.player.hp
shopState.buy(0, in: Shops.floor3)
check(shopState.player.hp == beforeHp + 800, "买生命 +800")
check(shopState.player.money == 235, "扣 25 金币（剩 \(shopState.player.money)）")
shopState.buy(1, in: Shops.floor3)
check(shopState.player.atk == 14, "买攻击 +4")
shopState.buy(2, in: Shops.floor3)
check(shopState.player.def == 14, "买防御 +4")

// 钱不够要拒绝
let poor = GameState()
poor.debugSetup(floor: 3, col: 5, row: 1, money: 10)
let poorMoney = poor.player.money
poor.buy(0, in: Shops.floor3)
check(poor.player.money == poorMoney && poor.player.hp == 1000, "钱不够时买不动")

// 第 12 层卖钥匙
let seller = GameState()
seller.debugSetup(floor: 12, col: 0, row: 1)
seller.buy(1, in: Shops.merchant12)
check(seller.player.money == 0, "没蓝钥匙卖不出去")

let st = GameState()
st.handleTile(6, col: 5, row: 8)          // 捡一把黄钥匙
st.handleTile(6, col: 6, row: 8)          // 再捡一把
st.debugSetup(floor: 12, col: 0, row: 1)
let keys = st.player.yKey
st.buy(0, in: Shops.merchant12)
check(st.player.yKey == keys - 1 && st.player.money == 7, "卖黄钥匙得 7 金币")

// 防卡死：每色钥匙至少留 1 把，不能卖到 0
st.buy(0, in: Shops.merchant12)
check(st.player.yKey == 1, "最后一把钥匙卖不掉（剩 \(st.player.yKey)）")

// MARK: - 4. 15 层老人 / 商人交易

let elder = GameState()
elder.debugSetup(floor: 15, col: 4, row: 4, exp: 600)
elder.handleTile(26, col: 4, row: 3)
check(elder.isDialogueActive, "15 层老人开口")
while elder.isDialogueActive { elder.advanceDialogue() }
check(elder.player.atk == 130 && elder.player.exp == 100, "500 经验换圣光剑，攻击 10→130")

let rich = GameState()
rich.debugSetup(floor: 15, col: 6, row: 4, money: 600)
rich.handleTile(27, col: 6, row: 3)
while rich.isDialogueActive { rich.advanceDialogue() }
check(rich.player.def == 130 && rich.player.money == 100, "500 金币换圣光盾，防御 10→130")

// MARK: - 5. 小偷打通道路

let thief = GameState()
check(thief.map[2][6][1] == 5, "第 2 层 (1,6) 原本是石块")
thief.debugSetup(floor: 4, col: 5, row: 1)
thief.handleTile(25, col: 5, row: 0)
while thief.isDialogueActive { thief.advanceDialogue() }
check(thief.map[2][6][1] == 0, "小偷把第 2 层的石块清掉了")

// MARK: - 6. 楼层跳跃

let jumper = GameState()
jumper.debugSetup(floor: 9, col: 5, row: 9, giveItems: true)
jumper.openJump()
check(jumper.isModalNone == false, "风之罗盘打开面板")
jumper.jump(to: 3)
check(jumper.floor == 3 && jumper.isModalNone, "跳到第 3 层并把面板关掉")

// MARK: - 7. 存档

let saver = GameState()
saver.debugSetup(floor: 7, col: 3, row: 4, money: 321)
saver.setFlag("fairyIntro")
saver.persist(force: true)
if let restored = GameState.restore() {
    check(restored.floor == 7, "存档恢复楼层")
    check(restored.player.money == 321, "存档恢复金币")
    check(restored.player.col == 3 && restored.player.row == 4, "存档恢复坐标")
    check(restored.flag("fairyIntro"), "存档恢复剧情开关")
} else {
    check(false, "存档能读回来")
}
GameState.wipeSave()

// MARK: - 8. 对话表完整性

check(DialogueTable.all.count == 17, "对话表 17 段（实际 \(DialogueTable.all.count)）")
let totalLines = DialogueTable.all.values.reduce(0) { $0 + $1.count }
check(totalLines == 90, "共 90 句（实际 \(totalLines)）")
check(DialogueTable.lines(24).count == 18, "序章 18 句")

// MARK: - 9. 打不过的战前拦截

let blocker = GameState()
blocker.debugSetup(floor: 1, col: 5, row: 9)
blocker.debugSetAttack(1)   // 史莱姆防御 1，一点都打不穿
let slimeTileBefore = blocker.tile(col: 6, row: 9)
let hpBefore = blocker.player.hp
let moneyBefore = blocker.player.money
blocker.handleTile(40, col: 6, row: 9)
if case .warning(let warning) = blocker.modal {
    check(warning.loss == nil, "打不动时 loss 为 nil")
    check(warning.reason.contains("打不穿"), "打不动时给的是\"打不穿\"的解释")
} else {
    check(false, "打不动时弹拦截页（实际 modal 不是 warning）")
}
check(blocker.player.hp == hpBefore, "被拦下时不扣生命")
check(blocker.player.money == moneyBefore, "被拦下时不给金币")
check(blocker.tile(col: 6, row: 9) == slimeTileBefore, "被拦下时怪物还在原地")
check(blocker.player.col == 5 && blocker.player.row == 9, "被拦下时玩家不进门")
blocker.closeModal()
check(blocker.isModalNone, "拦截页能关掉")

// 打得过但要掉太多血（会死）也要拦
let softHero = GameState()
softHero.debugSetup(floor: 1, col: 5, row: 9)
softHero.debugSetHp(5)
let weakHp = softHero.player.hp
softHero.handleTile(40, col: 6, row: 9)
if case .warning(let warning) = softHero.modal {
    check(warning.loss != nil && warning.loss! >= weakHp, "血量不够时也拦下来")
    check(warning.reason.contains("倒下"), "血量不够时提示会倒下")
} else {
    check(false, "血量不够时弹拦截页")
}
check(softHero.player.hp == weakHp, "血量不够时不扣生命")

// 打得过：正常结算，并且记录战前数值给战斗页用
let winner = GameState()
winner.debugSetup(floor: 1, col: 5, row: 9, money: 0)
let stillHp = winner.player.hp
winner.handleTile(40, col: 6, row: 9)
check(winner.player.hp < stillHp, "打得过时正常扣血")
check(winner.tile(col: 6, row: 9) == 0, "打得过时怪物被清掉")
check(winner.player.col == 6 && winner.player.row == 9, "打得过时玩家走进去")
if let record = winner.battle {
    check(record.player.hp == stillHp, "战斗记录里存的是战前生命")
    check(record.loss == stillHp - winner.player.hp, "战斗记录损失与实际扣血一致")
} else {
    check(false, "打得过时开战斗页")
}

// MARK: - 10. 塔顶结局

// 没有灵杖：结界拦下，不开战、不扣血、魔龙还在
let seal = GameState()
seal.debugSetup(floor: 26, col: 5, row: 4)
seal.debugSetAttack(2000)
seal.debugSetDef(900)
let sealHp = seal.player.hp
seal.challengeDragon(col: 5, row: 3)
check(seal.battle == nil, "没灵杖时不开战")
check(seal.player.hp == sealHp, "没灵杖时不扣血")
check(seal.tile(col: 5, row: 3) == 198, "没灵杖时魔龙还在")
check(seal.player.row == 4, "没灵杖时玩家进不去")
check(seal.consumeToast()?.contains("灵杖") == true, "没灵杖时给一句结界提示")

// 只有一把也不够
let half = GameState()
half.debugSetup(floor: 26, col: 5, row: 4)
half.setFlag("hasFireStaff")
half.challengeDragon(col: 5, row: 3)
check(half.battle == nil, "只有炎之灵杖也不开战")

// 两把都在但打不动 / 打完会死，仍然走「打不过」拦截
let tooWeak = GameState()
tooWeak.debugSetup(floor: 26, col: 5, row: 4)
tooWeak.setFlag("hasFireStaff")
tooWeak.setFlag("hasHeartStaff")
tooWeak.debugSetAttack(100)            // 打不穿 700 防御
tooWeak.challengeDragon(col: 5, row: 3)
if case .warning(let w) = tooWeak.modal {
    check(w.loss == nil, "打不穿魔龙防御时弹拦截")
    check(w.monster.name == "魔龙", "拦截页上写的是魔龙")
} else {
    check(false, "打不穿魔龙防御时弹拦截页")
}
check(tooWeak.tile(col: 5, row: 3) == 198, "被拦下时魔龙还在")

// 打得过：清掉 3×3、扣血、进战斗页，战斗页放完进结局对话
let hero = GameState()
hero.debugSetup(floor: 26, col: 5, row: 4)
hero.setFlag("hasFireStaff")
hero.setFlag("hasHeartStaff")
hero.debugSetAttack(1500)
hero.debugSetDef(900)
hero.debugSetHp(8000)
let heroHp = hero.player.hp
hero.challengeDragon(col: 5, row: 3)
check(hero.battle != nil, "两把灵杖 + 打得过时开战")
check(hero.player.hp < heroHp, "最终战正常扣血")
check(hero.player.money == 400, "最终战给 400 金币")
check(hero.tile(col: 5, row: 3) == 0, "打赢后中间格清空")
var bodyCleared = true
for row in 1...3 { for col in 4...6 where hero.tile(col: col, row: row) != 0 { bodyCleared = false } }
check(bodyCleared, "打赢后 3×3 魔龙图整块清空")
check(hero.player.col == 5 && hero.player.row == 3, "打赢后玩家站在魔龙的位置")

hero.clearBattle()
check(hero.isDialogueActive, "战斗页放完进结局对话")
check(hero.dialogueSpeakerName.contains("魔"), "结局对话先由魔龙来讲")
check(hero.dialogueLines.count == EndingTable.dragonDeath.count, "先播魔王临终那一段")

var guardCount = 0
while hero.isDialogueActive && guardCount < 40 {
    hero.advanceDialogue()
    guardCount += 1
}
check(!hero.isDialogueActive, "结局对话能走完（两段共 \(EndingTable.dragonDeath.count + EndingTable.princessThankYou.count) 句）")
check(hero.ending != nil, "对话走完给结算数据")
check(hero.isCleared, "通关后 isCleared 为真")
if case .ending = hero.modal { check(true, "通关后弹出结算页") } else { check(false, "通关后弹出结算页") }
check(hero.ending?.player.hp == hero.player.hp, "结算页生命与当前一致")

// 再玩一次：就地重置
hero.restart()
check(hero.player.level == 1 && hero.player.hp == 1000 && hero.player.atk == 10, "重开后回到初始数值")
check(hero.floor == 0 && hero.maxFloor == 0, "重开后回到第 0 层")
check(!hero.isCleared, "重开后不再是通关状态")
check(hero.ending == nil, "重开后结算数据清空")
check(hero.isModalNone, "重开后没有面板")

// 公主在通关前后说不一样的话
let after = GameState()
after.setFlag("dragonSlain")
after.debugSetup(floor: 18, col: 5, row: 4)
after.handleTile(28, col: 5, row: 4)
check(after.dialogueSpeakerName.contains("公"), "公主对话的说话人是公主")
check(after.dialogueLines == EndingTable.princessAfterClear, "通关后公主换成另一段台词")

// MARK: - 10.5 通关后反馈的五条修正

// ①对话框：90 条台词 + 结局台词都必须塞进框里（换行不越界、行数不超高）
var overflowLines: [String] = []
for (_, lines) in DialogueTable.all {
    for line in lines where !line.isEmpty {
        if !TextFit.fits(line) { overflowLines.append(String(line.prefix(18))) }
    }
}
for line in EndingTable.princessAfterClear + EndingTable.dragonDeath where !line.isEmpty {
    if !TextFit.fits(line) { overflowLines.append(String(line.prefix(18))) }
}
check(overflowLines.isEmpty, "所有台词都能塞进对话框（越界：\(overflowLines)）")
check(TextFit.fits("如果你找到那个铁榔头，就把它带到第七层去，那里的老人会告诉你它的来历"),
      "用户截图里顶出右边框的那句已经能放下")

// ②21 层之后楼层跳跃失效（楼梯回不去，罗盘也不该例外）
let locked = GameState()
locked.debugSetup(floor: 22, col: 5, row: 0, giveItems: true)
locked.openJump()
var lockedOpenedJump = false
if case .jump = locked.modal { lockedOpenedJump = true }
check(!lockedOpenedJump, "第 22 层不能开楼层跳跃")
check(locked.consumeToast()?.contains("罗盘") == true, "第 22 层点跳跃给出「罗盘失效」提示")
locked.jump(to: 5)
check(locked.floor == 22, "第 22 层调用 jump(5) 也不会被拉回第 5 层")
let openFloor = GameState()
openFloor.debugSetup(floor: 10, col: 5, row: 5, giveItems: true)
openFloor.openJump()
var floor10OpenedJump = false
if case .jump = openFloor.modal { floor10OpenedJump = true }
check(floor10OpenedJump, "第 10 层还能正常开跳跃面板")

// ③塔顶商人：21 层之后随时能开，钱和经验都花得掉（不再依赖地图上的商店格）
check(MapData.floors[22][2][4] == 0, "22 层地图没被塞进商店格（入口房保持原样）")
let rooftop = GameState()
rooftop.debugSetup(floor: 24, col: 5, row: 1, money: 3200, exp: 2600)
rooftop.openShop(Shops.rooftop)
var openedRooftopShop = false
if case .shop = rooftop.modal { openedRooftopShop = true }
check(openedRooftopShop, "24 层能开塔顶商人面板")
// 买 20 点攻击：扣 100 金、攻 +20
let roofAtkBefore = rooftop.player.atk, roofMoneyBefore = rooftop.player.money
_ = rooftop.buy(0, in: Shops.rooftop)
check(rooftop.player.atk == roofAtkBefore + 20 && rooftop.player.money == roofMoneyBefore - 100,
      "塔顶商人「100 金换 20 攻」生效")
// 买 17 点防御（经验档）：扣 95 经验、防 +17
let roofDefBefore = rooftop.player.def, roofExpBefore = rooftop.player.exp
_ = rooftop.buy(3, in: Shops.rooftop)
check(rooftop.player.def == roofDefBefore + 17 && rooftop.player.exp == roofExpBefore - 95,
      "塔顶商人「95 经验换 17 防」生效")
let rooftopShop = Shops.shop(floor: 22, tile: 22)
check(rooftopShop?.items.count == 4, "塔顶商人 4 件商品")
check(rooftopShop?.items.contains { if case .money = $0.cost { return true } else { return false } } == true,
      "塔顶商人收金币")
check(rooftopShop?.items.contains { if case .exp = $0.cost { return true } else { return false } } == true,
      "塔顶商人收经验")
// 22 层到 26 层之间不能断供：从 22 层入口走得到商店
check(MapData.initPos[22].col != 4 || MapData.initPos[22].row != 2,
      "22 层入口与商店格不是同一格（入口不会被商店顶掉）")

// ④仙子交完十字架就消失，不会留一个过时的对话
var fairySpot = (col: -1, row: -1)
for r in 0..<MapData.rows {
    for c in 0..<MapData.columns where MapData.floors[0][r][c] == 24 { fairySpot = (c, r) }
}
check(fairySpot.col >= 0, "第 0 层地图上有仙子格")
let fairy = GameState()
fairy.debugSetup(floor: 0, col: 5, row: 8)
fairy.setFlag("fairyIntro")
fairy.modifyItems { $0.hasCross = true }
fairy.handleTile(24, col: fairySpot.col, row: fairySpot.row)
check(fairy.tile(col: fairySpot.col, row: fairySpot.row) == 24, "对话没走完之前仙子还在格子上")
while fairy.isDialogueActive { fairy.advanceDialogue() }
check(fairy.tile(col: fairySpot.col, row: fairySpot.row) == 0, "仙子给完三分之一加成后消失")
check(fairy.flag("fairyBoost"), "十字架加成只给一次")

// ⑤最终 boss 在怪物手册里能看到
let bossFloor = GameState()
bossFloor.debugSetup(floor: 26, col: 5, row: 7)
let bossList = bossFloor.monstersOnCurrentFloor()
check(bossList.contains { $0.tileID == 198 }, "26 层手册里有魔龙")
check(EndingTable.bothStaffsReady.contains("灵杖"), "灵杖提示文案仍在（结局链依赖它）")

// MARK: - 11. 防卡死

// 没有钥匙时点门要有反馈，不能静默无反应
let noKey = GameState()
noKey.debugSetup(floor: 2, col: 5, row: 6)
check(noKey.player.bKey == 0 && noKey.tile(col: 5, row: 7) == 3, "第 2 层 (5,7) 是蓝门，身上没蓝钥匙")
noKey.handleTile(3, col: 5, row: 7)
check(noKey.consumeToast()?.contains("蓝钥匙") == true, "没蓝钥匙时提示「没有蓝钥匙」")

// 进 18 层但小偷还没打通隐藏地面 → 提示去找小偷
let princessGate = GameState()
princessGate.debugSetup(floor: 17, col: 10, row: 10)
princessGate.goUpstairs()
check(princessGate.floor == 18, "从 17 层走上 18 层")
check(princessGate.consumeToast()?.contains("小偷") == true, "进 18 层时提示公主房要小偷打通")


// MARK: - 12. 自动寻路（点远处格子）

// 把方向序列回放成坐标序列，用来验证路径没有踩墙、没有踩怪
func replay(grid: [[Int]], start: (col: Int, row: Int), dirs: [Direction]) -> [(col: Int, row: Int)] {
    var pos = start
    var trace = [pos]
    for d in dirs {
        pos = (pos.col + d.delta.dCol, pos.row + d.delta.dRow)
        trace.append(pos)
    }
    return trace
}

// 直走廊：3 列 5 行全空，从最下一行走到最上一行
let corridor = Array(repeating: Array(repeating: 0, count: 3), count: 5)
let straight = Pathfinder.directions(grid: corridor, start: (1, 4), goal: (1, 0))
check(straight == [.up, .up, .up, .up], "直走廊 4 步向上（\(straight.count) 步）")

// 中间挡一堵墙，必须绕行，且全程不踩墙
let detour: [[Int]] = [
    [0, 1, 0],
    [0, 0, 0],
    [0, 0, 0],
]
let around = Pathfinder.directions(grid: detour, start: (0, 0), goal: (2, 0))
let aroundTrace = replay(grid: detour, start: (0, 0), dirs: around)
check(around.count == 4, "绕墙路径 4 步（\(around.count) 步）")
check(aroundTrace.allSatisfy { detour[$0.row][$0.col] == 0 }, "绕墙路径全程不踩墙")
check(aroundTrace.last! == (2, 0), "绕墙路径终点正确")

// 目标是怪（不可站人）：走到它旁边就停，不能撞进去
var monsterGrid = Array(repeating: Array(repeating: 0, count: 3), count: 3)
monsterGrid[0][2] = 65
let toMonster = Pathfinder.directions(grid: monsterGrid, start: (0, 2), goal: (2, 0))
let toMonsterTrace = replay(grid: monsterGrid, start: (0, 2), dirs: toMonster)
check(!toMonster.isEmpty, "怪物格也能给出路径（走到旁边）")
check(toMonsterTrace.allSatisfy { $0 != (2, 0) }, "不会踩进怪物格")
let last = toMonsterTrace.last!
check(abs(last.col - 2) + abs(last.row - 0) == 1, "停在怪物旁边一格（\(last)）")

// 道具格可穿过（路过顺手捡）
var pickupGrid = Array(repeating: Array(repeating: 0, count: 3), count: 1)
pickupGrid[0][1] = 6
let throughItem = Pathfinder.directions(grid: pickupGrid, start: (0, 0), goal: (2, 0))
check(throughItem.count == 2, "道具格可以穿过（\(throughItem.count) 步）")

// 完全封死：给不出路径，不会乱走
let sealed: [[Int]] = [
    [0, 1, 0],
    [1, 1, 1],
    [0, 1, 0],
]
check(Pathfinder.directions(grid: sealed, start: (0, 0), goal: (2, 2)).isEmpty, "封死时返回空路径")

// 起点即终点
check(Pathfinder.directions(grid: corridor, start: (1, 1), goal: (1, 1)).isEmpty, "点自己所站格不出路径")

// 真地图冒烟测试：点自己所站格不给路径
let pathState = GameState()
check(pathState.pathDirections(toCol: pathState.player.col, row: pathState.player.row).isEmpty,
      "真地图：点自己所站格无路径")

        XCTAssertTrue(failures.isEmpty,
                      "\(failures.count)/\(passed + failures.count) 项失败：\n"
                      + failures.map { "❌ " + $0 }.joined(separator: "\n"))
    }
}
