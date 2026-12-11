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

    /// 用户头像
    private let avatarImageView = UIImageView()

    /// 用户昵称
    private let nicknameLabel = UILabel()

    /// 脱敏手机号
    private let phoneLabel = UILabel()

    /// 个人资料右侧箭头
    private let profileArrow = UIImageView()

    /// 右上角设置按钮
    private let settingButton = UIButton(type: .system)

    /// 下方浅色背景容器
    /// 顶部左右两侧使用圆角，并向上覆盖蓝色区域
    private let contentContainerView = UIView()

    /// 下方独立滚动视图
    private let scrollView = UIScrollView()

    /// 滚动视图内部内容容器
    private let scrollContentView = UIView()

    /// 我的常用白色卡片
    private let commonCardView = UIView()

    /// 我的常用标题
    private let commonTitleLabel = UILabel()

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
        setupCommonCard()
    }

    // MARK: - 顶部个人资料区域

    /// 创建顶部区域
    /// 背景从屏幕顶部延伸，覆盖状态栏
    private func setupHeaderView() {
        // 使用全局主题主色（低饱和度薰衣草紫）
        headerView.backgroundColor = AppTheme.primaryColor

        headerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerView)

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

            // 顶部区域固定高度
            headerView.heightAnchor.constraint(
                equalToConstant: 210
            ),
        ])
    }

    /// 创建右上角设置按钮
    private func setupSettingButton() {
        // 使用系统齿轮图标
        settingButton.setImage(
            UIImage(systemName: "gearshape"),
            for: .normal
        )

        settingButton.tintColor = .white
        settingButton.translatesAutoresizingMaskIntoConstraints = false

        headerView.addSubview(settingButton)

        NSLayoutConstraint.activate([
            // 设置按钮放在第一行
            settingButton.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 8
            ),

            // 设置按钮靠右
            settingButton.trailingAnchor.constraint(
                equalTo: headerView.trailingAnchor,
                constant: -24
            ),

            // 扩大按钮点击区域
            settingButton.widthAnchor.constraint(
                equalToConstant: 48
            ),
            settingButton.heightAnchor.constraint(
                equalToConstant: 48
            ),
        ])

        // 点击设置按钮进入设置页面
        settingButton.addTarget(
            self,
            action: #selector(openSettings),
            for: .touchUpInside
        )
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
            // 头像位置和尺寸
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
            profileTapButton.topAnchor.constraint(equalTo: avatarImageView.topAnchor, constant: -8),
            profileTapButton.bottomAnchor.constraint(equalTo: avatarImageView.bottomAnchor, constant: 8),
        ])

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

    // MARK: - 我的常用卡片

    /// 创建我的常用白色大卡片
    /// 展示我的常用标题和网址管理入口
    private func setupCommonCard() {
        // 设置我的常用卡片背景，自动适配深色模式
        commonCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        commonCardView.layer.cornerRadius = 18
        commonCardView.clipsToBounds = true
        commonCardView.translatesAutoresizingMaskIntoConstraints = false

        scrollContentView.addSubview(commonCardView)

        // 我的常用标题
        commonTitleLabel.text = "我的常用"
        commonTitleLabel.textColor = .label
        commonTitleLabel.font = .systemFont(
            ofSize: 17,
            weight: .semibold
        )
        commonTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        commonCardView.addSubview(commonTitleLabel)

        // 网址管理入口按钮
        let websiteManagementButton = UIButton(type: .custom)
        websiteManagementButton.translatesAutoresizingMaskIntoConstraints = false
        websiteManagementButton.addTarget(
            self,
            action: #selector(openWebsiteManagement),
            for: .touchUpInside
        )

        // 网址管理图标
        let websiteIconImageView = UIImageView(
            image: UIImage(systemName: "folder") // globe
        )
        websiteIconImageView.tintColor = .label
        websiteIconImageView.contentMode = .scaleAspectFit
        websiteIconImageView.translatesAutoresizingMaskIntoConstraints = false

        // 网址管理名称
        let websiteTitleLabel = UILabel()
        websiteTitleLabel.text = "网址管理"
        websiteTitleLabel.font = .systemFont(ofSize: 13)
        websiteTitleLabel.textColor = .label
        websiteTitleLabel.textAlignment = .center
        websiteTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 图标和文字纵向排列
        let websiteStackView = UIStackView(
            arrangedSubviews: [
                websiteIconImageView,
                websiteTitleLabel,
            ]
        )
        websiteStackView.axis = .vertical
        websiteStackView.alignment = .center
        websiteStackView.spacing = 4
        websiteStackView.isUserInteractionEnabled = false
        websiteStackView.translatesAutoresizingMaskIntoConstraints = false

        websiteManagementButton.addSubview(websiteStackView)
        commonCardView.addSubview(websiteManagementButton)

        // 模型管理入口按钮
        let modelManagementButton = UIButton(type: .custom)
        modelManagementButton.translatesAutoresizingMaskIntoConstraints = false

        modelManagementButton.addTarget(
            self,
            action: #selector(openModelManagement),
            for: .touchUpInside
        )

        // 模型管理图标
        let modelIconImageView = UIImageView(
            image: UIImage(systemName: "square.stack.3d.up")
        )
        modelIconImageView.tintColor = .label
        modelIconImageView.contentMode = .scaleAspectFit
        modelIconImageView.translatesAutoresizingMaskIntoConstraints = false

        // 模型管理名称
        let modelTitleLabel = UILabel()
        modelTitleLabel.text = "模型管理"
        modelTitleLabel.font = .systemFont(ofSize: 13)
        modelTitleLabel.textColor = .label
        modelTitleLabel.textAlignment = .center
        modelTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 图标和文字纵向排列
        let modelStackView = UIStackView(
            arrangedSubviews: [
                modelIconImageView,
                modelTitleLabel,
            ]
        )
        modelStackView.axis = .vertical
        modelStackView.alignment = .center
        modelStackView.spacing = 4
        modelStackView.isUserInteractionEnabled = false
        modelStackView.translatesAutoresizingMaskIntoConstraints = false

        modelManagementButton.addSubview(modelStackView)
        commonCardView.addSubview(modelManagementButton)

        // 扫一扫入口按钮
        let scanButton = UIButton(type: .custom)
        scanButton.translatesAutoresizingMaskIntoConstraints = false
        scanButton.addTarget(
            self,
            action: #selector(openQRScanner),
            for: .touchUpInside
        )

        let scanIconImageView = UIImageView(
            image: UIImage(systemName: "qrcode.viewfinder")
        )
        scanIconImageView.tintColor = .label
        scanIconImageView.contentMode = .scaleAspectFit
        scanIconImageView.translatesAutoresizingMaskIntoConstraints = false

        let scanTitleLabel = UILabel()
        scanTitleLabel.text = "扫一扫"
        scanTitleLabel.font = .systemFont(ofSize: 13)
        scanTitleLabel.textColor = .label
        scanTitleLabel.textAlignment = .center
        scanTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let scanStackView = UIStackView(
            arrangedSubviews: [
                scanIconImageView,
                scanTitleLabel,
            ]
        )
        scanStackView.axis = .vertical
        scanStackView.alignment = .center
        scanStackView.spacing = 4
        scanStackView.isUserInteractionEnabled = false
        scanStackView.translatesAutoresizingMaskIntoConstraints = false

        scanButton.addSubview(scanStackView)
        commonCardView.addSubview(scanButton)

        NSLayoutConstraint.activate([
            // 卡片距离浅色背景左右各 16pt
            commonCardView.topAnchor.constraint(
                equalTo: scrollContentView.topAnchor,
                constant: 20
            ),
            commonCardView.leadingAnchor.constraint(
                equalTo: scrollContentView.leadingAnchor,
                constant: 16
            ),
            commonCardView.trailingAnchor.constraint(
                equalTo: scrollContentView.trailingAnchor,
                constant: -16
            ),

            // 卡片高度
            commonCardView.heightAnchor.constraint(
                equalToConstant: 160
            ),

            // 我的常用标题位置
            commonTitleLabel.topAnchor.constraint(
                equalTo: commonCardView.topAnchor,
                constant: 18
            ),
            commonTitleLabel.leadingAnchor.constraint(
                equalTo: commonCardView.leadingAnchor,
                constant: 18
            ),

            // 网址管理按钮位置
            websiteManagementButton.topAnchor.constraint(
                equalTo: commonTitleLabel.bottomAnchor,
                constant: 12
            ),
            websiteManagementButton.leadingAnchor.constraint(
                equalTo: commonCardView.leadingAnchor,
                constant: 18
            ),
            websiteManagementButton.widthAnchor.constraint(
                equalToConstant: 60
            ),
            websiteManagementButton.heightAnchor.constraint(
                equalToConstant: 60
            ),

            // 模型管理按钮位置
            modelManagementButton.topAnchor.constraint(
                equalTo: websiteManagementButton.topAnchor
            ),
            modelManagementButton.leadingAnchor.constraint(
                equalTo: websiteManagementButton.trailingAnchor,
                constant: 24
            ),
            modelManagementButton.widthAnchor.constraint(
                equalToConstant: 60
            ),
            modelManagementButton.heightAnchor.constraint(
                equalToConstant: 60
            ),

            // 模型管理图标和文字居中
            modelStackView.centerXAnchor.constraint(
                equalTo: modelManagementButton.centerXAnchor
            ),
            modelStackView.centerYAnchor.constraint(
                equalTo: modelManagementButton.centerYAnchor
            ),

            // 模型管理图标尺寸
            modelIconImageView.widthAnchor.constraint(
                equalToConstant: 28
            ),
            modelIconImageView.heightAnchor.constraint(
                equalToConstant: 28
            ),

            // 扫一扫按钮位置
            scanButton.topAnchor.constraint(
                equalTo: modelManagementButton.topAnchor
            ),
            scanButton.leadingAnchor.constraint(
                equalTo: modelManagementButton.trailingAnchor,
                constant: 24
            ),
            scanButton.widthAnchor.constraint(
                equalToConstant: 60
            ),
            scanButton.heightAnchor.constraint(
                equalToConstant: 60
            ),

            scanStackView.centerXAnchor.constraint(
                equalTo: scanButton.centerXAnchor
            ),
            scanStackView.centerYAnchor.constraint(
                equalTo: scanButton.centerYAnchor
            ),

            scanIconImageView.widthAnchor.constraint(
                equalToConstant: 28
            ),
            scanIconImageView.heightAnchor.constraint(
                equalToConstant: 28
            ),

            // 图标和文字紧凑排列，并在按钮中居中
            websiteStackView.centerXAnchor.constraint(
                equalTo: websiteManagementButton.centerXAnchor
            ),
            websiteStackView.centerYAnchor.constraint(
                equalTo: websiteManagementButton.centerYAnchor
            ),
            websiteStackView.leadingAnchor.constraint(
                greaterThanOrEqualTo: websiteManagementButton.leadingAnchor
            ),
            websiteStackView.trailingAnchor.constraint(
                lessThanOrEqualTo: websiteManagementButton.trailingAnchor
            ),

            // 图标尺寸
            websiteIconImageView.widthAnchor.constraint(
                equalToConstant: 28
            ),
            websiteIconImageView.heightAnchor.constraint(
                equalToConstant: 28
            ),

            // 内容容器底部留白
            commonCardView.bottomAnchor.constraint(
                lessThanOrEqualTo: scrollContentView.bottomAnchor,
                constant: -20
            ),
        ])

        // 确保滚动内容至少延伸到卡片底部
        let contentBottomConstraint = commonCardView.bottomAnchor.constraint(
            equalTo: scrollContentView.bottomAnchor,
            constant: -20
        )
        contentBottomConstraint.priority = .defaultHigh
        contentBottomConstraint.isActive = true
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
        updateProfileInfo()
    }
}
