//
//  UIViewController+Navigation.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// UIViewController 导航栏公共扩展
extension UIViewController {
    /// 设置统一的自定义导航栏
    /// - Parameter title: 当前页面标题
    func setupCustomNavigationBar(title: String) {
        self.title = title

        // 配置导航栏外观，自动适配浅色和深色模式
        let appearance = UINavigationBarAppearance()

        // 使用系统默认导航栏背景效果
        appearance.configureWithDefaultBackground()

        // 设置导航栏背景颜色
        appearance.backgroundColor = .systemBackground

        // 设置导航栏标题颜色
        appearance.titleTextAttributes = [
            .foregroundColor: UIColor.label
        ]

        // 设置导航栏标准状态外观
        navigationController?.navigationBar.standardAppearance = appearance

        // 设置导航栏滚动边缘外观
        navigationController?.navigationBar.scrollEdgeAppearance = appearance

        // 设置导航栏横屏紧凑状态外观
        navigationController?.navigationBar.compactAppearance = appearance

        // 隐藏系统默认返回按钮
        navigationItem.hidesBackButton = true

        // 创建自定义返回按钮
        let backButton = UIButton(type: .system)

        // 使用细线返回箭头
        let config = UIImage.SymbolConfiguration(
            pointSize: 20,
            weight: .light
        )

        let image = UIImage(
            systemName: "chevron.left",
            withConfiguration: config
        )

        backButton.setImage(image, for: .normal)
        backButton.tintColor = .label

        // 设置按钮尺寸
        backButton.frame = CGRect(
            x: 0,
            y: 0,
            width: 36,
            height: 44
        )

        // 绑定统一返回事件
        backButton.addTarget(
            self,
            action: #selector(customNavigationBack),
            for: .touchUpInside
        )

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            customView: backButton
        )
    }

    /// 统一返回上一个页面
    @objc private func customNavigationBack() {
        navigationController?.popViewController(animated: true)
    }
}
