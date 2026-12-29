//
//  FontSizeSettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 字体大小设置页面
final class FontSizeSettingsViewController: UIViewController {
    // MARK: - 字体大小配置

    /// 五档字体大小
    private var fontSizes: [CGFloat] {
        AppFontManager.shared.fontSizes
    }

    /// 五档字体名称
    private var fontSizeNames: [String] {
        AppFontManager.shared.fontSizeNames
    }

    /// 当前选择的字体档位
    private var selectedLevel = AppFontManager.shared.currentLevel

    // MARK: - 页面控件

    /// 字体大小调节卡片
    private let settingCardView = UIView()

    /// 字体大小预览卡片
    private let previewCardView = UIView()

    /// 顶部小号 A
    private let smallLabel = UILabel()

    /// 顶部标准 A
    private let normalLabel = UILabel()

    /// 顶部大号 A
    private let largeLabel = UILabel()

    /// 字体大小滑块
    private let fontSlider = UISlider()

    /// 当前档位名称
    private let levelLabel = UILabel()

    /// 预览消息文字
    private let previewMessageLabel = UILabel()

    /// 预览回复文字
    private let previewReplyLabel = UILabel()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        loadFontSizeLevel()
        setupNavigationBar()
        setupUI()
        updateFontPreview()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    // MARK: - 导航栏

    /// 设置统一导航栏
    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "字体大小")
    }

    // MARK: - 页面布局

    /// 初始化页面
    private func setupUI() {
        view.backgroundColor = SettingsStyle.pageBackgroundColor

        setupSettingCard()
        setupPreviewCard()
    }

    // MARK: - 字体大小调节卡片

    /// 创建字体大小调节区域
    private func setupSettingCard() {
        settingCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        settingCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        settingCardView.clipsToBounds = true
        settingCardView.zx_configureGlassSurface(
            cornerRadius: SettingsStyle.cardCornerRadius,
            level: .regular,
            solidBackground: SettingsStyle.cardBackgroundColor,
            showsShadow: false
        )
        settingCardView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(settingCardView)

        // 小号 A
        smallLabel.text = "A"
        smallLabel.font = .systemFont(ofSize: 13)
        smallLabel.textColor = .secondaryLabel
        smallLabel.ignoresAppFontScaling = true

        // 标准 A
        normalLabel.text = "A"
        normalLabel.font = .systemFont(ofSize: 20)
        normalLabel.textColor = .label
        normalLabel.ignoresAppFontScaling = true

        // 大号 A
        largeLabel.text = "A"
        largeLabel.font = .systemFont(ofSize: 28)
        largeLabel.textColor = .secondaryLabel
        largeLabel.ignoresAppFontScaling = true

        let sizePreviewStack = UIStackView(
            arrangedSubviews: [smallLabel, normalLabel, largeLabel]
        )
        sizePreviewStack.axis = .horizontal
        sizePreviewStack.alignment = .center
        sizePreviewStack.distribution = .equalSpacing

        // 字体大小滑块
        fontSlider.minimumValue = 0
        fontSlider.maximumValue = 4
        fontSlider.minimumTrackTintColor = AppTheme.primaryColor
        fontSlider.maximumTrackTintColor = .systemGray5
        fontSlider.isContinuous = true

        // 拖动过程中实时更新预览
        fontSlider.addTarget(
            self,
            action: #selector(fontSliderChanged),
            for: .valueChanged
        )

        // 松开滑块后吸附到最近的档位
        fontSlider.addTarget(
            self,
            action: #selector(fontSliderTouchEnded),
            for: [.touchUpInside, .touchUpOutside, .touchCancel]
        )

        // 五档字体大小说明
        let levelStack = UIStackView()
        levelStack.axis = .horizontal
        levelStack.distribution = .equalSpacing

        for name in fontSizeNames {
            let label = UILabel()
            label.text = name
            label.font = .systemFont(ofSize: 12)
            label.textColor = .secondaryLabel

            levelStack.addArrangedSubview(label)
        }

        // 当前档位名称
        levelLabel.font = .systemFont(ofSize: 14, weight: .medium)
        levelLabel.textColor = AppTheme.primaryColor
        levelLabel.textAlignment = .center

        let stackView = UIStackView(
            arrangedSubviews: [
                sizePreviewStack,
                fontSlider,
                levelStack,
                levelLabel,
            ]
        )

        stackView.axis = .vertical
        stackView.spacing = 16
        stackView.translatesAutoresizingMaskIntoConstraints = false

        settingCardView.addSubview(stackView)

        NSLayoutConstraint.activate([
            // 调节卡片固定在页面底部
            settingCardView.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -16
            ),

            settingCardView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),

            settingCardView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -SettingsStyle.pageHorizontalSpacing
            ),

            // 卡片内部布局
            stackView.topAnchor.constraint(
                equalTo: settingCardView.topAnchor,
                constant: 20
            ),

            stackView.leadingAnchor.constraint(
                equalTo: settingCardView.leadingAnchor,
                constant: 24
            ),

            stackView.trailingAnchor.constraint(
                equalTo: settingCardView.trailingAnchor,
                constant: -24
            ),

            stackView.bottomAnchor.constraint(
                equalTo: settingCardView.bottomAnchor,
                constant: -20
            ),
        ])

        fontSlider.value = Float(selectedLevel)
    }

    // MARK: - 聊天预览卡片

    /// 创建聊天消息预览区域
    private func setupPreviewCard() {
        previewCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        previewCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        previewCardView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(previewCardView)

        // 预览标题
        let titleLabel = UILabel()
        titleLabel.text = "效果预览"
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label

        // 用户消息气泡
        let messageBubble = UIView()
        messageBubble.backgroundColor = UIColor { traitCollection in
            if traitCollection.userInterfaceStyle == .dark {
                return AppTheme.primaryColor.withAlphaComponent(0.25)
            } else {
                return AppTheme.primaryColor.withAlphaComponent(0.1)
            }
        }
        messageBubble.layer.cornerRadius = 12

        previewMessageLabel.text = "你好，欢迎使用知行"
        previewMessageLabel.textColor = .label
        previewMessageLabel.numberOfLines = 0
        previewMessageLabel.ignoresAppFontScaling = true
        previewMessageLabel.translatesAutoresizingMaskIntoConstraints = false

        messageBubble.addSubview(previewMessageLabel)

        NSLayoutConstraint.activate([
            previewMessageLabel.topAnchor.constraint(
                equalTo: messageBubble.topAnchor,
                constant: 12
            ),
            previewMessageLabel.leadingAnchor.constraint(
                equalTo: messageBubble.leadingAnchor,
                constant: 14
            ),
            previewMessageLabel.trailingAnchor.constraint(
                equalTo: messageBubble.trailingAnchor,
                constant: -14
            ),
            previewMessageLabel.bottomAnchor.constraint(
                equalTo: messageBubble.bottomAnchor,
                constant: -12
            ),
        ])

        // 助手回复气泡
        // 助手回复气泡
        let replyBubble = UIView()

        // 使用第三级系统分组背景，与外层预览卡片区分
        replyBubble.backgroundColor = .tertiarySystemGroupedBackground
        replyBubble.layer.cornerRadius = 12

        previewReplyLabel.text = "你好！我是你的个人助手，有什么可以帮你？"
        previewReplyLabel.textColor = .label
        previewReplyLabel.numberOfLines = 0
        previewReplyLabel.ignoresAppFontScaling = true
        previewReplyLabel.translatesAutoresizingMaskIntoConstraints = false

        replyBubble.addSubview(previewReplyLabel)

        NSLayoutConstraint.activate([
            previewReplyLabel.topAnchor.constraint(
                equalTo: replyBubble.topAnchor,
                constant: 12
            ),
            previewReplyLabel.leadingAnchor.constraint(
                equalTo: replyBubble.leadingAnchor,
                constant: 14
            ),
            previewReplyLabel.trailingAnchor.constraint(
                equalTo: replyBubble.trailingAnchor,
                constant: -14
            ),
            previewReplyLabel.bottomAnchor.constraint(
                equalTo: replyBubble.bottomAnchor,
                constant: -12
            ),
        ])

        let stackView = UIStackView(
            arrangedSubviews: [
                titleLabel,
                messageBubble,
                replyBubble,
            ]
        )

        stackView.axis = .vertical

        // 固定内容之间的间距，不再均匀分散
        stackView.distribution = .fill
        stackView.alignment = .fill
        stackView.spacing = 18

        stackView.translatesAutoresizingMaskIntoConstraints = false

        previewCardView.addSubview(stackView)

        NSLayoutConstraint.activate([
            // 聊天预览占据字体调节卡片上方的剩余空间
            previewCardView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 16
            ),

            previewCardView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: SettingsStyle.pageHorizontalSpacing
            ),

            previewCardView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -SettingsStyle.pageHorizontalSpacing
            ),

            previewCardView.bottomAnchor.constraint(
                equalTo: settingCardView.topAnchor,
                constant: -16
            ),

            // 聊天内容从预览卡片顶部开始排列
            stackView.topAnchor.constraint(
                equalTo: previewCardView.topAnchor,
                constant: 20
            ),

            stackView.leadingAnchor.constraint(
                equalTo: previewCardView.leadingAnchor,
                constant: 20
            ),

            stackView.trailingAnchor.constraint(
                equalTo: previewCardView.trailingAnchor,
                constant: -20
            ),
        ])
    }

    // MARK: - 字体大小调整

    /// 处理滑块变化
    @objc private func fontSliderChanged() {
        // 根据当前位置计算最近的字体档位
        selectedLevel = Int(fontSlider.value.rounded())

        // 实时更新聊天预览
        updateFontPreview()
    }

    /// 手指松开后吸附到最近的档位
    @objc private func fontSliderTouchEnded() {
        // 确定最终档位
        selectedLevel = min(max(Int(fontSlider.value.rounded()), 0), 4)

        // 滑块吸附到对应档位
        fontSlider.setValue(
            Float(selectedLevel),
            animated: true
        )

        // 保存最终选择
        saveFontSizeLevel()

        // 更新预览
        updateFontPreview()
    }

    /// 更新预览文字
    private func updateFontPreview() {
        let fontSize = fontSizes[selectedLevel]

        levelLabel.text = "当前大小：\(fontSizeNames[selectedLevel])"

        previewMessageLabel.font = .systemFont(ofSize: fontSize)
        previewReplyLabel.font = .systemFont(ofSize: fontSize)
    }

    // MARK: - 本地保存

    /// 读取本地保存的字体档位
    private func loadFontSizeLevel() {
        selectedLevel = AppFontManager.shared.currentLevel
    }

    /// 保存当前字体档位并通知全 App 生效
    private func saveFontSizeLevel() {
        AppFontManager.shared.currentLevel = selectedLevel
    }
}
