//
//  SettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 「其他设置」页面控制器（精简零重复：已在「我的」直达的液态玻璃、皮肤中心、主题配色、深色模式、字体与缩放、悬浮盯盘不再重复出现）
final class SettingsViewController: UIViewController {
    // MARK: - 页面组件

    /// 设置页面公共布局
    private let settingsPageView = SettingsPageView()

    /// 第一组设置卡片（通知 / 首页卡片 / 动效与交互 / 通用设置）
    private let generalCardView = SettingsCardView()

    /// 第二组设置卡片（关于我们 / 反馈与投诉）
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
        logoutButton.setTitleColor(AppTheme.primaryColor, for: .normal)
    }

    // MARK: - 导航栏

    /// 设置统一导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "其他设置")
    }

    // MARK: - 页面布局

    private func setupUI() {
        setupPageView()
        setupGeneralCard()
        setupAboutCard()
        setupLogoutCard()
    }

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

    private func setupGeneralCard() {
        let items: [(title: String, icon: String, rightText: String)] = [
            ("新消息通知", "bell", ""),
            ("首页卡片", "rectangle.grid.1x2", ""),
            ("动效与交互", "sparkles", ""),
            ("通用设置", "gearshape", "安全 · 音效 · 存储"),
        ]

        for item in items {
            let row = SettingsRowView(title: item.title, icon: item.icon)
            if !item.rightText.isEmpty {
                row.setRightText(item.rightText)
            }
            row.onTap = { [weak self] in
                self?.handleGeneralSettingTap(item.title)
            }
            generalCardView.addRow(row)
        }

        settingsPageView.addCard(generalCardView)
    }

    // MARK: - 第二组设置卡片

    private func setupAboutCard() {
        let items: [(title: String, icon: String)] = [
            ("关于我们", "info.circle"),
            ("反馈与投诉", "message"),
        ]

        for item in items {
            let row = SettingsRowView(title: item.title, icon: item.icon)
            row.onTap = { [weak self] in
                self?.handleAboutSettingTap(item.title)
            }
            aboutCardView.addRow(row)
        }

        settingsPageView.addCard(aboutCardView)
    }

    // MARK: - 退出登录

    private func setupLogoutCard() {
        logoutButton.setTitle("退出登录", for: .normal)
        logoutButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        logoutButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        logoutButton.heightAnchor.constraint(equalToConstant: 54).isActive = true
        logoutButton.addTarget(self, action: #selector(logoutButtonTapped), for: .touchUpInside)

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

    private func handleGeneralSettingTap(_ title: String) {
        switch title {
        case "新消息通知":
            navigationController?.pushViewController(NotificationSettingsViewController(), animated: true)

        case "首页卡片":
            navigationController?.pushViewController(HomeCardManageViewController(), animated: true)

        case "动效与交互":
            navigationController?.pushViewController(InteractionStyleSettingsViewController(), animated: true)

        case "通用设置":
            navigationController?.pushViewController(GeneralSettingsViewController(), animated: true)

        default:
            break
        }
    }

    private func handleAboutSettingTap(_ title: String) {
        switch title {
        case "关于我们":
            navigationController?.pushViewController(AboutViewController(), animated: true)

        case "反馈与投诉":
            navigationController?.pushViewController(FeedbackViewController(), animated: true)

        default:
            break
        }
    }
}
