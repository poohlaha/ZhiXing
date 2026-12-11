//
//  AboutViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 关于我们页面控制器
final class AboutViewController: UIViewController {
    // MARK: - 常量

    private let developerEmail = "poohlaha@gmail.com"
    private let githubRepoURL = "https://github.com/poohlaha/ZhiXing"

    // MARK: - 页面组件

    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    private let heroView = UIView()
    private let logoImageView = UIImageView()
    private let nameLabel = UILabel()
    private let versionLabel = UILabel()
    private let sloganBadgeLabel = UILabel()

    private let infoCardView = SettingsCardView()

    private let footerView = UIView()
    private let userAgreementButton = UIButton(type: .system)
    private let privacyPolicyButton = UIButton(type: .system)
    private let copyrightLabel = UILabel()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupLayout()
        setupHeroSection()
        setupInfoCard()
        setupFooterSection()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        setupCustomNavigationBar(title: "关于我们")
    }

    // MARK: - 布局骨架

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStackView.axis = .vertical
        contentStackView.spacing = 20
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStackView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor,
                constant: 20
            ),
            contentStackView.leadingAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.leadingAnchor,
                constant: SettingsStyle.cardHorizontalMargin
            ),
            contentStackView.trailingAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.trailingAnchor,
                constant: -SettingsStyle.cardHorizontalMargin
            ),
            contentStackView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor,
                constant: -32
            ),
        ])
    }

    // MARK: - 顶部品牌区

    private func setupHeroSection() {
        heroView.translatesAutoresizingMaskIntoConstraints = false

        let logoContainer = UIView()
        logoContainer.layer.shadowColor = AppTheme.primaryColor.cgColor
        logoContainer.layer.shadowOpacity = 0.28
        logoContainer.layer.shadowRadius = 16
        logoContainer.layer.shadowOffset = CGSize(width: 0, height: 8)
        logoContainer.translatesAutoresizingMaskIntoConstraints = false

        logoImageView.image = UIImage(named: "AppLogo")
        logoImageView.contentMode = .scaleAspectFill
        logoImageView.layer.cornerRadius = 18
        logoImageView.clipsToBounds = true
        logoImageView.backgroundColor = AppTheme.primaryColor
        logoImageView.translatesAutoresizingMaskIntoConstraints = false
        logoContainer.addSubview(logoImageView)

        nameLabel.text = AppConfig.appName
        nameLabel.font = .systemFont(ofSize: 22, weight: .bold)
        nameLabel.textColor = .label
        nameLabel.textAlignment = .center
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        versionLabel.text = formattedVersionText()
        versionLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        versionLabel.textColor = .secondaryLabel
        versionLabel.textAlignment = .center
        versionLabel.translatesAutoresizingMaskIntoConstraints = false

        sloganBadgeLabel.text = "  知行合一，让信息触手可及  "
        sloganBadgeLabel.font = .systemFont(ofSize: 13, weight: .medium)
        sloganBadgeLabel.textColor = AppTheme.primaryColor
        sloganBadgeLabel.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        sloganBadgeLabel.textAlignment = .center
        sloganBadgeLabel.layer.cornerRadius = 13
        sloganBadgeLabel.clipsToBounds = true
        sloganBadgeLabel.translatesAutoresizingMaskIntoConstraints = false

        heroView.addSubview(logoContainer)
        heroView.addSubview(nameLabel)
        heroView.addSubview(versionLabel)
        heroView.addSubview(sloganBadgeLabel)

        NSLayoutConstraint.activate([
            logoContainer.topAnchor.constraint(equalTo: heroView.topAnchor, constant: 8),
            logoContainer.centerXAnchor.constraint(equalTo: heroView.centerXAnchor),
            logoContainer.widthAnchor.constraint(equalToConstant: 78),
            logoContainer.heightAnchor.constraint(equalToConstant: 78),

            logoImageView.topAnchor.constraint(equalTo: logoContainer.topAnchor),
            logoImageView.leadingAnchor.constraint(equalTo: logoContainer.leadingAnchor),
            logoImageView.trailingAnchor.constraint(equalTo: logoContainer.trailingAnchor),
            logoImageView.bottomAnchor.constraint(equalTo: logoContainer.bottomAnchor),

            nameLabel.topAnchor.constraint(equalTo: logoContainer.bottomAnchor, constant: 14),
            nameLabel.centerXAnchor.constraint(equalTo: heroView.centerXAnchor),

            versionLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 4),
            versionLabel.centerXAnchor.constraint(equalTo: heroView.centerXAnchor),

            sloganBadgeLabel.topAnchor.constraint(equalTo: versionLabel.bottomAnchor, constant: 10),
            sloganBadgeLabel.centerXAnchor.constraint(equalTo: heroView.centerXAnchor),
            sloganBadgeLabel.heightAnchor.constraint(equalToConstant: 26),
            sloganBadgeLabel.bottomAnchor.constraint(equalTo: heroView.bottomAnchor, constant: -6),
        ])

        contentStackView.addArrangedSubview(heroView)
    }

    // MARK: - 功能信息卡片

    private func setupInfoCard() {
        let featureRow = SettingsRowView(title: "功能介绍", icon: "sparkles")
        featureRow.onTap = { [weak self] in
            self?.presentDocumentSheet(
                title: "功能介绍",
                content: """
                知行（ZhiXing）是一款专注于个人信息管理与效率提升的 iOS 应用：

                • 网址管理：支持自定义分组、多标签关联、收藏筛选、关键词搜索，以及 JSON 备份导入导出。
                • AI 助手：支持自定义 AI 模型管理与一键切换，支持本机/局域网地址与默认模型同步。
                • 阅读窗口与浮窗：支持多网页挂起至阅读窗口并按时间排序恢复，也支持可拖动浮窗随时切换阅读。
                • 隐私与安全：所有数据均保存在当前设备本地，支持 Face ID / 指纹锁与后台自动重新验证。
                • 个性化体验：支持全局字体大小五档实时缩放、浅色/深色模式切换与清澈网页刷新音效。
                """
            )
        }

        let updateRow = SettingsRowView(title: "检查更新", icon: "arrow.triangle.2.circlepath")
        updateRow.setRightText("已是最新")
        updateRow.onTap = { [weak self] in
            guard let self else { return }
            let version = self.shortVersionString()
            self.showToast("当前已是最新版本 v\(version)")
        }

        let contactRow = SettingsRowView(title: "联系开发者", icon: "envelope")
        contactRow.setRightText(developerEmail)
        contactRow.onTap = { [weak self] in
            guard let self else { return }
            UIPasteboard.general.string = self.developerEmail
            self.showToast("已复制邮箱：\(self.developerEmail)")
        }

        let repoRow = SettingsRowView(title: "开源地址", icon: "chevron.left.forwardslash.chevron.right")
        repoRow.setRightText("GitHub")
        repoRow.onTap = { [weak self] in
            self?.openGitHubRepository()
        }

        let rows = [featureRow, updateRow, contactRow, repoRow]
        for (index, row) in rows.enumerated() {
            infoCardView.addRow(row)
            if index < rows.count - 1 {
                infoCardView.addSeparator()
            }
        }

        contentStackView.addArrangedSubview(infoCardView)
    }

    // MARK: - 底部协议与版权

    private func setupFooterSection() {
        footerView.translatesAutoresizingMaskIntoConstraints = false

        userAgreementButton.setTitle("《用户协议》", for: .normal)
        userAgreementButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        userAgreementButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        userAgreementButton.addTarget(self, action: #selector(userAgreementTapped), for: .touchUpInside)

        let dividerLabel = UILabel()
        dividerLabel.text = "|"
        dividerLabel.font = .systemFont(ofSize: 12)
        dividerLabel.textColor = .tertiaryLabel

        privacyPolicyButton.setTitle("《隐私政策》", for: .normal)
        privacyPolicyButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        privacyPolicyButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        privacyPolicyButton.addTarget(self, action: #selector(privacyPolicyTapped), for: .touchUpInside)

        let linksStack = UIStackView(arrangedSubviews: [
            userAgreementButton,
            dividerLabel,
            privacyPolicyButton,
        ])
        linksStack.axis = .horizontal
        linksStack.spacing = 8
        linksStack.alignment = .center
        linksStack.translatesAutoresizingMaskIntoConstraints = false

        let year = Calendar.current.component(.year, from: Date())
        copyrightLabel.text = "Copyright © \(year) \(AppConfig.appName) All Rights Reserved"
        copyrightLabel.font = .systemFont(ofSize: 12)
        copyrightLabel.textColor = .secondaryLabel
        copyrightLabel.textAlignment = .center
        copyrightLabel.translatesAutoresizingMaskIntoConstraints = false

        footerView.addSubview(linksStack)
        footerView.addSubview(copyrightLabel)

        NSLayoutConstraint.activate([
            linksStack.topAnchor.constraint(equalTo: footerView.topAnchor, constant: 24),
            linksStack.centerXAnchor.constraint(equalTo: footerView.centerXAnchor),

            copyrightLabel.topAnchor.constraint(equalTo: linksStack.bottomAnchor, constant: 8),
            copyrightLabel.leadingAnchor.constraint(equalTo: footerView.leadingAnchor),
            copyrightLabel.trailingAnchor.constraint(equalTo: footerView.trailingAnchor),
            copyrightLabel.bottomAnchor.constraint(equalTo: footerView.bottomAnchor),
        ])

        contentStackView.addArrangedSubview(footerView)
    }

    // MARK: - 交互事件

    @objc private func userAgreementTapped() {
        presentDocumentSheet(
            title: "用户协议",
            content: """
            欢迎使用「\(AppConfig.appName)」。在使用本应用前，请您仔细阅读以下条款：

            1. 服务内容
            「\(AppConfig.appName)」是一款纯本地运行的个人信息管理工具，提供网址整理、AI 模型快捷入口、应用内网页浏览与阅读窗口等功能。

            2. 使用规范
            您通过本应用访问的所有第三方网站与 AI 服务均由对应服务提供方独立运营，请您在合法合规的前提下使用，并遵守各第三方网站的服务条款。

            3. 数据责任
            您的网址、分组、标签、模型及偏好设置保存在当前设备本地，请定期通过「网址管理」中的导出功能备份重要数据，以避免设备更换或卸载应用导致数据丢失。
            """
        )
    }

    @objc private func privacyPolicyTapped() {
        presentDocumentSheet(
            title: "隐私政策",
            content: """
            「\(AppConfig.appName)」高度重视您的个人隐私与数据安全：

            1. 本地存储原则
            您在本应用中填写的手机号、昵称、头像、网址收藏、AI 模型配置、反馈记录及各项设置均仅保存在当前设备本地，我们不会收集或上传至任何自有服务器。

            2. 权限说明
            • 相册与相机权限：仅在您主动更换头像、保存头像或上传反馈截图时使用；
            • 面容 ID / 触控 ID 权限：仅在您主动开启生物识别安全锁时调用系统本地验证接口，应用无法获取您的生物特征数据。

            3. 第三方网页
            当您在应用内浏览器或 AI 助手访问第三方网页时，相关网络请求由设备直接与目标网站通信，受目标网站各自的隐私政策约束。
            """
        )
    }

    private func openGitHubRepository() {
        let webVC = WebViewController()
        webVC.website = Website(
            name: "\(AppConfig.appName) GitHub",
            url: githubRepoURL
        )
        webVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(webVC, animated: true)
    }

    private func presentDocumentSheet(title: String, content: String) {
        let docVC = AboutDocumentViewController(title: title, content: content)
        let nav = UINavigationController(rootViewController: docVC)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    // MARK: - 工具方法

    private func shortVersionString() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }

    private func formattedVersionText() -> String {
        let version = shortVersionString()
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "Version \(version) (\(build))"
    }

    private func showToast(_ message: String) {
        let toastLabel = UILabel()
        toastLabel.text = "  \(message)  "
        toastLabel.font = .systemFont(ofSize: 13, weight: .medium)
        toastLabel.textColor = .white
        toastLabel.backgroundColor = UIColor.label.withAlphaComponent(0.84)
        toastLabel.textAlignment = .center
        toastLabel.layer.cornerRadius = 18
        toastLabel.clipsToBounds = true
        toastLabel.alpha = 0
        toastLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(toastLabel)

        NSLayoutConstraint.activate([
            toastLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toastLabel.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -36
            ),
            toastLabel.heightAnchor.constraint(equalToConstant: 36),
            toastLabel.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -48),
        ])

        UIView.animate(withDuration: 0.2) {
            toastLabel.alpha = 1
        } completion: { _ in
            UIView.animate(
                withDuration: 0.25,
                delay: 1.5,
                options: [],
                animations: {
                    toastLabel.alpha = 0
                },
                completion: { _ in
                    toastLabel.removeFromSuperview()
                }
            )
        }
    }
}

// MARK: - 协议与功能说明弹窗页

private final class AboutDocumentViewController: UIViewController {
    private let documentTitle: String
    private let documentContent: String

    init(title: String, content: String) {
        documentTitle = title
        documentContent = content
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        title = documentTitle
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "关闭",
            style: .done,
            target: self,
            action: #selector(closeTapped)
        )
        navigationItem.rightBarButtonItem?.tintColor = AppTheme.primaryColor

        let textView = UITextView()
        textView.isEditable = false
        textView.backgroundColor = .clear
        textView.textColor = .label
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 28, right: 16)
        textView.translatesAutoresizingMaskIntoConstraints = false

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 6
        textView.attributedText = NSAttributedString(
            string: documentContent,
            attributes: [
                .font: UIFont.systemFont(ofSize: 15),
                .foregroundColor: UIColor.label,
                .paragraphStyle: paragraphStyle,
            ]
        )

        view.addSubview(textView)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}
