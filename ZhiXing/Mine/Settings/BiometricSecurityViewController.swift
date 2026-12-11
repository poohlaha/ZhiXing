//
//  BiometricSecurityViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

//
//  BiometricSecurityViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import LocalAuthentication
import UIKit

/// 生物识别安全设置页面
final class BiometricSecurityViewController: UIViewController {
    // MARK: - 配置

    /// 生物识别开关保存键
    private let biometricEnabledKey = "appBiometricSecurityEnabled"

    // MARK: - 控件

    /// 页面滚动视图
    private let scrollView = UIScrollView()

    /// 页面内容容器
    private let contentView = UIView()

    /// 生物识别设置卡片
    private let securityCardView = UIView()

    /// 生物识别标题
    private let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "Face ID"
        label.font = .systemFont(ofSize: 16, weight: .medium)
        label.textColor = .label
        return label
    }()

    /// 生物识别说明
    private let descriptionLabel: UILabel = {
        let label = UILabel()
        label.text = "开启后，打开 App 时可通过 Face ID 保护隐私安全"
        label.font = .systemFont(ofSize: 13)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        return label
    }()

    /// 生物识别开关
    private lazy var biometricSwitch: UISwitch = {
        let control = UISwitch()
        control.onTintColor = .systemBlue
        control.addTarget(
            self,
            action: #selector(biometricSwitchChanged(_:)),
            for: .valueChanged
        )
        return control
    }()

    /// 后台验证规则说明
    private let timeoutDescriptionLabel: UILabel = {
        let label = UILabel()
        label.text = "当 App 在后台停留超过 15 分钟，再次打开时需要重新进行 Face ID 验证"
        label.font = .systemFont(ofSize: 13)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        return label
    }()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        setupView()
        setupNavigationBar()
        setupLayout()
        updateSwitchState()
    }

    // MARK: - 页面初始化

    /// 设置页面背景
    private func setupView() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor
    }

    /// 设置导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "生物识别安全")
    }

    // MARK: - 页面布局

    /// 创建页面布局
    private func setupLayout() {
        // 添加滚动视图
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)

        // 添加设置卡片
        contentView.addSubview(securityCardView)

        // 添加卡片控件
        securityCardView.addSubview(titleLabel)
        securityCardView.addSubview(descriptionLabel)
        securityCardView.addSubview(biometricSwitch)

        // 添加后台验证说明
        contentView.addSubview(timeoutDescriptionLabel)

        // 关闭自动布局转换
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        securityCardView.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        descriptionLabel.translatesAutoresizingMaskIntoConstraints = false
        biometricSwitch.translatesAutoresizingMaskIntoConstraints = false
        timeoutDescriptionLabel.translatesAutoresizingMaskIntoConstraints = false

        // 设置卡片样式
        securityCardView.backgroundColor = .secondarySystemGroupedBackground
        securityCardView.layer.cornerRadius = 14
        securityCardView.clipsToBounds = true

        NSLayoutConstraint.activate([
            // 滚动视图布局
            scrollView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            scrollView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            scrollView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            scrollView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            ),

            // 内容容器布局
            contentView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor
            ),
            contentView.leadingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.leadingAnchor
            ),
            contentView.trailingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.trailingAnchor
            ),
            contentView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor
            ),
            contentView.widthAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.widthAnchor
            ),

            // 设置卡片布局
            securityCardView.topAnchor.constraint(
                equalTo: contentView.topAnchor,
                constant: 16
            ),
            securityCardView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: 16
            ),
            securityCardView.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -16
            ),

            // 标题布局
            titleLabel.topAnchor.constraint(
                equalTo: securityCardView.topAnchor,
                constant: 18
            ),
            titleLabel.leadingAnchor.constraint(
                equalTo: securityCardView.leadingAnchor,
                constant: 16
            ),
            titleLabel.trailingAnchor.constraint(
                lessThanOrEqualTo: biometricSwitch.leadingAnchor,
                constant: -12
            ),

            // 说明文字布局
            descriptionLabel.topAnchor.constraint(
                equalTo: titleLabel.bottomAnchor,
                constant: 8
            ),
            descriptionLabel.leadingAnchor.constraint(
                equalTo: titleLabel.leadingAnchor
            ),
            descriptionLabel.trailingAnchor.constraint(
                equalTo: titleLabel.trailingAnchor
            ),
            descriptionLabel.bottomAnchor.constraint(
                equalTo: securityCardView.bottomAnchor,
                constant: -18
            ),

            // 开关布局
            biometricSwitch.centerYAnchor.constraint(
                equalTo: securityCardView.centerYAnchor
            ),
            biometricSwitch.trailingAnchor.constraint(
                equalTo: securityCardView.trailingAnchor,
                constant: -16
            ),

            // 后台验证说明布局
            timeoutDescriptionLabel.topAnchor.constraint(
                equalTo: securityCardView.bottomAnchor,
                constant: 14
            ),
            timeoutDescriptionLabel.leadingAnchor.constraint(
                equalTo: securityCardView.leadingAnchor,
                constant: 4
            ),
            timeoutDescriptionLabel.trailingAnchor.constraint(
                equalTo: securityCardView.trailingAnchor,
                constant: -4
            ),
            timeoutDescriptionLabel.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -16
            ),
        ])
    }

    // MARK: - 开关状态

    /// 根据本地保存状态更新开关
    private func updateSwitchState() {
        let isEnabled = UserDefaults.standard.bool(
            forKey: biometricEnabledKey
        )

        biometricSwitch.setOn(isEnabled, animated: false)
    }

    /// 处理生物识别开关变化
    @objc private func biometricSwitchChanged(_ sender: UISwitch) {
        // 暂存用户希望切换到的状态
        let targetState = sender.isOn

        // 先恢复原来的状态，验证成功后再正式修改
        sender.setOn(!targetState, animated: true)

        authenticateBiometric(targetState: targetState)
    }

    // MARK: - Face ID 验证

    /// 执行 Face ID 验证
    private func authenticateBiometric(targetState: Bool) {
        let context = LAContext()
        var error: NSError?

        // 检查设备是否支持生物识别
        guard context.canEvaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            error: &error
        ) else {
            showErrorAlert(
                message: "当前设备暂时无法使用 Face ID"
            )
            return
        }

        // 确认当前设备使用的是 Face ID
        guard context.biometryType == .faceID else {
            showErrorAlert(
                message: "当前设备不支持 Face ID"
            )
            return
        }

        // 设置系统验证提示
        let reason = targetState
            ? "验证 Face ID 以开启生物识别安全"
            : "验证 Face ID 以关闭生物识别安全"

        // 调用系统 Face ID 验证
        context.evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            localizedReason: reason
        ) { [weak self] success, authenticationError in
            DispatchQueue.main.async {
                guard let self = self else { return }

                if success {
                    // 验证成功，保存新的开关状态
                    UserDefaults.standard.set(
                        targetState,
                        forKey: self.biometricEnabledKey
                    )

                    self.biometricSwitch.setOn(
                        targetState,
                        animated: true
                    )

                } else {
                    // 验证失败，保持原来的开关状态
                    self.biometricSwitch.setOn(
                        !targetState,
                        animated: true
                    )

                    // 用户取消验证时不额外弹窗
                    if let error = authenticationError as? LAError,
                       error.code == .userCancel ||
                       error.code == .appCancel
                    {
                        return
                    }

                    self.showErrorAlert(
                        message: "Face ID 验证失败，设置未发生变化"
                    )
                }
            }
        }
    }

    // MARK: - 提示框

    /// 显示错误提示
    private func showErrorAlert(message: String) {
        let alert = UIAlertController(
            title: "提示",
            message: message,
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "确定", style: .default)
        )

        present(alert, animated: true)
    }
}
