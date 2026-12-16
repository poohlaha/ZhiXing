//
//  AppTheme.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 预设主题色方案
struct AppThemeColorPreset: Equatable {
    let id: String
    let name: String
    let hex: String
    let subtitle: String

    var color: UIColor {
        AppTheme.color(fromHex: hex) ?? AppTheme.defaultColor
    }
}

/// 全局主题配色（统一维护，支持设置页动态更换预设或自定义主题色并持久化）
enum AppTheme {
    /// 主题色变更通知
    static let didChangeNotification = Notification.Name("ZhiXing.AppTheme.didChange")

    /// 默认经典薰衣草紫 (#6E6194)
    static let defaultPresetId = "lavender"
    static let customPresetId = "custom"
    static let defaultHex = "#6E6194"
    static let defaultColor = UIColor(red: 0.43, green: 0.38, blue: 0.58, alpha: 1)

    private static let presetIdKey = "ZhiXing.AppTheme.presetId.v1"
    private static let customHexKey = "ZhiXing.AppTheme.customHex.v1"

    /// 精选 8 套高质感主题色预设
    static let presets: [AppThemeColorPreset] = [
        AppThemeColorPreset(id: "lavender", name: "薰衣草紫", hex: "#6E6194", subtitle: "经典默认"),
        AppThemeColorPreset(id: "skyBlue", name: "晴空蓝", hex: "#2B6CB0", subtitle: "专业稳重"),
        AppThemeColorPreset(id: "emerald", name: "翡翠绿", hex: "#0E9B6E", subtitle: "清新护眼"),
        AppThemeColorPreset(id: "coral", name: "珊瑚红", hex: "#D94854", subtitle: "活力温暖"),
        AppThemeColorPreset(id: "amber", name: "琥珀橙", hex: "#D97706", subtitle: "明快焦糖"),
        AppThemeColorPreset(id: "indigo", name: "极客靛", hex: "#4F46E5", subtitle: "深邃科技"),
        AppThemeColorPreset(id: "rose", name: "玫瑰粉", hex: "#C24178", subtitle: "雅致柔和"),
        AppThemeColorPreset(id: "teal", name: "青黛绿", hex: "#0F766E", subtitle: "沉稳静谧"),
    ]

    /// 当前选中的预设 ID（"custom" 表示自定义颜色）
    static var currentPresetId: String {
        UserDefaults.standard.string(forKey: presetIdKey) ?? defaultPresetId
    }

    /// 当前生效的主题色 Hex（如 "#6E6194"）
    static var currentHex: String {
        if currentPresetId == customPresetId,
           let hex = UserDefaults.standard.string(forKey: customHexKey),
           color(fromHex: hex) != nil
        {
            return hex
        }
        return presets.first(where: { $0.id == currentPresetId })?.hex ?? defaultHex
    }

    /// 当前主题色展示名称（供设置页右侧显示）
    static var currentDisplayName: String {
        if currentPresetId == customPresetId {
            return "自定义"
        }
        return presets.first(where: { $0.id == currentPresetId })?.name ?? "薰衣草紫"
    }

    /// 全局主题主色（动态读取当前已选主题色）
    static var primaryColor: UIColor {
        color(fromHex: currentHex) ?? defaultColor
    }

    /// 应用预设主题色
    static func applyPreset(id: String) {
        let validId = presets.contains(where: { $0.id == id }) ? id : defaultPresetId
        UserDefaults.standard.set(validId, forKey: presetIdKey)
        notifyThemeChanged()
    }

    /// 应用自定义主题色
    static func applyCustomColor(_ color: UIColor) {
        let hex = hexString(from: color)
        UserDefaults.standard.set(customPresetId, forKey: presetIdKey)
        UserDefaults.standard.set(hex, forKey: customHexKey)
        notifyThemeChanged()
    }

    /// 恢复默认主题色
    static func resetToDefault() {
        UserDefaults.standard.set(defaultPresetId, forKey: presetIdKey)
        UserDefaults.standard.removeObject(forKey: customHexKey)
        notifyThemeChanged()
    }

    private static func notifyThemeChanged() {
        NotificationCenter.default.post(name: didChangeNotification, object: nil)
    }

    static func color(fromHex hex: String) -> UIColor? {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let rgb = UInt64(cleaned, radix: 16) else { return nil }
        let r = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(rgb & 0x0000FF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1)
    }

    static func hexString(from color: UIColor) -> String {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 1
        let resolved = color.resolvedColor(with: UITraitCollection.current)
        if !resolved.getRed(&r, green: &g, blue: &b, alpha: &a) {
            var w: CGFloat = 0
            resolved.getWhite(&w, alpha: &a)
            r = w
            g = w
            b = w
        }
        return String(
            format: "#%02X%02X%02X",
            Int(round(max(0, min(1, r)) * 255)),
            Int(round(max(0, min(1, g)) * 255)),
            Int(round(max(0, min(1, b)) * 255))
        )
    }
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
