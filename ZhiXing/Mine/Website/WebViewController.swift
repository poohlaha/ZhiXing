//
//  WebViewController.swift
//  xcsc-live-demo
//
//  Created by Smile on 2026/12/8.
//

import UIKit
import WebKit

/// H5网页容器
class WebViewController: UIViewController {
    var website: Website!

    private var webView: WKWebView!

    /// 小尺寸居中 Loading
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)

    // 超时控制
    private var timeoutWorkItem: DispatchWorkItem?
    private var hasTimedOut = false

    /// 更多操作按钮
    private var moreButton: UIBarButtonItem!

    /// 自定义菜单背景
    private var menuBackdrop: UIControl?

    /// 自定义菜单容器
    private var menuContainer: UIView?

    /// 刷新菜单按钮
    private var refreshMenuButton: UIButton?

    /// 阅读窗口菜单按钮
    private var readingWindowMenuButton: UIButton?

    /// 当前网页是否正在加载
    private var isPageLoading = false

    /// 退出标记
    private var isLeavingPage = false

    /// 是否正在进入小窗模式
    private var isEnteringFloatingWindow = false

    /// 是否正在进入阅读窗口
    private var isEnteringReadingWindow = false

    override func viewDidLoad() {
        super.viewDidLoad()

        title = website.name
        view.backgroundColor = .systemBackground

        setupNavigationBar()
        setupWebView()
        loadWebsite()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        // 只有真正离开网页页面时才处理
        if !isEnteringFloatingWindow,
           !isEnteringReadingWindow,
           isMovingFromParent ||
           isBeingDismissed ||
           navigationController?.isBeingDismissed == true
        {
            isLeavingPage = true

            // 关闭更多菜单
            hideMoreMenu()

            // 取消超时任务
            timeoutWorkItem?.cancel()
            timeoutWorkItem = nil

            // 停止网页加载
            webView?.stopLoading()

            // 关闭 Loading
            loadingIndicator.stopAnimating()
            loadingIndicator.isHidden = true

            // 关闭当前错误弹窗
            presentedViewController?.dismiss(animated: false)
        }
    }

    /// 修改标题
    private func updateNavigationTitle() {
        let pageTitle = webView.title?.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        if let pageTitle = pageTitle, !pageTitle.isEmpty {
            navigationItem.title = pageTitle
        } else {
            navigationItem.title = website.name
        }
    }

    /// 标题监听
    override func observeValue(
        forKeyPath keyPath: String?,
        of object: Any?,
        change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        if keyPath == "title" {
            DispatchQueue.main.async { [weak self] in
                self?.updateNavigationTitle()
            }
        } else {
            super.observeValue(
                forKeyPath: keyPath,
                of: object,
                change: change,
                context: context
            )
        }
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        setupCustomNavigationBar(
            title: website.name,
            rightActions: [
                NavigationAction(
                    imageName: "ellipsis",
                    accessibilityLabel: "更多操作",
                    action: { [weak self] in
                        self?.toggleMoreMenu()
                    }
                )
            ],
            onBack: { [weak self] in
                self?.backButtonTapped()
            }
        )
    }

    // MARK: - 更多操作菜单

    /// 显示或隐藏更多操作菜单
    @objc private func toggleMoreMenu() {
        if menuBackdrop != nil {
            hideMoreMenu()
        } else {
            showMoreMenu()
        }
    }

    /// 显示自定义操作菜单
    private func showMoreMenu() {
        updateReadingWindowMenuButton()

        let backdrop = UIControl()
        backdrop.backgroundColor = .clear
        backdrop.translatesAutoresizingMaskIntoConstraints = false

        backdrop.addTarget(
            self,
            action: #selector(hideMoreMenu),
            for: .touchUpInside
        )

        view.addSubview(backdrop)

        NSLayoutConstraint.activate([
            backdrop.topAnchor.constraint(equalTo: view.topAnchor),
            backdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        // 创建菜单容器
        let container = UIView()
        container.backgroundColor = .secondarySystemBackground
        container.layer.cornerRadius = 12
        container.layer.shadowColor = UIColor.black.cgColor
        container.layer.shadowOpacity = 0.15
        container.layer.shadowRadius = 10
        container.layer.shadowOffset = CGSize(width: 0, height: 4)
        container.translatesAutoresizingMaskIntoConstraints = false

        backdrop.addSubview(container)

        // 添加到浮窗
        let floatingWindowButton = makeMenuButton(
            title: "添加到浮窗",
            imageName: "pip",
            action: #selector(floatingWindowMenuTapped)
        )

        // 添加到阅读窗口
        let isAdded = mainTabController?
            .containsReadingWindow(viewController: self) ?? false

        let readingWindowButton = makeMenuButton(
            title: isAdded ? "已添加到阅读窗口" : "添加到阅读窗口",
            imageName: "rectangle.stack",
            action: #selector(addToReadingWindowTapped)
        )

        // 刷新按钮
        let refreshButton = makeMenuButton(
            title: "刷新",
            imageName: "arrow.clockwise",
            action: #selector(refreshMenuTapped)
        )

        // 清缓存按钮
        let clearCacheButton = makeMenuButton(
            title: "清缓存",
            imageName: "trash",
            action: #selector(clearCacheMenuTapped)
        )

        let stackView = UIStackView(
            arrangedSubviews: [
                floatingWindowButton,
                readingWindowButton,
                refreshButton,
                clearCacheButton
            ]
        )

        stackView.axis = .vertical
        stackView.spacing = 2
        stackView.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(stackView)

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 4
            ),
            container.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -12
            ),
            container.widthAnchor.constraint(equalToConstant: 210),

            stackView.topAnchor.constraint(
                equalTo: container.topAnchor,
                constant: 6
            ),
            stackView.leadingAnchor.constraint(
                equalTo: container.leadingAnchor,
                constant: 8
            ),
            stackView.trailingAnchor.constraint(
                equalTo: container.trailingAnchor,
                constant: -8
            ),
            stackView.bottomAnchor.constraint(
                equalTo: container.bottomAnchor,
                constant: -6
            ),

            refreshButton.heightAnchor.constraint(equalToConstant: 42),
            clearCacheButton.heightAnchor.constraint(equalToConstant: 42),
            floatingWindowButton.heightAnchor.constraint(equalToConstant: 42),
            readingWindowButton.heightAnchor.constraint(equalToConstant: 42)
        ])

        menuBackdrop = backdrop
        menuContainer = container
        refreshMenuButton = refreshButton
        readingWindowMenuButton = readingWindowButton

        updateRefreshMenuButton()
        updateReadingWindowMenuButton()
    }

    private var mainTabController: MainTabBarController? {
        var controller: UIViewController? = navigationController

        while let current = controller {
            if let main = current as? MainTabBarController {
                return main
            }
            controller = current.parent
        }

        return nil
    }

    private func updateReadingWindowMenuButton() {
        let isAdded = mainTabController?
            .containsReadingWindow(viewController: self) ?? false

        var configuration = readingWindowMenuButton?.configuration

        configuration?.title = isAdded
            ? "已添加到阅读窗口"
            : "添加到阅读窗口"

        readingWindowMenuButton?.configuration = configuration
    }

    /// 点击添加到浮窗
    @objc private func floatingWindowMenuTapped() {
        hideMoreMenu()
        enterFloatingWindow()
    }

    /// 点击添加到阅读窗口
    @objc private func addToReadingWindowTapped() {
        hideMoreMenu()

        guard let mainTabBarController = mainTabController,
              let navigationController = navigationController
        else {
            return
        }

        // 已经加入：再次点击则移除
        if mainTabBarController.containsReadingWindow(viewController: self) {
            mainTabBarController.removeReadingWindow(viewController: self)
            updateReadingWindowMenuButton()
            return
        }

        // 尚未加入：截取网页预览并添加
        webView.takeSnapshot(with: nil) { [weak self] image, _ in
            DispatchQueue.main.async {
                guard let self = self else { return }

                let title = self.webView.title
                    ?? self.navigationItem.title
                    ?? "网页"

                let added = mainTabBarController.addReadingWindow(
                    title: title,
                    previewImage: image,
                    viewController: self,
                    from: navigationController
                )

                // 只有添加成功，才关闭当前网页页面
                if added {
                    self.isEnteringReadingWindow = true
                    navigationController.popViewController(animated: true)
                }
            }
        }
    }

    /// 创建菜单按钮
    private func makeMenuButton(
        title: String,
        imageName: String,
        action: Selector
    ) -> UIButton {
        var configuration = UIButton.Configuration.plain()

        configuration.image = UIImage(
            systemName: imageName,
            withConfiguration: UIImage.SymbolConfiguration(
                pointSize: 12,
                weight: .regular
            )
        )
        configuration.title = title
        configuration.imagePlacement = .leading
        configuration.imagePadding = 10

        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: 0,
            leading: 10,
            bottom: 0,
            trailing: 10
        )

        configuration.baseForegroundColor = .label

        let button = UIButton(configuration: configuration)
        button.contentHorizontalAlignment = .leading
        button.titleLabel?.numberOfLines = 1
        button.titleLabel?.lineBreakMode = .byClipping
        button.titleLabel?.adjustsFontSizeToFitWidth = false

        button.addTarget(
            self,
            action: action,
            for: .touchUpInside
        )

        button.titleLabel?.numberOfLines = 1
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.85

        return button
    }

    /// 关闭更多操作菜单
    @objc private func hideMoreMenu() {
        menuBackdrop?.removeFromSuperview()

        menuBackdrop = nil
        menuContainer = nil
        refreshMenuButton = nil
        readingWindowMenuButton = nil
    }

    /// 点击刷新菜单项
    @objc private func refreshMenuTapped() {
        hideMoreMenu()
        refreshWebsite()
    }

    /// 点击清缓存菜单项
    @objc private func clearCacheMenuTapped() {
        hideMoreMenu()
        clearWebCache()
    }

    /// 更新刷新菜单项状态
    private func updateRefreshMenuButton() {
        refreshMenuButton?.isEnabled = !isPageLoading
        refreshMenuButton?.alpha = isPageLoading ? 0.4 : 1.0
    }

    /// 更新网页加载状态
    private func setPageLoading(_ loading: Bool) {
        isPageLoading = loading
        updateRefreshMenuButton()
    }

    // MARK: - 阅读小窗

    /// 进入网页阅读小窗模式
    @objc private func enterFloatingWindow() {
        guard !isLeavingPage,
              !isEnteringFloatingWindow,
              let mainTabBarController = tabBarController as? MainTabBarController,
              let currentNavigationController = navigationController
        else {
            return
        }

        // 防止重复创建小窗
        guard !mainTabBarController.hasFloatingWindow else {
            return
        }

        // 获取当前网页截图
        let snapshotConfiguration = WKSnapshotConfiguration()

        webView.takeSnapshot(
            with: snapshotConfiguration
        ) { [weak self] image, _ in
            guard let self = self,
                  !self.isLeavingPage,
                  let mainTabBarController = self.tabBarController as? MainTabBarController,
                  let currentNavigationController = self.navigationController
            else {
                return
            }

            // 使用截图显示小窗
            self.showFloatingWindow(
                previewImage: image
            )
        }
    }

    /// 显示网页阅读小窗
    private func showFloatingWindow(previewImage: UIImage?) {
        guard let mainTabBarController = tabBarController as? MainTabBarController,
              let currentNavigationController = navigationController
        else {
            return
        }

        // 标记当前操作为进入小窗
        isEnteringFloatingWindow = true

        // 保存原导航栈
        let previousViewControllers = currentNavigationController.viewControllers

        // 从原导航栈中移除当前网页控制器
        let remainingViewControllers = previousViewControllers.filter {
            $0 !== self
        }

        // 确保不会移除导航栈根控制器
        guard !remainingViewControllers.isEmpty else {
            isEnteringFloatingWindow = false
            return
        }

        currentNavigationController.setViewControllers(
            remainingViewControllers,
            animated: true
        )

        // 显示全局网页小窗
        mainTabBarController.showFloatingWindow(
            title: website.name,
            previewImage: previewImage,
            onRestore: { [self] in
                // 恢复网页阅读状态
                isEnteringFloatingWindow = false

                // 切换回原来的 Tab
                mainTabBarController.selectedViewController =
                    currentNavigationController

                // 获取当前导航栈
                var viewControllers = currentNavigationController.viewControllers

                // 防止重复添加
                if !viewControllers.contains(where: { $0 === self }) {
                    viewControllers.append(self)
                }

                // 恢复网页控制器
                currentNavigationController.setViewControllers(
                    viewControllers,
                    animated: true
                )
            },
            onClose: { [self] in
                // 彻底关闭网页
                closeFloatingWebPage()
            }
        )
    }

    /// 彻底关闭小窗中的网页
    private func closeFloatingWebPage() {
        isLeavingPage = true
        isEnteringFloatingWindow = false

        // 取消超时任务
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        // 停止网页加载
        webView?.stopLoading()

        // 关闭 Loading
        loadingIndicator.stopAnimating()
        loadingIndicator.isHidden = true

        // 关闭更多菜单
        hideMoreMenu()
    }

    /// 标记网页正在移入阅读窗口
    func prepareForReadingWindow() {
        isEnteringReadingWindow = true
    }

    /// 从阅读窗口恢复网页
    func prepareForReadingWindowRestore() {
        isEnteringReadingWindow = false
        isEnteringFloatingWindow = false
        isLeavingPage = false
    }

    /// 从阅读窗口彻底关闭网页
    func closeReadingWindowPage() {
        isLeavingPage = true
        isEnteringReadingWindow = false
        isEnteringFloatingWindow = false

        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        webView?.stopLoading()

        loadingIndicator.stopAnimating()
        loadingIndicator.isHidden = true

        hideMoreMenu()
        presentedViewController?.dismiss(animated: false)
    }

    // MARK: - 清除缓存

    @objc private func clearWebCache() {
        let cacheTypes: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeOfflineWebApplicationCache,
            WKWebsiteDataTypeFetchCache
        ]

        let dataStore = WKWebsiteDataStore.default()

        dataStore.removeData(
            ofTypes: cacheTypes,
            modifiedSince: Date(timeIntervalSince1970: 0)
        ) { [weak self] in
            DispatchQueue.main.async {
                guard let self = self, !self.isLeavingPage else {
                    return
                }

                self.webView.reload()
            }
        }
    }

    // MARK: - 返回

    @objc private func backButtonTapped() {
        // 如果网页还有历史记录，优先返回上一页
        if webView.canGoBack {
            webView.goBack()
        } else {
            // 没有网页历史，才关闭 WebView
            navigationController?.popViewController(animated: true)
        }
    }

    // MARK: - 刷新网页

    @objc private func refreshWebsite() {
        guard !isPageLoading else {
            return
        }

        hasTimedOut = false

        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        loadingIndicator.isHidden = false
        loadingIndicator.startAnimating()

        // 刷新后立即禁用刷新操作
        setPageLoading(true)

        webView.reload()
        startLoadingTimeout()
    }

    // MARK: - WebView

    private func setupWebView() {
        let configuration = WKWebViewConfiguration()

        // 允许网页内嵌播放视频
        configuration.allowsInlineMediaPlayback = true

        // 取消音视频播放必须经过用户手势的限制
        configuration.mediaTypesRequiringUserActionForPlayback = []

        // 使用默认数据存储
        configuration.websiteDataStore = .default()

        webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )

        // 开启 Safari Web Inspector 调试
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }

        webView.navigationDelegate = self

        // 监听网页标题变化
        webView.addObserver(
            self,
            forKeyPath: "title",
            options: [.new],
            context: nil
        )

        view.addSubview(webView)
        webView.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            webView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            ),
            webView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            webView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            )
        ])

        // 居中 Loading
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.hidesWhenStopped = true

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

    // MARK: - 加载网页

    private func loadWebsite() {
        let input = website.url.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !input.isEmpty else {
            finishLoading()
            showLoadError()
            return
        }

        // 没有协议头时，默认使用 HTTPS
        let urlString: String

        if input.range(
            of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#,
            options: .regularExpression
        ) != nil {
            urlString = input
        } else {
            urlString = "https://" + input
        }

        guard let url = URL(string: urlString),
              let host = url.host,
              !host.isEmpty
        else {
            finishLoading()
            showLoadError()
            return
        }

        hasTimedOut = false

        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        loadingIndicator.isHidden = false
        loadingIndicator.startAnimating()

        // 开始加载后禁用刷新操作
        setPageLoading(true)

        webView.load(URLRequest(url: url))
    }

    // MARK: - 超时控制

    private func startLoadingTimeout() {
        timeoutWorkItem?.cancel()
        hasTimedOut = false

        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self, !self.isLeavingPage else {
                return
            }

            self.hasTimedOut = true

            self.loadingIndicator.stopAnimating()
            self.loadingIndicator.isHidden = true

            self.webView.stopLoading()

            // 超时后恢复刷新操作
            self.setPageLoading(false)

            self.showLoadError()
        }

        timeoutWorkItem = workItem

        DispatchQueue.main.asyncAfter(
            deadline: .now() + 10,
            execute: workItem
        )
    }

    // MARK: - 加载完成

    private func finishLoading() {
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        hasTimedOut = false

        loadingIndicator.stopAnimating()
        loadingIndicator.isHidden = true

        // 加载结束，恢复刷新操作
        setPageLoading(false)
    }

    // MARK: - 加载失败提示

    private func showLoadError() {
        guard !isLeavingPage,
              presentedViewController == nil
        else {
            return
        }

        let alert = UIAlertController(
            title: "网页无法加载",
            message: "网页加载失败或超过 10 秒，请检查网络后重试。",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "取消", style: .cancel)
        )

        alert.addAction(
            UIAlertAction(title: "重新加载", style: .default) {
                [weak self] _ in
                self?.loadWebsite()
            }
        )

        present(alert, animated: true)
    }

    // MARK: - 加载失败处理

    private func handleLoadFailure(_ error: Error) {
        let nsError = error as NSError

        // 请求取消属于正常导航行为，不处理当前 Loading 状态
        if nsError.domain == NSURLErrorDomain,
           nsError.code == NSURLErrorCancelled
        {
            return
        }

        // 如果网页已经有内容并且主框架不再加载，不再报错
        if webView.url != nil, !webView.isLoading {
            finishLoading()
            return
        }

        if hasTimedOut {
            return
        }

        finishLoading()
        showLoadError()
    }

    deinit {
        timeoutWorkItem?.cancel()
        webView?.removeObserver(self, forKeyPath: "title")
    }
}

// MARK: - WKNavigationDelegate

extension WebViewController: WKNavigationDelegate {
    func webView(
        _ webView: WKWebView,
        didStartProvisionalNavigation navigation: WKNavigation!
    ) {
        print("开始加载网页")

        loadingIndicator.isHidden = false
        loadingIndicator.startAnimating()

        setPageLoading(true)
        startLoadingTimeout()
    }

    /// 主框架开始提交内容，页面已经开始显示
    func webView(
        _ webView: WKWebView,
        didCommit navigation: WKNavigation!
    ) {
        print("网页已经开始显示，关闭 Loading")
        finishLoading()
    }

    /// 页面全部加载完成
    func webView(
        _ webView: WKWebView,
        didFinish navigation: WKNavigation!
    ) {
        print("网页加载完成")

        updateNavigationTitle()
        finishLoading()
    }

    func webView(
        _ webView: WKWebView,
        didFail navigation: WKNavigation!,
        withError error: Error
    ) {
        print("网页加载失败：\(error.localizedDescription)")
        handleLoadFailure(error)
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        print("网页加载失败：\(error.localizedDescription)")
        handleLoadFailure(error)
    }
}
