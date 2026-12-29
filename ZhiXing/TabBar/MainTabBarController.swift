//
//  MainTabBarController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 只响应小窗自身范围内的触摸事件
private final class FloatingWindowContainerView: UIView {
    override func hitTest(
        _ point: CGPoint,
        with event: UIEvent?
    ) -> UIView? {
        guard !isHidden, alpha > 0.01, isUserInteractionEnabled else {
            return nil
        }

        for subview in subviews.reversed() {
            let convertedPoint = subview.convert(point, from: self)

            if let hitView = subview.hitTest(convertedPoint, with: event) {
                return hitView
            }
        }

        // 小窗以外的区域交给下面的网址管理页面处理
        return nil
    }
}

/// 底部 Tab 控制器
final class MainTabBarController: UITabBarController, UITabBarControllerDelegate, UIGestureRecognizerDelegate {
    /// 全局网页小窗容器
    private let floatingWindowContainer = FloatingWindowContainerView()

    /// 当前悬浮小窗
    private var floatingWindowView: FloatingWebWindowView?

    /// 恢复网页阅读回调
    private var onFloatingWindowRestore: ((UINavigationController) -> Void)?

    /// 关闭网页小窗回调
    private var onFloatingWindowClose: (() -> Void)?

    /// 阅读窗口面板容器
    private let floatingPanelContainer = UIView()

    /// 阅读窗口面板控制器
    private let floatingPanelController = FloatingWebWindowPanelViewController()

    /// 自定义悬浮底部导航栏（根据「设置 → 动效与交互 → 底部导航样式」实时切换）
    private var customTabBarView: CustomTabBarContainerView?

    /// 保存的阅读窗口
    private var readingWindowItems: [FloatingWebWindowItem] = []

    /// 每个阅读窗口原来所属的导航控制器
    private var readingWindowNavigationControllers: [UUID: UINavigationController] = [:]

    /// 阅读窗口面板宽度约束
    private var floatingPanelWidthConstraint: NSLayoutConstraint?

    /// 右侧圆角主页面盖住阅读窗口右边缘的重叠宽度
    private let floatingPanelOverlapWidth: CGFloat = 20

    /// 打开阅读窗口时右侧滑出的主页面圆角快照容器
    private var floatingPanelRightPreviewContainer: UIView?

    /// 是否已经初始化面板位置
    private var hasConfiguredFloatingPanelPosition = false

    /// 阅读窗口面板是否正在显示
    private var isFloatingPanelVisible = false

    /// 保存各页面原来的变换
    private var originalContentTransforms: [ObjectIdentifier: CGAffineTransform] = [:]

    private weak var floatingPanelOriginalController: UIViewController?

    /// 保存 TabBar 原来的变换
    private var originalTabBarTransform: CGAffineTransform = .identity

    /// 阅读窗口面板蒙层
    private let floatingPanelDimmingView = UIView()

    /// 全局悬浮盯盘球与弹出看板
    private var floatingMonitorController: FloatingMonitorOverlayController?

    override var shouldAutorotate: Bool {
        if let presented = presentedViewController, !presented.isBeingDismissed {
            return presented.shouldAutorotate
        }
        return selectedViewController?.shouldAutorotate ?? false
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        if let presented = presentedViewController, !presented.isBeingDismissed {
            return presented.supportedInterfaceOrientations
        }
        return selectedViewController?.supportedInterfaceOrientations ?? .portrait
    }

    override var prefersStatusBarHidden: Bool {
        isFloatingPanelVisible
    }

    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation {
        .fade
    }

    override var childForStatusBarHidden: UIViewController? {
        isFloatingPanelVisible ? nil : super.childForStatusBarHidden
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        setupTabBar()
        setupViewControllers()
        delegate = self
        setupFloatingWindowContainer()
        setupFloatingWebWindowPanel()
        setupFloatingWindowNavigationButton()
        setupCustomTabBarIfNeeded()
        floatingMonitorController = FloatingMonitorOverlayController(tabBarController: self)
        updateFloatingMonitorVisibility()

        // 恢复本地保存的阅读窗口
        restoreSavedReadingWindows()

        // 应用当前字体档位到已加载的界面（含阅读窗口面板）
        AppFontManager.shared.apply(to: floatingPanelController.view)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleFontSizeChanged),
            name: AppFontManager.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleNavigationStackChanged),
            name: CommonNavigationController.didUpdateStackNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleInteractionStyleChanged),
            name: .appInteractionStyleDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppThemeChangedForTabBar),
            name: AppTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassThemeChangedForTabBar),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    private func setupCustomTabBarIfNeeded() {
        let items: [CustomTabBarContainerView.Item] = [
            .init(title: "首页", icon: "house", selectedIcon: "house.fill"),
            .init(title: "AI助手", icon: "sparkles", selectedIcon: "sparkles"),
            .init(title: "股票", icon: "chart.line.uptrend.xyaxis", selectedIcon: "chart.line.uptrend.xyaxis"),
            .init(title: "基金", icon: "chart.pie", selectedIcon: "chart.pie.fill"),
            .init(title: "我的", icon: "person", selectedIcon: "person.fill"),
        ]
        let bar = CustomTabBarContainerView(
            items: items,
            style: AppInteractionStyleManager.shared.tabBarStyle,
            selectedIndex: selectedIndex
        )
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.onSelectIndex = { [weak self] idx in
            guard let self, let count = self.viewControllers?.count, idx < count else { return }
            let isSameTab = (self.selectedIndex == idx)
            if let targetNav = self.viewControllers?[idx] as? UINavigationController,
               targetNav.viewControllers.count > 1
            {
                // 切到目标 Tab（或再次点击当前 Tab）时自动回到该 Tab 首页，避免从通知/灵动岛返回后误落入旧的二级页面
                targetNav.popToRootViewController(animated: isSameTab)
            }
            self.selectedIndex = idx
            bar.update(style: AppInteractionStyleManager.shared.tabBarStyle, selectedIndex: idx, animated: true)
            self.applyCustomTabBarVisibility(animated: false)
            self.updateFloatingMonitorVisibility()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        view.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            bar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -2),
            bar.heightAnchor.constraint(equalToConstant: 86),
        ])
        customTabBarView = bar
        applyCustomTabBarVisibility(animated: false)
    }

    @objc private func handleInteractionStyleChanged() {
        applyCustomTabBarVisibility(animated: true)
    }

    @objc private func handleAppThemeChangedForTabBar() {
        setupTabBar()
        customTabBarView?.refreshTheme()
    }

    @objc private func handleGlassThemeChangedForTabBar() {
        setupTabBar()
        customTabBarView?.refreshTheme()
    }

    private func applyCustomTabBarVisibility(animated: Bool) {
        let style = AppInteractionStyleManager.shared.tabBarStyle
        let isRoot: Bool = {
            if let nav = selectedViewController as? UINavigationController {
                return nav.viewControllers.count <= 1
            }
            return true
        }()
        let useCustom = style != .system
        let showCustom = useCustom && isRoot && !tabBar.isHidden && !isFloatingPanelVisible

        if useCustom {
            tabBar.alpha = 0
            tabBar.isUserInteractionEnabled = false
        } else {
            tabBar.alpha = 1
            tabBar.isUserInteractionEnabled = true
        }
        customTabBarView?.isHidden = !showCustom
        if showCustom {
            customTabBarView?.update(style: style, selectedIndex: selectedIndex, animated: animated)
            if let customTabBarView {
                view.bringSubviewToFront(customTabBarView)
            }
            bringOverlayViewsToFront()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// 首次手机号登录进入主界面后，若设备支持生物识别且未设置、未取消过，弹窗引导开启
    func promptBiometricSetupIfNeeded() {
        let session = AuthSessionManager.shared
        guard session.shouldPromptBiometricSetup else {
            return
        }

        let biometricName = session.availableBiometricType().displayName

        let alert = UIAlertController(
            title: "开启 \(biometricName) 快速登录",
            message: "检测到当前设备支持 \(biometricName)，开启后下次打开\(AppConfig.appName)可直接通过 \(biometricName) 验证登录。",
            preferredStyle: .alert
        )

        alert.addAction(
            UIAlertAction(title: "暂不开启", style: .cancel) { _ in
                // 取消后记录标记，以后不再自动提示
                AuthSessionManager.shared.hasDismissedBiometricPrompt = true
            }
        )

        alert.addAction(
            UIAlertAction(title: "立即开启", style: .default) { [weak self] _ in
                let reason = "验证 \(biometricName) 以开启快速登录"

                AuthSessionManager.shared.authenticateBiometric(reason: reason) { success, code in
                    if success {
                        AuthSessionManager.shared.isBiometricEnabled = true
                    } else if code != .userCancel, code != .appCancel {
                        let failAlert = UIAlertController(
                            title: "提示",
                            message: "\(biometricName) 验证失败，您也可以稍后在设置中开启",
                            preferredStyle: .alert
                        )
                        failAlert.addAction(UIAlertAction(title: "知道了", style: .default))
                        self?.present(failAlert, animated: true)
                    }
                }
            }
        )

        present(alert, animated: true)
    }

    @objc private func handleFontSizeChanged() {
        if floatingPanelController.isViewLoaded {
            AppFontManager.shared.apply(to: floatingPanelController.view)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        // 切换 Tab 或从隐藏 TabBar 的页面返回时，确保浮窗和阅读窗口面板始终在 TabBar 上方
        bringOverlayViewsToFront()
        applyCustomTabBarVisibility(animated: false)
        updateFloatingMonitorVisibility()
    }

    /// 供通知 / 灵动岛深链跳转时统一切换 Tab 并同步自定义悬浮底栏状态
    func selectTabAndSyncBar(_ idx: Int, popToRoot: Bool = true, animated: Bool = false) {
        guard let count = viewControllers?.count, idx >= 0, idx < count else { return }
        selectedIndex = idx
        if popToRoot, let nav = viewControllers?[idx] as? UINavigationController {
            if nav.presentedViewController != nil {
                nav.dismiss(animated: false)
            }
            if nav.viewControllers.count > 1 {
                nav.popToRootViewController(animated: false)
            }
        }
        customTabBarView?.update(
            style: AppInteractionStyleManager.shared.tabBarStyle,
            selectedIndex: idx,
            animated: animated
        )
        applyCustomTabBarVisibility(animated: false)
        updateFloatingMonitorVisibility()
    }

    func tabBarController(_: UITabBarController, didSelect viewController: UIViewController) {
        if let nav = viewController as? UINavigationController, nav.viewControllers.count > 1 {
            nav.popToRootViewController(animated: false)
        }
        customTabBarView?.update(
            style: AppInteractionStyleManager.shared.tabBarStyle,
            selectedIndex: selectedIndex,
            animated: true
        )
        applyCustomTabBarVisibility(animated: true)
        updateFloatingMonitorVisibility()
    }

    @objc private func handleNavigationStackChanged() {
        applyCustomTabBarVisibility(animated: false)
        updateFloatingMonitorVisibility()
    }

    private func updateFloatingMonitorVisibility() {
        let isRoot: Bool = {
            if let nav = selectedViewController as? UINavigationController {
                if let tc = nav.transitionCoordinator, tc.isInteractive {
                    return false
                }
                return nav.viewControllers.count <= 1
            }
            return true
        }()
        floatingMonitorController?.updateVisibility(isRootOfFirstFourTabs: isRoot && !isFloatingPanelVisible)
    }

    /// 保持全局浮窗与阅读窗口面板层级正确
    private func bringOverlayViewsToFront() {
        floatingMonitorController?.layoutInHost()
        if !floatingWindowContainer.isHidden {
            view.bringSubviewToFront(floatingWindowContainer)
        }

        if isFloatingPanelVisible {
            view.bringSubviewToFront(floatingPanelContainer)
            if let rightPreview = floatingPanelRightPreviewContainer {
                view.bringSubviewToFront(rightPreview)
            }
        }
    }

    // MARK: - 首页阅读窗口入口

    /// 设置首页、AI 助手、股票、基金的阅读窗口按钮
    private func setupFloatingWindowNavigationButton() {
        // 给前四个 Tab 添加入口，「我的」不添加
        guard let controllers = viewControllers else {
            return
        }

        for tabController in controllers.prefix(4) {
            guard
                let navigationController = tabController as? UINavigationController,
                let rootViewController = navigationController.viewControllers.first
            else {
                continue
            }

            let windowButton = UIBarButtonItem(
                image: UIImage(
                    systemName: "rectangle.stack",
                    withConfiguration: UIImage.SymbolConfiguration(
                        pointSize: 15,
                        weight: .regular
                    )
                ),
                style: .plain,
                target: self,
                action: #selector(floatingWindowNavigationButtonTapped)
            )

            windowButton.tintColor = .label
            windowButton.accessibilityLabel = "阅读窗口"

            // 保留页面原有的左侧导航按钮
            var leftItems = rootViewController.navigationItem.leftBarButtonItems ?? []

            leftItems.insert(windowButton, at: 0)

            rootViewController.navigationItem.leftBarButtonItems = leftItems
        }
    }

    /// 点击阅读窗口入口
    @objc private func floatingWindowNavigationButtonTapped() {
        showFloatingWebWindowPanel()
    }

    // MARK: - 阅读窗口管理面板

    /// 初始化阅读窗口管理面板
    private func setupFloatingWebWindowPanel() {
        // 获取当前 Tab 控制器的根视图
        let rootView = view!

        // 设置蒙层（浅色模式压暗白底，深色模式叠加柔和浅灰雾面以区分左右区域）
        floatingPanelDimmingView.backgroundColor = UIColor { traitCollection in
            if traitCollection.userInterfaceStyle == .dark {
                return UIColor(white: 1.0, alpha: 0.16)
            } else {
                return UIColor(
                    red: 39 / 255.0,
                    green: 37 / 255.0,
                    blue: 54 / 255.0,
                    alpha: 0.45
                )
            }
        }

        floatingPanelDimmingView.alpha = 0
        floatingPanelDimmingView.isHidden = true
        floatingPanelDimmingView.translatesAutoresizingMaskIntoConstraints = false

        // 设置阅读窗口容器（参考微信：浅色模式深蓝紫灰 #272536，深色模式暖炭灰 #262626）
        floatingPanelContainer.backgroundColor = UIColor { traitCollection in
            if traitCollection.userInterfaceStyle == .dark {
                return UIColor(
                    red: 38 / 255.0,
                    green: 38 / 255.0,
                    blue: 38 / 255.0,
                    alpha: 1
                )
            } else {
                return UIColor(
                    red: 39 / 255.0,
                    green: 37 / 255.0,
                    blue: 54 / 255.0,
                    alpha: 1
                )
            }
        }
        floatingPanelContainer.clipsToBounds = false
        floatingPanelContainer.translatesAutoresizingMaskIntoConstraints = false

        rootView.addSubview(floatingPanelContainer)

        // 阅读窗口可见内容宽度 + 延伸到右侧圆角下方的 20pt 重叠宽度
        let widthConstraint = floatingPanelContainer.widthAnchor.constraint(
            equalTo: rootView.widthAnchor,
            multiplier: 0.82,
            constant: floatingPanelOverlapWidth
        )

        // 比例宽度让位于最大宽度限制，横屏（如全屏 K 线）时不再与 ≤380 冲突
        widthConstraint.priority = .defaultHigh
        floatingPanelWidthConstraint = widthConstraint

        NSLayoutConstraint.activate([
            floatingPanelContainer.topAnchor.constraint(
                equalTo: rootView.topAnchor
            ),
            floatingPanelContainer.leadingAnchor.constraint(
                equalTo: rootView.leadingAnchor
            ),
            floatingPanelContainer.bottomAnchor.constraint(
                equalTo: rootView.bottomAnchor
            ),
            widthConstraint,
            floatingPanelContainer.widthAnchor.constraint(
                lessThanOrEqualToConstant: 360 + floatingPanelOverlapWidth
            ),
        ])

        // 添加阅读窗口面板控制器（内容区域留在左侧可见宽度内，不被右侧圆角遮挡）
        let panelView = floatingPanelController.view!
        panelView.translatesAutoresizingMaskIntoConstraints = false

        floatingPanelContainer.addSubview(panelView)

        NSLayoutConstraint.activate([
            panelView.topAnchor.constraint(
                equalTo: floatingPanelContainer.topAnchor
            ),
            panelView.leadingAnchor.constraint(
                equalTo: floatingPanelContainer.leadingAnchor
            ),
            panelView.trailingAnchor.constraint(
                equalTo: floatingPanelContainer.trailingAnchor,
                constant: -floatingPanelOverlapWidth
            ),
            panelView.bottomAnchor.constraint(
                equalTo: floatingPanelContainer.bottomAnchor
            ),
        ])

        floatingPanelController.didMove(toParent: self)

        // 收起面板
        floatingPanelController.onCollapseTapped = { [weak self] in
            self?.hideFloatingWebWindowPanel()
        }

        // 恢复阅读窗口
        floatingPanelController.onRestoreWindow = { [weak self] item in
            self?.restoreReadingWindow(item)
        }

        // 关闭阅读窗口
        floatingPanelController.onCloseWindow = { [weak self] item in
            self?.closeReadingWindow(item)
        }

        // 点击蒙层收起面板
        let dimmingTap = UITapGestureRecognizer(
            target: self,
            action: #selector(dimmingViewTapped)
        )

        floatingPanelDimmingView.addGestureRecognizer(dimmingTap)

        floatingPanelContainer.isHidden = true

        // 左侧边缘向右跟手滑动，慢慢拉出阅读窗口面板（仅在 Tab 根页面生效，不影响二级页返回手势）
        let edgePan = UIScreenEdgePanGestureRecognizer(
            target: self,
            action: #selector(handleReadingWindowEdgePan(_:))
        )
        edgePan.edges = .left
        view.addGestureRecognizer(edgePan)

        // 阅读窗口展开后，任意位置从右向左跟手滑动，慢慢收起面板（不拦截垂直滚动）
        let closePan = UIPanGestureRecognizer(
            target: self,
            action: #selector(handleReadingWindowClosePan(_:))
        )
        closePan.delegate = self
        view.addGestureRecognizer(closePan)
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
              !(gestureRecognizer is UIScreenEdgePanGestureRecognizer)
        else {
            return true
        }
        guard isFloatingPanelVisible else { return false }
        let v = pan.velocity(in: view)
        return v.x < 0 && abs(v.x) > abs(v.y) * 1.15
    }

    @objc private func handleReadingWindowClosePan(_ gr: UIPanGestureRecognizer) {
        guard isFloatingPanelVisible,
              let rightPreview = floatingPanelRightPreviewContainer
        else { return }
        let panelWidth = floatingPanelContainer.bounds.width
        let visiblePanelWidth = max(0, panelWidth - floatingPanelOverlapWidth)
        guard visiblePanelWidth > 0 else { return }

        switch gr.state {
        case .changed:
            let tx = min(0, gr.translation(in: view).x)
            let progress = min(max(1.0 + tx / visiblePanelWidth, 0), 1)
            floatingPanelDimmingView.alpha = progress
            floatingPanelContainer.transform = CGAffineTransform(translationX: -panelWidth * (1 - progress), y: 0)
            rightPreview.layer.cornerRadius = 20 * progress
            rightPreview.transform = CGAffineTransform(translationX: visiblePanelWidth * progress, y: 0)

        case .ended, .cancelled, .failed:
            let tx = min(0, gr.translation(in: view).x)
            let progress = min(max(1.0 + tx / visiblePanelWidth, 0), 1)
            let vx = gr.velocity(in: view).x
            let shouldClose = progress < 0.72 || vx < -420
            if shouldClose {
                isFloatingPanelVisible = false
                UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseIn], animations: {
                    self.setNeedsStatusBarAppearanceUpdate()
                    self.floatingPanelDimmingView.alpha = 0
                    self.floatingPanelContainer.transform = CGAffineTransform(translationX: -panelWidth, y: 0)
                    rightPreview.layer.cornerRadius = 0
                    rightPreview.transform = .identity
                }) { _ in
                    rightPreview.removeFromSuperview()
                    if self.floatingPanelRightPreviewContainer === rightPreview {
                        self.floatingPanelRightPreviewContainer = nil
                    }
                    self.floatingPanelContainer.isHidden = true
                    self.floatingPanelDimmingView.isHidden = true
                }
            } else {
                UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut]) {
                    self.floatingPanelDimmingView.alpha = 1
                    self.floatingPanelContainer.transform = .identity
                    rightPreview.layer.cornerRadius = 20
                    rightPreview.transform = CGAffineTransform(translationX: visiblePanelWidth, y: 0)
                }
            }

        default:
            break
        }
    }

    @objc private func handleReadingWindowEdgePan(_ gr: UIScreenEdgePanGestureRecognizer) {
        if let nav = selectedViewController as? UINavigationController, nav.viewControllers.count > 1 {
            return
        }
        view.layoutIfNeeded()
        configureFloatingPanelPosition()
        let panelWidth = floatingPanelContainer.bounds.width
        let visiblePanelWidth = max(0, panelWidth - floatingPanelOverlapWidth)
        guard visiblePanelWidth > 0 else { return }

        switch gr.state {
        case .began:
            guard !isFloatingPanelVisible else { return }
            let pageSnapshot = view.snapshotView(afterScreenUpdates: false)
            floatingPanelOriginalController = selectedViewController

            floatingPanelRightPreviewContainer?.removeFromSuperview()
            let rightPreview = UIView(frame: view.bounds)
            rightPreview.backgroundColor = .systemBackground
            rightPreview.layer.cornerRadius = 0
            rightPreview.layer.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
            rightPreview.clipsToBounds = true
            if let pageSnapshot {
                pageSnapshot.frame = rightPreview.bounds
                pageSnapshot.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                rightPreview.addSubview(pageSnapshot)
            }
            floatingPanelDimmingView.removeFromSuperview()
            floatingPanelDimmingView.translatesAutoresizingMaskIntoConstraints = true
            floatingPanelDimmingView.frame = rightPreview.bounds
            floatingPanelDimmingView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            floatingPanelDimmingView.isHidden = false
            floatingPanelDimmingView.alpha = 0
            rightPreview.addSubview(floatingPanelDimmingView)
            floatingPanelRightPreviewContainer = rightPreview

            floatingPanelContainer.isHidden = false
            view.addSubview(rightPreview)
            bringOverlayViewsToFront()

        case .changed:
            guard let rightPreview = floatingPanelRightPreviewContainer, !isFloatingPanelVisible else { return }
            let tx = max(0, gr.translation(in: view).x)
            let progress = min(tx / visiblePanelWidth, 1.0)
            floatingPanelDimmingView.alpha = progress
            floatingPanelContainer.transform = CGAffineTransform(translationX: -panelWidth + panelWidth * progress, y: 0)
            rightPreview.layer.cornerRadius = 20 * progress
            rightPreview.transform = CGAffineTransform(translationX: visiblePanelWidth * progress, y: 0)

        case .ended, .cancelled, .failed:
            guard let rightPreview = floatingPanelRightPreviewContainer, !isFloatingPanelVisible else { return }
            let tx = max(0, gr.translation(in: view).x)
            let vx = gr.velocity(in: view).x
            let shouldOpen = (tx / visiblePanelWidth) > 0.35 || vx > 420
            if shouldOpen {
                isFloatingPanelVisible = true
                UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseOut]) {
                    self.setNeedsStatusBarAppearanceUpdate()
                    self.floatingPanelDimmingView.alpha = 1
                    self.floatingPanelContainer.transform = .identity
                    rightPreview.layer.cornerRadius = 20
                    rightPreview.transform = CGAffineTransform(translationX: visiblePanelWidth, y: 0)
                }
            } else {
                UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseIn], animations: {
                    self.floatingPanelDimmingView.alpha = 0
                    self.floatingPanelContainer.transform = CGAffineTransform(translationX: -panelWidth, y: 0)
                    rightPreview.layer.cornerRadius = 0
                    rightPreview.transform = .identity
                }) { _ in
                    rightPreview.removeFromSuperview()
                    if self.floatingPanelRightPreviewContainer === rightPreview {
                        self.floatingPanelRightPreviewContainer = nil
                    }
                    self.floatingPanelContainer.isHidden = true
                    self.floatingPanelDimmingView.isHidden = true
                }
            }

        default:
            break
        }
    }

    /// 点击蒙层收起面板
    @objc private func dimmingViewTapped() {
        hideFloatingWebWindowPanel()
    }

    /// 设置面板初始位置
    private func configureFloatingPanelPosition() {
        guard !hasConfiguredFloatingPanelPosition else {
            return
        }

        view.layoutIfNeeded()

        let panelWidth = floatingPanelContainer.bounds.width

        guard panelWidth > 0 else {
            return
        }

        floatingPanelContainer.transform = CGAffineTransform(
            translationX: -panelWidth,
            y: 0
        )

        hasConfiguredFloatingPanelPosition = true
    }

    /// 显示阅读窗口面板
    func showFloatingWebWindowPanel() {
        guard !isFloatingPanelVisible else {
            return
        }

        view.layoutIfNeeded()
        configureFloatingPanelPosition()

        let visiblePanelWidth = max(
            0,
            floatingPanelContainer.bounds.width - floatingPanelOverlapWidth
        )

        guard visiblePanelWidth > 0 else {
            return
        }

        // 先对当前主界面（含导航栏、网页、TabBar）截一张完整快照，用于右侧圆角滑出展示
        let pageSnapshot = view.snapshotView(afterScreenUpdates: false)

        floatingPanelOriginalController = selectedViewController
        isFloatingPanelVisible = true

        // 创建右侧圆角主页面容器（放在阅读窗口上方，盖住阅读窗口最右边 20pt）
        floatingPanelRightPreviewContainer?.removeFromSuperview()

        let rightPreview = UIView(frame: view.bounds)
        rightPreview.backgroundColor = .systemBackground
        rightPreview.layer.cornerRadius = 0
        rightPreview.layer.maskedCorners = [
            .layerMinXMinYCorner,
            .layerMinXMaxYCorner,
        ]
        rightPreview.clipsToBounds = true

        if let pageSnapshot {
            pageSnapshot.frame = rightPreview.bounds
            pageSnapshot.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            rightPreview.addSubview(pageSnapshot)
        }

        floatingPanelDimmingView.removeFromSuperview()
        floatingPanelDimmingView.translatesAutoresizingMaskIntoConstraints = true
        floatingPanelDimmingView.frame = rightPreview.bounds
        floatingPanelDimmingView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        floatingPanelDimmingView.isHidden = false
        floatingPanelDimmingView.alpha = 0
        rightPreview.addSubview(floatingPanelDimmingView)

        floatingPanelRightPreviewContainer = rightPreview

        floatingPanelContainer.isHidden = false
        view.addSubview(rightPreview)
        bringOverlayViewsToFront()

        UIView.animate(
            withDuration: 0.32,
            delay: 0,
            options: [.curveEaseOut]
        ) {
            self.setNeedsStatusBarAppearanceUpdate()

            self.floatingPanelDimmingView.alpha = 1

            // 阅读窗口从左侧滑入
            self.floatingPanelContainer.transform = .identity

            // 右侧主页面圆角卡片滑出，左侧圆角盖在阅读窗口右边缘上方
            rightPreview.layer.cornerRadius = 20
            rightPreview.transform = CGAffineTransform(
                translationX: visiblePanelWidth,
                y: 0
            )
        }
    }

    /// 收起阅读窗口面板
    func hideFloatingWebWindowPanel() {
        guard isFloatingPanelVisible else {
            return
        }

        isFloatingPanelVisible = false

        let rightPreview = floatingPanelRightPreviewContainer

        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            options: [.curveEaseIn]
        ) {
            self.setNeedsStatusBarAppearanceUpdate()

            let panelWidth = self.floatingPanelContainer.bounds.width

            self.floatingPanelDimmingView.alpha = 0
            self.floatingPanelContainer.transform = CGAffineTransform(
                translationX: -panelWidth,
                y: 0
            )

            rightPreview?.layer.cornerRadius = 0
            rightPreview?.transform = .identity

        } completion: { _ in
            rightPreview?.removeFromSuperview()
            if self.floatingPanelRightPreviewContainer === rightPreview {
                self.floatingPanelRightPreviewContainer = nil
            }

            self.floatingPanelContainer.isHidden = true
            self.floatingPanelDimmingView.isHidden = true
            self.originalContentTransforms.removeAll()
        }
    }

    /// 将当前阅读窗口列表保存到本地
    private func saveReadingWindows() {
        let records = readingWindowItems.map { item in
            ReadingWindowRecord(
                id: item.id,
                websiteURL: item.websiteURL,
                rootURL: item.rootURL,
                title: item.title,
                previewImageData: item.previewImage?.jpegData(
                    compressionQuality: 0.7
                ),
                addedAt: item.addedAt
            )
        }

        ReadingWindowStore.shared.save(records)
    }

    /// 从本地恢复阅读窗口
    private func restoreSavedReadingWindows() {
        let records = ReadingWindowStore.shared.load()

        guard !records.isEmpty else {
            return
        }

        // 获取当前默认导航控制器，作为恢复前的临时归属
        let defaultNavigationController =
            selectedViewController as? UINavigationController

        for record in records {
            let rootURL = record.rootURL ?? record.websiteURL

            // 优先使用网址管理中配置的名称，避免历史记录残留网页 <title>
            let configuredName = (
                WebsiteDataStore.shared.websiteItems
                    .first(where: { $0.url == rootURL })
                    ?? WebsiteDataStore.shared.websiteItems
                    .first(where: { $0.url == record.websiteURL })
            )?
                .name
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let displayTitle = (configuredName?.isEmpty == false)
                ? configuredName!
                : record.title

            // 重建网址模型（加载用户保存时的页面，同时保留一级入口网址用于返回）
            let website = Website(
                name: displayTitle,
                url: record.websiteURL
            )

            // 重建网页控制器
            let webViewController = WebViewController()
            webViewController.website = website
            webViewController.rootWebsiteURL = rootURL

            // 恢复预览截图
            let previewImage = record.previewImageData.flatMap {
                UIImage(data: $0)
            }

            // 重建阅读窗口项目，保留原来的 ID 与添加时间
            let item = FloatingWebWindowItem(
                id: record.id,
                websiteURL: record.websiteURL,
                rootURL: rootURL,
                title: displayTitle,
                previewImage: previewImage,
                viewController: webViewController,
                addedAt: record.addedAt ?? .distantPast
            )

            readingWindowItems.append(item)

            if let navigationController = defaultNavigationController {
                readingWindowNavigationControllers[item.id] =
                    navigationController
            }
        }

        // 按添加时间倒序排列（最新添加的排在最前面）
        readingWindowItems.sort { $0.addedAt > $1.addedAt }

        // 更新阅读窗口面板
        floatingPanelController.setItems(readingWindowItems)
    }

    /// 添加网页到阅读窗口
    @discardableResult
    func addReadingWindow(
        title: String,
        previewImage: UIImage?,
        viewController: WebViewController,
        from navigationController: UINavigationController
    ) -> Bool {
        let targetURL = viewController.currentPageURL

        // 同一个网址不重复添加
        guard !readingWindowItems.contains(where: {
            $0.websiteURL == targetURL
        }) else {
            return false
        }

        // 确认网页仍然属于当前导航栈
        guard navigationController.viewControllers.contains(where: {
            $0 === viewController
        }) else {
            return false
        }

        let item = FloatingWebWindowItem(
            websiteURL: targetURL,
            rootURL: viewController.rootWebsiteURL ?? viewController.website.url,
            title: title,
            previewImage: previewImage,
            viewController: viewController,
            addedAt: Date()
        )

        // 新添加的阅读窗口插入到最前面
        readingWindowItems.insert(item, at: 0)
        readingWindowNavigationControllers[item.id] = navigationController

        saveReadingWindows()

        floatingPanelController.setItems(readingWindowItems)

        return true
    }

    /// 恢复阅读窗口
    private func restoreReadingWindow(_ item: FloatingWebWindowItem) {
        // 先记录打开阅读窗口面板时选中的导航控制器
        guard let targetNavigationController =
            floatingPanelOriginalController as? UINavigationController,
            let sourceNavigationController =
            readingWindowNavigationControllers[item.id]
        else {
            return
        }

        // 收起阅读窗口面板
        hideFloatingWebWindowPanel()

        // 如果网页原来属于其他 Tab，先从原导航栈移除
        if sourceNavigationController !== targetNavigationController {
            let sourceControllers = sourceNavigationController.viewControllers.filter {
                $0 !== item.viewController
            }

            sourceNavigationController.setViewControllers(
                sourceControllers,
                animated: false
            )
        }

        // 切回打开阅读窗口时所在的 Tab
        selectedViewController = targetNavigationController

        // 显示顶部导航栏
        targetNavigationController.setNavigationBarHidden(
            false,
            animated: false
        )

        // 网页隐藏底部 TabBar，返回时自动恢复
        item.viewController.hidesBottomBarWhenPushed = true

        // 将网页放到目标 Tab 的导航栈顶部
        var controllers = targetNavigationController.viewControllers

        controllers.removeAll {
            $0 === item.viewController
        }

        controllers.append(item.viewController)

        // 先标记阅读窗口模式，再入栈以确保配置公共导航栏时已关联导航控制器
        item.viewController.isRestoredFromReadingWindow = true

        targetNavigationController.setViewControllers(
            controllers,
            animated: true
        )

        // 恢复网页状态并更新阅读导航栏
        item.viewController.prepareForReadingWindowRestore()

        // 点击后将该阅读窗口置顶并更新最近打开时间
        item.addedAt = Date()
        readingWindowItems.removeAll { $0.id == item.id }
        readingWindowItems.insert(item, at: 0)
        saveReadingWindows()
        floatingPanelController.setItems(readingWindowItems)
    }

    /// 最新一条阅读窗口记录（供首页「继续阅读」展示）
    var latestReadingWindowItem: FloatingWebWindowItem? {
        readingWindowItems.first
    }

    /// 从首页「继续阅读」直接恢复指定阅读窗口
    func openReadingWindowFromHome(_ item: FloatingWebWindowItem) {
        floatingPanelOriginalController = selectedViewController
        restoreReadingWindow(item)
    }

    /// 从首页「AI 快捷直达」切换至 AI 助手 Tab 并选中指定模型
    func switchToAssistant(selecting model: AIModelItem) {
        AIModelDataStore.shared.setDefaultModel(id: model.id)
        selectedIndex = 1
    }

    /// 关闭阅读窗口
    private func closeReadingWindow(_ item: FloatingWebWindowItem) {
        item.viewController.closeReadingWindowPage()

        removeReadingWindowItem(item)
    }

    /// 从阅读窗口列表移除
    private func removeReadingWindowItem(_ item: FloatingWebWindowItem) {
        readingWindowItems.removeAll {
            $0.id == item.id
        }

        readingWindowNavigationControllers.removeValue(
            forKey: item.id
        )

        saveReadingWindows()

        floatingPanelController.setItems(readingWindowItems)
    }

    // MARK: - TabBar

    /// 配置底部 TabBar 外观
    private func setupTabBar() {
        tabBar.tintColor = AppTheme.primaryColor
        tabBar.unselectedItemTintColor = .secondaryLabel

        // Tab 均匀填满底部宽度
        tabBar.itemPositioning = .fill

        let appearance = UITabBarAppearance()
        if AppGlassTheme.isEnabled {
            tabBar.backgroundColor = .clear
            tabBar.isTranslucent = true
            appearance.configureWithTransparentBackground()
            appearance.backgroundEffect = AppGlassTheme.blurEffect(level: .elevated)
            appearance.backgroundColor = UIColor { tc in
                tc.userInterfaceStyle == .dark
                    ? UIColor(red: 0.06, green: 0.08, blue: 0.14, alpha: 0.56)
                    : UIColor.white.withAlphaComponent(0.52)
            }
            appearance.shadowColor = AppGlassTheme.cardBorderColor(level: .regular)
        } else {
            tabBar.backgroundColor = .systemBackground
            appearance.configureWithDefaultBackground()
            appearance.backgroundColor = .systemBackground
            appearance.shadowColor = SettingsStyle.separatorColor
        }

        appearance.stackedLayoutAppearance.selected.iconColor = AppTheme.primaryColor
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = [
            .foregroundColor: AppTheme.primaryColor,
        ]

        appearance.stackedLayoutAppearance.normal.iconColor = .secondaryLabel
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor.secondaryLabel,
        ]

        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
    }

    // MARK: - 页面初始化

    /// 初始化并配置底部四个 Tab 页面
    private func setupViewControllers() {
        // 首页（个人助手工作台）
        let homeViewController = HomeViewController()
        let home = CommonNavigationController(
            rootViewController: homeViewController
        )
        home.tabBarItem = UITabBarItem(
            title: "首页",
            image: UIImage(systemName: "house"),
            selectedImage: UIImage(systemName: "house.fill")
        )

        // AI 助手
        let assistantViewController = AssistantViewController()

        let assistant = CommonNavigationController(
            rootViewController: assistantViewController
        )

        assistant.tabBarItem = UITabBarItem(
            title: "AI助手",
            image: UIImage(systemName: "sparkles"),
            selectedImage: UIImage(systemName: "sparkles")
        )

        // 股票
        let stockViewController = MarketHomeViewController()
        let stock = CommonNavigationController(
            rootViewController: stockViewController
        )
        stock.tabBarItem = UITabBarItem(
            title: "股票",
            image: UIImage(systemName: "chart.line.uptrend.xyaxis"),
            selectedImage: UIImage(systemName: "chart.line.uptrend.xyaxis")
        )

        // 基金
        let fundViewController = MarketFundHomeViewController()
        let fund = CommonNavigationController(
            rootViewController: fundViewController
        )
        fund.tabBarItem = UITabBarItem(
            title: "基金",
            image: UIImage(systemName: "chart.pie"),
            selectedImage: UIImage(systemName: "chart.pie.fill")
        )

        // 我的
        let mineViewController = MineViewController()

        let mine = CommonNavigationController(
            rootViewController: mineViewController
        )

        mine.tabBarItem = UITabBarItem(
            title: "我的",
            image: UIImage(systemName: "person.crop.circle"),
            selectedImage: UIImage(systemName: "person.crop.circle.fill")
        )

        // 设置 Tab 顺序（5 Tab：首页 / AI助手 / 股票 / 基金 / 我的）
        viewControllers = [
            home,
            assistant,
            stock,
            fund,
            mine,
        ]

        // 默认进入我的页面
        selectedIndex = 0
    }

    /// 创建 Tab 页面
    private func createTab(
        title: String,
        image: String,
        selectedImage: String
    ) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .systemBackground
        controller.title = title

        controller.tabBarItem = UITabBarItem(
            title: title,
            image: UIImage(systemName: image),
            selectedImage: UIImage(systemName: selectedImage)
        )

        return CommonNavigationController(
            rootViewController: controller
        )
    }

    // MARK: - 全局小窗容器

    /// 创建全局网页小窗容器
    private func setupFloatingWindowContainer() {
        floatingWindowContainer.backgroundColor = .clear
        floatingWindowContainer.isUserInteractionEnabled = true
        floatingWindowContainer.clipsToBounds = false
        floatingWindowContainer.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(floatingWindowContainer)

        NSLayoutConstraint.activate([
            floatingWindowContainer.topAnchor.constraint(
                equalTo: view.topAnchor
            ),
            floatingWindowContainer.leadingAnchor.constraint(
                equalTo: view.leadingAnchor
            ),
            floatingWindowContainer.trailingAnchor.constraint(
                equalTo: view.trailingAnchor
            ),
            floatingWindowContainer.bottomAnchor.constraint(
                equalTo: view.bottomAnchor
            ),
        ])

        floatingWindowContainer.isHidden = true
    }

    // MARK: - 显示网页小窗

    /// 显示网页阅读小窗
    func showFloatingWindow(
        title: String,
        previewImage: UIImage?,
        onRestore: @escaping (UINavigationController) -> Void,
        onClose: @escaping () -> Void
    ) {
        // 如果已经存在小窗，先移除并清理旧小窗对应的网页
        let previousClose = onFloatingWindowClose
        removeFloatingWindow()
        previousClose?()

        view.layoutIfNeeded()

        let windowView = FloatingWebWindowView()

        // 配置网页标题
        windowView.configure(
            title: title,
            previewImage: previewImage
        )

        // 点击浮窗：在当前选中的 Tab 导航栈内恢复网页，避免关闭后切回原 Tab
        windowView.onRestoreTapped = { [weak self] in
            guard let self = self,
                  let targetNavigationController =
                  self.selectedViewController as? UINavigationController
            else {
                return
            }

            // 移除浮窗
            self.hideFloatingWindow()

            // 在当前 Tab 恢复原网页
            onRestore(targetNavigationController)
        }

        // 设置小窗关闭回调
        windowView.onCloseTapped = { [weak self] in
            guard let self = self else { return }

            // 移除浮窗
            self.hideFloatingWindow()

            // 执行网页关闭清理
            onClose()
        }

        // 添加到全局容器（使用 frame 定位，避免返回 TabBar 页面触发重新布局时将拖动后的位置重置）
        let windowWidth: CGFloat = 160
        let windowHeight: CGFloat = 240
        let tabBarHeight = max(
            tabBar.bounds.height,
            view.safeAreaInsets.bottom + 49
        )

        let originX = max(
            16,
            floatingWindowContainer.bounds.width - windowWidth - 16
        )
        let originY = max(
            view.safeAreaInsets.top + 16,
            floatingWindowContainer.bounds.height - tabBarHeight - windowHeight - 16
        )

        windowView.translatesAutoresizingMaskIntoConstraints = true
        windowView.frame = CGRect(
            x: originX,
            y: originY,
            width: windowWidth,
            height: windowHeight
        )

        floatingWindowContainer.addSubview(windowView)

        floatingWindowView = windowView

        onFloatingWindowRestore = onRestore
        onFloatingWindowClose = onClose

        // 显示容器
        floatingWindowContainer.isHidden = false

        // 确保小窗显示在 TabBar 和当前 Tab 页面内容上方
        bringOverlayViewsToFront()

        // 添加出现动画
        windowView.alpha = 0
        windowView.transform = CGAffineTransform(
            scaleX: 0.9,
            y: 0.9
        )

        UIView.animate(withDuration: 0.25) {
            windowView.alpha = 1
            windowView.transform = .identity
        }
    }

    // MARK: - 隐藏网页小窗

    /// 隐藏小窗但不执行恢复或关闭回调
    func hideFloatingWindow() {
        removeFloatingWindow()
    }

    /// 移除当前小窗
    private func removeFloatingWindow() {
        floatingWindowView?.removeFromSuperview()
        floatingWindowView = nil

        onFloatingWindowRestore = nil
        onFloatingWindowClose = nil

        floatingWindowContainer.isHidden = true
    }

    /// 当前是否存在网页小窗
    var hasFloatingWindow: Bool {
        floatingWindowView != nil
    }

    /// 判断网页是否已经加入阅读窗口
    func containsReadingWindow(
        viewController: WebViewController
    ) -> Bool {
        let currentURL = viewController.currentPageURL

        return readingWindowItems.contains {
            $0.viewController === viewController || $0.websiteURL == currentURL
        }
    }

    /// 从阅读窗口移除网页，但不关闭网页
    func removeReadingWindow(
        viewController: WebViewController
    ) {
        let currentURL = viewController.currentPageURL

        guard let index = readingWindowItems.firstIndex(where: {
            $0.viewController === viewController || $0.websiteURL == currentURL
        }) else {
            return
        }

        let item = readingWindowItems.remove(at: index)

        readingWindowNavigationControllers.removeValue(forKey: item.id)

        saveReadingWindows()

        floatingPanelController.setItems(readingWindowItems)
    }
}
