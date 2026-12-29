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

    /// 顶部网页加载进度条
    private let progressView: UIProgressView = {
        let view = UIProgressView(progressViewStyle: .bar)
        view.progressTintColor = AppTheme.primaryColor
        view.trackTintColor = .clear
        view.isHidden = true
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    /// 网页初次加载时的居中动态过渡视图
    private let loadingOverlayView = WebLoadingView()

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

    /// 是否正在截取小窗预览图
    private var isCapturingFloatingSnapshot = false

    /// 是否正在进入阅读窗口
    private var isEnteringReadingWindow = false

    /// 是否通过阅读窗口恢复进入
    var isRestoredFromReadingWindow = false

    /// 对应的一级入口网址（用于重启或 WebContent 进程被回收后从二级页面返回一级页面）
    var rootWebsiteURL: String?

    /// 标记是否因重启或系统回收 WebContent 进程丢失了原生返回栈，需要通过一级入口网址兜底返回
    private var hasRestoredSubPageFallback = false

    /// 标记 WebContent 进程在后台被系统回收，下次恢复显示时需要重新加载
    private var needsReloadAfterProcessTermination = false

    /// 记录最近一次成功访问的页面 URL
    private var lastLoadedURL: URL?

    /// 当前实际浏览的网页地址（优先取 WKWebView 当前 URL，兜底取初始网址）
    var currentPageURL: String {
        if let currentURL = webView?.url?.absoluteString,
           !currentURL.isEmpty
        {
            return currentURL
        }

        if let lastURL = lastLoadedURL?.absoluteString,
           !lastURL.isEmpty
        {
            return lastURL
        }

        return website.url
    }

    /// 有效的一级入口网址
    private var effectiveRootURL: String {
        if let rootURL = rootWebsiteURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rootURL.isEmpty
        {
            return rootURL
        }

        return website.url
    }

    /// 标准化 URL 字符串用于比较是否处于同一页面
    private func normalizedURLString(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        let withScheme: String
        if trimmed.range(
            of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#,
            options: .regularExpression
        ) != nil {
            withScheme = trimmed
        } else {
            withScheme = "https://" + trimmed
        }

        guard var components = URLComponents(string: withScheme) else {
            return trimmed.lowercased()
        }

        components.scheme = components.scheme?.lowercased()
        components.host = components.host?.lowercased()
        components.fragment = nil

        if components.path == "/" {
            components.path = ""
        } else if components.path.hasSuffix("/") {
            components.path.removeLast()
        }

        return components.string ?? withScheme.lowercased()
    }

    /// 当前是否处于一级入口页面
    private var isAtRootPage: Bool {
        normalizedURLString(currentPageURL) == normalizedURLString(effectiveRootURL)
    }

    /// 阅读窗口模式下是否应显示左侧返回按钮
    private var shouldShowReadingBackButton: Bool {
        if webView?.canGoBack == true {
            return true
        }

        return hasRestoredSubPageFallback && !isAtRootPage
    }

    /// 阅读窗口模式右上角双按钮胶囊（复用，避免频繁重建）
    private lazy var readingNavigationCapsule: UIView = makeNavigationCapsule()

    override func viewDidLoad() {
        super.viewDidLoad()

        title = website.name
        view.backgroundColor = .systemBackground

        if let rootURL = rootWebsiteURL,
           normalizedURLString(rootURL) != normalizedURLString(website.url)
        {
            hasRestoredSubPageFallback = true
        }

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

            // 关闭顶部加载进度条
            hideProgressView()

            // 关闭当前错误弹窗
            presentedViewController?.dismiss(animated: false)
        }
    }

    /// 获取当前导航栏标题
    private func currentNavigationTitle() -> String {
        let pageTitle = webView?.title?.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        if let pageTitle = pageTitle, !pageTitle.isEmpty {
            return pageTitle
        } else {
            return website.name
        }
    }

    /// 修改标题
    private func updateNavigationTitle() {
        navigationItem.title = currentNavigationTitle()
    }

    /// 标题及返回状态监听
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
        } else if keyPath == "canGoBack" {
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.isRestoredFromReadingWindow else {
                    return
                }

                self.setupReadingNavigationBar()
            }
        } else if keyPath == "estimatedProgress" {
            DispatchQueue.main.async { [weak self] in
                self?.updateLoadingProgress()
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
        if isRestoredFromReadingWindow {
            setupReadingNavigationBar()
        } else {
            // 普通网页：保持原来的导航栏
            setupCustomNavigationBar(
                title: website.name,
                rightActions: [
                    NavigationAction(
                        imageName: "ellipsis",
                        accessibilityLabel: "更多操作",
                        action: { [weak self] in
                            self?.toggleMoreMenu()
                        }
                    ),
                ],
                onBack: { [weak self] in
                    self?.backButtonTapped()
                }
            )
        }
    }

    /// 公共阅读导航栏配置：一级页面不显示返回，二级及以上页面显示返回，右侧关闭胶囊
    func setupReadingNavigationBar() {
        guard navigationController != nil else {
            return
        }

        navigationController?.setNavigationBarHidden(false, animated: false)

        setupCustomNavigationBar(
            title: currentNavigationTitle(),
            showsBackButton: shouldShowReadingBackButton,
            rightCustomView: readingNavigationCapsule,
            onBack: { [weak self] in
                self?.backButtonTapped()
            }
        )
    }

    /// 创建右上角双按钮胶囊
    private func makeNavigationCapsule() -> UIView {
        let capsule = UIView(
            frame: CGRect(x: 0, y: 0, width: 88, height: 34)
        )

        capsule.layer.cornerRadius = 17
        capsule.layer.borderWidth = 1
        capsule.layer.borderColor = UIColor.separator.cgColor
        capsule.clipsToBounds = true

        // 左侧：关闭网页按钮
        let closeButton = UIButton(type: .system)
        closeButton.frame = CGRect(x: 0, y: 0, width: 43, height: 34)
        closeButton.setImage(makeCloseIcon(), for: .normal)
        closeButton.tintColor = .label
        closeButton.addTarget(
            self,
            action: #selector(closeReadingPageTapped),
            for: .touchUpInside
        )

        // 中间分隔线
        let separator = UIView(
            frame: CGRect(x: 43, y: 9, width: 1, height: 16)
        )
        separator.backgroundColor = .separator

        // 右侧：更多菜单按钮
        let moreButton = UIButton(type: .system)
        moreButton.frame = CGRect(x: 44, y: 0, width: 43, height: 34)
        moreButton.setImage(
            UIImage(systemName: "ellipsis"),
            for: .normal
        )
        moreButton.tintColor = .label
        moreButton.addTarget(
            self,
            action: #selector(toggleMoreMenu),
            for: .touchUpInside
        )

        capsule.addSubview(closeButton)
        capsule.addSubview(separator)
        capsule.addSubview(moreButton)

        return capsule
    }

    /// 绘制圆圈中的小圆点图标
    private func makeCloseIcon() -> UIImage {
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: 20, height: 20)
        )

        return renderer.image { _ in
            let rect = CGRect(x: 2, y: 2, width: 16, height: 16)

            let circle = UIBezierPath(ovalIn: rect)
            circle.lineWidth = 1.5
            UIColor.label.setStroke()
            circle.stroke()

            let dotRect = CGRect(
                x: 7.5,
                y: 7.5,
                width: 5,
                height: 5
            )

            UIColor.label.setFill()
            UIBezierPath(ovalIn: dotRect).fill()
        }.withRenderingMode(.alwaysTemplate)
    }

    /// 统一关闭网页：胶囊关闭和悬浮小窗关闭共用
    @objc func closeReadingPageTapped() {
        guard !isLeavingPage else {
            return
        }

        // 网页仍在导航栈顶部：执行原来的阅读窗口关闭动画
        if let navigationController = navigationController,
           navigationController.topViewController === self
        {
            isLeavingPage = true

            let navigationView = navigationController.view!
            navigationView.layoutIfNeeded()

            guard let snapshot = navigationView.snapshotView(
                afterScreenUpdates: false
            ) else {
                navigationController.popViewController(animated: false)
                return
            }

            snapshot.frame = navigationView.bounds
            navigationView.addSubview(snapshot)

            navigationController.popViewController(animated: false)

            UIView.animate(
                withDuration: 0.35,
                delay: 0,
                options: [.curveEaseInOut]
            ) {
                snapshot.frame.origin.y = navigationView.bounds.height
            } completion: { _ in
                snapshot.removeFromSuperview()
            }

        } else {
            // 网页已经从导航栈移出（悬浮小窗状态）
            // 不执行 pop，只执行原有网页清理
            closeReadingWindowPage()
        }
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
            backdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // 创建菜单容器
        let container = UIView()
        container.backgroundColor = .secondarySystemGroupedBackground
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

        // 分屏浏览
        let splitScreenButton = makeMenuButton(
            title: "分屏浏览",
            imageName: "rectangle.split.1x2",
            action: #selector(openSplitScreenMenuTapped)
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
                splitScreenButton,
                refreshButton,
                clearCacheButton,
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
            readingWindowButton.heightAnchor.constraint(equalToConstant: 42),
            splitScreenButton.heightAnchor.constraint(equalToConstant: 42),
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

    /// 点击分屏浏览（从下向上弹出分屏工作台，当前网页作为上/左屏，下/右屏默认打开 AI 助手）
    @objc private func openSplitScreenMenuTapped() {
        hideMoreMenu()
        let currentTitle = webView?.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (currentTitle?.isEmpty == false) ? currentTitle! : (website?.name ?? "网页")
        SplitScreenViewController.present(
            from: self,
            initialPrimary: .web(title: title, url: currentPageURL)
        )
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

                let websiteName = self.website.name.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
                let title = websiteName.isEmpty ? "网页" : websiteName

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
              !isCapturingFloatingSnapshot,
              mainTabController != nil,
              navigationController != nil
        else {
            return
        }

        isCapturingFloatingSnapshot = true

        // 获取当前网页截图
        let snapshotConfiguration = WKSnapshotConfiguration()

        webView.takeSnapshot(
            with: snapshotConfiguration
        ) { [weak self] image, _ in
            guard let self = self else {
                return
            }

            self.isCapturingFloatingSnapshot = false

            guard !self.isLeavingPage,
                  !self.isEnteringFloatingWindow,
                  self.mainTabController != nil,
                  self.navigationController != nil
            else {
                return
            }

            // 使用截图显示小窗（若已有旧小窗则自动替换）
            self.showFloatingWindow(
                previewImage: image
            )
        }
    }

    /// 显示网页阅读小窗
    private func showFloatingWindow(previewImage: UIImage?) {
        guard let mainTabBarController = mainTabController,
              let currentNavigationController = navigationController
        else {
            return
        }

        // 标记当前操作为进入小窗
        isEnteringFloatingWindow = true

        // 从当前导航栈移除网页页面，让原主页面显示出来
        let remainingViewControllers = currentNavigationController.viewControllers.filter {
            $0 !== self
        }

        guard !remainingViewControllers.isEmpty else {
            isEnteringFloatingWindow = false
            return
        }

        currentNavigationController.setViewControllers(
            remainingViewControllers,
            animated: true
        )

        // 在主页面上显示网页浮窗
        mainTabBarController.showFloatingWindow(
            title: website.name,
            previewImage: previewImage,
            onRestore: { [self] targetNavigationController in
                // 如果网页仍存在于原导航栈且目标导航栈不同，先从原导航栈移除
                if currentNavigationController !== targetNavigationController {
                    let sourceControllers = currentNavigationController.viewControllers.filter {
                        $0 !== self
                    }

                    if sourceControllers.count != currentNavigationController.viewControllers.count {
                        currentNavigationController.setViewControllers(
                            sourceControllers,
                            animated: false
                        )
                    }
                }

                // 点击浮窗：在当前选中的 Tab 导航栈顶部恢复原网页
                isEnteringFloatingWindow = false
                isRestoredFromReadingWindow = true
                isLeavingPage = false

                hidesBottomBarWhenPushed = true

                var viewControllers = targetNavigationController.viewControllers
                viewControllers.removeAll { $0 === self }
                viewControllers.append(self)

                targetNavigationController.setViewControllers(
                    viewControllers,
                    animated: false
                )

                targetNavigationController.setNavigationBarHidden(
                    false,
                    animated: false
                )

                setupReadingNavigationBar()

                view.setNeedsLayout()
                view.layoutIfNeeded()
            },
            onClose: { [self] in
                // 关闭浮窗：直接执行原有网页关闭逻辑
                closeReadingPageTapped()
            }
        )
    }

    /// 标记网页正在移入阅读窗口
    func prepareForReadingWindow() {
        isEnteringReadingWindow = true
    }

    /// 从阅读窗口恢复网页
    func prepareForReadingWindowRestore() {
        isRestoredFromReadingWindow = true
        isEnteringReadingWindow = false
        isEnteringFloatingWindow = false
        isLeavingPage = false

        view.transform = .identity
        webView?.transform = .identity

        if needsReloadAfterProcessTermination {
            needsReloadAfterProcessTermination = false
            reloadAfterProcessTermination()
        }

        setupReadingNavigationBar()
    }

    /// 系统回收 WebContent 进程后恢复当前页面
    private func reloadAfterProcessTermination() {
        guard webView != nil else {
            return
        }

        if let reloadURL = webView.url ?? lastLoadedURL {
            webView.load(URLRequest(url: reloadURL))
        } else {
            loadWebsite()
        }
    }

    /// 从阅读窗口彻底关闭网页
    func closeReadingWindowPage() {
        isLeavingPage = true
        isEnteringReadingWindow = false
        isEnteringFloatingWindow = false

        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        webView?.stopLoading()

        hideProgressView()

        hideMoreMenu()
        presentedViewController?.dismiss(animated: false)
    }

    // MARK: - 清除缓存

    @objc private func clearWebCache() {
        let cacheTypes: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeOfflineWebApplicationCache,
            WKWebsiteDataTypeFetchCache,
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
        } else if isRestoredFromReadingWindow,
                  hasRestoredSubPageFallback,
                  !isAtRootPage
        {
            // 重启或系统回收进程导致原生历史栈丢失时，兜底返回对应的一级入口页面
            hasRestoredSubPageFallback = false
            loadURLString(effectiveRootURL)
            setupReadingNavigationBar()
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

        RefreshSoundManager.shared.playIfEnabled()

        hasTimedOut = false

        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        showProgressView()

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

        // 监听网页返回栈变化，控制阅读模式下返回按钮显隐
        webView.addObserver(
            self,
            forKeyPath: "canGoBack",
            options: [.new],
            context: nil
        )

        // 监听网页加载进度，驱动顶部进度条
        webView.addObserver(
            self,
            forKeyPath: "estimatedProgress",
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
            ),
        ])

        // 居中动态加载过渡视图
        loadingOverlayView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingOverlayView)

        // 顶部加载进度条
        view.addSubview(progressView)

        NSLayoutConstraint.activate([
            loadingOverlayView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            loadingOverlayView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            loadingOverlayView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            loadingOverlayView.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            ),

            progressView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            progressView.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            progressView.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            progressView.heightAnchor.constraint(equalToConstant: 2),
        ])
    }

    // MARK: - 加载网页

    private func loadWebsite() {
        loadURLString(website.url)
    }

    private func loadURLString(_ rawURL: String) {
        let input = rawURL.trimmingCharacters(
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

        showProgressView(showCenterOverlay: true)

        // 开始加载后禁用刷新操作
        setPageLoading(true)

        webView.load(URLRequest(url: url))
    }

    /// 显示顶部加载进度条
    private func showProgressView(showCenterOverlay: Bool = false) {
        if showCenterOverlay {
            view.bringSubviewToFront(loadingOverlayView)
            loadingOverlayView.startAnimating()
        }

        view.bringSubviewToFront(progressView)
        progressView.isHidden = false
        progressView.alpha = 1
        progressView.setProgress(0.1, animated: false)
    }

    /// 隐藏顶部加载进度条（支持平滑完成 100% 演出后淡出）
    private func hideProgressView(completeOverlay: Bool = false) {
        if completeOverlay {
            loadingOverlayView.completeAndDismiss(animated: true)
        } else {
            loadingOverlayView.stopAnimating(animated: true)
        }
        progressView.isHidden = true
        progressView.alpha = 0
        progressView.setProgress(0, animated: false)
    }

    /// 同步顶部加载进度条与居中百分比动效
    private func updateLoadingProgress() {
        let progress = Float(webView.estimatedProgress)
        loadingOverlayView.setProgress(CGFloat(progress))

        if progress >= 1.0 {
            progressView.setProgress(1.0, animated: true)
            loadingOverlayView.completeAndDismiss(animated: true)

            UIView.animate(withDuration: 0.2, delay: 0.15, options: []) {
                self.progressView.alpha = 0
            } completion: { _ in
                if self.webView.estimatedProgress >= 1.0 {
                    self.hideProgressView(completeOverlay: true)
                }
            }
        } else {
            view.bringSubviewToFront(progressView)
            progressView.isHidden = false
            progressView.alpha = 1
            progressView.setProgress(max(progress, 0.1), animated: true)
        }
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

            self.hideProgressView()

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

        hideProgressView(completeOverlay: true)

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
        webView?.removeObserver(self, forKeyPath: "canGoBack")
        webView?.removeObserver(self, forKeyPath: "estimatedProgress")
    }
}

// MARK: - WKNavigationDelegate

extension WebViewController: WKNavigationDelegate {
    func webView(
        _: WKWebView,
        didStartProvisionalNavigation _: WKNavigation!
    ) {
        print("开始加载网页")

        showProgressView()

        setPageLoading(true)
        startLoadingTimeout()
    }

    /// 主框架开始提交内容，页面已开始渲染（居中加载动效持续跟随真实进度至 100% 满格后自然淡出）
    func webView(
        _ webView: WKWebView,
        didCommit _: WKNavigation!
    ) {
        if let currentURL = webView.url {
            lastLoadedURL = currentURL
        }
        if isRestoredFromReadingWindow {
            setupReadingNavigationBar()
        }
        loadingOverlayView.setProgress(CGFloat(max(webView.estimatedProgress, 0.45)))
    }

    /// 页面全部加载完成
    func webView(
        _ webView: WKWebView,
        didFinish _: WKNavigation!
    ) {
        print("网页加载完成")

        if let currentURL = webView.url {
            lastLoadedURL = currentURL
        }
        updateNavigationTitle()
        if isRestoredFromReadingWindow {
            setupReadingNavigationBar()
        }
        finishLoading()
    }

    /// 系统因内存压力回收 WebContent 进程时，保留二级返回兜底状态并在可见时恢复当前页
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if webView.canGoBack || !isAtRootPage {
            hasRestoredSubPageFallback = true
        }

        if let currentURL = webView.url {
            lastLoadedURL = currentURL
        }

        if view.window != nil {
            reloadAfterProcessTermination()
        } else {
            needsReloadAfterProcessTermination = true
        }
    }

    func webView(
        _: WKWebView,
        didFail _: WKNavigation!,
        withError error: Error
    ) {
        print("网页加载失败：\(error.localizedDescription)")
        handleLoadFailure(error)
    }

    func webView(
        _: WKWebView,
        didFailProvisionalNavigation _: WKNavigation!,
        withError error: Error
    ) {
        print("网页加载失败：\(error.localizedDescription)")
        handleLoadFailure(error)
    }
}
