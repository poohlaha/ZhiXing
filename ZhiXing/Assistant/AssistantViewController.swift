//
//  AssistantViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import Photos
import UIKit
import WebKit

/// AI 助手页面
final class AssistantViewController: UIViewController {
    // MARK: - AI 模型数据

    private var models: [AIModelItem] {
        AIModelDataStore.shared.models
    }

    /// 当前正在显示的模型 ID
    private var selectedModelID: UUID?

    /// 当前已加载的模型 URL 字符串（用于判断是否需要重新加载网页）
    private var loadedModelURL: String?

    /// 标记页面在后台 Tab 时模型已切换，切回前台时再加载新网页
    private var needsReloadOnAppear = false

    /// 当前选中的模型
    private var selectedModel: AIModelItem? {
        if let selectedModelID,
           let matched = models.first(where: { $0.id == selectedModelID })
        {
            return matched
        }

        return AIModelDataStore.shared.defaultModel ?? models.first
    }

    // MARK: - 页面组件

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

    /// 居中品牌文字扫光过渡视图
    private let loadingOverlayView = WebLoadingView()

    /// 网页加载失败占位视图
    private let errorContainerView = UIView()
    private let errorTitleLabel = UILabel()
    private let errorMessageLabel = UILabel()
    private let retryButton = UIButton(type: .system)

    /// 无模型时的空状态占位视图
    private let emptyStateView = UIView()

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

        selectedModelID = AIModelDataStore.shared.defaultModel?.id
        setupWebView()
        setupNavigationBar()
        loadSelectedWebsite()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleModelsDidChange),
            name: AIModelDataStore.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

        syncWithDefaultModelIfNeeded(allowLoadNow: true)
    }

    /// 模型管理发生增删改或默认模型变更时同步刷新
    @objc private func handleModelsDidChange() {
        dismissWebsiteMenu()
        syncWithDefaultModelIfNeeded(allowLoadNow: view.window != nil)
    }

    /// 同步默认模型并在页面可见时加载新网页
    private func syncWithDefaultModelIfNeeded(allowLoadNow: Bool) {
        guard !models.isEmpty else {
            selectedModelID = nil
            loadedModelURL = nil
            needsReloadOnAppear = false
            updateWebsiteButton()
            showEmptyState()
            return
        }

        emptyStateView.isHidden = true

        let defaultID = AIModelDataStore.shared.defaultModel?.id

        // 若默认模型变化或当前模型已被删除，切换到最新默认模型
        if let defaultID,
           selectedModelID != defaultID || !models.contains(where: { $0.id == selectedModelID })
        {
            selectedModelID = defaultID
        }

        updateWebsiteButton()

        let currentURL = selectedModel?.url
        let urlChanged = currentURL != nil && currentURL != loadedModelURL

        if urlChanged || needsReloadOnAppear {
            if allowLoadNow {
                needsReloadOnAppear = false
                webView.stopLoading()
                loadSelectedWebsite()
            } else {
                needsReloadOnAppear = true
            }
        }
    }

    // MARK: - 初始化网页

    private func setupWebView() {
        let configuration = WKWebViewConfiguration()

        // 允许 AI 助手语音输入/实时通话与内联媒体播放
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []

        // 注入 blob:/data: 下载拦截脚本（兼容 ChatGPT 等生成的图片一键保存到相册）
        let contentController = WKUserContentController()
        contentController.add(self, name: "zhixingDownload")
        let downloadInterceptJS = """
        (function() {
          if (window.__zhixingDownloadHooked) return;
          window.__zhixingDownloadHooked = true;
          function sendBase64(url, filename) {
            try {
              if (url.startsWith('data:')) {
                window.webkit.messageHandlers.zhixingDownload.postMessage({ dataURL: url, filename: filename || 'image.png' });
                return true;
              }
              if (url.startsWith('blob:')) {
                fetch(url).then(r => r.blob()).then(blob => {
                  var reader = new FileReader();
                  reader.onloadend = function() {
                    window.webkit.messageHandlers.zhixingDownload.postMessage({ dataURL: reader.result, filename: filename || 'image.png' });
                  };
                  reader.readAsDataURL(blob);
                }).catch(function(){});
                return true;
              }
            } catch (e) {}
            return false;
          }
          document.addEventListener('click', function(e) {
            var a = e.target && e.target.closest ? e.target.closest('a[download]') : null;
            if (!a) return;
            var href = a.getAttribute('href') || '';
            if (href.startsWith('blob:') || href.startsWith('data:')) {
              if (sendBase64(href, a.getAttribute('download'))) {
                e.preventDefault();
                e.stopPropagation();
              }
            }
          }, true);
        })();
        """
        let userScript = WKUserScript(source: downloadInterceptJS, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        contentController.addUserScript(userScript)
        configuration.userContentController = contentController

        // 使用系统默认网站数据存储
        configuration.websiteDataStore = .default()

        webView = WKWebView(
            frame: .zero,
            configuration: configuration
        )

        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false

        // 监听网页加载进度，驱动顶部进度条
        webView.addObserver(
            self,
            forKeyPath: "estimatedProgress",
            options: [.new],
            context: nil
        )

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
            ),
        ])

        // 居中品牌扫光过渡视图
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

        setupErrorView()
        setupEmptyStateView()
    }

    /// 初始化无模型时的空状态占位视图
    private func setupEmptyStateView() {
        emptyStateView.backgroundColor = .systemBackground
        emptyStateView.isHidden = true
        emptyStateView.translatesAutoresizingMaskIntoConstraints = false

        let iconImageView = UIImageView(
            image: UIImage(
                systemName: "square.stack.3d.up",
                withConfiguration: UIImage.SymbolConfiguration(
                    pointSize: 38,
                    weight: .regular
                )
            )
        )
        iconImageView.tintColor = .secondaryLabel
        iconImageView.contentMode = .scaleAspectFit

        let titleLabel = UILabel()
        titleLabel.text = "暂无可用模型"
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center

        let subtitleLabel = UILabel()
        subtitleLabel.text = "添加模型后即可在这里快速切换和使用"
        subtitleLabel.font = .systemFont(ofSize: 13)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0

        let addButton = UIButton(type: .system)
        addButton.setTitle("去添加模型", for: .normal)
        addButton.setTitleColor(.white, for: .normal)
        addButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        addButton.backgroundColor = AppTheme.primaryColor
        addButton.layer.cornerRadius = 10
        addButton.translatesAutoresizingMaskIntoConstraints = false
        addButton.addTarget(
            self,
            action: #selector(openModelManagementTapped),
            for: .touchUpInside
        )

        let stackView = UIStackView(
            arrangedSubviews: [
                iconImageView,
                titleLabel,
                subtitleLabel,
                addButton,
            ]
        )
        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.spacing = 12
        stackView.setCustomSpacing(20, after: subtitleLabel)
        stackView.translatesAutoresizingMaskIntoConstraints = false

        emptyStateView.addSubview(stackView)
        view.insertSubview(emptyStateView, belowSubview: progressView)

        NSLayoutConstraint.activate([
            emptyStateView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            emptyStateView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyStateView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emptyStateView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.centerXAnchor.constraint(equalTo: emptyStateView.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: emptyStateView.centerYAnchor, constant: -24),
            stackView.leadingAnchor.constraint(
                greaterThanOrEqualTo: emptyStateView.leadingAnchor,
                constant: 32
            ),
            stackView.trailingAnchor.constraint(
                lessThanOrEqualTo: emptyStateView.trailingAnchor,
                constant: -32
            ),

            addButton.widthAnchor.constraint(equalToConstant: 136),
            addButton.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    @objc private func openModelManagementTapped() {
        let modelManagementVC = ModelManagementViewController()
        modelManagementVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(modelManagementVC, animated: true)
    }

    /// 显示无模型空状态
    private func showEmptyState() {
        hideLoadingUI(animated: false)
        errorContainerView.isHidden = true
        webView.stopLoading()
        webView.isHidden = true
        emptyStateView.isHidden = false
    }

    /// 初始化加载失败提示视图
    private func setupErrorView() {
        errorContainerView.backgroundColor = .systemBackground
        errorContainerView.isHidden = true
        errorContainerView.translatesAutoresizingMaskIntoConstraints = false

        let iconImageView = UIImageView(
            image: UIImage(
                systemName: "wifi.exclamationmark",
                withConfiguration: UIImage.SymbolConfiguration(
                    pointSize: 36,
                    weight: .regular
                )
            )
        )
        iconImageView.tintColor = .secondaryLabel
        iconImageView.contentMode = .scaleAspectFit

        errorTitleLabel.text = "页面无法访问"
        errorTitleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        errorTitleLabel.textColor = .label
        errorTitleLabel.textAlignment = .center

        errorMessageLabel.font = .systemFont(ofSize: 13)
        errorMessageLabel.textColor = .secondaryLabel
        errorMessageLabel.textAlignment = .center
        errorMessageLabel.numberOfLines = 0

        retryButton.setTitle("重新加载", for: .normal)
        retryButton.setTitleColor(.white, for: .normal)
        retryButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        retryButton.backgroundColor = AppTheme.primaryColor
        retryButton.layer.cornerRadius = 10
        retryButton.translatesAutoresizingMaskIntoConstraints = false
        retryButton.addTarget(
            self,
            action: #selector(retryLoadTapped),
            for: .touchUpInside
        )

        let stackView = UIStackView(
            arrangedSubviews: [
                iconImageView,
                errorTitleLabel,
                errorMessageLabel,
                retryButton,
            ]
        )
        stackView.axis = .vertical
        stackView.alignment = .center
        stackView.spacing = 12
        stackView.setCustomSpacing(20, after: errorMessageLabel)
        stackView.translatesAutoresizingMaskIntoConstraints = false

        errorContainerView.addSubview(stackView)
        view.insertSubview(errorContainerView, belowSubview: progressView)

        NSLayoutConstraint.activate([
            errorContainerView.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor
            ),
            errorContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            errorContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            errorContainerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.centerXAnchor.constraint(equalTo: errorContainerView.centerXAnchor),
            stackView.centerYAnchor.constraint(equalTo: errorContainerView.centerYAnchor, constant: -24),
            stackView.leadingAnchor.constraint(
                greaterThanOrEqualTo: errorContainerView.leadingAnchor,
                constant: 32
            ),
            stackView.trailingAnchor.constraint(
                lessThanOrEqualTo: errorContainerView.trailingAnchor,
                constant: -32
            ),

            retryButton.widthAnchor.constraint(equalToConstant: 128),
            retryButton.heightAnchor.constraint(equalToConstant: 40),
        ])
    }

    @objc private func retryLoadTapped() {
        loadSelectedWebsite()
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        var configuration = UIButton.Configuration.plain()

        configuration.title = selectedModel?.name ?? "模型"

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
        let hasModels = !models.isEmpty
        websiteButton.isHidden = !hasModels

        guard hasModels else {
            return
        }

        var configuration = websiteButton.configuration

        configuration?.title = selectedModel?.name ?? "模型"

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
            .flexibleHeight,
        ]

        overlay.addTarget(
            self,
            action: #selector(dismissWebsiteMenu),
            for: .touchUpInside
        )

        containerView.addSubview(overlay)

        // 菜单主体（液态玻璃开启时自动切换为 L3 玻璃弹层）
        let menuView = UIView()
        menuView.backgroundColor = .secondarySystemGroupedBackground
        menuView.layer.cornerRadius = 14
        menuView.layer.masksToBounds = false
        menuView.layer.shadowColor = UIColor.black.cgColor
        menuView.layer.shadowOpacity = 0.15
        menuView.layer.shadowRadius = 12
        menuView.layer.shadowOffset = CGSize(width: 0, height: 4)
        menuView.zx_configureGlassSurface(
            cornerRadius: 14,
            level: .modal,
            solidBackground: .secondarySystemGroupedBackground,
            showsShadow: true
        )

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
                equalToConstant: menuRowHeight * CGFloat(models.count)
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
            ),
        ])

        // 创建模型选项
        let activeModelID = selectedModel?.id

        for (index, model) in models.enumerated() {
            let button = UIButton(type: .system)
            button.tag = index
            button.backgroundColor = .clear

            button.addTarget(
                self,
                action: #selector(websiteMenuItemTapped(_:)),
                for: .touchUpInside
            )

            let nameLabel = UILabel()
            nameLabel.text = model.name
            nameLabel.font = .systemFont(ofSize: 15)
            nameLabel.textColor = .label

            let checkImageView = UIImageView(
                image: UIImage(systemName: "checkmark")
            )

            checkImageView.tintColor = AppTheme.primaryColor
            checkImageView.contentMode = .scaleAspectFit
            checkImageView.isHidden = model.id != activeModelID

            checkImageView.translatesAutoresizingMaskIntoConstraints = false

            NSLayoutConstraint.activate([
                checkImageView.widthAnchor.constraint(equalToConstant: 16),
                checkImageView.heightAnchor.constraint(equalToConstant: 16),
            ])

            let rowStack = UIStackView(
                arrangedSubviews: [
                    nameLabel,
                    UIView(),
                    checkImageView,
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
                ),
            ])

            NSLayoutConstraint.activate([
                button.heightAnchor.constraint(
                    equalToConstant: menuRowHeight
                ),
            ])

            stackView.addArrangedSubview(button)
        }

        // 菜单位置：以导航栏按钮的实际位置为基准
        let buttonFrame = websiteButton.convert(
            websiteButton.bounds,
            to: overlay
        )

        let menuHeight = menuRowHeight * CGFloat(models.count)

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
        guard models.indices.contains(index) else {
            return
        }

        let target = models[index]

        guard target.id != selectedModel?.id else {
            return
        }

        selectedModelID = target.id

        updateWebsiteButton()
        loadSelectedWebsite()
        AIModelDataStore.shared.setDefaultModel(id: target.id)
    }

    // MARK: - 加载网页

    private func loadSelectedWebsite() {
        guard let model = selectedModel else {
            loadedModelURL = nil
            updateWebsiteButton()
            showEmptyState()
            return
        }

        title = "AI助手"
        loadedModelURL = model.url
        emptyStateView.isHidden = true
        errorContainerView.isHidden = true

        // 切换模型时先隐藏旧页面，避免新页面加载失败时仍残留上一个模型的画面
        webView.stopLoading()
        webView.isHidden = true

        guard let url = AIModelDataStore.loadableURL(from: model.url) else {
            showLoadError(message: "无效的访问地址：\(model.url)")
            return
        }

        showLoadingUI(showCenterOverlay: true)

        let request = URLRequest(
            url: url,
            cachePolicy: .useProtocolCachePolicy,
            timeoutInterval: 30
        )

        webView.load(request)
    }

    /// 显示顶部进度条（切换模型时同时显示居中品牌扫光过渡）
    private func showLoadingUI(showCenterOverlay: Bool) {
        if showCenterOverlay {
            view.bringSubviewToFront(loadingOverlayView)
            loadingOverlayView.startAnimating()
        }

        view.bringSubviewToFront(progressView)
        progressView.isHidden = false
        progressView.alpha = 1
        progressView.setProgress(0.1, animated: false)
    }

    /// 隐藏加载 UI
    private func hideLoadingUI(animated: Bool) {
        loadingOverlayView.stopAnimating(animated: animated)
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
                    self.progressView.isHidden = true
                    self.progressView.setProgress(0, animated: false)
                }
            }
        } else {
            view.bringSubviewToFront(progressView)
            progressView.isHidden = false
            progressView.alpha = 1
            progressView.setProgress(max(progress, 0.1), animated: true)
        }
    }

    /// 监听加载进度
    override func observeValue(
        forKeyPath keyPath: String?,
        of object: Any?,
        change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        if keyPath == "estimatedProgress" {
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

    /// 显示加载失败占位页
    private func showLoadError(message: String) {
        hideLoadingUI(animated: false)
        webView.isHidden = true

        let modelName = selectedModel?.name ?? "模型"
        errorTitleLabel.text = "无法访问「\(modelName)」"
        errorMessageLabel.text = message
        errorContainerView.isHidden = false
    }

    // MARK: - 清理

    deinit {
        NotificationCenter.default.removeObserver(self)
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "zhixingDownload")
        webView?.removeObserver(self, forKeyPath: "estimatedProgress")
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView?.uiDelegate = nil
    }

    // MARK: - 图片/文件下载保存

    private func showToast(_ text: String) {
        DispatchQueue.main.async {
            let lbl = UILabel()
            lbl.text = "  \(text)  "
            lbl.font = .systemFont(ofSize: 13.5, weight: .medium)
            lbl.textColor = .white
            lbl.backgroundColor = UIColor.black.withAlphaComponent(0.78)
            lbl.layer.cornerRadius = 16
            lbl.clipsToBounds = true
            lbl.translatesAutoresizingMaskIntoConstraints = false
            self.view.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.centerXAnchor.constraint(equalTo: self.view.centerXAnchor),
                lbl.bottomAnchor.constraint(equalTo: self.view.safeAreaLayoutGuide.bottomAnchor, constant: -36),
                lbl.heightAnchor.constraint(equalToConstant: 32),
            ])
            lbl.alpha = 0
            UIView.animate(withDuration: 0.2, animations: { lbl.alpha = 1 }) { _ in
                UIView.animate(withDuration: 0.25, delay: 1.6, options: [], animations: { lbl.alpha = 0 }) { _ in
                    lbl.removeFromSuperview()
                }
            }
        }
    }

    private func saveImageToPhotos(_ image: UIImage) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard status == .authorized || status == .limited else {
                self?.showToast("请在系统设置中允许访问相册")
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            }) { success, _ in
                self?.showToast(success ? "图片已保存到相册" : "保存失败，请重试")
            }
        }
    }

    private func handleDownloadedFile(at fileURL: URL) {
        let ext = fileURL.pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "webp", "gif", "heic"].contains(ext),
           let data = try? Data(contentsOf: fileURL),
           let img = UIImage(data: data)
        {
            saveImageToPhotos(img)
            return
        }
        DispatchQueue.main.async {
            let av = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
            if let pop = av.popoverPresentationController {
                pop.sourceView = self.view
                pop.sourceRect = CGRect(x: self.view.bounds.midX, y: self.view.bounds.midY, width: 1, height: 1)
            }
            self.present(av, animated: true)
        }
    }
}

// MARK: - WKScriptMessageHandler

extension AssistantViewController: WKScriptMessageHandler {
    func userContentController(_: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "zhixingDownload",
              let body = message.body as? [String: Any],
              let dataURL = body["dataURL"] as? String,
              let commaRange = dataURL.range(of: ",")
        else { return }
        let base64Str = String(dataURL[commaRange.upperBound...])
        guard let data = Data(base64Encoded: base64Str, options: .ignoreUnknownCharacters) else {
            showToast("无法解析图片数据")
            return
        }
        if let img = UIImage(data: data) {
            saveImageToPhotos(img)
        } else {
            let filename = (body["filename"] as? String) ?? "download.bin"
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            if (try? data.write(to: dest, options: .atomic)) != nil {
                handleDownloadedFile(at: dest)
            } else {
                showToast("保存文件失败")
            }
        }
    }
}

// MARK: - WKDownloadDelegate

extension AssistantViewController: WKDownloadDelegate {
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let safeName = suggestedFilename.isEmpty ? (response.suggestedFilename ?? "image.png") : suggestedFilename
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)_\(safeName)")
        try? FileManager.default.removeItem(at: dest)
        Self.lastDownloadURLByObject[ObjectIdentifier(download)] = dest
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        if let url = download.originalRequest?.url {
            _ = url
        }
        // 实际文件已由 lastDownloadURL 保存
        if let dest = Self.lastDownloadURLByObject[ObjectIdentifier(download)] {
            Self.lastDownloadURLByObject.removeValue(forKey: ObjectIdentifier(download))
            handleDownloadedFile(at: dest)
        }
    }

    func download(_ download: WKDownload, didFailWithError _: Error, resumeData _: Data?) {
        Self.lastDownloadURLByObject.removeValue(forKey: ObjectIdentifier(download))
        showToast("下载失败，请重试")
    }

    private static var lastDownloadURLByObject: [ObjectIdentifier: URL] = [:]
    private static var transientRetryCounts: [ObjectIdentifier: Int] = [:]
}

// MARK: - WKNavigationDelegate

extension AssistantViewController: WKNavigationDelegate {
    func webView(
        _: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }

    func webView(
        _: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        if let http = navigationResponse.response as? HTTPURLResponse,
           let disp = http.value(forHTTPHeaderField: "Content-Disposition")?.lowercased(),
           disp.contains("attachment")
        {
            decisionHandler(.download)
            return
        }
        if !navigationResponse.canShowMIMEType {
            decisionHandler(.download)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_: WKWebView, navigationAction _: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_: WKWebView, navigationResponse _: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(
        _: WKWebView,
        didStartProvisionalNavigation _: WKNavigation!
    ) {
        errorContainerView.isHidden = true
        showLoadingUI(showCenterOverlay: webView.isHidden)
    }

    func webView(
        _: WKWebView,
        didCommit _: WKNavigation!
    ) {
        errorContainerView.isHidden = true
    }

    func webView(
        _: WKWebView,
        didFinish _: WKNavigation!
    ) {
        Self.transientRetryCounts[ObjectIdentifier(self)] = 0
        errorContainerView.isHidden = true
        webView.isHidden = false
        loadingOverlayView.completeAndDismiss(animated: true)
    }

    func webView(
        _: WKWebView,
        didFail _: WKNavigation!,
        withError error: Error
    ) {
        handleLoadError(error)
    }

    func webView(
        _: WKWebView,
        didFailProvisionalNavigation _: WKNavigation!,
        withError error: Error
    ) {
        handleLoadError(error)
    }

    private func handleLoadError(_ error: Error) {
        let nsError = error as NSError

        // 主动切换或取消导航属于正常行为，不显示错误页
        if nsError.domain == NSURLErrorDomain,
           nsError.code == NSURLErrorCancelled
        {
            return
        }

        // TLS/瞬时网络抖动自动重试 1 次，避免偶尔误弹连接失败页
        let isTransient = nsError.domain == NSURLErrorDomain && (
            nsError.code == NSURLErrorSecureConnectionFailed
                || nsError.code == NSURLErrorNetworkConnectionLost
                || nsError.code == NSURLErrorTimedOut
        )
        let key = ObjectIdentifier(self)
        let retryCount = Self.transientRetryCounts[key] ?? 0
        if isTransient, retryCount < 1, let url = webView.url ?? selectedModel.flatMap({ URL(string: $0.url) }) {
            Self.transientRetryCounts[key] = retryCount + 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self else { return }
                self.webView.load(URLRequest(url: url))
            }
            return
        }

        print("AI 网站加载失败：\(error.localizedDescription)")
        showLoadError(message: error.localizedDescription)
    }
}

// MARK: - WKUIDelegate

extension AssistantViewController: WKUIDelegate {
    /// 支持 AI 助手网页端语音输入与麦克风/摄像头权限请求，防止真机崩溃或无响应
    func webView(
        _: WKWebView,
        requestMediaCapturePermissionFor _: WKSecurityOrigin,
        initiatedByFrame _: WKFrameInfo,
        type _: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.grant)
    }

    /// 支持网页打开新窗口的请求
    func webView(
        _ webView: WKWebView,
        createWebViewWith _: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures _: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil,
           let url = navigationAction.request.url
        {
            webView.load(URLRequest(url: url))
        }

        return nil
    }
}
