//
//  AppFontManager.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import ObjectiveC.runtime
import UIKit
import WebKit

private enum AppFontAssociatedKeys {
    static var baseFont: UInt8 = 0
    static var ignoresScaling: UInt8 = 0
}

extension UIView {
    /// 标记当前视图及其子视图是否忽略全局字体缩放
    var ignoresAppFontScaling: Bool {
        get {
            (objc_getAssociatedObject(
                self,
                &AppFontAssociatedKeys.ignoresScaling
            ) as? Bool) ?? false
        }
        set {
            objc_setAssociatedObject(
                self,
                &AppFontAssociatedKeys.ignoresScaling,
                newValue,
                .OBJC_ASSOCIATION_RETAIN_NONATOMIC
            )
        }
    }

    fileprivate var appBaseFont: UIFont? {
        get {
            objc_getAssociatedObject(
                self,
                &AppFontAssociatedKeys.baseFont
            ) as? UIFont
        }
        set {
            objc_setAssociatedObject(
                self,
                &AppFontAssociatedKeys.baseFont,
                newValue,
                .OBJC_ASSOCIATION_RETAIN_NONATOMIC
            )
        }
    }
}

/// 全局字体大小管理器
/// 统一读取、保存用户选择的字体档位，并将缩放应用到全 App 的原生界面
final class AppFontManager {
    static let shared = AppFontManager()

    /// 字体大小变化通知
    static let didChangeNotification = Notification.Name("AppFontSizeDidChange")

    /// 本地存储键（与字体大小设置页保持一致）
    private let fontSizeKey = "appFontSizeLevel"

    /// 五档基准预览字号（标准档位为 16）
    let fontSizes: [CGFloat] = [13, 14, 16, 18, 20]

    /// 五档字体名称
    let fontSizeNames = ["小", "较小", "标准", "较大", "大"]

    /// 标准档位字号
    private let standardFontSize: CGFloat = 16

    /// 当前字体档位（0...4，默认标准档位 2）
    var currentLevel: Int {
        didSet {
            let clamped = min(max(currentLevel, 0), fontSizes.count - 1)

            if currentLevel != clamped {
                currentLevel = clamped
                return
            }

            UserDefaults.standard.set(currentLevel, forKey: fontSizeKey)

            guard oldValue != currentLevel else {
                return
            }

            NotificationCenter.default.post(
                name: Self.didChangeNotification,
                object: self
            )

            applyToAllWindows()
        }
    }

    /// 当前档位名称（默认“标准”）
    var currentLevelName: String {
        fontSizeNames[currentLevel]
    }

    /// 当前缩放比例（标准档位为 1.0）
    var scaleFactor: CGFloat {
        fontSizes[currentLevel] / standardFontSize
    }

    private init() {
        if UserDefaults.standard.object(forKey: fontSizeKey) == nil {
            currentLevel = 2
        } else {
            let saved = UserDefaults.standard.integer(forKey: fontSizeKey)
            currentLevel = min(max(saved, 0), fontSizes.count - 1)
        }
    }

    /// 按当前档位缩放指定字号
    func scaledSize(_ baseSize: CGFloat) -> CGFloat {
        (baseSize * scaleFactor * 2).rounded() / 2
    }

    /// 按当前档位缩放指定字体（保留原有字重与字体特性）
    func scaledFont(from baseFont: UIFont) -> UIFont {
        let targetSize = scaledSize(baseFont.pointSize)
        return baseFont.withSize(targetSize)
    }

    /// 将当前字体档位立即应用到所有已连接的窗口
    func applyToAllWindows() {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }

        for scene in scenes {
            for window in scene.windows {
                apply(to: window)
            }
        }
    }

    /// 递归将当前字体缩放应用到指定视图树
    func apply(to rootView: UIView?) {
        guard let rootView = rootView,
              !rootView.ignoresAppFontScaling
        else {
            return
        }

        // 跳过系统导航栏、TabBar 内部视图及 WebView 内部视图
        if rootView is UINavigationBar ||
            rootView is UITabBar ||
            rootView is WKWebView
        {
            return
        }

        if let label = rootView as? UILabel {
            applyFont(to: label)
        } else if let textField = rootView as? UITextField {
            applyFont(to: textField)
        } else if let textView = rootView as? UITextView {
            applyFont(to: textView)
        } else if let button = rootView as? UIButton {
            applyFont(to: button)
        }

        for subview in rootView.subviews {
            apply(to: subview)
        }
    }

    // MARK: - 控件字体更新

    private func applyFont(to label: UILabel) {
        if let parentButton = label.superview as? UIButton,
           parentButton.configuration != nil
        {
            return
        }

        if label.appBaseFont == nil {
            label.appBaseFont = label.font
        }

        guard let baseFont = label.appBaseFont else {
            return
        }

        let newFont = scaledFont(from: baseFont)

        if label.font != newFont {
            label.font = newFont
            label.invalidateIntrinsicContentSize()
        }
    }

    private func applyFont(to textField: UITextField) {
        if textField.appBaseFont == nil {
            textField.appBaseFont = textField.font
        }

        guard let baseFont = textField.appBaseFont else {
            return
        }

        let newFont = scaledFont(from: baseFont)

        if textField.font != newFont {
            textField.font = newFont
            textField.invalidateIntrinsicContentSize()
        }
    }

    private func applyFont(to textView: UITextView) {
        if textView.appBaseFont == nil {
            textView.appBaseFont = textView.font
        }

        guard let baseFont = textView.appBaseFont else {
            return
        }

        let newFont = scaledFont(from: baseFont)

        if textView.font != newFont {
            textView.font = newFont
            textView.invalidateIntrinsicContentSize()
        }
    }

    private func applyFont(to button: UIButton) {
        // 使用 UIButton.Configuration 的按钮由其配置自身控制，避免覆盖自定义样式
        guard button.configuration == nil,
              let titleLabel = button.titleLabel
        else {
            return
        }

        if titleLabel.appBaseFont == nil {
            titleLabel.appBaseFont = titleLabel.font
        }

        guard let baseFont = titleLabel.appBaseFont else {
            return
        }

        let newFont = scaledFont(from: baseFont)

        if titleLabel.font != newFont {
            titleLabel.font = newFont
            button.invalidateIntrinsicContentSize()
        }
    }
}
