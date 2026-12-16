//
//  Platform.swift
//  同一份源码要同时编 iOS 和 macOS，这里把两端类型名对齐。
//

#if canImport(UIKit)
import UIKit
typealias PlatformImage = UIImage
typealias PlatformFont = UIFont
#else
import AppKit
typealias PlatformImage = NSImage
typealias PlatformFont = NSFont
#endif

extension PlatformImage {
    /// 从磁盘 PNG 载入（两端初始化器名字不一样，这里包一层）
    static func loadPNG(at url: URL) -> PlatformImage? {
        #if canImport(UIKit)
        return UIImage(contentsOfFile: url.path)
        #else
        return NSImage(contentsOf: url)
        #endif
    }
}
