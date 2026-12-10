//
//  UIViewController+Navigation.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import UIKit

extension UIViewController {
    /// 配置公共导航栏
    ///
    /// - Parameters:
    ///   - title: 导航栏标题
    ///   - leftAction: 左侧自定义按钮，不传则使用默认返回按钮
    ///   - rightActions: 右侧操作按钮
    ///   - onBack: 自定义返回事件，不传则执行默认返回
    func setupCustomNavigationBar(
        title: String,
        leftAction: NavigationAction? = nil,
        rightActions: [NavigationAction] = [],
        onBack: (() -> Void)? = nil
    ) {
        guard let commonNavigation =
            navigationController as? CommonNavigationController
        else {
            assertionFailure(
                "当前页面没有使用 CommonNavigationController"
            )
            return
        }

        commonNavigation.configureNavigationBar(
            for: self,
            title: title,
            leftAction: leftAction,
            rightActions: rightActions,
            onBack: onBack
        )
    }
}
