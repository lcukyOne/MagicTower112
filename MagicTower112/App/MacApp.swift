//
//  MacApp.swift
//  仅 macOS：用 AppKit 自己建窗口，不再让 SwiftUI 的 WindowGroup 代管。
//
//  为什么：SwiftUI 的 WindowGroup 会给窗口加 .fullSizeContentView，SpriteView 于是铺到
//  标题栏底下。macOS 端干脆自己建 NSWindow，窗口结构完全可控。
//
//  标题栏三键点不动的真正原因（2026-12-16 定位）：GameScene.installKeyMonitor() 里那个
//  leftMouseDown 的本地监听只判断了 event.window === view.window，没判断点击是否落在
//  游戏区域内，于是标题栏上的点击也被它当成“点格子”处理并 return nil 吞掉，窗口的
//  sendEvent 根本收不到事件。内容换成一块空 NSView（-blank）时 SKView 不在窗口里，
//  view.window 为 nil，监听自动放行，所以空页面三键完全正常 —— 与布局、图层无关。
//

#if os(macOS)
import AppKit
import SpriteKit

@main
struct MacMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = MacAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}

/// 标准的 NSWindow 子类，只额外提供一个日志出口。
/// 标题栏三键交给系统原生按钮处理，不做任何接管。
final class MTWindow: NSWindow {
    /// 只为排障留一行日志：能确认点击是否真的进了窗口事件循环。
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown {
            MTWindow.log("S p=\(Int(event.locationInWindow.x)),\(Int(event.locationInWindow.y))")
        }
        super.sendEvent(event)
    }

    static func log(_ text: String) {
        let line = text + "\n"
        if let handle = FileHandle(forWritingAtPath: "/tmp/mttb.log") {
            handle.seekToEndOfFile(); handle.write(Data(line.utf8)); handle.closeFile()
        } else {
            try? line.write(toFile: "/tmp/mttb.log", atomically: true, encoding: .utf8)
        }
    }
}
/// SKView 不直接当 contentView，套一层普通 NSView，让窗口视图层级保持标准结构。
final class MTContentView: NSView {}

final class MacAppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var skView: SKView!
    private let state = GameState.restore() ?? GameState()

    /// 强制把窗口摆到主屏可见区域中央（不跟着上次的屏幕跑）
    /// 注意不能用 NSScreen.main：它指“当前活动窗口所在屏”，副屏上还有窗口时会指到副屏去。
    /// 主屏在 AppKit 里的坐标原点就是 (0,0)。
    private func placeOnMainScreen() {
        let screens = NSScreen.screens
        let screen = screens.first { $0.frame.origin == .zero } ?? screens.first
        guard let screen else { return }
        let visible = screen.visibleFrame
        var frame = window.frame
        // 尺寸保持设计值 1080×812 不动（缩窗口会让游戏画面留黑边，而且重启会越缩越小），
        // 只把位置clamp到可见区域内。
        frame.origin.x = max(visible.minX + 10, visible.midX - frame.width / 2)
        frame.origin.y = max(visible.minY + 10, visible.midY - frame.height / 2)
        if frame.maxX > visible.maxX - 10 { frame.origin.x = visible.maxX - frame.width - 10 }
        if frame.maxY > visible.maxY - 10 { frame.origin.y = visible.maxY - frame.height - 10 }
        window.setFrame(frame, display: true)
    }

    /// 覆盖在标题栏左侧三键上的透明视图。
    /// 关键：SpriteKit 的 Metal 图层会把窗口变成 layer-backed，系统标题栏在窗口**非激活**时
    /// 就不再响应第一下点击（空白内容页没有 Metal 图层，所以那版三键完全正常）。
    /// acceptsFirstMouse 返回 true 时，AppKit 会把非激活窗口的第一下点击直接交给这个视图。
    /// 注意：不能只在“非激活”时接管 —— 这个窗口是 layer-backed，原生按钮在激活状态下
    /// 收到点击同样不响应（之前靠 local monitor 兜着才显得能动）。所以按钮区域一律由这里接管，
    /// 自己按真实矩形调用系统的 performClose / performMiniaturize / performZoom。

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()

        let contentSize = CGSize(width: 1080, height: 780)
        window = MTWindow(contentRect: NSRect(origin: .zero, size: contentSize),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "魔塔 112"
        window.isReleasedWhenClosed = false
        // 窗口位置一律落在主屏（有菜单栏那块）中央：不能被系统恢复到副屏去。
        window.isRestorable = false
        window.setFrameAutosaveName("")
        placeOnMainScreen()

        // SKView 不直接当 contentView：SpriteKit 视图做 contentView 时，
        // 系统标题栏三键的鼠标点击会失效（按钮状态全正常、AX 能触发、只有点击不响应）。
        // 套一层普通 NSView 让窗口的视图层级回到标准结构。
        let container = MTContentView(frame: NSRect(origin: .zero, size: contentSize))
        container.layer?.masksToBounds = true
        container.autoresizesSubviews = true
        skView = SKView(frame: container.bounds)
        skView.autoresizingMask = [.width, .height]
        // SpriteKit 的 CAMetalLayer 会铺到窗口标题栏底下（视觉上内容顶到标题栏，
        // 同时把标题栏三键的点击挡掉），这里把 SKView 的图层限制在自己的 frame 里。
        skView.wantsLayer = true
        skView.layer?.masksToBounds = true
        skView.ignoresSiblingOrder = true
        let scene = GameScene(state: state)
        scene.scaleMode = .aspectFit
        skView.presentScene(scene)
        if CommandLine.arguments.contains("-blank") {
            // 诊断模式：内容区只有一块纯色 NSView，什么都不画，
            // 用来单独验证系统标题栏三键在这台机器上是否能点击。
            let plain = NSView(frame: NSRect(origin: .zero, size: contentSize))
            plain.wantsLayer = true
            plain.layer?.backgroundColor = NSColor(calibratedWhite: 0.25, alpha: 1).cgColor
            window.contentView = plain
        } else {
            container.addSubview(skView)
            window.contentView = container
        }

        window.acceptsMouseMovedEvents = true
        for (name, _) in [(NSWindow.didBecomeKeyNotification, 0), (NSWindow.didResignKeyNotification, 0),
                          (NSApplication.didBecomeActiveNotification, 0), (NSApplication.didResignActiveNotification, 0)] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MTWindow.log("evt \(name.rawValue)")
            }
        }
        window.styleMask.remove(.fullSizeContentView)
        window.makeKeyAndOrderFront(nil)
        MTWindow.log("win=\(window.frame) content=\(window.contentView?.frame ?? .zero) sk=\(skView.frame) mask=\(window.styleMask.rawValue)")
        window.makeFirstResponder(window.contentView)
        NSApp.activate(ignoringOtherApps: true)
        Sfx.shared.startMusic()
    }

    /// 关掉窗口就等于退出（进度在 applicationWillTerminate 里落盘）
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ notification: Notification) {
        state.persist(force: true)
        Sfx.shared.pauseMusic()
    }

    func applicationDidResignActive(_ notification: Notification) {
        state.persist(force: true)
        Sfx.shared.pauseMusic()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(skView)
        Sfx.shared.startMusic()
    }

    /// 没有菜单就没有 ⌘Q / ⌘W，手工补一个
    private func buildMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "关于 魔塔 112", action: nil, keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 魔塔 112", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出 魔塔 112", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let windowItem = NSMenuItem()
        mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        windowItem.submenu = windowMenu
        NSApp.mainMenu = mainMenu
        NSApp.windowsMenu = windowMenu
    }
}
#endif

