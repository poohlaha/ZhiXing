//
//  MainTabBarController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

// 底部 Tab 控制器
import UIKit

final class MainTabBarController: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()

        setupTabBar()
        setupViewControllers()
    }

    /// 配置底部 TabBar 外观，自动适配浅色和深色模式
    private func setupTabBar() {
        // 设置 TabBar 背景颜色
        tabBar.backgroundColor = .systemBackground

        // 设置选中状态颜色
        tabBar.tintColor = .systemBlue

        // 设置未选中状态颜色
        tabBar.unselectedItemTintColor = .secondaryLabel

        // 创建 TabBar 外观配置
        let appearance = UITabBarAppearance()

        // 使用系统默认背景效果，自动适配深浅色模式
        appearance.configureWithDefaultBackground()

        // 设置背景颜色
        appearance.backgroundColor = .systemBackground

        // 设置顶部细分割线颜色
        appearance.shadowColor = SettingsStyle.separatorColor

        // 设置选中图标和文字颜色
        appearance.stackedLayoutAppearance.selected.iconColor = .systemBlue
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [
            .foregroundColor: UIColor.systemBlue
        ]

        // 设置未选中图标和文字颜色
        appearance.stackedLayoutAppearance.normal.iconColor = .secondaryLabel
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor.secondaryLabel
        ]

        // 应用标准状态外观
        tabBar.standardAppearance = appearance

        // 应用滚动边缘外观
        tabBar.scrollEdgeAppearance = appearance
    }

    /// 初始化并配置底部四个 Tab 页面
    private func setupViewControllers() {
        // MARK: 首页

        // 创建首页控制器
        let home = createTab(
            title: "首页",
            image: "house",
            selectedImage: "house.fill"
        )

        // MARK: AI 助手

        // 创建 AI 助手控制器
        let assistant = createTab(
            title: "AI助手",
            image: "sparkles",
            selectedImage: "sparkles"
        )

        // MARK: 行情

        // 创建行情控制器
        let market = createTab(
            title: "行情",
            image: "chart.line.uptrend.xyaxis",
            selectedImage: "chart.line.uptrend.xyaxis"
        )

        // MARK: 我的

        // 创建真正的我的页面控制器
        let mineViewController = MineViewController()

        // 为我的页面创建导航控制器
        // 后续个人资料、通用设置等二级页面由这个导航控制器管理
        let mine = UINavigationController(
            rootViewController: mineViewController
        )

        // 设置我的 Tab 图标和标题
        mine.tabBarItem = UITabBarItem(
            title: "我的",
            image: UIImage(systemName: "person.crop.circle"),
            selectedImage: UIImage(systemName: "person.crop.circle.fill")
        )

        // MARK: 设置 Tab 顺序

        // 将四个页面按照指定顺序放入底部导航栏
        viewControllers = [
            home,
            assistant,
            market,
            mine
        ]

        // 默认进入首页
        selectedIndex = 3
    }

    private func createTab(
        title: String,
        image: String,
        selectedImage: String
    ) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .systemBackground
        controller.title = title

        controller.tabBarItem = UITabBarItem(
            title: title,
            image: UIImage(systemName: image),
            selectedImage: UIImage(systemName: selectedImage)
        )

        return UINavigationController(rootViewController: controller)
    }
}
