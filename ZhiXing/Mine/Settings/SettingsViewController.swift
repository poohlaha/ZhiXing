//
//  SettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 设置页面控制器
/// 使用公共设置组件展示各项设置入口
final class SettingsViewController: UIViewController {
    // MARK: - 页面组件

    /// 设置页面公共布局
    private let settingsPageView = SettingsPageView()

    /// 第一组设置卡片
    private let generalCardView = SettingsCardView()

    /// 主题色设置行（用于动态刷新右侧当前主题色名称）
    private var themeColorRow: SettingsRowView?

    /// 第二组设置卡片
    private let aboutCardView = SettingsCardView()

    /// 底部退出登录卡片
    private let logoutCardView = SettingsCardView()

    /// 退出登录按钮
    private let logoutButton = UIButton(type: .system)

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupNavigationBar()
        setupUI()
    }

    /// 页面即将显示时显示导航栏
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        themeColorRow?.setRightText(AppTheme.currentDisplayName)
        logoutButton.setTitleColor(AppTheme.primaryColor, for: .normal)
    }

    // MARK: - 导航栏

    /// 设置统一导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "设置")
    }

    // MARK: - 页面布局

    /// 初始化页面
    private func setupUI() {
        setupPageView()
        setupGeneralCard()
        setupAboutCard()
        setupLogoutCard()
    }

    /// 添加公共页面布局
    private func setupPageView() {
        settingsPageView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(settingsPageView)

        NSLayoutConstraint.activate([
            settingsPageView.topAnchor.constraint(equalTo: view.topAnchor),
            settingsPageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            settingsPageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            settingsPageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    // MARK: - 第一组设置卡片

    /// 创建新消息通知、皮肤中心、主题色和通用设置
    private func setupGeneralCard() {
        let items: [(title: String, icon: String)] = [
            ("新消息通知", "bell"),
            ("皮肤中心", "paintpalette"),
            ("主题色", "swatchpalette"),
            ("悬浮盯盘", "waveform.path.ecg"),
            ("首页卡片", "rectangle.grid.1x2"),
            ("动效与交互", "sparkles"),
            ("通用设置", "gearshape"),
        ]

        for (index, item) in items.enumerated() {
            let row = SettingsRowView(
                title: item.title,
                icon: item.icon
            )

            if item.title == "主题色" {
                themeColorRow = row
                row.setRightText(AppTheme.currentDisplayName)
            }

            row.onTap = { [weak self] in
                self?.handleGeneralSettingTap(item.title)
            }

            generalCardView.addRow(row)

            if index < items.count - 1 {
                generalCardView.addSeparator()
            }
        }

        settingsPageView.addCard(generalCardView)
    }

    // MARK: - 第二组设置卡片

    /// 创建关于我们和反馈与投诉
    private func setupAboutCard() {
        let items: [(title: String, icon: String)] = [
            ("关于我们", "info.circle"),
            ("反馈与投诉", "message"),
        ]

        for (index, item) in items.enumerated() {
            let row = SettingsRowView(
                title: item.title,
                icon: item.icon
            )

            row.onTap = { [weak self] in
                self?.handleAboutSettingTap(item.title)
            }

            aboutCardView.addRow(row)

            if index < items.count - 1 {
                aboutCardView.addSeparator()
            }
        }

        settingsPageView.addCard(aboutCardView)
    }

    // MARK: - 退出登录

    /// 创建底部退出登录按钮
    private func setupLogoutCard() {
        logoutButton.setTitle("退出登录", for: .normal)
        logoutButton.setTitleColor(AppTheme.primaryColor, for: .normal)

        logoutButton.titleLabel?.font = .systemFont(
            ofSize: 16,
            weight: .medium
        )

        logoutButton.heightAnchor.constraint(
            equalToConstant: 54
        ).isActive = true

        logoutButton.addTarget(
            self,
            action: #selector(logoutButtonTapped),
            for: .touchUpInside
        )

        logoutCardView.addRow(logoutButton)

        settingsPageView.addCard(logoutCardView)
    }

    @objc private func logoutButtonTapped() {
        let alert = UIAlertController(
            title: "退出登录",
            message: "确定要退出当前账号吗？",
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(
            UIAlertAction(title: "退出", style: .destructive) { _ in
                AuthSessionManager.shared.logout()
            }
        )

        present(alert, animated: true)
    }

    // MARK: - 设置入口事件

    /// 处理第一组设置入口点击
    private func handleGeneralSettingTap(_ title: String) {
        switch title {
        case "新消息通知":
            let notificationVC = NotificationSettingsViewController()
            navigationController?.pushViewController(
                notificationVC,
                animated: true
            )

        case "皮肤中心":
            let skinVC = SkinCenterViewController()
            navigationController?.pushViewController(
                skinVC,
                animated: true
            )

        case "主题色":
            let themeVC = ThemeColorSettingsViewController()
            navigationController?.pushViewController(
                themeVC,
                animated: true
            )

        case "悬浮盯盘":
            let monitorVC = FloatingMonitorManageViewController()
            navigationController?.pushViewController(
                monitorVC,
                animated: true
            )

        case "首页卡片":
            let cardsVC = HomeCardManageViewController()
            navigationController?.pushViewController(
                cardsVC,
                animated: true
            )

        case "动效与交互":
            let styleVC = InteractionStyleSettingsViewController()
            navigationController?.pushViewController(
                styleVC,
                animated: true
            )

        case "通用设置":
            // 打开通用设置页面
            let generalVC = GeneralSettingsViewController()
            navigationController?.pushViewController(
                generalVC,
                animated: true
            )

        default:
            break
        }
    }

    /// 处理第二组设置入口点击
    private func handleAboutSettingTap(_ title: String) {
        switch title {
        case "关于我们":
            let aboutVC = AboutViewController()
            navigationController?.pushViewController(aboutVC, animated: true)

        case "反馈与投诉":
            let feedbackVC = FeedbackViewController()
            navigationController?.pushViewController(feedbackVC, animated: true)

        default:
            break
        }
    }
}
