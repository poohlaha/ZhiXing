//
//  AppTheme.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 全局主题配色（统一维护，后续调整主题色只需修改此处）
enum AppTheme {
    /// 全局主题主色（低饱和度薰衣草紫，#6E6194）
    static let primaryColor = UIColor(
        red: 0.43,
        green: 0.38,
        blue: 0.58,
        alpha: 1
    )
}

extension UIButton {
    /// iOS 15+ 无弃用警告的内边距设置，保留按钮原有字体、前景色与圆角背景
    func applyContentInsets(_ insets: UIEdgeInsets) {
        let savedFont = titleLabel?.font
        let savedNormalColor = titleColor(for: .normal)
        var cfg = configuration ?? .plain()
        cfg.contentInsets = NSDirectionalEdgeInsets(
            top: insets.top,
            leading: insets.left,
            bottom: insets.bottom,
            trailing: insets.right
        )
        cfg.background.backgroundColor = .clear
        cfg.background.cornerRadius = 0
        if let savedFont {
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = savedFont
                return out
            }
        }
        if let savedNormalColor {
            cfg.baseForegroundColor = savedNormalColor
        }
        configuration = cfg
    }

    /// 兼容 UIButton.Configuration 的前景色动态更新
    func applyForegroundColor(_ color: UIColor) {
        if var cfg = configuration {
            cfg.baseForegroundColor = color
            configuration = cfg
        } else {
            setTitleColor(color, for: .normal)
        }
    }
}
