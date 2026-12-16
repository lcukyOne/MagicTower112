//
//  TextFit.swift
//  对话框文字的换行与尺寸自适应。
//
//  为什么单独抽出来：SKLabelNode 不会自动换行，得自己按像素宽度断行；
//  而断行时必须用「跟 label 真正一致的字体」来量宽度。早先用系统字体量，
//  系统字体比 PingFangSC 窄一截，量出来塞得下、实际渲染就顶出边框了。
//  抽成独立类型后，单元测试可以逐句把 90 条台词都过一遍。
//

import Foundation
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

enum TextFit {

    /// 对话框内部可用宽度（盒子 880 宽，左边留 124 放头像，右边留 ~40）
    static let boxWidth: CGFloat = 880
    static let boxHeight: CGFloat = 380
    /// 正文左上角相对盒子中心的偏移（与 GameScene 里的摆放保持一致）
    static let textInsetX: CGFloat = 124
    static let textInsetTop: CGFloat = 76
    static let maxWidth: CGFloat = 660

    /// 正文字号从大到小挑一个能塞下的
    static let candidateSizes: [CGFloat] = [25, 23, 21, 19, 17]
    /// SKLabelNode 多行文本的行高约为字号的 1.28 倍（实测）
    static let lineHeightFactor: CGFloat = 1.28

    /// 正文可用高度：盒子高度 - 顶部留白 - 底部「轻点继续」那一行
    static var availableHeight: CGFloat {
        boxHeight - textInsetTop - 46
    }

    static func font(size: CGFloat) -> PlatformFont {
#if canImport(UIKit)
        return UIFont(name: "PingFangSC-Regular", size: size) ?? UIFont.systemFont(ofSize: size)
#else
        return NSFont(name: "PingFangSC-Regular", size: size) ?? NSFont.systemFont(ofSize: size)
#endif
    }

    static func width(_ text: String, size: CGFloat) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font(size: size)]).width
    }

    /// 按像素宽度断行，保留原文里的 \n（原版台词靠它分自然段）
    static func wrap(_ text: String, size: CGFloat, maxWidth: CGFloat = maxWidth) -> String {
        let attributes: [NSAttributedString.Key: Any] = [.font: font(size: size)]
        var lines: [String] = []
        for paragraph in text.components(separatedBy: "\n") {
            var line = ""
            for character in paragraph {
                let candidate = line + String(character)
                if (candidate as NSString).size(withAttributes: attributes).width > maxWidth,
                   !line.isEmpty {
                    lines.append(line)
                    line = String(character)
                } else {
                    line = candidate
                }
            }
            lines.append(line)
        }
        return lines.joined(separator: "\n")
    }

    /// 挑一个字号，让换行后的总高度不超过可用高度；返回换好行的文本 + 字号
    static func fit(_ text: String) -> (text: String, size: CGFloat) {
        var best = (text: wrap(text, size: candidateSizes.last!), size: candidateSizes.last!)
        for size in candidateSizes {
            let wrapped = wrap(text, size: size)
            let lines = CGFloat(wrapped.components(separatedBy: "\n").count)
            best = (text: wrapped, size: size)
            if lines * size * lineHeightFactor <= availableHeight { break }
        }
        return best
    }

    /// 换行后是否真的不会溢出（测试用）
    static func fits(_ text: String) -> Bool {
        let result = fit(text)
        let lines = result.text.components(separatedBy: "\n")
        let heightOK = CGFloat(lines.count) * result.size * lineHeightFactor <= availableHeight
        let widthOK = lines.allSatisfy { width($0, size: result.size) <= maxWidth + 0.5 }
        return heightOK && widthOK
    }
}
