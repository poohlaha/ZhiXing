//
//  NavigationAction.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import UIKit

/// 导航栏按钮配置
struct NavigationAction {
    /// SF Symbols 图标名称
    let imageName: String

    /// 按钮无障碍描述
    let accessibilityLabel: String

    /// 点击事件
    let action: () -> Void

    /// 图标大小
    var pointSize: CGFloat = 17

    /// 图标粗细
    var weight: UIImage.SymbolWeight = .regular

    /// 图标颜色
    var tintColor: UIColor = .label
}
