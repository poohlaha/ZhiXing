//
//  AssistantViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import UIKit
import WebKit

/// AI 助手网页入口
private struct AssistantWebsite {
    let name: String
    let url: URL
}

/// AI 助手页面
final class AssistantViewController: UIViewController {
    // MARK: - AI 网站

    private let websites: [AssistantWebsite] = [
        AssistantWebsite(
            name: "Qoder CN",
            url: URL(string: "https://qoder.cn/m/sessions")!
        ),
        AssistantWebsite(
            name: "ChatGPT",
            url: URL(string: "https://chatgpt.com")!
        ),
        AssistantWebsite(
            name: "Gemini",
            url: URL(string: "https://gemini.google.com")!
        )
    ]

    /// 默认选中 ChatGPT
    private var selectedWebsiteIndex = 1

    // MARK: - 页面组件

    private var webView: WKWebView!

    private let loadingIndicator = UIActivityIndicatorView(
        style: .medium
    )

    private var websiteButton: UIButton!

    // MARK: - 网站菜单

    private var websiteMenuOverlay: UIControl?
    private var websiteMenuView: UIView?

    private let menuWidth: CGFloat = 154
    private let menuRowHeight: CGFloat = 42

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        title = "AI助手"
        view.backgroundColor = .systemBackground

        setupWebView()
        setupNavigationBar()
        loadSelectedWebsite()
    }

    // MARK: - 初始化网页

    private func setupWebView() {
        let configuration = WKWebViewConfiguration()

        // 使用系统默认网站数据存储
        configuration.websiteDataStore = .default()

        webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(webView)

        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            webView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            webView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            webView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            )
        ])

        // Loading
        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(loadingIndicator)

        NSLayoutConstraint.activate([
            loadingIndicator.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),
            loadingIndicator.centerYAnchor.constraint(
                equalTo: view.centerYAnchor
            )
        ])
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        var configuration = UIButton.Configuration.plain()

        configuration.title = websites[selectedWebsiteIndex].name

        // 缩小向下箭头
        configuration.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(
                pointSize: 9,
                weight: .semibold
            )
        )

        configuration.imagePlacement = .trailing
        configuration.imagePadding = 4
        configuration.contentInsets = .zero

        configuration.titleTextAttributesTransformer =
            UIConfigurationTextAttributesTransformer { attributes in
                var updated = attributes
                updated.font = .systemFont(ofSize: 15)
                updated.foregroundColor = .label

                return updated
            }

        websiteButton = UIButton(configuration: configuration)
        // 固定按钮宽度，防止网站名称换行
        websiteButton.widthAnchor.constraint(
            equalToConstant: 105
        ).isActive = true

        websiteButton.titleLabel?.numberOfLines = 1
        websiteButton.titleLabel?.lineBreakMode = .byClipping

        websiteButton.setContentCompressionResistancePriority(
            .required,
            for: .horizontal
        )

        // 使用系统默认文字颜色，不显示蓝色
        websiteButton.tintColor = .label

        websiteButton.addTarget(
            self,
            action: #selector(toggleWebsiteMenu),
            for: .touchUpInside
        )

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            customView: websiteButton
        )
    }

    /// 更新右上角按钮文字
    private func updateWebsiteButton() {
        var configuration = websiteButton.configuration

        configuration?.title = websites[selectedWebsiteIndex].name

        websiteButton.configuration = configuration
        websiteButton.tintColor = .label
    }

    // MARK: - 自定义网站菜单

    @objc private func toggleWebsiteMenu() {
        if websiteMenuOverlay != nil {
            dismissWebsiteMenu()
        } else {
            showWebsiteMenu()
        }
    }

    /// 显示网站选择浮层
    private func showWebsiteMenu() {
        guard let containerView = navigationController?.view else {
            return
        }

        // 点击菜单外部关闭
        let overlay = UIControl(frame: containerView.bounds)
        overlay.backgroundColor = .clear
        overlay.autoresizingMask = [
            .flexibleWidth,
            .flexibleHeight
        ]

        overlay.addTarget(
            self,
            action: #selector(dismissWebsiteMenu),
            for: .touchUpInside
        )

        containerView.addSubview(overlay)

        // 菜单主体
        let menuView = UIView()
        menuView.backgroundColor = .secondarySystemBackground
        menuView.layer.cornerRadius = 12
        menuView.layer.masksToBounds = false
        menuView.layer.shadowColor = UIColor.black.cgColor
        menuView.layer.shadowOpacity = 0.15
        menuView.layer.shadowRadius = 12
        menuView.layer.shadowOffset = CGSize(width: 0, height: 4)

        // 使用 frame 定位，不启用 Auto Layout
        menuView.translatesAutoresizingMaskIntoConstraints = true

        overlay.addSubview(menuView)

        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 0
        stackView.translatesAutoresizingMaskIntoConstraints = false

        menuView.addSubview(stackView)

        NSLayoutConstraint.activate([
            menuView.widthAnchor.constraint(
                equalToConstant: menuWidth
            ),

            menuView.heightAnchor.constraint(
                equalToConstant: menuRowHeight * CGFloat(websites.count)
            ),

            stackView.topAnchor.constraint(
                equalTo: menuView.topAnchor
            ),
            stackView.leadingAnchor.constraint(
                equalTo: menuView.leadingAnchor
            ),
            stackView.trailingAnchor.constraint(
                equalTo: menuView.trailingAnchor
            ),
            stackView.bottomAnchor.constraint(
                equalTo: menuView.bottomAnchor
            )
        ])

        // 创建网站选项
        for (index, website) in websites.enumerated() {
            let button = UIButton(type: .system)
            button.tag = index
            button.backgroundColor = .clear

            button.addTarget(
                self,
                action: #selector(websiteMenuItemTapped(_:)),
                for: .touchUpInside
            )

            let nameLabel = UILabel()
            nameLabel.text = website.name
            nameLabel.font = .systemFont(ofSize: 15)
            nameLabel.textColor = .label

            let checkImageView = UIImageView(
                image: UIImage(systemName: "checkmark")
            )

            checkImageView.tintColor = .systemBlue
            checkImageView.contentMode = .scaleAspectFit
            checkImageView.isHidden = index != selectedWebsiteIndex

            checkImageView.translatesAutoresizingMaskIntoConstraints = false

            NSLayoutConstraint.activate([
                checkImageView.widthAnchor.constraint(equalToConstant: 16),
                checkImageView.heightAnchor.constraint(equalToConstant: 16)
            ])

            let rowStack = UIStackView(
                arrangedSubviews: [
                    nameLabel,
                    UIView(),
                    checkImageView
                ]
            )

            rowStack.axis = .horizontal
            rowStack.alignment = .center
            rowStack.spacing = 8
            rowStack.isUserInteractionEnabled = false

            rowStack.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(rowStack)

            NSLayoutConstraint.activate([
                rowStack.leadingAnchor.constraint(
                    equalTo: button.leadingAnchor,
                    constant: 14
                ),
                rowStack.trailingAnchor.constraint(
                    equalTo: button.trailingAnchor,
                    constant: -14
                ),
                rowStack.centerYAnchor.constraint(
                    equalTo: button.centerYAnchor
                )
            ])

            NSLayoutConstraint.activate([
                button.heightAnchor.constraint(
                    equalToConstant: menuRowHeight
                )
            ])

            stackView.addArrangedSubview(button)
        }

        // 菜单位置：以导航栏按钮的实际位置为基准
        let buttonFrame = websiteButton.convert(
            websiteButton.bounds,
            to: overlay
        )

        let menuHeight = menuRowHeight * CGFloat(websites.count)

        let x = min(
            max(8, buttonFrame.maxX - menuWidth),
            overlay.bounds.width - menuWidth - 8
        )

        var y = buttonFrame.maxY + 6

        if y + menuHeight > overlay.bounds.height {
            y = buttonFrame.minY - menuHeight - 6
        }

        menuView.frame = CGRect(
            x: x,
            y: y,
            width: menuWidth,
            height: menuHeight
        )
        websiteMenuOverlay = overlay
        websiteMenuView = menuView
    }

    /// 点击网站选项
    @objc private func websiteMenuItemTapped(_ sender: UIButton) {
        let index = sender.tag

        dismissWebsiteMenu()
        selectWebsite(at: index)
    }

    /// 关闭网站选择浮层
    @objc private func dismissWebsiteMenu() {
        websiteMenuOverlay?.removeFromSuperview()

        websiteMenuOverlay = nil
        websiteMenuView = nil
    }

    // MARK: - 网站切换

    private func selectWebsite(at index: Int) {
        guard websites.indices.contains(index),
              index != selectedWebsiteIndex
        else {
            return
        }

        selectedWebsiteIndex = index

        updateWebsiteButton()
        loadSelectedWebsite()
    }

    // MARK: - 加载网页

    private func loadSelectedWebsite() {
        let website = websites[selectedWebsiteIndex]

        title = "AI助手"

        let request = URLRequest(
            url: website.url,
            cachePolicy: .useProtocolCachePolicy,
            timeoutInterval: 30
        )

        webView.load(request)
    }

    // MARK: - 清理

    deinit {
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
    }
}

// MARK: - WKNavigationDelegate

extension AssistantViewController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        didStartProvisionalNavigation navigation: WKNavigation!
    ) {
        loadingIndicator.startAnimating()
    }

    func webView(
        _ webView: WKWebView,
        didFinish navigation: WKNavigation!
    ) {
        loadingIndicator.stopAnimating()
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        loadingIndicator.stopAnimating()
        print("AI 网站加载失败：\(error.localizedDescription)")
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        loadingIndicator.stopAnimating()
        print("AI 网站加载失败：\(error.localizedDescription)")
    }
}

// MARK: - WKUIDelegate

extension AssistantViewController: WKUIDelegate {
    /// 支持网页打开新窗口的请求
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil,
           let url = navigationAction.request.url
        {
            webView.load(URLRequest(url: url))
        }

        return nil
    }
}
