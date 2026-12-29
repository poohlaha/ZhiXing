//
//  GeneralSettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import LocalAuthentication
import UIKit

/// 通用设置页面控制器（保留安全、音效、存储；深色模式与字体缩放已提升至「我的」页直达）
final class GeneralSettingsViewController: UIViewController {
    // MARK: - 页面组件

    /// 通用设置页面公共布局
    private let settingsPageView = SettingsPageView()

    /// 安全设置卡片（设备支持生物识别时展示）
    private let securityCardView = SettingsCardView()

    /// 音效与存储卡片
    private let otherCardView = SettingsCardView()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupNavigationBar()
        setupUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "通用设置")
    }

    // MARK: - 页面布局

    private func setupUI() {
        setupPageView()
        setupSecurityCardIfSupported()
        setupOtherCard()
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

    // MARK: - 安全设置卡片

    private func setupSecurityCardIfSupported() {
        guard let biometricInfo = getBiometricInfo() else { return }

        let biometricRow = SettingsRowView(
            title: biometricInfo.title,
            icon: biometricInfo.icon
        )
        biometricRow.onTap = { [weak self] in
            self?.handleGeneralSettingTap("biometric")
        }
        securityCardView.addRow(biometricRow)
        settingsPageView.addCard(securityCardView)
    }

    // MARK: - 音效与存储卡片

    private func setupOtherCard() {
        let refreshSoundEnabled = RefreshSoundManager.shared.isEnabled

        let refreshSoundRow = SettingsRowView(
            title: "刷新音效",
            icon: "speaker.wave.2",
            isOn: refreshSoundEnabled
        )
        refreshSoundRow.onSwitchChanged = { isOn in
            RefreshSoundManager.shared.isEnabled = isOn
            if isOn {
                RefreshSoundManager.shared.playRefreshSound()
            }
        }
        otherCardView.addRow(refreshSoundRow)

        let storageRow = SettingsRowView(
            title: "存储空间管理",
            icon: "internaldrive"
        )
        storageRow.onTap = { [weak self] in
            self?.handleGeneralSettingTap("storage")
        }
        otherCardView.addRow(storageRow)

        settingsPageView.addCard(otherCardView)
    }

    // MARK: - 生物识别能力

    private func getBiometricInfo() -> (title: String, icon: String)? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        ) else {
            return nil
        }

        switch context.biometryType {
        case .faceID:
            return ("面容 ID 安全", "faceid")
        case .touchID:
            return ("触控 ID 安全", "touchid")
        case .none:
            return nil
        default:
            return ("生物识别安全", "faceid")
        }
    }

    // MARK: - 设置入口事件

    private func handleGeneralSettingTap(_ action: String) {
        switch action {
        case "biometric":
            navigationController?.pushViewController(BiometricSecurityViewController(), animated: true)

        case "storage":
            navigationController?.pushViewController(StorageManagementViewController(), animated: true)

        default:
            break
        }
    }
}
