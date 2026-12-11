//
//  GeneralSettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import LocalAuthentication
import UIKit

/// 通用设置页面控制器
final class GeneralSettingsViewController: UIViewController {
    // MARK: - 页面组件

    /// 通用设置页面公共布局
    private let settingsPageView = SettingsPageView()

    /// 基础设置卡片
    private let generalCardView = SettingsCardView()

    /// 其他设置卡片
    private let otherCardView = SettingsCardView()

    /// 字体大小设置行，用于更新右侧状态文字
    private var fontSizeRow: SettingsRowView?

    /// 深色模式设置行，用于更新右侧状态文字
    private var darkModeRow: SettingsRowView?

    /// 刷新音效本地保存键
    private let refreshSoundKey = "refreshSoundEnabled"

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupNavigationBar()
        setupUI()
    }

    // MARK: - 导航栏

    /// 设置统一导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "通用设置")
    }

    // MARK: - 页面布局

    /// 初始化页面布局
    private func setupUI() {
        setupPageView()
        setupGeneralCard()
        setupOtherCard()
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

    // MARK: - 第一张卡片

    /// 创建字体大小、深色模式和生物识别安全入口
    private func setupGeneralCard() {
        let items: [(title: String, icon: String, action: String)] = [
            ("字体大小", "textformat.size", "fontSize"),
            ("深色模式", "moon", "appearance"),
        ]

        for item in items {
            let row = SettingsRowView(
                title: item.title,
                icon: item.icon
            )

            // 保存字体大小和深色模式设置行，方便后续刷新状态
            if item.action == "fontSize" {
                fontSizeRow = row
            } else if item.action == "appearance" {
                darkModeRow = row
            }

            row.onTap = { [weak self] in
                self?.handleGeneralSettingTap(item.action)
            }

            addRow(row, to: generalCardView)
        }

        // 检测设备支持的生物识别类型
        if let biometricInfo = getBiometricInfo() {
            // 创建生物识别安全入口
            let biometricRow = SettingsRowView(
                title: biometricInfo.title,
                icon: biometricInfo.icon
            )

            // 设置点击事件
            biometricRow.onTap = { [weak self] in
                self?.handleGeneralSettingTap("biometric")
            }

            // 添加到通用设置卡片
            generalCardView.addRow(biometricRow)
        }
        settingsPageView.addCard(generalCardView)
    }

    // MARK: - 第二张卡片

    /// 创建刷新音效和存储空间管理入口
    private func setupOtherCard() {
        // 读取本地保存的刷新音效状态
        // 第一次使用时默认开启
        let refreshSoundEnabled: Bool

        if UserDefaults.standard.object(forKey: refreshSoundKey) == nil {
            refreshSoundEnabled = true
        } else {
            refreshSoundEnabled = UserDefaults.standard.bool(
                forKey: refreshSoundKey
            )
        }

        // 刷新音效开关行
        let refreshSoundRow = SettingsRowView(
            title: "刷新音效",
            icon: "speaker.wave.2",
            isOn: refreshSoundEnabled
        )

        // 保存用户修改后的开关状态
        refreshSoundRow.onSwitchChanged = { [weak self] isOn in
            guard let self = self else { return }

            UserDefaults.standard.set(
                isOn,
                forKey: self.refreshSoundKey
            )
        }

        addRow(refreshSoundRow, to: otherCardView)

        // 存储空间管理入口
        let storageRow = SettingsRowView(
            title: "存储空间管理",
            icon: "internaldrive"
        )

        storageRow.onTap = { [weak self] in
            self?.handleGeneralSettingTap("storage")
        }

        addRow(storageRow, to: otherCardView)

        settingsPageView.addCard(otherCardView)
    }

    // MARK: - 公共行布局

    /// 向卡片添加设置行，并在行之间添加分割线
    private func addRow(_ row: SettingsRowView, to card: SettingsCardView) {
        card.addRow(row)
    }

    // MARK: - 生物识别能力

    /// 获取设备支持的生物识别类型
    private func getBiometricInfo() -> (title: String, icon: String)? {
        // 创建系统生物识别验证对象
        let context = LAContext()

        // 保存系统检测错误
        var error: NSError?

        // 判断设备是否支持并已设置生物识别
        guard context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        ) else {
            return nil
        }

        // 根据系统返回的生物识别类型设置名称和图标
        switch context.biometryType {
        case .faceID:
            return ("Face ID 安全", "faceid")

        case .touchID:
            return ("指纹安全", "touchid")

        case .none:
            return nil

        @unknown default:
            return nil
        }
    }

    // MARK: - 设置入口事件

    /// 处理通用设置入口点击
    private func handleGeneralSettingTap(_ action: String) {
        switch action {
        case "fontSize":
            // 打开字体大小设置页面
            let fontSizeVC = FontSizeSettingsViewController()
            navigationController?.pushViewController(
                fontSizeVC,
                animated: true
            )

        case "appearance":
            // 打开深色模式设置页面
            let darkModeVC = DarkModeSettingsViewController()
            navigationController?.pushViewController(
                darkModeVC,
                animated: true
            )

        case "biometric":
            // 打开生物识别安全设置页面
            let biometricVC = BiometricSecurityViewController()

            navigationController?.pushViewController(
                biometricVC,
                animated: true
            )

        case "storage":
            // 打开存储空间管理页面
            let storageVC = StorageManagementViewController()
            navigationController?.pushViewController(
                storageVC,
                animated: true
            )

        default:
            break
        }
    }

    /// 刷新字体大小设置行的状态文字
    private func updateFontSizeStatus() {
        fontSizeRow?.setRightText(AppFontManager.shared.currentLevelName)
    }

    /// 刷新深色模式设置行的状态文字
    private func updateDarkModeStatus() {
        // 获取是否跟随系统
        let followSystem = UserDefaults.standard.bool(
            forKey: "appFollowSystemDarkMode"
        )

        // 获取手动深色模式状态
        let darkModeEnabled = UserDefaults.standard.bool(
            forKey: "appDarkModeEnabled"
        )

        // 判断当前实际生效的外观
        let isDarkModeEnabled: Bool

        if followSystem {
            // 跟随系统时，读取当前窗口实际外观
            guard let window = view.window else {
                return
            }

            isDarkModeEnabled = window.traitCollection.userInterfaceStyle == .dark
        } else {
            // 手动模式时，读取用户保存的设置
            isDarkModeEnabled = darkModeEnabled
        }

        // 更新右侧状态文字
        darkModeRow?.setRightText(
            isDarkModeEnabled ? "已开启" : "已关闭"
        )
    }

    /// 页面即将显示时刷新设置状态
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        updateFontSizeStatus()
        updateDarkModeStatus()
    }

    /// 页面完全显示后刷新状态，确保能够读取到当前窗口
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        updateDarkModeStatus()
    }

    /// 系统外观发生变化时刷新深色模式状态
    override func traitCollectionDidChange(
        _ previousTraitCollection: UITraitCollection?
    ) {
        super.traitCollectionDidChange(previousTraitCollection)

        // 只有颜色外观发生变化时才刷新
        if traitCollection.hasDifferentColorAppearance(
            comparedTo: previousTraitCollection
        ) {
            updateDarkModeStatus()
        }
    }
}
