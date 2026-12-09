//
//  SettingsStyle.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 设置页面统一样式
enum SettingsStyle {
    // MARK: - 页面背景

    /// 设置页面统一浅灰背景
    /// 设置页面背景颜色，自动适配浅色和深色模式
    static let pageBackgroundColor = UIColor.systemGroupedBackground

    /// 设置卡片背景颜色，自动适配浅色和深色模式
    static let cardBackgroundColor = UIColor.secondarySystemGroupedBackground

    /// 卡片圆角
    static let cardCornerRadius: CGFloat = 14

    /// 卡片左右边距
    static let cardHorizontalMargin: CGFloat = 16

    /// 页面顶部间距
    static let pageTopSpacing: CGFloat = 16

    /// 卡片之间的间距
    static let cardSpacing: CGFloat = 16

    // MARK: - 设置行样式

    /// 设置行高度
    static let rowHeight: CGFloat = 58

    /// 设置行图标尺寸
    static let iconSize: CGFloat = 22

    /// 图标左侧间距
    static let iconLeadingSpacing: CGFloat = 18

    /// 图标与标题之间的间距
    static let iconTitleSpacing: CGFloat = 14

    /// 右侧箭头右边距
    static let arrowTrailingSpacing: CGFloat = 16

    /// 设置标题字体
    static let titleFont = UIFont.systemFont(ofSize: 16)

    /// 设置图标颜色
    static let iconColor = UIColor.secondaryLabel

    /// 设置箭头颜色
    static let arrowColor = UIColor.tertiaryLabel

    /// 设置页面左右边距
    static let pageHorizontalSpacing: CGFloat = 16

    // MARK: - 分割线

    /// 设置卡片分割线颜色，自动适配浅色和深色模式
    static let separatorColor = UIColor { traitCollection in
        if traitCollection.userInterfaceStyle == .dark {
            return UIColor.white.withAlphaComponent(0.12)
        } else {
            return UIColor.black.withAlphaComponent(0.08)
        }
    }

    /// 分割线高度
    static let separatorHeight: CGFloat = 0.5

    // MARK: - 页面底部

    /// 页面底部留白
    static let pageBottomSpacing: CGFloat = 24
}
