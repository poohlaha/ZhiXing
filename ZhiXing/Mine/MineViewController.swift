//
//  MineViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 我的页面控制器
/// 负责展示个人资料、应用设置等个人中心内容
final class MineViewController: UIViewController {
    // MARK: - 页面组件

    /// 顶部个人资料区域
    /// 包含头像、昵称和右上角设置按钮
    /// 该区域固定在页面顶部，不参与滚动
    private let headerView = UIView()

    /// 顶部皮肤背景层（支持纯色、渐变、内置壁纸与自定义相册图片）
    private let headerSkinBackdropView = MineHeaderSkinBackdropView()

    /// 用户头像
    private let avatarImageView = UIImageView()

    /// 用户昵称
    private let nicknameLabel = UILabel()

    /// 脱敏手机号
    private let phoneLabel = UILabel()

    /// 个人资料右侧箭头
    private let profileArrow = UIImageView()

    /// 右上角消息通知按钮（位于设置按钮左侧）
    private let messageButton = UIButton(type: .system)

    /// 消息未读红点
    private let messageUnreadDotView = UIView()

    /// 右上角设置按钮
    private let settingButton = UIButton(type: .system)

    /// 下方浅色背景容器
    /// 顶部左右两侧使用圆角，并向上覆盖蓝色区域
    private let contentContainerView = UIView()

    /// 下方独立滚动视图
    private let scrollView = UIScrollView()

    /// 滚动视图内部内容容器
    private let scrollContentView = UIView()

    /// 功能分组卡片纵向容器
    private let cardsStackView = UIStackView()

    /// 我的待办未完成数量角标
    private let todoBadgeLabel = UILabel()

    // MARK: - 生命周期

    /// 页面加载完成后调用
    override func viewDidLoad() {
        super.viewDidLoad()

        // 清空当前页面标题，避免设置页面的返回按钮显示 Mine 等文字
        navigationItem.title = ""

        // 设置页面基础属性
        setupView()

        // 创建页面布局
        setupUI()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateProfileInfo),
            name: AuthSessionManager.profileDidChangeNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateTodoBadge),
            name: HomeTodoDataStore.didChangeNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateMessageUnreadDot),
            name: AppMessageDataStore.didChangeNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateHeaderSkin),
            name: MineHeaderSkinManager.didChangeNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 页面初始化

    /// 设置页面基础外观
    private func setupView() {
        // 设置页面背景色
        view.backgroundColor = .systemBackground

        // 隐藏系统导航栏，使用自定义顶部区域
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    /// 初始化页面 UI
    private func setupUI() {
        setupHeaderView()
        setupSettingButton()
        setupProfileView()
        setupContentContainer()
        setupScrollView()
        setupFunctionCards()
    }

    // MARK: - 顶部个人资料区域

    /// 创建顶部区域
    /// 背景从屏幕顶部延伸，覆盖状态栏
    private func setupHeaderView() {
        // 使用全局主题主色作为默认底色，并叠加可自定义的皮肤背景层
        headerView.backgroundColor = AppTheme.primaryColor
        headerView.clipsToBounds = true

        headerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerView)

        headerSkinBackdropView.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(headerSkinBackdropView)

        NSLayoutConstraint.activate([
            // 顶部背景延伸到屏幕最上方
            headerView.topAnchor.constraint(
                equalTo: view.topAnchor
            ),

            // 左右铺满屏幕
            headerView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            headerView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),

            headerSkinBackdropView.topAnchor.constraint(equalTo: headerView.topAnchor),
            headerSkinBackdropView.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            headerSkinBackdropView.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            headerSkinBackdropView.bottomAnchor.constraint(equalTo: headerView.bottomAnchor),
        ])

        updateHeaderSkin()
    }

    /// 刷新顶部皮肤背景
    @objc private func updateHeaderSkin() {
        headerSkinBackdropView.apply(skin: MineHeaderSkinManager.shared.currentSkin())
    }

    /// 创建右上角消息通知按钮（左侧）与设置按钮（右侧）
    private func setupSettingButton() {
        // 1. 设置按钮（最右侧）
        settingButton.setImage(
            UIImage(systemName: "gearshape"),
            for: .normal
        )
        settingButton.tintColor = .white
        settingButton.accessibilityLabel = "设置"
        settingButton.translatesAutoresizingMaskIntoConstraints = false
        settingButton.addTarget(
            self,
            action: #selector(openSettings),
            for: .touchUpInside
        )

        // 2. 消息通知按钮（位于设置按钮左侧，带未读红点）
        messageButton.setImage(
            UIImage(systemName: "bell"),
            for: .normal
        )
        messageButton.tintColor = .white
        messageButton.accessibilityLabel = "消息中心"
        messageButton.translatesAutoresizingMaskIntoConstraints = false
        messageButton.addTarget(
            self,
            action: #selector(openMessageCenter),
            for: .touchUpInside
        )

        messageUnreadDotView.backgroundColor = .systemRed
        messageUnreadDotView.layer.cornerRadius = 4
        messageUnreadDotView.isUserInteractionEnabled = false
        messageUnreadDotView.isHidden = true
        messageUnreadDotView.translatesAutoresizingMaskIntoConstraints = false
        messageButton.addSubview(messageUnreadDotView)

        headerView.addSubview(messageButton)
        headerView.addSubview(settingButton)

        NSLayoutConstraint.activate([
            // 设置按钮放在顶部第一行，与下方个人资料区留出充足间距
            settingButton.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 4
            ),
            settingButton.trailingAnchor.constraint(
                equalTo: headerView.trailingAnchor,
                constant: -16
            ),
            settingButton.widthAnchor.constraint(equalToConstant: 44),
            settingButton.heightAnchor.constraint(equalToConstant: 44),

            // 消息按钮紧靠设置按钮左侧
            messageButton.centerYAnchor.constraint(equalTo: settingButton.centerYAnchor),
            messageButton.trailingAnchor.constraint(
                equalTo: settingButton.leadingAnchor,
                constant: -2
            ),
            messageButton.widthAnchor.constraint(equalToConstant: 44),
            messageButton.heightAnchor.constraint(equalToConstant: 44),

            messageUnreadDotView.topAnchor.constraint(equalTo: messageButton.topAnchor, constant: 10),
            messageUnreadDotView.trailingAnchor.constraint(equalTo: messageButton.trailingAnchor, constant: -10),
            messageUnreadDotView.widthAnchor.constraint(equalToConstant: 8),
            messageUnreadDotView.heightAnchor.constraint(equalToConstant: 8),
        ])

        updateMessageUnreadDot()
    }

    // MARK: - 个人资料区域

    /// 创建头像、昵称和个人资料箭头
    private func setupProfileView() {
        // 默认用户头像（圆角矩形）
        avatarImageView.tintColor = .white
        avatarImageView.backgroundColor = .clear
        avatarImageView.layer.cornerRadius = 14
        avatarImageView.clipsToBounds = true
        avatarImageView.translatesAutoresizingMaskIntoConstraints = false

        // 用户昵称
        nicknameLabel.textColor = .white
        nicknameLabel.font = .systemFont(
            ofSize: 20,
            weight: .semibold
        )
        nicknameLabel.numberOfLines = 1

        // 脱敏手机号（小字）
        phoneLabel.textColor = UIColor.white.withAlphaComponent(0.78)
        phoneLabel.font = .systemFont(ofSize: 13)
        phoneLabel.numberOfLines = 1

        let profileTextStackView = UIStackView(
            arrangedSubviews: [
                nicknameLabel,
                phoneLabel,
            ]
        )
        profileTextStackView.axis = .vertical
        profileTextStackView.alignment = .leading
        profileTextStackView.spacing = 4
        profileTextStackView.translatesAutoresizingMaskIntoConstraints = false

        // 个人资料右侧箭头
        profileArrow.image = UIImage(
            systemName: "chevron.right"
        )
        profileArrow.tintColor = .white
        profileArrow.contentMode = .scaleAspectFit
        profileArrow.translatesAutoresizingMaskIntoConstraints = false

        // 添加到顶部区域
        headerView.addSubview(avatarImageView)
        headerView.addSubview(profileTextStackView)
        headerView.addSubview(profileArrow)

        NSLayoutConstraint.activate([
            // 头像位于设置行下方，避免与设置按钮热区重叠
            avatarImageView.topAnchor.constraint(
                equalTo: settingButton.bottomAnchor,
                constant: 14
            ),
            avatarImageView.leadingAnchor.constraint(
                equalTo: headerView.leadingAnchor,
                constant: 22
            ),
            avatarImageView.bottomAnchor.constraint(
                equalTo: headerView.bottomAnchor,
                constant: -42
            ),
            avatarImageView.widthAnchor.constraint(
                equalToConstant: 60
            ),
            avatarImageView.heightAnchor.constraint(
                equalToConstant: 60
            ),

            // 昵称与手机号位于头像右侧居中
            profileTextStackView.leadingAnchor.constraint(
                equalTo: avatarImageView.trailingAnchor,
                constant: 14
            ),
            profileTextStackView.centerYAnchor.constraint(
                equalTo: avatarImageView.centerYAnchor
            ),
            profileTextStackView.trailingAnchor.constraint(
                lessThanOrEqualTo: profileArrow.leadingAnchor,
                constant: -12
            ),

            // 箭头固定在整个顶部区域最右侧
            profileArrow.trailingAnchor.constraint(
                equalTo: headerView.trailingAnchor,
                constant: -24
            ),
            profileArrow.centerYAnchor.constraint(
                equalTo: avatarImageView.centerYAnchor
            ),
            profileArrow.widthAnchor.constraint(
                equalToConstant: 12
            ),
            profileArrow.heightAnchor.constraint(
                equalToConstant: 16
            ),
        ])

        // 点击个人资料整行（头像 / 昵称 / 右侧箭头）进入个人资料页
        let profileTapButton = UIButton(type: .custom)
        profileTapButton.backgroundColor = .clear
        profileTapButton.translatesAutoresizingMaskIntoConstraints = false
        profileTapButton.addTarget(
            self,
            action: #selector(openProfile),
            for: .touchUpInside
        )
        headerView.addSubview(profileTapButton)

        NSLayoutConstraint.activate([
            profileTapButton.leadingAnchor.constraint(equalTo: avatarImageView.leadingAnchor),
            profileTapButton.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -12),
            profileTapButton.topAnchor.constraint(equalTo: avatarImageView.topAnchor, constant: -4),
            profileTapButton.bottomAnchor.constraint(equalTo: avatarImageView.bottomAnchor, constant: 6),
        ])

        // 确保顶部按钮层级始终在最上方，不被个人资料点击层拦截
        headerView.bringSubviewToFront(messageButton)
        headerView.bringSubviewToFront(settingButton)

        updateProfileInfo()
    }

    /// 刷新顶部头像、昵称与脱敏手机号
    @objc private func updateProfileInfo() {
        let session = AuthSessionManager.shared

        avatarImageView.image = session.avatarImage ?? AuthSessionManager.defaultAvatarImage
        avatarImageView.contentMode = .scaleAspectFill

        nicknameLabel.text = session.displayNickname

        let maskedPhone = session.maskedPhoneNumber
        phoneLabel.text = maskedPhone
        phoneLabel.isHidden = maskedPhone.isEmpty
    }

    // MARK: - 下方内容区域

    /// 创建下方浅色背景容器
    /// 容器向上覆盖蓝色区域一部分
    /// 只有顶部左右两个角设置圆角
    private func setupContentContainer() {
        contentContainerView.backgroundColor = SettingsStyle.pageBackgroundColor
        contentContainerView.layer.cornerRadius = 24

        // 只设置顶部两个圆角
        contentContainerView.layer.maskedCorners = [
            .layerMinXMinYCorner,
            .layerMaxXMinYCorner,
        ]

        contentContainerView.clipsToBounds = true
        contentContainerView.translatesAutoresizingMaskIntoConstraints = false

        // 添加到主页面
        // 由于顶部区域已经先添加，因此浅色区域会覆盖蓝色区域底部
        view.addSubview(contentContainerView)

        NSLayoutConstraint.activate([
            // 向上覆盖蓝色区域 24pt
            contentContainerView.topAnchor.constraint(
                equalTo: headerView.bottomAnchor,
                constant: -24
            ),

            // 左右铺满屏幕
            contentContainerView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            contentContainerView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),

            // 延伸到页面底部
            contentContainerView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            ),
        ])
    }

    // MARK: - 滚动区域

    /// 创建下方独立滚动视图
    /// 顶部个人资料区域不参与滚动
    private func setupScrollView() {
        scrollView.backgroundColor = .clear
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        contentContainerView.addSubview(scrollView)

        NSLayoutConstraint.activate([
            // 滚动视图填满下方容器
            scrollView.topAnchor.constraint(
                equalTo: contentContainerView.topAnchor
            ),
            scrollView.leadingAnchor.constraint(
                equalTo: contentContainerView.leadingAnchor
            ),
            scrollView.trailingAnchor.constraint(
                equalTo: contentContainerView.trailingAnchor
            ),
            scrollView.bottomAnchor.constraint(
                equalTo: contentContainerView.bottomAnchor
            ),
        ])

        // 创建滚动内容容器
        scrollContentView.backgroundColor = .clear
        scrollContentView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.addSubview(scrollContentView)

        NSLayoutConstraint.activate([
            // 内容容器绑定滚动视图的内容区域
            scrollContentView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor
            ),
            scrollContentView.leadingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.leadingAnchor
            ),
            scrollContentView.trailingAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.trailingAnchor
            ),
            scrollContentView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor
            ),

            // 内容容器宽度与滚动视图保持一致
            scrollContentView.widthAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.widthAnchor
            ),
        ])
    }

    // MARK: - 功能分组卡片（数据管理 / 效率工具）

    /// 创建功能分组卡片
    /// - 数据管理：网址管理、模型管理
    /// - 效率工具：我的待办、分屏工作台、扫一扫、天气
    private func setupFunctionCards() {
        cardsStackView.axis = .vertical
        cardsStackView.spacing = 14
        cardsStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollContentView.addSubview(cardsStackView)

        let websiteButton = makeCommonEntryButton(
            symbolName: "folder",
            title: "网址管理",
            action: #selector(openWebsiteManagement)
        )
        let modelButton = makeCommonEntryButton(
            symbolName: "square.stack.3d.up",
            title: "模型管理",
            action: #selector(openModelManagement)
        )

        let todoButton = makeCommonEntryButton(
            symbolName: "checklist",
            title: "我的待办",
            action: #selector(openMyTodos)
        )
        let splitScreenButton = makeCommonEntryButton(
            symbolName: "rectangle.split.1x2",
            title: "分屏工作台",
            action: #selector(openSplitScreen)
        )
        let scanButton = makeCommonEntryButton(
            symbolName: "qrcode.viewfinder",
            title: "扫一扫",
            action: #selector(openQRScanner)
        )
        let weatherButton = makeCommonEntryButton(
            symbolName: "cloud.sun",
            title: "天气",
            action: #selector(openWeather)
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

        let dataCard = makeSectionCard(
            title: "数据管理",
            buttons: [websiteButton, modelButton]
        )
        let toolsCard = makeSectionCard(
            title: "效率工具",
            buttons: [todoButton, splitScreenButton, scanButton, weatherButton]
        )

        cardsStackView.addArrangedSubview(dataCard)
        cardsStackView.addArrangedSubview(toolsCard)

        NSLayoutConstraint.activate([
            cardsStackView.topAnchor.constraint(
                equalTo: scrollContentView.topAnchor,
                constant: 20
            ),
            cardsStackView.leadingAnchor.constraint(
                equalTo: scrollContentView.leadingAnchor,
                constant: 16
            ),
            cardsStackView.trailingAnchor.constraint(
                equalTo: scrollContentView.trailingAnchor,
                constant: -16
            ),
            cardsStackView.bottomAnchor.constraint(
                lessThanOrEqualTo: scrollContentView.bottomAnchor,
                constant: -20
            ),

            todoBadgeLabel.topAnchor.constraint(equalTo: todoButton.topAnchor, constant: 2),
            todoBadgeLabel.centerXAnchor.constraint(equalTo: todoButton.centerXAnchor, constant: 18),
            todoBadgeLabel.heightAnchor.constraint(equalToConstant: 18),
            todoBadgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 18),
        ])

        let contentBottomConstraint = cardsStackView.bottomAnchor.constraint(
            equalTo: scrollContentView.bottomAnchor,
            constant: -20
        )
        contentBottomConstraint.priority = .defaultHigh
        contentBottomConstraint.isActive = true

        updateTodoBadge()
    }

    private func makeSectionCard(title: String, buttons: [UIButton]) -> UIView {
        let cardView = UIView()
        cardView.backgroundColor = SettingsStyle.cardBackgroundColor
        cardView.layer.cornerRadius = 18
        cardView.clipsToBounds = true
        cardView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.textColor = .label
        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(titleLabel)

        let entriesStackView = UIStackView()
        entriesStackView.axis = .vertical
        entriesStackView.spacing = 12
        entriesStackView.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(entriesStackView)

        let columns = 4
        var index = 0
        while index < buttons.count {
            let end = min(index + columns, buttons.count)
            var rowViews: [UIView] = Array(buttons[index ..< end])
            while rowViews.count < columns {
                rowViews.append(UIView())
            }
            let rowStack = UIStackView(arrangedSubviews: rowViews)
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 8
            rowStack.heightAnchor.constraint(equalToConstant: 66).isActive = true
            entriesStackView.addArrangedSubview(rowStack)
            index = end
        }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 18),
            titleLabel.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 18),
            titleLabel.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -18),

            entriesStackView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 14),
            entriesStackView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            entriesStackView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            entriesStackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -18),
        ])

        return cardView
    }

    private func makeCommonEntryButton(
        symbolName: String,
        title: String,
        action: Selector
    ) -> UIButton {
        let button = UIButton(type: .custom)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: action, for: .touchUpInside)

        let iconImageView = UIImageView(image: UIImage(systemName: symbolName))
        iconImageView.tintColor = .label
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 13)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let stackView = UIStackView(arrangedSubviews: [iconImageView, titleLabel])
        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.spacing = 6
        stackView.isUserInteractionEnabled = false
        stackView.translatesAutoresizingMaskIntoConstraints = false

        button.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 28),
            iconImageView.heightAnchor.constraint(equalToConstant: 28),
        ])

        return button
    }

    /// 刷新「我的待办」未完成角标
    @objc private func updateTodoBadge() {
        let count = HomeTodoDataStore.shared.pendingCount()
        if count > 0 {
            todoBadgeLabel.text = count > 99 ? " 99+ " : " \(count) "
            todoBadgeLabel.isHidden = false
        } else {
            todoBadgeLabel.isHidden = true
        }
    }

    // MARK: - 页面跳转

    /// 打开二维码扫描页面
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

    /// 打开模型管理页面
    @objc private func openModelManagement() {
        let modelManagementVC = ModelManagementViewController()

        // 推入下一级页面时隐藏底部 TabBar
        modelManagementVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            modelManagementVC,
            animated: true
        )
    }

    /// 打开网址管理页面
    @objc private func openWebsiteManagement() {
        let websiteManagementVC = WebsiteManagementViewController()

        // 推入下一级页面时隐藏底部 TabBar
        websiteManagementVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            websiteManagementVC,
            animated: true
        )
    }

    /// 打开天气页面
    @objc private func openWeather() {
        let weatherVC = WeatherViewController()
        weatherVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            weatherVC,
            animated: true
        )
    }

    /// 打开分屏工作台页面（传统 Push 方式进入，保留公共返回按钮）
    @objc private func openSplitScreen() {
        let splitVC = SplitScreenViewController(presentationMode: .pushedStandard)
        splitVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            splitVC,
            animated: true
        )
    }

    /// 打开我的待办页面
    @objc private func openMyTodos() {
        let myTodosVC = MyTodosViewController()
        myTodosVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            myTodosVC,
            animated: true
        )
    }

    /// 刷新消息中心未读红点
    @objc private func updateMessageUnreadDot() {
        messageUnreadDotView.isHidden = AppMessageDataStore.shared.unreadCount() == 0
    }

    /// 打开消息中心页面
    @objc private func openMessageCenter() {
        let messageVC = MessageCenterViewController()
        messageVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            messageVC,
            animated: true
        )
    }

    /// 打开设置页面
    @objc private func openSettings() {
        let settingsVC = SettingsViewController()

        // 推入下一级页面时隐藏底部 TabBar
        settingsVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            settingsVC,
            animated: true
        )
    }

    /// 打开个人资料页面
    @objc private func openProfile() {
        let profileVC = ProfileViewController()
        profileVC.hidesBottomBarWhenPushed = true

        navigationController?.pushViewController(
            profileVC,
            animated: true
        )
    }

    /// 页面即将显示时隐藏系统导航栏并刷新个人资料
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        navigationController?.setNavigationBarHidden(true, animated: animated)
        TodoNotificationManager.shared.syncDeliveredNotifications()
        updateHeaderSkin()
        updateProfileInfo()
        updateTodoBadge()
        updateMessageUnreadDot()
    }
}
