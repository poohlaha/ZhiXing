//
//  MineViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 「我的」页面控制器（统一重构版：实体与液态玻璃双模式共享同一清晰层次，全面兼容浅色与深色模式）
/// - 顶部铺满皮肤氛围横幅（保留皮肤中心纯色/渐变/壁纸/相册图，并向下方柔和羽化融合）
/// - 顶部标题栏 + 圆形消息通知 / 其他设置按钮
/// - 悬浮半透个人资料卡 + 3×2 快捷工具卡 + 常用设置直达卡（含全局液态玻璃开关与通透度调节）
final class MineViewController: UIViewController, UIScrollViewDelegate {
    // MARK: - 背景与顶部皮肤层

    private let meshBackdropView = AppMeshBackdropView()
    private let headerSkinContainer = UIView()
    private let headerSkinBackdropView = MineHeaderSkinBackdropView()
    private let headerSkinFadeMask = CAGradientLayer()
    private var headerSkinHeightConstraint: NSLayoutConstraint?
    private var headerSkinTopConstraint: NSLayoutConstraint?
    private let baseHeaderSkinHeight: CGFloat = 312

    // MARK: - 滚动与主容器

    private let scrollView = UIScrollView()
    private let scrollContentView = UIView()
    private let mainStackView = UIStackView()

    // MARK: - 顶部栏

    private let pageTitleLabel = UILabel()
    private let messageButton = UIButton(type: .system)
    private let messageUnreadDotView = UIView()
    private let settingButton = UIButton(type: .system)

    // MARK: - 个人资料悬浮卡

    private let profileCardView = UIView()
    private let profileSolidBlurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
    private let profileSolidTintView = UIView()
    private let avatarImageView = UIImageView()
    private let nicknameLabel = UILabel()
    private let phoneLabel = UILabel()
    private let profilePillView = UIView()
    private let profilePillTextLabel = UILabel()
    private let profilePillArrowView = UIImageView()

    // MARK: - 顶部皮肤快捷切换栏（跟随主题 + 精选壁纸）

    private let skinQuickTitleLabel = UILabel()
    private let skinQuickScrollView = UIScrollView()
    private let skinQuickStack = UIStackView()
    private var skinQuickOptions: [(title: String, skin: MineHeaderSkin)] = []
    private var skinQuickButtons: [UIButton] = []

    // MARK: - 工具卡（3×2）

    private let toolsCardView = UIView()
    private let todoBadgeLabel = UILabel()
    private var toolIconContainers: [(view: UIView, accent: UIColor)] = []

    // MARK: - 快捷设置卡

    private let quickSettingsCard = SettingsCardView()
    private var glassSwitchRow: SettingsRowView!
    private let intensityRowContainer = UIView()
    private let intensitySeparator = UIView()
    private var intensityPillsView: FundSegmentedPillsView!
    private var skinRow: SettingsRowView!
    private var marketBackdropRow: SettingsRowView!
    private var themeColorRow: SettingsRowView!
    private var darkModeRow: SettingsRowView!
    private var fontSizeRow: SettingsRowView!
    private var monitorRow: SettingsRowView!
    private var otherSettingsRow: SettingsRowView!

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        navigationItem.title = ""
        setupBaseAppearance()
        setupBackgroundAndScrollView()
        setupTopBar()
        setupProfileCard()
        setupSkinQuickBar()
        setupToolsCard()
        setupQuickSettingsCard()
        registerObservers()
        refreshAllStates()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        navigationController?.setNavigationBarHidden(true, animated: animated)
        TodoNotificationManager.shared.syncDeliveredNotifications()
        refreshAllStates()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        updateDarkModeRowStatus()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        headerSkinFadeMask.frame = headerSkinContainer.bounds
        CATransaction.commit()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshGlassAndThemeAppearance()
            updateDarkModeRowStatus()
        }
    }

    // MARK: - 通知监听

    private func registerObservers() {
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(updateProfileInfo), name: AuthSessionManager.profileDidChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateTodoBadge), name: HomeTodoDataStore.didChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateMessageUnreadDot), name: AppMessageDataStore.didChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateHeaderSkin), name: MineHeaderSkinManager.didChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleGlassOrThemeChanged), name: AppGlassTheme.didChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleGlassOrThemeChanged), name: AppTheme.didChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateFontSizeRowStatus), name: AppFontManager.didChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateMonitorRowStatus), name: FloatingMonitorStore.didChangeNotification, object: nil)
        nc.addObserver(self, selector: #selector(updateMarketBackdropRowStatus), name: MarketBackdropStyleStore.didChangeNotification, object: nil)
    }

    private func refreshAllStates() {
        updateHeaderSkin()
        updateMarketBackdropRowStatus()
        updateProfileInfo()
        updateTodoBadge()
        updateMessageUnreadDot()
        updateGlassRowsState(animated: false)
        updateThemeColorRowStatus()
        updateDarkModeRowStatus()
        updateFontSizeRowStatus()
        updateMonitorRowStatus()
        refreshGlassAndThemeAppearance()
    }

    // MARK: - 基础外观与背景层

    private func setupBaseAppearance() {
        view.backgroundColor = AppGlassTheme.isEnabled
            ? AppGlassTheme.pageBackgroundColor
            : SettingsStyle.pageBackgroundColor
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    private func setupBackgroundAndScrollView() {
        // L0 液态玻璃弥散光斑层（关闭玻璃态时自动隐藏）
        meshBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(meshBackdropView)
        NSLayoutConstraint.activate([
            meshBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            meshBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            meshBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            meshBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // 顶部皮肤氛围横幅（铺满状态栏并向下柔和羽化过渡，完整兼容皮肤中心所有样式）
        headerSkinContainer.isUserInteractionEnabled = false
        headerSkinContainer.clipsToBounds = true
        headerSkinContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerSkinContainer)

        headerSkinBackdropView.translatesAutoresizingMaskIntoConstraints = false
        headerSkinContainer.addSubview(headerSkinBackdropView)

        headerSkinFadeMask.colors = [
            UIColor.black.cgColor,
            UIColor.black.cgColor,
            UIColor.black.withAlphaComponent(0.45).cgColor,
            UIColor.clear.cgColor,
        ]
        headerSkinFadeMask.locations = [0.0, 0.54, 0.80, 1.0]
        headerSkinFadeMask.startPoint = CGPoint(x: 0.5, y: 0.0)
        headerSkinFadeMask.endPoint = CGPoint(x: 0.5, y: 1.0)
        headerSkinContainer.layer.mask = headerSkinFadeMask

        let topConstraint = headerSkinContainer.topAnchor.constraint(equalTo: view.topAnchor)
        let heightConstraint = headerSkinContainer.heightAnchor.constraint(equalToConstant: baseHeaderSkinHeight)
        headerSkinTopConstraint = topConstraint
        headerSkinHeightConstraint = heightConstraint

        NSLayoutConstraint.activate([
            topConstraint,
            headerSkinContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerSkinContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            heightConstraint,

            headerSkinBackdropView.topAnchor.constraint(equalTo: headerSkinContainer.topAnchor),
            headerSkinBackdropView.leadingAnchor.constraint(equalTo: headerSkinContainer.leadingAnchor),
            headerSkinBackdropView.trailingAnchor.constraint(equalTo: headerSkinContainer.trailingAnchor),
            headerSkinBackdropView.bottomAnchor.constraint(equalTo: headerSkinContainer.bottomAnchor),
        ])

        // 主滚动容器
        scrollView.backgroundColor = .clear
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = true
        scrollView.delegate = self
        scrollView.contentInsetAdjustmentBehavior = .automatic
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        scrollContentView.backgroundColor = .clear
        scrollContentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(scrollContentView)

        mainStackView.axis = .vertical
        mainStackView.spacing = 14
        mainStackView.alignment = .fill
        mainStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollContentView.addSubview(mainStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scrollContentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            scrollContentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            scrollContentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            scrollContentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            scrollContentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            mainStackView.topAnchor.constraint(equalTo: scrollContentView.topAnchor, constant: 8),
            mainStackView.leadingAnchor.constraint(equalTo: scrollContentView.leadingAnchor, constant: 16),
            mainStackView.trailingAnchor.constraint(equalTo: scrollContentView.trailingAnchor, constant: -16),
            mainStackView.bottomAnchor.constraint(equalTo: scrollContentView.bottomAnchor, constant: -108),
        ])
    }

    // 滚动视差与下拉拉伸皮肤横幅
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let offsetY = scrollView.contentOffset.y + scrollView.adjustedContentInset.top
        if offsetY < 0 {
            headerSkinTopConstraint?.constant = 0
            headerSkinHeightConstraint?.constant = baseHeaderSkinHeight - offsetY
        } else {
            headerSkinTopConstraint?.constant = -min(offsetY * 0.65, baseHeaderSkinHeight)
            headerSkinHeightConstraint?.constant = baseHeaderSkinHeight
        }
    }

    // MARK: - 顶部标题与圆形工具按钮

    private func setupTopBar() {
        let barView = UIView()
        barView.translatesAutoresizingMaskIntoConstraints = false

        pageTitleLabel.text = "我的"
        pageTitleLabel.font = .systemFont(ofSize: 28, weight: .bold)
        pageTitleLabel.textColor = .white
        pageTitleLabel.layer.shadowColor = UIColor.black.cgColor
        pageTitleLabel.layer.shadowOpacity = 0.22
        pageTitleLabel.layer.shadowRadius = 4
        pageTitleLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        pageTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        configureHeaderCircleButton(messageButton, systemName: "bell", accessibilityLabel: "消息中心", action: #selector(openMessageCenter))
        configureHeaderCircleButton(settingButton, systemName: "gearshape", accessibilityLabel: "其他设置", action: #selector(openSettings))

        messageUnreadDotView.backgroundColor = .systemRed
        messageUnreadDotView.layer.cornerRadius = 4
        messageUnreadDotView.layer.borderWidth = 1.2
        messageUnreadDotView.layer.borderColor = UIColor.white.cgColor
        messageUnreadDotView.isUserInteractionEnabled = false
        messageUnreadDotView.isHidden = true
        messageUnreadDotView.translatesAutoresizingMaskIntoConstraints = false
        messageButton.addSubview(messageUnreadDotView)

        barView.addSubview(pageTitleLabel)
        barView.addSubview(messageButton)
        barView.addSubview(settingButton)

        NSLayoutConstraint.activate([
            barView.heightAnchor.constraint(equalToConstant: 44),

            pageTitleLabel.leadingAnchor.constraint(equalTo: barView.leadingAnchor, constant: 4),
            pageTitleLabel.centerYAnchor.constraint(equalTo: barView.centerYAnchor),

            settingButton.trailingAnchor.constraint(equalTo: barView.trailingAnchor),
            settingButton.centerYAnchor.constraint(equalTo: barView.centerYAnchor),
            settingButton.widthAnchor.constraint(equalToConstant: 38),
            settingButton.heightAnchor.constraint(equalToConstant: 38),

            messageButton.trailingAnchor.constraint(equalTo: settingButton.leadingAnchor, constant: -10),
            messageButton.centerYAnchor.constraint(equalTo: barView.centerYAnchor),
            messageButton.widthAnchor.constraint(equalToConstant: 38),
            messageButton.heightAnchor.constraint(equalToConstant: 38),

            messageUnreadDotView.topAnchor.constraint(equalTo: messageButton.topAnchor, constant: 7),
            messageUnreadDotView.trailingAnchor.constraint(equalTo: messageButton.trailingAnchor, constant: -7),
            messageUnreadDotView.widthAnchor.constraint(equalToConstant: 8),
            messageUnreadDotView.heightAnchor.constraint(equalToConstant: 8),
        ])

        mainStackView.addArrangedSubview(barView)
    }

    private func configureHeaderCircleButton(_ button: UIButton, systemName: String, accessibilityLabel: String, action: Selector) {
        let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        button.setImage(UIImage(systemName: systemName, withConfiguration: cfg), for: .normal)
        button.tintColor = .white
        button.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        button.layer.cornerRadius = 19
        button.layer.cornerCurve = .continuous
        button.layer.borderWidth = 1.0
        button.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        button.accessibilityLabel = accessibilityLabel
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    // MARK: - 悬浮个人资料卡

    private func setupProfileCard() {
        profileCardView.layer.cornerRadius = 20
        profileCardView.layer.cornerCurve = .continuous
        profileCardView.clipsToBounds = true
        profileCardView.translatesAutoresizingMaskIntoConstraints = false

        // 实体模式下也采用轻透毛玻璃压在皮肤横幅上，保证头像、昵称与「资料 ›」在任何皮肤下清晰易读
        profileSolidBlurView.isUserInteractionEnabled = false
        profileSolidBlurView.translatesAutoresizingMaskIntoConstraints = false
        profileSolidTintView.isUserInteractionEnabled = false
        profileSolidTintView.translatesAutoresizingMaskIntoConstraints = false
        profileCardView.addSubview(profileSolidBlurView)
        profileCardView.addSubview(profileSolidTintView)

        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.layer.cornerRadius = 15
        avatarImageView.layer.cornerCurve = .continuous
        avatarImageView.layer.borderWidth = 1.5
        avatarImageView.layer.borderColor = UIColor.white.withAlphaComponent(0.65).cgColor
        avatarImageView.clipsToBounds = true
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false

        nicknameLabel.font = .systemFont(ofSize: 19, weight: .bold)
        nicknameLabel.textColor = .label
        nicknameLabel.numberOfLines = 1

        phoneLabel.font = .systemFont(ofSize: 12.5, weight: .regular)
        phoneLabel.textColor = .secondaryLabel
        phoneLabel.numberOfLines = 1

        let textStack = UIStackView(arrangedSubviews: [nicknameLabel, phoneLabel])
        textStack.axis = .vertical
        textStack.alignment = .leading
        textStack.spacing = 4
        textStack.isUserInteractionEnabled = false
        textStack.translatesAutoresizingMaskIntoConstraints = false

        profilePillView.layer.cornerRadius = 15
        profilePillView.layer.cornerCurve = .continuous
        profilePillView.clipsToBounds = true
        profilePillView.isUserInteractionEnabled = false
        profilePillView.translatesAutoresizingMaskIntoConstraints = false

        profilePillTextLabel.text = "资料"
        profilePillTextLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        profilePillTextLabel.textColor = .secondaryLabel
        profilePillTextLabel.setContentHuggingPriority(.required, for: .horizontal)
        profilePillTextLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        profilePillTextLabel.translatesAutoresizingMaskIntoConstraints = false

        profilePillArrowView.image = UIImage(systemName: "chevron.right")
        profilePillArrowView.tintColor = SettingsStyle.arrowColor
        profilePillArrowView.contentMode = .scaleAspectFit
        profilePillArrowView.translatesAutoresizingMaskIntoConstraints = false

        profilePillView.addSubview(profilePillTextLabel)
        profilePillView.addSubview(profilePillArrowView)

        profileCardView.addSubview(avatarImageView)
        profileCardView.addSubview(textStack)
        profileCardView.addSubview(profilePillView)

        let tap = UITapGestureRecognizer(target: self, action: #selector(openProfile))
        profileCardView.addGestureRecognizer(tap)
        profileCardView.isUserInteractionEnabled = true

        NSLayoutConstraint.activate([
            profileSolidBlurView.topAnchor.constraint(equalTo: profileCardView.topAnchor),
            profileSolidBlurView.leadingAnchor.constraint(equalTo: profileCardView.leadingAnchor),
            profileSolidBlurView.trailingAnchor.constraint(equalTo: profileCardView.trailingAnchor),
            profileSolidBlurView.bottomAnchor.constraint(equalTo: profileCardView.bottomAnchor),

            profileSolidTintView.topAnchor.constraint(equalTo: profileCardView.topAnchor),
            profileSolidTintView.leadingAnchor.constraint(equalTo: profileCardView.leadingAnchor),
            profileSolidTintView.trailingAnchor.constraint(equalTo: profileCardView.trailingAnchor),
            profileSolidTintView.bottomAnchor.constraint(equalTo: profileCardView.bottomAnchor),

            avatarImageView.topAnchor.constraint(equalTo: profileCardView.topAnchor, constant: 16),
            avatarImageView.bottomAnchor.constraint(equalTo: profileCardView.bottomAnchor, constant: -16),
            avatarImageView.leadingAnchor.constraint(equalTo: profileCardView.leadingAnchor, constant: 16),
            avatarImageView.widthAnchor.constraint(equalToConstant: 56),
            avatarImageView.heightAnchor.constraint(equalToConstant: 56),

            textStack.leadingAnchor.constraint(equalTo: avatarImageView.trailingAnchor, constant: 14),
            textStack.centerYAnchor.constraint(equalTo: avatarImageView.centerYAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: profilePillView.leadingAnchor, constant: -10),

            profilePillView.trailingAnchor.constraint(equalTo: profileCardView.trailingAnchor, constant: -14),
            profilePillView.centerYAnchor.constraint(equalTo: avatarImageView.centerYAnchor),
            profilePillView.heightAnchor.constraint(equalToConstant: 30),

            profilePillTextLabel.leadingAnchor.constraint(equalTo: profilePillView.leadingAnchor, constant: 11),
            profilePillTextLabel.centerYAnchor.constraint(equalTo: profilePillView.centerYAnchor),

            profilePillArrowView.leadingAnchor.constraint(equalTo: profilePillTextLabel.trailingAnchor, constant: 5),
            profilePillArrowView.trailingAnchor.constraint(equalTo: profilePillView.trailingAnchor, constant: -10),
            profilePillArrowView.centerYAnchor.constraint(equalTo: profilePillView.centerYAnchor),
            profilePillArrowView.widthAnchor.constraint(equalToConstant: 8),
            profilePillArrowView.heightAnchor.constraint(equalToConstant: 14),
        ])

        profileCardView.zx_configureGlassSurface(
            cornerRadius: 20,
            level: .elevated,
            solidBackground: .clear,
            showsShadow: false
        )

        mainStackView.addArrangedSubview(profileCardView)
    }

    // MARK: - 顶部皮肤快捷切换栏（跟随主题 + 皮肤中心全部精选壁纸）

    private func setupSkinQuickBar() {
        let bar = UIView()
        bar.translatesAutoresizingMaskIntoConstraints = false

        skinQuickTitleLabel.text = "顶部皮肤:"
        skinQuickTitleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        skinQuickTitleLabel.textColor = UIColor.white.withAlphaComponent(0.92)
        skinQuickTitleLabel.layer.shadowColor = UIColor.black.cgColor
        skinQuickTitleLabel.layer.shadowOpacity = 0.25
        skinQuickTitleLabel.layer.shadowRadius = 3
        skinQuickTitleLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        skinQuickTitleLabel.setContentHuggingPriority(.required, for: .horizontal)
        skinQuickTitleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        skinQuickTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        skinQuickScrollView.showsHorizontalScrollIndicator = false
        skinQuickScrollView.backgroundColor = .clear
        skinQuickScrollView.translatesAutoresizingMaskIntoConstraints = false

        skinQuickStack.axis = .horizontal
        skinQuickStack.alignment = .center
        skinQuickStack.spacing = 7
        skinQuickStack.translatesAutoresizingMaskIntoConstraints = false
        skinQuickScrollView.addSubview(skinQuickStack)

        var options: [(title: String, skin: MineHeaderSkin)] = [
            ("跟随主题", .default),
        ]
        for wall in MineHeaderSkinCatalog.wallpaperSkins {
            options.append((wall.name, wall))
        }
        skinQuickOptions = options
        skinQuickButtons.removeAll()

        for (idx, item) in options.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(item.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
            btn.layer.cornerRadius = 13
            btn.layer.cornerCurve = .continuous
            btn.applyContentInsets(UIEdgeInsets(top: 5, left: 11, bottom: 5, right: 11))
            btn.tag = idx
            btn.addTarget(self, action: #selector(handleSkinQuickPillTapped(_:)), for: .touchUpInside)
            skinQuickButtons.append(btn)
            skinQuickStack.addArrangedSubview(btn)
        }

        bar.addSubview(skinQuickTitleLabel)
        bar.addSubview(skinQuickScrollView)

        NSLayoutConstraint.activate([
            bar.heightAnchor.constraint(equalToConstant: 30),

            skinQuickTitleLabel.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 4),
            skinQuickTitleLabel.centerYAnchor.constraint(equalTo: bar.centerYAnchor),

            skinQuickScrollView.leadingAnchor.constraint(equalTo: skinQuickTitleLabel.trailingAnchor, constant: 8),
            skinQuickScrollView.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            skinQuickScrollView.topAnchor.constraint(equalTo: bar.topAnchor),
            skinQuickScrollView.bottomAnchor.constraint(equalTo: bar.bottomAnchor),

            skinQuickStack.topAnchor.constraint(equalTo: skinQuickScrollView.contentLayoutGuide.topAnchor),
            skinQuickStack.leadingAnchor.constraint(equalTo: skinQuickScrollView.contentLayoutGuide.leadingAnchor),
            skinQuickStack.trailingAnchor.constraint(equalTo: skinQuickScrollView.contentLayoutGuide.trailingAnchor, constant: -2),
            skinQuickStack.bottomAnchor.constraint(equalTo: skinQuickScrollView.contentLayoutGuide.bottomAnchor),
            skinQuickStack.heightAnchor.constraint(equalTo: skinQuickScrollView.frameLayoutGuide.heightAnchor),
        ])

        mainStackView.addArrangedSubview(bar)
    }

    @objc private func handleSkinQuickPillTapped(_ sender: UIButton) {
        let idx = sender.tag
        guard skinQuickOptions.indices.contains(idx) else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        MineHeaderSkinManager.shared.applySkin(skinQuickOptions[idx].skin)
    }

    private func updateSkinQuickPillsVisual() {
        let currentId = MineHeaderSkinManager.shared.currentSkin().id
        let isDark = traitCollection.userInterfaceStyle == .dark
        let inactiveBg = isDark
            ? UIColor.white.withAlphaComponent(0.14)
            : UIColor(red: 0.16, green: 0.20, blue: 0.30, alpha: 0.42)
        for (idx, btn) in skinQuickButtons.enumerated() {
            let active = skinQuickOptions.indices.contains(idx) && skinQuickOptions[idx].skin.id == currentId
            if active {
                btn.backgroundColor = UIColor.white.withAlphaComponent(0.96)
                btn.applyForegroundColor(UIColor(red: 0.12, green: 0.14, blue: 0.22, alpha: 1))
                btn.layer.borderWidth = 0
            } else {
                btn.backgroundColor = inactiveBg
                btn.applyForegroundColor(UIColor.white.withAlphaComponent(0.92))
                btn.layer.borderWidth = 0.6
                btn.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
            }
        }
    }

    // MARK: - 3×2 快捷工具卡

    private func setupToolsCard() {
        toolsCardView.layer.cornerRadius = 18
        toolsCardView.layer.cornerCurve = .continuous
        toolsCardView.clipsToBounds = true
        toolsCardView.translatesAutoresizingMaskIntoConstraints = false

        let todoButton = makeToolTileButton(
            symbolName: "checklist",
            title: "我的待办",
            accent: UIColor(red: 0.36, green: 0.43, blue: 0.96, alpha: 1),
            action: #selector(openMyTodos)
        )
        let weatherButton = makeToolTileButton(
            symbolName: "cloud.sun.fill",
            title: "天气",
            accent: UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1),
            action: #selector(openWeather)
        )
        let websiteButton = makeToolTileButton(
            symbolName: "globe",
            title: "网址管理",
            accent: UIColor(red: 0.06, green: 0.72, blue: 0.51, alpha: 1),
            action: #selector(openWebsiteManagement)
        )
        let modelButton = makeToolTileButton(
            symbolName: "sparkles",
            title: "模型管理",
            accent: UIColor(red: 0.55, green: 0.36, blue: 0.96, alpha: 1),
            action: #selector(openModelManagement)
        )
        let splitScreenButton = makeToolTileButton(
            symbolName: "rectangle.split.1x2.fill",
            title: "分屏工作台",
            accent: UIColor(red: 0.05, green: 0.65, blue: 0.91, alpha: 1),
            action: #selector(openSplitScreen)
        )
        let scanButton = makeToolTileButton(
            symbolName: "qrcode.viewfinder",
            title: "扫一扫",
            accent: UIColor(red: 0.93, green: 0.28, blue: 0.60, alpha: 1),
            action: #selector(openQRScanner)
        )

        // 我的待办未完成角标
        todoBadgeLabel.font = .monospacedDigitSystemFont(ofSize: 10, weight: .bold)
        todoBadgeLabel.textColor = .white
        todoBadgeLabel.backgroundColor = .systemRed
        todoBadgeLabel.textAlignment = .center
        todoBadgeLabel.layer.cornerRadius = 9
        todoBadgeLabel.clipsToBounds = true
        todoBadgeLabel.isHidden = true
        todoBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        todoButton.addSubview(todoBadgeLabel)

        let row1 = UIStackView(arrangedSubviews: [todoButton, weatherButton, websiteButton])
        row1.axis = .horizontal
        row1.distribution = .fillEqually
        row1.spacing = 6

        let row2 = UIStackView(arrangedSubviews: [modelButton, splitScreenButton, scanButton])
        row2.axis = .horizontal
        row2.distribution = .fillEqually
        row2.spacing = 6

        let gridStack = UIStackView(arrangedSubviews: [row1, row2])
        gridStack.axis = .vertical
        gridStack.spacing = 12
        gridStack.translatesAutoresizingMaskIntoConstraints = false
        toolsCardView.addSubview(gridStack)

        NSLayoutConstraint.activate([
            gridStack.topAnchor.constraint(equalTo: toolsCardView.topAnchor, constant: 16),
            gridStack.leadingAnchor.constraint(equalTo: toolsCardView.leadingAnchor, constant: 12),
            gridStack.trailingAnchor.constraint(equalTo: toolsCardView.trailingAnchor, constant: -12),
            gridStack.bottomAnchor.constraint(equalTo: toolsCardView.bottomAnchor, constant: -16),

            row1.heightAnchor.constraint(equalToConstant: 70),
            row2.heightAnchor.constraint(equalToConstant: 70),

            todoBadgeLabel.topAnchor.constraint(equalTo: todoButton.topAnchor, constant: 0),
            todoBadgeLabel.centerXAnchor.constraint(equalTo: todoButton.centerXAnchor, constant: 20),
            todoBadgeLabel.heightAnchor.constraint(equalToConstant: 18),
            todoBadgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 18),
        ])

        toolsCardView.zx_configureGlassSurface(
            cornerRadius: 18,
            level: .regular,
            solidBackground: SettingsStyle.cardBackgroundColor,
            showsShadow: false
        )

        mainStackView.addArrangedSubview(toolsCardView)
    }

    private func makeToolTileButton(
        symbolName: String,
        title: String,
        accent: UIColor,
        action: Selector
    ) -> UIButton {
        let button = UIButton(type: .custom)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: action, for: .touchUpInside)

        let iconBox = UIView()
        iconBox.isUserInteractionEnabled = false
        iconBox.layer.cornerRadius = 14
        iconBox.layer.cornerCurve = .continuous
        iconBox.translatesAutoresizingMaskIntoConstraints = false
        toolIconContainers.append((iconBox, accent))

        let cfg = UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold)
        let iconView = UIImageView(image: UIImage(systemName: symbolName, withConfiguration: cfg))
        iconView.tintColor = accent
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconBox.addSubview(iconView)

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [iconBox, titleLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 6
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(stack)

        NSLayoutConstraint.activate([
            iconBox.widthAnchor.constraint(equalToConstant: 44),
            iconBox.heightAnchor.constraint(equalToConstant: 44),
            iconView.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            stack.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: button.centerYAnchor),
        ])

        return button
    }

    // MARK: - 快捷设置卡（液态玻璃开关 + 通透度 + 皮肤/主题/深色/字体/悬浮盯盘 + 其他设置）

    private func setupQuickSettingsCard() {
        // 1. 液态玻璃开关 + 可折叠「玻璃通透度」子行（合在同一个纵向容器内，折叠时不留多余分隔线）
        let glassGroupStack = UIStackView()
        glassGroupStack.axis = .vertical
        glassGroupStack.spacing = 0
        glassGroupStack.alignment = .fill

        glassSwitchRow = SettingsRowView(
            title: "液态玻璃",
            icon: "sparkles.rectangle.stack",
            isOn: AppGlassTheme.isEnabled
        )
        glassSwitchRow.onSwitchChanged = { [weak self] isOn in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            AppGlassTheme.isEnabled = isOn
            self?.updateGlassRowsState(animated: true)
        }
        glassGroupStack.addArrangedSubview(glassSwitchRow)

        // 通透度选择子行
        intensityRowContainer.backgroundColor = .clear
        intensityRowContainer.translatesAutoresizingMaskIntoConstraints = false

        intensitySeparator.backgroundColor = SettingsStyle.separatorColor
        intensitySeparator.translatesAutoresizingMaskIntoConstraints = false
        intensityRowContainer.addSubview(intensitySeparator)

        let intensityIcon = UIImageView(image: UIImage(systemName: "slider.horizontal.3"))
        intensityIcon.tintColor = SettingsStyle.iconColor
        intensityIcon.contentMode = .scaleAspectFit
        intensityIcon.translatesAutoresizingMaskIntoConstraints = false

        let intensityLabel = UILabel()
        intensityLabel.text = "玻璃通透度"
        intensityLabel.font = SettingsStyle.titleFont
        intensityLabel.textColor = .label
        intensityLabel.translatesAutoresizingMaskIntoConstraints = false

        let intensityCases = AppGlassIntensity.allCases
        let currentIdx = intensityCases.firstIndex(of: AppGlassTheme.intensity) ?? 1
        intensityPillsView = FundSegmentedPillsView(
            items: intensityCases.map(\.displayName),
            selectedIndex: currentIdx,
            layoutMode: .compact
        )
        intensityPillsView.translatesAutoresizingMaskIntoConstraints = false
        intensityPillsView.onSelectionChanged = { idx in
            guard idx >= 0, idx < intensityCases.count else { return }
            AppGlassTheme.intensity = intensityCases[idx]
        }

        intensityRowContainer.addSubview(intensityIcon)
        intensityRowContainer.addSubview(intensityLabel)
        intensityRowContainer.addSubview(intensityPillsView)

        NSLayoutConstraint.activate([
            intensityRowContainer.heightAnchor.constraint(equalToConstant: 54),

            intensitySeparator.topAnchor.constraint(equalTo: intensityRowContainer.topAnchor),
            intensitySeparator.leadingAnchor.constraint(equalTo: intensityRowContainer.leadingAnchor, constant: 16),
            intensitySeparator.trailingAnchor.constraint(equalTo: intensityRowContainer.trailingAnchor, constant: -16),
            intensitySeparator.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

            intensityIcon.leadingAnchor.constraint(equalTo: intensityRowContainer.leadingAnchor, constant: SettingsStyle.iconLeadingSpacing),
            intensityIcon.centerYAnchor.constraint(equalTo: intensityRowContainer.centerYAnchor),
            intensityIcon.widthAnchor.constraint(equalToConstant: SettingsStyle.iconSize),
            intensityIcon.heightAnchor.constraint(equalToConstant: SettingsStyle.iconSize),

            intensityLabel.leadingAnchor.constraint(equalTo: intensityIcon.trailingAnchor, constant: SettingsStyle.iconTitleSpacing),
            intensityLabel.centerYAnchor.constraint(equalTo: intensityRowContainer.centerYAnchor),

            intensityPillsView.trailingAnchor.constraint(equalTo: intensityRowContainer.trailingAnchor, constant: -16),
            intensityPillsView.centerYAnchor.constraint(equalTo: intensityRowContainer.centerYAnchor),
            intensityLabel.trailingAnchor.constraint(lessThanOrEqualTo: intensityPillsView.leadingAnchor, constant: -10),
        ])

        glassGroupStack.addArrangedSubview(intensityRowContainer)
        quickSettingsCard.addRow(glassGroupStack)

        // 2. 皮肤中心
        skinRow = SettingsRowView(title: "皮肤中心", icon: "paintpalette")
        skinRow.onTap = { [weak self] in self?.openSkinCenter() }
        quickSettingsCard.addRow(skinRow)

        // 2.5 行情背景（商品、基金、股票/基金自选等页面背景风格）
        marketBackdropRow = SettingsRowView(title: "行情背景", icon: "cloud.sun")
        marketBackdropRow.onTap = { [weak self] in self?.openMarketBackdropPicker() }
        quickSettingsCard.addRow(marketBackdropRow)

        // 3. 主题配色
        themeColorRow = SettingsRowView(title: "主题配色", icon: "swatchpalette")
        themeColorRow.onTap = { [weak self] in self?.openThemeColor() }
        quickSettingsCard.addRow(themeColorRow)

        // 4. 深色模式
        darkModeRow = SettingsRowView(title: "深色模式", icon: "moon")
        darkModeRow.onTap = { [weak self] in self?.openDarkMode() }
        quickSettingsCard.addRow(darkModeRow)

        // 5. 字体与缩放
        fontSizeRow = SettingsRowView(title: "字体与缩放", icon: "textformat.size")
        fontSizeRow.onTap = { [weak self] in self?.openFontSize() }
        quickSettingsCard.addRow(fontSizeRow)

        // 6. 悬浮盯盘
        monitorRow = SettingsRowView(title: "悬浮盯盘", icon: "waveform.path.ecg")
        monitorRow.onTap = { [weak self] in self?.openFloatingMonitor() }
        quickSettingsCard.addRow(monitorRow)

        // 7. 其他设置
        otherSettingsRow = SettingsRowView(title: "其他设置", icon: "gearshape")
        otherSettingsRow.setRightText("通知 · 卡片 · 动效 · 通用 · 关于")
        otherSettingsRow.onTap = { [weak self] in self?.openSettings() }
        quickSettingsCard.addRow(otherSettingsRow)

        mainStackView.addArrangedSubview(quickSettingsCard)
    }

    // MARK: - 状态刷新

    @objc private func updateHeaderSkin() {
        let skin = MineHeaderSkinManager.shared.currentSkin()
        headerSkinBackdropView.apply(skin: skin)
        skinRow?.setRightText(skin.id == MineHeaderSkin.default.id ? "跟随主题" : skin.name)
        updateSkinQuickPillsVisual()
    }

    @objc private func updateMarketBackdropRowStatus() {
        marketBackdropRow?.setRightText(MarketBackdropStyleStore.shared.currentStyle.displayName)
    }

    @objc private func updateProfileInfo() {
        let session = AuthSessionManager.shared
        avatarImageView.image = session.avatarImage ?? AuthSessionManager.defaultAvatarImage
        nicknameLabel.text = session.displayNickname
        let maskedPhone = session.maskedPhoneNumber
        phoneLabel.text = maskedPhone.isEmpty ? "知行 · 个人工作台" : maskedPhone
    }

    @objc private func updateTodoBadge() {
        let count = HomeTodoDataStore.shared.pendingCount()
        if count > 0 {
            todoBadgeLabel.text = count > 99 ? " 99+ " : " \(count) "
            todoBadgeLabel.isHidden = false
        } else {
            todoBadgeLabel.isHidden = true
        }
    }

    @objc private func updateMessageUnreadDot() {
        messageUnreadDotView.isHidden = AppMessageDataStore.shared.unreadCount() == 0
    }

    @objc private func handleGlassOrThemeChanged() {
        updateGlassRowsState(animated: false)
        updateThemeColorRowStatus()
        refreshGlassAndThemeAppearance()
    }

    private func updateGlassRowsState(animated: Bool) {
        let enabled = AppGlassTheme.isEnabled
        if glassSwitchRow.isSwitchOn != enabled {
            glassSwitchRow.setSwitchOn(enabled, animated: animated)
        }
        let idx = AppGlassIntensity.allCases.firstIndex(of: AppGlassTheme.intensity) ?? 1
        if intensityPillsView.selectedIndex != idx {
            intensityPillsView.select(index: idx, notify: false)
        }
        let shouldHide = !enabled
        if intensityRowContainer.isHidden != shouldHide {
            if animated {
                UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseInOut]) {
                    self.intensityRowContainer.isHidden = shouldHide
                    self.intensityRowContainer.alpha = shouldHide ? 0 : 1
                    self.view.layoutIfNeeded()
                }
            } else {
                intensityRowContainer.isHidden = shouldHide
                intensityRowContainer.alpha = shouldHide ? 0 : 1
            }
        }
    }

    private func updateThemeColorRowStatus() {
        themeColorRow?.setRightText(AppTheme.currentDisplayName)
    }

    private func updateDarkModeRowStatus() {
        let followSystem = UserDefaults.standard.bool(forKey: "appFollowSystemDarkMode")
        let darkModeEnabled = UserDefaults.standard.bool(forKey: "appDarkModeEnabled")
        if followSystem {
            darkModeRow?.setRightText("跟随系统")
        } else {
            darkModeRow?.setRightText(darkModeEnabled ? "深色模式" : "浅色模式")
        }
    }

    @objc private func updateFontSizeRowStatus() {
        fontSizeRow?.setRightText(AppFontManager.shared.currentLevelName)
    }

    @objc private func updateMonitorRowStatus() {
        let store = FloatingMonitorStore.shared
        let hasBall = store.isEnabled
        let hasIsland = store.showInDynamicIsland
        let text: String
        switch (hasIsland, hasBall) {
        case (true, true): text = "灵动岛 + 悬浮球"
        case (true, false): text = "仅灵动岛"
        case (false, true): text = "仅悬浮球"
        case (false, false): text = "已关闭"
        }
        monitorRow?.setRightText(text)
    }

    private func refreshGlassAndThemeAppearance() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glassOn = AppGlassTheme.isEnabled

        view.backgroundColor = glassOn
            ? AppGlassTheme.pageBackgroundColor
            : SettingsStyle.pageBackgroundColor
        meshBackdropView.refreshAppearance()

        // 个人资料卡：玻璃态交由 AppGlassBackingView 渲染；实体态采用柔和半透白/深灰磨砂贴合顶部皮肤横幅
        profileSolidBlurView.isHidden = glassOn
        profileSolidTintView.isHidden = glassOn
        if !glassOn {
            profileSolidBlurView.effect = UIBlurEffect(style: isDark ? .systemMaterialDark : .systemChromeMaterialLight)
            profileSolidTintView.backgroundColor = isDark
                ? UIColor(red: 0.11, green: 0.12, blue: 0.16, alpha: 0.68)
                : UIColor.white.withAlphaComponent(0.76)
            profileCardView.layer.borderWidth = 1.0
            profileCardView.layer.borderColor = (isDark
                ? UIColor.white.withAlphaComponent(0.14)
                : UIColor.white.withAlphaComponent(0.75)).cgColor
        }
        profileCardView.zx_refreshGlassSurfaceIfNeeded()

        profilePillView.backgroundColor = glassOn
            ? AppGlassTheme.subtleFillColor()
            : (isDark ? UIColor.white.withAlphaComponent(0.10) : UIColor.black.withAlphaComponent(0.06))
        updateSkinQuickPillsVisual()

        // 工具图标底块柔和着色
        for item in toolIconContainers {
            let alpha: CGFloat = isDark ? (glassOn ? 0.24 : 0.20) : (glassOn ? 0.14 : 0.11)
            item.view.backgroundColor = item.accent.withAlphaComponent(alpha)
        }
        toolsCardView.zx_refreshGlassSurfaceIfNeeded()
        quickSettingsCard.zx_refreshGlassSurfaceIfNeeded()
        glassSwitchRow?.setIconTintColor(glassOn ? AppTheme.primaryColor : SettingsStyle.iconColor)
    }

    // MARK: - 页面跳转

    private func pushWithNavigationBar(_ viewController: UIViewController) {
        viewController.hidesBottomBarWhenPushed = true
        navigationController?.setNavigationBarHidden(false, animated: true)
        navigationController?.pushViewController(viewController, animated: true)
    }

    @objc private func openProfile() {
        pushWithNavigationBar(ProfileViewController())
    }

    @objc private func openMessageCenter() {
        pushWithNavigationBar(MessageCenterViewController())
    }

    @objc private func openSettings() {
        pushWithNavigationBar(SettingsViewController())
    }

    @objc private func openSkinCenter() {
        pushWithNavigationBar(SkinCenterViewController())
    }

    @objc private func openMarketBackdropPicker() {
        let sheet = MarketCalmBackdropPickerSheet()
        if let presentation = sheet.sheetPresentationController {
            presentation.detents = [.medium()]
            presentation.prefersGrabberVisible = true
            presentation.preferredCornerRadius = 24
        }
        present(sheet, animated: true)
    }

    @objc private func openThemeColor() {
        pushWithNavigationBar(ThemeColorSettingsViewController())
    }

    @objc private func openDarkMode() {
        pushWithNavigationBar(DarkModeSettingsViewController())
    }

    @objc private func openFontSize() {
        pushWithNavigationBar(FontSizeSettingsViewController())
    }

    @objc private func openFloatingMonitor() {
        pushWithNavigationBar(FloatingMonitorManageViewController())
    }

    @objc private func openMyTodos() {
        pushWithNavigationBar(MyTodosViewController())
    }

    @objc private func openWeather() {
        let weatherVC = WeatherViewController()
        weatherVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(weatherVC, animated: true)
    }

    @objc private func openWebsiteManagement() {
        pushWithNavigationBar(WebsiteManagementViewController())
    }

    @objc private func openModelManagement() {
        pushWithNavigationBar(ModelManagementViewController())
    }

    @objc private func openSplitScreen() {
        pushWithNavigationBar(SplitScreenViewController(presentationMode: .pushedStandard))
    }

    @objc private func openQRScanner() {
        let scannerVC = QRScannerViewController()
        scannerVC.modalPresentationStyle = .fullScreen

        scannerVC.onOpenWebsite = { [weak self] urlString in
            guard let self else { return }
            let webVC = WebViewController()
            let hostTitle = URL(string: urlString)?.host ?? urlString
            webVC.website = Website(name: hostTitle, url: urlString)
            webVC.hidesBottomBarWhenPushed = true
            self.navigationController?.setNavigationBarHidden(false, animated: false)
            self.navigationController?.pushViewController(webVC, animated: true)
        }

        scannerVC.onAddWebsite = { [weak self] urlString in
            guard let self else { return }
            let addVC = AddWebsiteViewController()
            addVC.prefilledURL = urlString
            addVC.hidesBottomBarWhenPushed = true
            self.navigationController?.setNavigationBarHidden(false, animated: false)
            self.navigationController?.pushViewController(addVC, animated: true)
        }

        present(scannerVC, animated: true)
    }
}

// MARK: - 行情页面柔和背景预设选择器（商品 / 基金 / 股票自选 / 基金自选）

private final class MarketCalmBackdropPickerSheet: UIViewController {
    private let listStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = AppGlassTheme.isEnabled
            ? AppGlassTheme.pageBackgroundColor
            : SettingsStyle.pageBackgroundColor

        let titleLbl = UILabel()
        titleLbl.text = "行情背景风格"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let subLbl = UILabel()
        subLbl.text = "适用于商品、基金、股票自选与基金自选页面，自动适配浅色、深色与玻璃模式"
        subLbl.font = .systemFont(ofSize: 12.5)
        subLbl.textColor = .secondaryLabel
        subLbl.numberOfLines = 0
        subLbl.translatesAutoresizingMaskIntoConstraints = false

        listStack.axis = .vertical
        listStack.spacing = 10
        listStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(titleLbl)
        view.addSubview(subLbl)
        view.addSubview(listStack)

        NSLayoutConstraint.activate([
            titleLbl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            titleLbl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            titleLbl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            subLbl.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 6),
            subLbl.leadingAnchor.constraint(equalTo: titleLbl.leadingAnchor),
            subLbl.trailingAnchor.constraint(equalTo: titleLbl.trailingAnchor),

            listStack.topAnchor.constraint(equalTo: subLbl.bottomAnchor, constant: 16),
            listStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            listStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
        ])

        renderOptions()
    }

    private func renderOptions() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let selected = MarketBackdropStyleStore.shared.currentStyle
        let isDark = traitCollection.userInterfaceStyle == .dark

        for style in MarketCalmBackdropStyle.allCases {
            let isOn = style == selected
            let row = UIControl()
            row.backgroundColor = isOn
                ? AppTheme.primaryColor.withAlphaComponent(isDark ? 0.20 : 0.10)
                : SettingsStyle.cardBackgroundColor
            row.layer.cornerRadius = 14
            row.layer.borderWidth = isOn ? 1.2 : 0.5
            row.layer.borderColor = (isOn
                ? AppTheme.primaryColor.withAlphaComponent(0.65)
                : UIColor.separator.withAlphaComponent(0.22)).cgColor
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: 58).isActive = true

            let swatch = SwatchGradientPreviewView(style: style)
            swatch.layer.cornerRadius = 10
            swatch.clipsToBounds = true
            swatch.layer.borderWidth = 0.5
            swatch.layer.borderColor = UIColor.label.withAlphaComponent(0.12).cgColor
            swatch.isUserInteractionEnabled = false
            swatch.translatesAutoresizingMaskIntoConstraints = false

            let nameLbl = UILabel()
            nameLbl.text = style.displayName
            nameLbl.font = .systemFont(ofSize: 15, weight: .semibold)
            nameLbl.textColor = .label

            let descLbl = UILabel()
            descLbl.text = style.subtitle
            descLbl.font = .systemFont(ofSize: 12)
            descLbl.textColor = .secondaryLabel

            let textStack = UIStackView(arrangedSubviews: [nameLbl, descLbl])
            textStack.axis = .vertical
            textStack.spacing = 2
            textStack.isUserInteractionEnabled = false
            textStack.translatesAutoresizingMaskIntoConstraints = false

            let checkIv = UIImageView(image: UIImage(
                systemName: isOn ? "checkmark.circle.fill" : "circle",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .medium)
            ))
            checkIv.tintColor = isOn ? AppTheme.primaryColor : .tertiaryLabel
            checkIv.isUserInteractionEnabled = false
            checkIv.translatesAutoresizingMaskIntoConstraints = false

            row.addSubview(swatch)
            row.addSubview(textStack)
            row.addSubview(checkIv)

            NSLayoutConstraint.activate([
                swatch.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
                swatch.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                swatch.widthAnchor.constraint(equalToConstant: 36),
                swatch.heightAnchor.constraint(equalToConstant: 36),

                textStack.leadingAnchor.constraint(equalTo: swatch.trailingAnchor, constant: 12),
                textStack.trailingAnchor.constraint(lessThanOrEqualTo: checkIv.leadingAnchor, constant: -10),
                textStack.centerYAnchor.constraint(equalTo: row.centerYAnchor),

                checkIv.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                checkIv.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])

            row.addAction(UIAction { [weak self] _ in
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                MarketBackdropStyleStore.shared.currentStyle = style
                self?.renderOptions()
            }, for: .touchUpInside)

            listStack.addArrangedSubview(row)
        }
    }
}

private final class SwatchGradientPreviewView: UIView {
    private let grad = CAGradientLayer()
    private let style: MarketCalmBackdropStyle

    init(style: MarketCalmBackdropStyle) {
        self.style = style
        super.init(frame: .zero)
        grad.startPoint = CGPoint(x: 0.2, y: 0.0)
        grad.endPoint = CGPoint(x: 0.8, y: 1.0)
        layer.addSublayer(grad)
        applyColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyColors()
    }

    private func applyColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let c = style.gradientColors(isDark: isDark, alphaScale: 1.0)
        grad.colors = [c.top.cgColor, c.mid.cgColor, c.bottom.cgColor]
    }
}
