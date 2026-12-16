//
//  TextureStore.swift
//  对应原版 com.mymt.data.ImageData —— 但不再用 HashMap 手动塞 92 条，
//  改为按文件名约定懒加载 + 缓存。
//

import SpriteKit

enum TextureStore {
    private static var cache: [String: SKTexture] = [:]

    /// 原版里地图用到、但素材包里没有对应图片的 8 个 tile。
    /// Java 版直接画 null（会崩），这里用长得最像的邻居顶上。
    private static let fallback: [Int: Int] = [
        115: 15,                            // 可通过的护栏 → 护栏
        119: 1, 129: 1,                     // 可通行的砖墙 → 砖墙
        301: 13, 302: 13, 303: 13,          // 跨层传送点 → 楼梯
        304: 13, 305: 13,
    ]

    /// tile 贴图。frame 传 1 或 2（原版每 0.5s 在两帧间整体切换）。
    static func tile(_ id: Int, frame: Int) -> SKTexture? {
        if frame == 2, let t = load("t\(id)b") { return t }
        if let t = load("t\(id)") { return t }
        if let alias = fallback[id] { return tile(alias, frame: frame) }
        return nil
    }

    static func named(_ name: String) -> SKTexture? {
        load(name)
    }

    private static func load(_ name: String) -> SKTexture? {
        if let hit = cache[name] { return hit }

        var image: PlatformImage?
        if let url = Bundle.main.url(forResource: name, withExtension: "png") {
            image = PlatformImage.loadPNG(at: url)
        }
        if image == nil {
            image = PlatformImage(named: name)
        }
        guard let image else { return nil }

        let texture = SKTexture(image: image)
        texture.filteringMode = .nearest      // 像素风不要插值
        cache[name] = texture
        return texture
    }
}
