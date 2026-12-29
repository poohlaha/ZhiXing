//
//  DarkModeSettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 深色模式设置页面
final class DarkModeSettingsViewController: UIViewController {
    // MARK: - UserDefaults 配置

    /// 是否跟随系统深色模式
    private let followSystemKey = "appFollowSystemDarkMode"

    /// 用户手动选择的深色模式状态
    private let darkModeKey = "appDarkModeEnabled"

    /// 是否跟随系统
    private var isFollowSystem = false

    /// 是否启用深色模式
    private var isDarkMode = false

    // MARK: - 页面组件

    /// 页面滚动视图
    private let scrollView = UIScrollView()

    /// 页面内容容器
    private let contentStackView = UIStackView()

    /// 跟随系统卡片
    private let followSystemCard = SettingsCardView()

    /// 跟随系统设置行
    private var followSystemRow: UIView!

    /// 跟随系统开关
    private let followSystemSwitch = UISwitch()

    /// 跟随系统说明文字容器
    private let followSystemDescriptionContainer = UIView()

    /// 跟随系统功能说明
    private let followSystemDescriptionLabel = UILabel()

    /// 手动选择标题
    private let manualTitleLabel = UILabel()

    /// 手动选择卡片
    private let manualModeCard = SettingsCardView()

    /// 普通模式勾选图标
    private let normalCheckmark = UIImageView()

    /// 深色模式勾选图标
    private let darkCheckmark = UIImageView()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        // 加载本地保存的设置
        loadSettings()

        // 设置导航栏
        setupCustomNavigationBar(title: "深色模式")

        // 初始化页面
        setupUI()

        // 更新手动选择状态
        updateManualSelectionUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        // 应用当前外观设置
        applyAppearance()
    }

    // MARK: - 加载设置

    /// 从本地读取设置
    private func loadSettings() {
        let defaults = UserDefaults.standard

        // 默认关闭跟随系统
        isFollowSystem = defaults.object(forKey: followSystemKey) as? Bool ?? false

        // 默认使用普通模式
        isDarkMode = defaults.object(forKey: darkModeKey) as? Bool ?? false
    }

    // MARK: - 页面布局

    /// 初始化页面
    private func setupUI() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor

        setupScrollView()
        setupFollowSystemCard()
        setupManualTitle()
        setupManualModeCard()
    }

    /// 设置滚动容器
    private func setupScrollView() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false

        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])

        contentStackView.axis = .vertical
        contentStackView.spacing = 12 // 设置各个页面组件之间的间距
        contentStackView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            contentStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            contentStackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: SettingsStyle.pageHorizontalSpacing),
            contentStackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -SettingsStyle.pageHorizontalSpacing),
            contentStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            contentStackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor, constant: -SettingsStyle.pageHorizontalSpacing * 2),
        ])
    }

    /// 设置跟随系统卡片
    private func setupFollowSystemCard() {
        // 创建设置行容器
        followSystemRow = UIView()
        followSystemRow.translatesAutoresizingMaskIntoConstraints = false

        // 设置标题
        let titleLabel = UILabel()
        titleLabel.text = "跟随系统"
        titleLabel.font = .systemFont(ofSize: 16)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 设置开关
        followSystemSwitch.isOn = isFollowSystem
        followSystemSwitch.onTintColor = AppTheme.primaryColor
        followSystemSwitch.translatesAutoresizingMaskIntoConstraints = false

        // 监听开关变化
        followSystemSwitch.addTarget(
            self,
            action: #selector(followSystemSwitchChanged(_:)),
            for: .valueChanged
        )

        // 添加标题和开关
        followSystemRow.addSubview(titleLabel)
        followSystemRow.addSubview(followSystemSwitch)

        // 设置标题和开关的位置
        NSLayoutConstraint.activate([
            followSystemRow.heightAnchor.constraint(equalToConstant: 56),

            titleLabel.leadingAnchor.constraint(
                equalTo: followSystemRow.leadingAnchor,
                constant: 16
            ),
            titleLabel.centerYAnchor.constraint(
                equalTo: followSystemRow.centerYAnchor
            ),

            followSystemSwitch.trailingAnchor.constraint(
                equalTo: followSystemRow.trailingAnchor,
                constant: -16
            ),
            followSystemSwitch.centerYAnchor.constraint(
                equalTo: followSystemRow.centerYAnchor
            ),
        ])

        // 设置说明文字
        followSystemDescriptionLabel.text = "开启后，将跟随系统打开或关闭深色模式"
        followSystemDescriptionLabel.font = .systemFont(ofSize: 13)
        followSystemDescriptionLabel.textColor = .secondaryLabel
        followSystemDescriptionLabel.numberOfLines = 0
        followSystemDescriptionLabel.translatesAutoresizingMaskIntoConstraints = false

        // 创建说明文字容器
        followSystemDescriptionContainer.translatesAutoresizingMaskIntoConstraints = false
        followSystemDescriptionContainer.addSubview(followSystemDescriptionLabel)

        // 设置说明文字的左右边距和底部间距
        NSLayoutConstraint.activate([
            followSystemDescriptionLabel.topAnchor.constraint(
                equalTo: followSystemDescriptionContainer.topAnchor
            ),
            followSystemDescriptionLabel.leadingAnchor.constraint(
                equalTo: followSystemDescriptionContainer.leadingAnchor,
                constant: 16
            ),
            followSystemDescriptionLabel.trailingAnchor.constraint(
                equalTo: followSystemDescriptionContainer.trailingAnchor,
                constant: -16
            ),
            followSystemDescriptionLabel.bottomAnchor.constraint(
                equalTo: followSystemDescriptionContainer.bottomAnchor,
                constant: -14
            ),
        ])

        // 添加设置行和说明容器
        followSystemCard.addRow(followSystemRow)
        followSystemCard.addRow(followSystemDescriptionContainer)

        // 添加卡片到页面
        contentStackView.addArrangedSubview(followSystemCard)
    }

    /// 处理跟随系统开关变化
    @objc private func followSystemSwitchChanged(_ sender: UISwitch) {
        // 更新跟随系统状态
        isFollowSystem = sender.isOn

        // 保存设置
        UserDefaults.standard.set(isFollowSystem, forKey: followSystemKey)

        // 更新手动选择区域
        updateManualSelectionUI()

        // 应用外观
        applyAppearance()
    }

    /// 设置手动选择标题
    private func setupManualTitle() {
        manualTitleLabel.text = "手动选择"
        manualTitleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        manualTitleLabel.textColor = .secondaryLabel

        manualTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 将标题添加到页面容器
        contentStackView.addArrangedSubview(manualTitleLabel)

        // 设置标题高度
        NSLayoutConstraint.activate([
            manualTitleLabel.heightAnchor.constraint(equalToConstant: 20),
        ])
    }

    /// 设置手动模式卡片
    private func setupManualModeCard() {
        // 普通模式
        let normalRow = makeModeRow(
            title: "普通模式",
            tag: 0,
            checkmark: normalCheckmark
        )

        // 深色模式
        let darkRow = makeModeRow(
            title: "深色模式",
            tag: 1,
            checkmark: darkCheckmark
        )

        manualModeCard.addRow(normalRow)
        manualModeCard.addRow(darkRow)

        contentStackView.addArrangedSubview(manualModeCard)
    }

    // MARK: - 手动模式选项

    /// 创建手动模式选项行
    private func makeModeRow(
        title: String,
        tag: Int,
        checkmark: UIImageView
    ) -> UIView {
        let row = UIControl()
        row.translatesAutoresizingMaskIntoConstraints = false
        row.tag = tag

        // 选项文字
        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 16)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 选中图标
        checkmark.image = UIImage(systemName: "checkmark")
        checkmark.tintColor = AppTheme.primaryColor
        checkmark.contentMode = .scaleAspectFit
        checkmark.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(titleLabel)
        row.addSubview(checkmark)

        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 52),

            titleLabel.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            checkmark.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            checkmark.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            checkmark.widthAnchor.constraint(equalToConstant: 20),
            checkmark.heightAnchor.constraint(equalToConstant: 20),
        ])

        // 监听点击
        row.addTarget(
            self,
            action: #selector(manualModeTapped(_:)),
            for: .touchUpInside
        )

        return row
    }

    /// 点击手动模式
    @objc private func manualModeTapped(_ sender: UIControl) {
        // 跟随系统时不允许手动选择
        guard !isFollowSystem else { return }

        // 根据选项更新模式
        isDarkMode = sender.tag == 1

        // 保存手动模式
        UserDefaults.standard.set(isDarkMode, forKey: darkModeKey)

        // 更新勾选状态
        updateManualSelectionUI()

        // 应用外观
        applyAppearance()
    }

    // MARK: - 更新界面

    /// 更新手动选择区域
    private func updateManualSelectionUI() {
        // 普通模式和深色模式的勾选状态
        normalCheckmark.isHidden = isDarkMode
        darkCheckmark.isHidden = !isDarkMode

        // 跟随系统时禁用手动选择
        manualModeCard.isUserInteractionEnabled = !isFollowSystem

        // 禁用时降低卡片透明度
        manualModeCard.alpha = isFollowSystem ? 0.45 : 1.0
    }

    // MARK: - 应用外观

    /// 将外观设置应用到当前 App 窗口
    private func applyAppearance() {
        guard let window = view.window else { return }

        if isFollowSystem {
            // 跟随 iOS 系统外观
            window.overrideUserInterfaceStyle = .unspecified

        } else if isDarkMode {
            // 手动启用深色模式
            window.overrideUserInterfaceStyle = .dark

        } else {
            // 手动启用普通模式
            window.overrideUserInterfaceStyle = .light
        }
    }
}
