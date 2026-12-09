//
//  WebViewController.swift
//  xcsc-live-demo
//
//  Created by Smile on 2026/12/8.
//

// H5网页容器
import UIKit
import WebKit

class WebViewController: UIViewController {
    var website: Website!

    private var webView: WKWebView!

    /// 小尺寸居中 Loading
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)

    // 超时控制
    private var timeoutWorkItem: DispatchWorkItem?
    private var hasTimedOut = false

    /// 刷新按钮
    private var refreshButton: UIBarButtonItem!

    /// 清除缓存
    private var clearCacheButton: UIBarButtonItem!

    /// 退出标记
    private var isLeavingPage = false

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
        if isMovingFromParent ||
            isBeingDismissed ||
            navigationController?.isBeingDismissed == true
        {
            isLeavingPage = true

            // 取消超时任务
            timeoutWorkItem?.cancel()
            timeoutWorkItem = nil

            // 停止网页加载
            webView?.stopLoading()

            // 关闭 Loading
            loadingIndicator.stopAnimating()
            loadingIndicator.isHidden = true

            // 恢复刷新按钮状态
            refreshButton?.isEnabled = true

            // 关闭当前错误弹窗
            presentedViewController?.dismiss(animated: false)
        }
    }

    /// 修改标题
    private func updateNavigationTitle() {
        let pageTitle = webView.title?.trimmingCharacters(in: .whitespacesAndNewlines)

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
        // 接管系统返回按钮
        navigationItem.hidesBackButton = true

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "chevron.left"),
            style: .plain,
            target: self,
            action: #selector(backButtonTapped)
        )

        refreshButton = UIBarButtonItem(
            image: UIImage(systemName: "arrow.clockwise"),
            style: .plain,
            target: self,
            action: #selector(refreshWebsite)
        )

        // 初始化时先置灰
        refreshButton.isEnabled = false

        clearCacheButton = UIBarButtonItem(
            title: "清缓存",
            style: .plain,
            target: self,
            action: #selector(clearWebCache)
        )

        navigationItem.rightBarButtonItems = [
            refreshButton,
            clearCacheButton
        ]
    }

    /// 清除缓存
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
                self?.webView.reload()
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

    @objc private func refreshWebsite() {
        guard !loadingIndicator.isAnimating else { return }

        hasTimedOut = false

        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        loadingIndicator.isHidden = false
        loadingIndicator.startAnimating()

        refreshButton.isEnabled = false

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

        // 使用非持久化数据存储，不保留网页缓存和网站数据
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
            showLoadError()
            return
        }

        hasTimedOut = false

        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil

        loadingIndicator.isHidden = false
        loadingIndicator.startAnimating()

        refreshButton.isEnabled = false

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
            self.refreshButton?.isEnabled = true

            self.webView.stopLoading()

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

        refreshButton.isEnabled = true
    }

    // MARK: - 加载失败提示

    private func showLoadError() {
        guard !isLeavingPage, presentedViewController == nil, presentedViewController == nil else { return }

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

        loadingIndicator.startAnimating()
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
