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
    ///   - leftAction: 左侧自定义按钮，不传则根据 showsBackButton 决定是否显示默认返回按钮
    ///   - showsBackButton: 非根页面是否显示默认返回按钮，默认 true
    ///   - rightActions: 右侧操作按钮
    ///   - rightCustomView: 右侧自定义视图（传入时优先于 rightActions）
    ///   - onBack: 自定义返回事件，不传则执行默认返回
    func setupCustomNavigationBar(
        title: String,
        leftAction: NavigationAction? = nil,
        showsBackButton: Bool = true,
        rightActions: [NavigationAction] = [],
        rightCustomView: UIView? = nil,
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
            showsBackButton: showsBackButton,
            rightActions: rightActions,
            rightCustomView: rightCustomView,
            onBack: onBack
        )
    }
}
