//
//  SplitScreenViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit
import WebKit

/// 分屏工作台页面
/// - 竖屏自动上下分屏，横屏自动左右分屏
/// - 中间可拖拽分隔条调节比例（25%～75%，双击复位 50/50）
/// - 支持 网页 / AI 模型 / 今日待办 任意组合、一键互换、单窗全屏、记忆上次状态
/// - 全面适配浅色与深色模式
final class SplitScreenViewController: UIViewController {
    enum PresentationMode {
        /// 传统 Push 进入（左侧返回箭头 + 右侧普通 ··· 按钮）
        case pushedStandard
        /// 从下向上全屏弹出（无返回箭头 + 右上角阅读同款胶囊）
        case modalCapsule
    }

    private enum PaneSlot {
        case primary
        case secondary
    }

    // MARK: - 状态

    private let presentationMode: PresentationMode
    private var currentWorkspace: SplitWorkspaceItem
    private var state: SplitScreenState
    private var maximizedSlot: PaneSlot?
    private var isLandscapeLayout = false
    private var didRequestLandscapeByButton = false
    private var dragStartRatio: Double = 0.5

    // MARK: - 导航栏胶囊与标题切换按钮

    private let workspaceTitleButton = UIButton(type: .system)
    private var capsuleView: UIView?
    private var moreCapsuleButton: UIButton?

    // MARK: - 容器与分隔条

    private let splitContainerView = UIView()
    private var primaryPane = SplitPaneView()
    private var secondaryPane = SplitPaneView()
    private let dividerHandleView = UIView()
    private let dividerPillView = UIView()
    private let dividerLine1 = UIView()
    private let dividerLine2 = UIView()

    private var dynamicLayoutConstraints: [NSLayoutConstraint] = []
    private var primarySizeConstraint: NSLayoutConstraint?
    private let dividerThickness: CGFloat = 22

    // MARK: - 统一模态弹出入口（从下向上弹出）

    static func present(
        from presenter: UIViewController,
        initialPrimary: SplitPaneSource? = nil,
        initialSecondary: SplitPaneSource? = nil
    ) {
        let splitVC = SplitScreenViewController(
            initialPrimary: initialPrimary,
            initialSecondary: initialSecondary,
            presentationMode: .modalCapsule
        )
        let nav = CommonNavigationController(rootViewController: splitVC)
        nav.modalPresentationStyle = .fullScreen
        nav.modalTransitionStyle = .coverVertical
        let host = presenter.tabBarController ?? presenter
        host.present(nav, animated: true)
    }

    // MARK: - 初始化

    init(
        initialPrimary: SplitPaneSource? = nil,
        initialSecondary: SplitPaneSource? = nil,
        presentationMode: PresentationMode = .pushedStandard
    ) {
        self.presentationMode = presentationMode
        var workspace = SplitScreenStore.shared.activeWorkspace()
        var saved = workspace.state
        if let initialPrimary {
            saved.primarySource = initialPrimary
            if let initialSecondary {
                saved.secondarySource = initialSecondary
            } else if saved.secondarySource == initialPrimary {
                saved.secondarySource = SplitScreenStore.shared.defaultSecondarySource()
            }
        } else if let initialSecondary {
            saved.secondarySource = initialSecondary
        }
        workspace.state = saved
        currentWorkspace = workspace
        state = saved
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupSplitContainer()
        bindPaneCallbacks()

        primaryPane.configure(source: state.primarySource)
        secondaryPane.configure(source: state.secondarySource)
        persistCurrentWorkspace()
    }

    private func persistCurrentWorkspace() {
        currentWorkspace.state = state
        currentWorkspace.updatedAt = Date()
        SplitScreenStore.shared.updateWorkspace(currentWorkspace)
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        didRequestLandscapeByButton ? .landscapeRight : .portrait
    }

    override var shouldAutorotate: Bool {
        didRequestLandscapeByButton
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        primaryPane.refreshTodoIfNeeded()
        secondaryPane.refreshTodoIfNeeded()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        applyIdleTimerSetting()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = false
        if isMovingFromParent || isBeingDismissed, didRequestLandscapeByButton {
            didRequestLandscapeByButton = false
            requestInterfaceOrientation(.portrait)
        }
    }

    deinit {
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private static let keepScreenOnKey = "splitScreenKeepScreenOn"

    private var isKeepScreenOn: Bool {
        get { UserDefaults.standard.bool(forKey: Self.keepScreenOnKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.keepScreenOnKey)
            applyIdleTimerSetting()
        }
    }

    private func applyIdleTimerSetting() {
        UIApplication.shared.isIdleTimerDisabled = isKeepScreenOn && isViewLoaded && view.window != nil
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            capsuleView?.layer.borderColor = UIColor.separator.cgColor
        }
    }

    override func viewWillTransition(
        to size: CGSize,
        with coordinator: UIViewControllerTransitionCoordinator
    ) {
        super.viewWillTransition(to: size, with: coordinator)
        let targetLandscape = size.width > size.height
        coordinator.animate { _ in
            if self.isLandscapeLayout != targetLandscape {
                self.isLandscapeLayout = targetLandscape
                self.rebuildSplitLayout()
                self.view.layoutIfNeeded()
            }
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = splitContainerView.bounds.size
        guard size.width > 0, size.height > 0 else { return }

        let shouldBeLandscape = size.width > size.height
        if dynamicLayoutConstraints.isEmpty || shouldBeLandscape != isLandscapeLayout {
            isLandscapeLayout = shouldBeLandscape
            rebuildSplitLayout()
        } else if maximizedSlot == nil {
            updatePrimarySizeConstant()
        }
    }

    // MARK: - 导航栏（支持传统 Push 与模态胶囊两种模式）

    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never

        switch presentationMode {
        case .modalCapsule:
            let capsule = makeNavigationCapsule()
            capsuleView = capsule
            setupCustomNavigationBar(
                title: currentWorkspace.name,
                showsBackButton: false,
                rightCustomView: capsule
            )

        case .pushedStandard:
            capsuleView = nil
            moreCapsuleButton = nil
            setupCustomNavigationBar(
                title: currentWorkspace.name,
                showsBackButton: true,
                rightActions: [
                    NavigationAction(
                        imageName: "ellipsis",
                        accessibilityLabel: "更多操作",
                        action: { [weak self] in
                            self?.moreCapsuleMenuTapped()
                        }
                    ),
                ]
            )
        }

        workspaceTitleButton.setTitleColor(.label, for: .normal)
        workspaceTitleButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        workspaceTitleButton.addTarget(self, action: #selector(openWorkspaceListTapped), for: .touchUpInside)
        updateWorkspaceTitleButton()
        navigationItem.titleView = workspaceTitleButton
    }

    private func updateWorkspaceTitleButton() {
        workspaceTitleButton.setTitle("\(currentWorkspace.name) ▾", for: .normal)
        workspaceTitleButton.sizeToFit()
    }

    @objc private func openWorkspaceListTapped() {
        let listVC = SplitWorkspaceListViewController(activeWorkspaceId: currentWorkspace.id)
        listVC.onSelectWorkspace = { [weak self] selected in
            self?.applyWorkspace(selected)
        }
        listVC.onWorkspacesChanged = { [weak self] active in
            guard let self else { return }
            if active.id != self.currentWorkspace.id {
                self.applyWorkspace(active)
            } else {
                self.currentWorkspace = active
                self.updateWorkspaceTitleButton()
            }
        }

        let nav = UINavigationController(rootViewController: listVC)
        if #available(iOS 15.0, *), let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    private func saveAsNewWorkspaceTapped() {
        let existingCount = SplitScreenStore.shared.loadWorkspaces().count
        guard existingCount < SplitScreenStore.maxWorkspaceCount else {
            let alert = UIAlertController(
                title: "分屏方案已达上限",
                message: "最多可保存 \(SplitScreenStore.maxWorkspaceCount) 组分屏方案，可先在方案列表中左滑删除旧方案。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "知道了", style: .default))
            present(alert, animated: true)
            return
        }

        let alert = UIAlertController(
            title: "保存为新分屏方案",
            message: "将当前两个窗口组合与比例另存为一组新方案",
            preferredStyle: .alert
        )
        alert.addTextField { textField in
            textField.placeholder = "例如：查资料、写代码、双 AI 对比"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(
            UIAlertAction(title: "保存", style: .default) { [weak self] _ in
                guard let self else { return }
                let name = alert.textFields?.first?.text
                if let created = SplitScreenStore.shared.createWorkspace(name: name, state: self.state) {
                    self.currentWorkspace = created
                    self.updateWorkspaceTitleButton()
                }
            }
        )
        present(alert, animated: true)
    }

    private func applyWorkspace(_ workspace: SplitWorkspaceItem) {
        currentWorkspace = workspace
        state = workspace.state
        maximizedSlot = nil
        updateWorkspaceTitleButton()
        primaryPane.configure(source: state.primarySource)
        secondaryPane.configure(source: state.secondarySource)
        rebuildSplitLayout()
    }

    /// 创建右上角双按钮胶囊（与阅读窗口页样式完全一致）
    private func makeNavigationCapsule() -> UIView {
        let capsule = UIView(frame: CGRect(x: 0, y: 0, width: 88, height: 34))
        capsule.layer.cornerRadius = 17
        capsule.layer.borderWidth = 1
        capsule.layer.borderColor = UIColor.separator.cgColor
        capsule.clipsToBounds = true

        // 左侧：关闭分屏按钮
        let closeButton = UIButton(type: .system)
        closeButton.frame = CGRect(x: 0, y: 0, width: 43, height: 34)
        closeButton.setImage(makeCloseIcon(), for: .normal)
        closeButton.tintColor = .label
        closeButton.accessibilityLabel = "关闭分屏"
        closeButton.addTarget(self, action: #selector(closeSplitScreenTapped), for: .touchUpInside)

        // 中间分隔线
        let separator = UIView(frame: CGRect(x: 43, y: 9, width: 1, height: 16))
        separator.backgroundColor = .separator

        // 右侧：更多操作按钮
        let moreButton = UIButton(type: .system)
        moreButton.frame = CGRect(x: 44, y: 0, width: 43, height: 34)
        moreButton.setImage(UIImage(systemName: "ellipsis"), for: .normal)
        moreButton.tintColor = .label
        moreButton.accessibilityLabel = "更多操作"
        moreButton.addTarget(self, action: #selector(moreCapsuleMenuTapped), for: .touchUpInside)
        moreCapsuleButton = moreButton

        capsule.addSubview(closeButton)
        capsule.addSubview(separator)
        capsule.addSubview(moreButton)

        return capsule
    }

    /// 绘制圆圈中的小圆点关闭图标（与阅读窗口保持一致）
    private func makeCloseIcon() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20))
        return renderer.image { _ in
            let rect = CGRect(x: 2, y: 2, width: 16, height: 16)
            let circle = UIBezierPath(ovalIn: rect)
            circle.lineWidth = 1.5
            UIColor.label.setStroke()
            circle.stroke()

            let dotRect = CGRect(x: 7.5, y: 7.5, width: 5, height: 5)
            UIColor.label.setFill()
            UIBezierPath(ovalIn: dotRect).fill()
        }.withRenderingMode(.alwaysTemplate)
    }

    @objc private func closeSplitScreenTapped() {
        if didRequestLandscapeByButton {
            didRequestLandscapeByButton = false
            requestInterfaceOrientation(.portrait)
        }
        if presentingViewController != nil {
            dismiss(animated: true)
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    @objc private func moreCapsuleMenuTapped() {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.view.tintColor = .label
        func addDefaultAction(title: String, checkmarkTheme: Bool = false, handler: @escaping () -> Void) {
            let action = UIAlertAction(title: title, style: .default) { _ in handler() }
            action.setValue(UIColor.label, forKey: "titleTextColor")
            if checkmarkTheme,
               let checkImg = UIImage(systemName: "checkmark")?
                   .withTintColor(MarketTheme.primaryColor, renderingMode: .alwaysOriginal)
            {
                action.setValue(checkImg, forKey: "image")
            }
            sheet.addAction(action)
        }
        addDefaultAction(title: "保存为新分屏方案") { [weak self] in
            self?.saveAsNewWorkspaceTapped()
        }
        addDefaultAction(title: "切换 / 管理分屏方案") { [weak self] in
            self?.openWorkspaceListTapped()
        }
        let swapTitle = isLandscapeLayout ? "左右窗口互换" : "上下窗口互换"
        addDefaultAction(title: swapTitle) { [weak self] in
            self?.swapPanesTapped()
        }
        let orientTitle = isLandscapeLayout ? "切回竖屏上下分屏" : "旋转横屏左右分屏"
        addDefaultAction(title: orientTitle) { [weak self] in
            self?.toggleOrientationTapped()
        }
        addDefaultAction(title: "恢复 50/50 均分") { [weak self] in
            self?.resetRatioTapped()
        }
        addDefaultAction(title: "盯盘屏幕常亮（不熄屏）", checkmarkTheme: isKeepScreenOn) { [weak self] in
            self?.isKeepScreenOn.toggle()
        }
        let cancelAction = UIAlertAction(title: "取消", style: .cancel)
        cancelAction.setValue(UIColor.label, forKey: "titleTextColor")
        sheet.addAction(cancelAction)

        if let popover = sheet.popoverPresentationController {
            if let source = moreCapsuleButton {
                popover.sourceView = source
                popover.sourceRect = source.bounds
            } else {
                popover.barButtonItem = navigationItem.rightBarButtonItem
            }
        }
        present(sheet, animated: true)
    }

    // MARK: - 分屏容器与拖拽手柄

    private func setupSplitContainer() {
        splitContainerView.backgroundColor = SettingsStyle.pageBackgroundColor
        splitContainerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(splitContainerView)

        primaryPane.translatesAutoresizingMaskIntoConstraints = false
        secondaryPane.translatesAutoresizingMaskIntoConstraints = false

        dividerHandleView.backgroundColor = SettingsStyle.cardBackgroundColor
        dividerHandleView.translatesAutoresizingMaskIntoConstraints = false

        dividerPillView.backgroundColor = .tertiaryLabel
        dividerPillView.layer.cornerRadius = 2
        dividerPillView.isUserInteractionEnabled = false
        dividerPillView.translatesAutoresizingMaskIntoConstraints = false

        dividerLine1.backgroundColor = SettingsStyle.separatorColor
        dividerLine1.isUserInteractionEnabled = false
        dividerLine1.translatesAutoresizingMaskIntoConstraints = false

        dividerLine2.backgroundColor = SettingsStyle.separatorColor
        dividerLine2.isUserInteractionEnabled = false
        dividerLine2.translatesAutoresizingMaskIntoConstraints = false

        dividerHandleView.addSubview(dividerLine1)
        dividerHandleView.addSubview(dividerLine2)
        dividerHandleView.addSubview(dividerPillView)

        let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handleDividerPan(_:)))
        dividerHandleView.addGestureRecognizer(panGesture)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(resetRatioTapped))
        doubleTap.numberOfTapsRequired = 2
        dividerHandleView.addGestureRecognizer(doubleTap)

        splitContainerView.addSubview(primaryPane)
        splitContainerView.addSubview(dividerHandleView)
        splitContainerView.addSubview(secondaryPane)

        NSLayoutConstraint.activate([
            splitContainerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            splitContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            splitContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            splitContainerView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
    }

    private func bindPaneCallbacks() {
        for pane in [primaryPane, secondaryPane] {
            pane.hostViewController = self
            pane.onSwitchSource = { [weak self, weak pane] in
                guard let self, let pane, let slot = self.slot(for: pane) else { return }
                self.presentSourcePicker(for: slot)
            }
            pane.onToggleMaximize = { [weak self, weak pane] in
                guard let self, let pane, let slot = self.slot(for: pane) else { return }
                self.toggleMaximize(for: slot)
            }
        }
    }

    private func slot(for pane: SplitPaneView) -> PaneSlot? {
        if pane === primaryPane { return .primary }
        if pane === secondaryPane { return .secondary }
        return nil
    }

    // MARK: - 动态分屏布局（竖屏上下 / 横屏左右 / 单窗全屏）

    private func rebuildSplitLayout() {
        NSLayoutConstraint.deactivate(dynamicLayoutConstraints)
        dynamicLayoutConstraints.removeAll()
        primarySizeConstraint = nil

        primaryPane.setMaximized(maximizedSlot == .primary)
        secondaryPane.setMaximized(maximizedSlot == .secondary)

        if let maximizedSlot {
            let activePane = (maximizedSlot == .primary) ? primaryPane : secondaryPane
            let hiddenPane = (maximizedSlot == .primary) ? secondaryPane : primaryPane

            activePane.isHidden = false
            hiddenPane.isHidden = true
            dividerHandleView.isHidden = true

            dynamicLayoutConstraints = [
                activePane.topAnchor.constraint(equalTo: splitContainerView.topAnchor),
                activePane.leadingAnchor.constraint(equalTo: splitContainerView.leadingAnchor),
                activePane.trailingAnchor.constraint(equalTo: splitContainerView.trailingAnchor),
                activePane.bottomAnchor.constraint(equalTo: splitContainerView.bottomAnchor),
            ]
            NSLayoutConstraint.activate(dynamicLayoutConstraints)
            return
        }

        primaryPane.isHidden = false
        secondaryPane.isHidden = false
        dividerHandleView.isHidden = false

        if isLandscapeLayout {
            // 横屏：左右分屏
            let availableWidth = max(100, splitContainerView.bounds.width - dividerThickness)
            let primaryWidth = availableWidth * CGFloat(state.splitRatio)
            let widthConstraint = primaryPane.widthAnchor.constraint(equalToConstant: primaryWidth)
            primarySizeConstraint = widthConstraint

            dynamicLayoutConstraints = [
                primaryPane.topAnchor.constraint(equalTo: splitContainerView.topAnchor),
                primaryPane.leadingAnchor.constraint(equalTo: splitContainerView.leadingAnchor),
                primaryPane.bottomAnchor.constraint(equalTo: splitContainerView.bottomAnchor),
                widthConstraint,

                dividerHandleView.topAnchor.constraint(equalTo: splitContainerView.topAnchor),
                dividerHandleView.leadingAnchor.constraint(equalTo: primaryPane.trailingAnchor),
                dividerHandleView.bottomAnchor.constraint(equalTo: splitContainerView.bottomAnchor),
                dividerHandleView.widthAnchor.constraint(equalToConstant: dividerThickness),

                dividerPillView.centerXAnchor.constraint(equalTo: dividerHandleView.centerXAnchor),
                dividerPillView.centerYAnchor.constraint(equalTo: dividerHandleView.centerYAnchor),
                dividerPillView.widthAnchor.constraint(equalToConstant: 4),
                dividerPillView.heightAnchor.constraint(equalToConstant: 36),

                dividerLine1.topAnchor.constraint(equalTo: dividerHandleView.topAnchor),
                dividerLine1.bottomAnchor.constraint(equalTo: dividerHandleView.bottomAnchor),
                dividerLine1.leadingAnchor.constraint(equalTo: dividerHandleView.leadingAnchor),
                dividerLine1.widthAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

                dividerLine2.topAnchor.constraint(equalTo: dividerHandleView.topAnchor),
                dividerLine2.bottomAnchor.constraint(equalTo: dividerHandleView.bottomAnchor),
                dividerLine2.trailingAnchor.constraint(equalTo: dividerHandleView.trailingAnchor),
                dividerLine2.widthAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

                secondaryPane.topAnchor.constraint(equalTo: splitContainerView.topAnchor),
                secondaryPane.leadingAnchor.constraint(equalTo: dividerHandleView.trailingAnchor),
                secondaryPane.trailingAnchor.constraint(equalTo: splitContainerView.trailingAnchor),
                secondaryPane.bottomAnchor.constraint(equalTo: splitContainerView.bottomAnchor),
            ]
        } else {
            // 竖屏：上下分屏
            let availableHeight = max(100, splitContainerView.bounds.height - dividerThickness)
            let primaryHeight = availableHeight * CGFloat(state.splitRatio)
            let heightConstraint = primaryPane.heightAnchor.constraint(equalToConstant: primaryHeight)
            primarySizeConstraint = heightConstraint

            dynamicLayoutConstraints = [
                primaryPane.topAnchor.constraint(equalTo: splitContainerView.topAnchor),
                primaryPane.leadingAnchor.constraint(equalTo: splitContainerView.leadingAnchor),
                primaryPane.trailingAnchor.constraint(equalTo: splitContainerView.trailingAnchor),
                heightConstraint,

                dividerHandleView.topAnchor.constraint(equalTo: primaryPane.bottomAnchor),
                dividerHandleView.leadingAnchor.constraint(equalTo: splitContainerView.leadingAnchor),
                dividerHandleView.trailingAnchor.constraint(equalTo: splitContainerView.trailingAnchor),
                dividerHandleView.heightAnchor.constraint(equalToConstant: dividerThickness),

                dividerPillView.centerXAnchor.constraint(equalTo: dividerHandleView.centerXAnchor),
                dividerPillView.centerYAnchor.constraint(equalTo: dividerHandleView.centerYAnchor),
                dividerPillView.widthAnchor.constraint(equalToConstant: 38),
                dividerPillView.heightAnchor.constraint(equalToConstant: 4),

                dividerLine1.topAnchor.constraint(equalTo: dividerHandleView.topAnchor),
                dividerLine1.leadingAnchor.constraint(equalTo: dividerHandleView.leadingAnchor),
                dividerLine1.trailingAnchor.constraint(equalTo: dividerHandleView.trailingAnchor),
                dividerLine1.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

                dividerLine2.bottomAnchor.constraint(equalTo: dividerHandleView.bottomAnchor),
                dividerLine2.leadingAnchor.constraint(equalTo: dividerHandleView.leadingAnchor),
                dividerLine2.trailingAnchor.constraint(equalTo: dividerHandleView.trailingAnchor),
                dividerLine2.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

                secondaryPane.topAnchor.constraint(equalTo: dividerHandleView.bottomAnchor),
                secondaryPane.leadingAnchor.constraint(equalTo: splitContainerView.leadingAnchor),
                secondaryPane.trailingAnchor.constraint(equalTo: splitContainerView.trailingAnchor),
                secondaryPane.bottomAnchor.constraint(equalTo: splitContainerView.bottomAnchor),
            ]
        }

        NSLayoutConstraint.activate(dynamicLayoutConstraints)
    }

    private func updatePrimarySizeConstant() {
        guard maximizedSlot == nil, let primarySizeConstraint else { return }
        let total = isLandscapeLayout
            ? max(100, splitContainerView.bounds.width - dividerThickness)
            : max(100, splitContainerView.bounds.height - dividerThickness)
        primarySizeConstraint.constant = total * CGFloat(state.splitRatio)
    }

    // MARK: - 交互事件

    @objc private func handleDividerPan(_ gesture: UIPanGestureRecognizer) {
        let total = isLandscapeLayout
            ? max(100, splitContainerView.bounds.width - dividerThickness)
            : max(100, splitContainerView.bounds.height - dividerThickness)

        switch gesture.state {
        case .began:
            dragStartRatio = state.splitRatio
        case .changed:
            let translation = gesture.translation(in: splitContainerView)
            let delta = isLandscapeLayout ? translation.x : translation.y
            var nextRatio = dragStartRatio + Double(delta / total)
            nextRatio = min(max(nextRatio, SplitScreenState.minRatio), SplitScreenState.maxRatio)
            if abs(nextRatio - 0.5) < 0.025 {
                nextRatio = 0.5
            }
            state.splitRatio = nextRatio
            updatePrimarySizeConstant()
        case .ended, .cancelled:
            persistCurrentWorkspace()
        default:
            break
        }
    }

    @objc private func swapPanesTapped() {
        (state.primarySource, state.secondarySource) = (state.secondarySource, state.primarySource)
        (primaryPane, secondaryPane) = (secondaryPane, primaryPane)
        if let slot = maximizedSlot {
            maximizedSlot = (slot == .primary) ? .secondary : .primary
        }
        persistCurrentWorkspace()
        UIView.animate(withDuration: 0.22) {
            self.rebuildSplitLayout()
            self.view.layoutIfNeeded()
        }
    }

    @objc private func toggleOrientationTapped() {
        if isLandscapeLayout {
            didRequestLandscapeByButton = false
            requestInterfaceOrientation(.portrait)
        } else {
            didRequestLandscapeByButton = true
            requestInterfaceOrientation(.landscapeRight)
        }
    }

    private func requestInterfaceOrientation(_ orientation: UIInterfaceOrientation) {
        if #available(iOS 16.0, *) {
            setNeedsUpdateOfSupportedInterfaceOrientations()
            navigationController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            tabBarController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            guard let windowScene = view.window?.windowScene else { return }
            let mask: UIInterfaceOrientationMask = (orientation == .portrait) ? .portrait : .landscapeRight
            windowScene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
        } else {
            UIDevice.current.setValue(orientation.rawValue, forKey: "orientation")
            UIViewController.attemptRotationToDeviceOrientation()
        }
    }

    @objc private func resetRatioTapped() {
        maximizedSlot = nil
        state.splitRatio = 0.5
        persistCurrentWorkspace()
        UIView.animate(withDuration: 0.22) {
            self.rebuildSplitLayout()
            self.view.layoutIfNeeded()
        }
    }

    private func toggleMaximize(for slot: PaneSlot) {
        maximizedSlot = (maximizedSlot == slot) ? nil : slot
        UIView.animate(withDuration: 0.22) {
            self.rebuildSplitLayout()
            self.view.layoutIfNeeded()
        }
    }

    private func presentSourcePicker(for slot: PaneSlot) {
        let title: String
        let current: SplitPaneSource
        switch slot {
        case .primary:
            title = isLandscapeLayout ? "切换左侧窗口" : "切换上方窗口"
            current = state.primarySource
        case .secondary:
            title = isLandscapeLayout ? "切换右侧窗口" : "切换下方窗口"
            current = state.secondarySource
        }

        let picker = SplitScreenSourcePickerViewController(title: title, currentSource: current)
        picker.onSelectSource = { [weak self] source in
            guard let self else { return }
            switch slot {
            case .primary:
                self.state.primarySource = source
                self.primaryPane.configure(source: source)
            case .secondary:
                self.state.secondarySource = source
                self.secondaryPane.configure(source: source)
            }
            self.persistCurrentWorkspace()
        }

        let nav = UINavigationController(rootViewController: picker)
        if #available(iOS 15.0, *), let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }
}

// MARK: - 单个分屏子窗口视图（迷你顶栏 + WKWebView / 今日待办面板）

private final class SplitPaneView: UIView, WKNavigationDelegate {
    weak var hostViewController: UIViewController?
    var onSwitchSource: (() -> Void)?
    var onToggleMaximize: (() -> Void)?

    private var currentSource: SplitPaneSource = .todayTodo
    private var progressObservation: NSKeyValueObservation?

    private let headerBar = UIView()
    private let badgeLabel = UILabel()
    private let titleLabel = UILabel()
    private let backButton = UIButton(type: .system)
    private let reloadButton = UIButton(type: .system)
    private let switchButton = UIButton(type: .system)
    private let maximizeButton = UIButton(type: .system)
    private let headerSeparator = UIView()

    private let progressView = UIProgressView(progressViewStyle: .bar)
    private let contentContainer = UIView()
    private let errorOverlayView = UIView()
    private let errorMessageLabel = UILabel()
    private var webView: WKWebView?
    private var todoPanelView: SplitTodayTodoPanelView?
    private var embeddedStockVC: MarketStockDetailViewController?
    private var embeddedStockId: String?
    private var lastRequestedURLString: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        progressObservation?.invalidate()
    }

    private func setupUI() {
        backgroundColor = SettingsStyle.pageBackgroundColor

        headerBar.backgroundColor = SettingsStyle.cardBackgroundColor
        headerBar.translatesAutoresizingMaskIntoConstraints = false

        badgeLabel.font = .systemFont(ofSize: 10, weight: .semibold)
        badgeLabel.textColor = AppTheme.primaryColor
        badgeLabel.backgroundColor = TodoSemanticColors.primarySoftBackground
        badgeLabel.layer.cornerRadius = 5
        badgeLabel.clipsToBounds = true
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .systemFont(ofSize: 12, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let miniConfig = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        backButton.setImage(UIImage(systemName: "chevron.left", withConfiguration: miniConfig), for: .normal)
        backButton.tintColor = .secondaryLabel
        backButton.addTarget(self, action: #selector(goBackTapped), for: .touchUpInside)
        backButton.translatesAutoresizingMaskIntoConstraints = false

        reloadButton.setImage(UIImage(systemName: "arrow.clockwise", withConfiguration: miniConfig), for: .normal)
        reloadButton.tintColor = .secondaryLabel
        reloadButton.addTarget(self, action: #selector(reloadTapped), for: .touchUpInside)
        reloadButton.translatesAutoresizingMaskIntoConstraints = false

        switchButton.setTitle("切换", for: .normal)
        switchButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        switchButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .medium)
        switchButton.backgroundColor = TodoSemanticColors.primarySoftBackground
        switchButton.layer.cornerRadius = 6
        switchButton.applyContentInsets(UIEdgeInsets(top: 3, left: 7, bottom: 3, right: 7))
        switchButton.addTarget(self, action: #selector(switchTapped), for: .touchUpInside)
        switchButton.translatesAutoresizingMaskIntoConstraints = false

        maximizeButton.setImage(
            UIImage(systemName: "arrow.up.left.and.arrow.down.right", withConfiguration: miniConfig),
            for: .normal
        )
        maximizeButton.tintColor = .secondaryLabel
        maximizeButton.addTarget(self, action: #selector(maximizeTapped), for: .touchUpInside)
        maximizeButton.translatesAutoresizingMaskIntoConstraints = false

        headerSeparator.backgroundColor = SettingsStyle.separatorColor
        headerSeparator.translatesAutoresizingMaskIntoConstraints = false

        let actionsStack = UIStackView(arrangedSubviews: [backButton, reloadButton, switchButton, maximizeButton])
        actionsStack.axis = .horizontal
        actionsStack.alignment = .center
        actionsStack.spacing = 6
        actionsStack.translatesAutoresizingMaskIntoConstraints = false

        headerBar.addSubview(badgeLabel)
        headerBar.addSubview(titleLabel)
        headerBar.addSubview(actionsStack)
        headerBar.addSubview(headerSeparator)

        progressView.progressTintColor = AppTheme.primaryColor
        progressView.trackTintColor = .clear
        progressView.isHidden = true
        progressView.translatesAutoresizingMaskIntoConstraints = false

        contentContainer.backgroundColor = SettingsStyle.pageBackgroundColor
        contentContainer.translatesAutoresizingMaskIntoConstraints = false

        setupErrorOverlayView()

        addSubview(headerBar)
        addSubview(contentContainer)
        addSubview(errorOverlayView)
        addSubview(progressView)

        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: topAnchor),
            headerBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 36),

            badgeLabel.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 10),
            badgeLabel.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            badgeLabel.heightAnchor.constraint(equalToConstant: 18),

            titleLabel.leadingAnchor.constraint(equalTo: badgeLabel.trailingAnchor, constant: 6),
            titleLabel.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: actionsStack.leadingAnchor, constant: -8),

            actionsStack.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -10),
            actionsStack.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            backButton.widthAnchor.constraint(equalToConstant: 24),
            backButton.heightAnchor.constraint(equalToConstant: 24),
            reloadButton.widthAnchor.constraint(equalToConstant: 24),
            reloadButton.heightAnchor.constraint(equalToConstant: 24),
            maximizeButton.widthAnchor.constraint(equalToConstant: 24),
            maximizeButton.heightAnchor.constraint(equalToConstant: 24),

            headerSeparator.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            headerSeparator.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            headerSeparator.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),
            headerSeparator.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

            progressView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            progressView.leadingAnchor.constraint(equalTo: leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: trailingAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2),

            contentContainer.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            contentContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            errorOverlayView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            errorOverlayView.leadingAnchor.constraint(equalTo: leadingAnchor),
            errorOverlayView.trailingAnchor.constraint(equalTo: trailingAnchor),
            errorOverlayView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        badgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        switchButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        switchButton.setContentHuggingPriority(.required, for: .horizontal)
        actionsStack.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    func configure(source: SplitPaneSource) {
        currentSource = source
        badgeLabel.text = " \(source.badgeText) "
        titleLabel.text = source.displayTitle

        switch source {
        case .todayTodo:
            backButton.isHidden = true
            reloadButton.isHidden = true
            progressView.isHidden = true
            detachStockDetailVC()
            showTodoPanel()
        case let .stock(quoteId, code, name):
            backButton.isHidden = true
            reloadButton.isHidden = false
            progressView.isHidden = true
            showStockDetail(quoteId: quoteId, code: code, name: name)
        case let .web(_, urlString), let .aiModel(_, urlString):
            backButton.isHidden = false
            reloadButton.isHidden = false
            detachStockDetailVC()
            showWebView(urlString: urlString)
        }
    }

    func setMaximized(_ maximized: Bool) {
        let miniConfig = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        let name = maximized ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"
        maximizeButton.setImage(UIImage(systemName: name, withConfiguration: miniConfig), for: .normal)
    }

    func refreshTodoIfNeeded() {
        todoPanelView?.reloadTodos()
    }

    private func setupErrorOverlayView() {
        errorOverlayView.backgroundColor = SettingsStyle.pageBackgroundColor
        errorOverlayView.isHidden = true
        errorOverlayView.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(
            image: UIImage(
                systemName: "wifi.exclamationmark",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 26, weight: .light)
            )
        )
        icon.tintColor = .tertiaryLabel
        icon.translatesAutoresizingMaskIntoConstraints = false

        errorMessageLabel.text = "网页加载失败"
        errorMessageLabel.font = .systemFont(ofSize: 13)
        errorMessageLabel.textColor = .secondaryLabel
        errorMessageLabel.textAlignment = .center
        errorMessageLabel.numberOfLines = 2
        errorMessageLabel.translatesAutoresizingMaskIntoConstraints = false

        let retryBtn = UIButton(type: .system)
        retryBtn.setTitle("重新加载", for: .normal)
        retryBtn.setTitleColor(.white, for: .normal)
        retryBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        retryBtn.backgroundColor = AppTheme.primaryColor
        retryBtn.layer.cornerRadius = 8
        retryBtn.applyContentInsets(UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16))
        retryBtn.addTarget(self, action: #selector(reloadTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [icon, errorMessageLabel, retryBtn])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        errorOverlayView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: errorOverlayView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: errorOverlayView.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: errorOverlayView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: errorOverlayView.trailingAnchor, constant: -20),
        ])
    }

    private func showError(message: String) {
        errorMessageLabel.text = message
        errorOverlayView.isHidden = false
        progressView.isHidden = true
    }

    private func hideError() {
        errorOverlayView.isHidden = true
    }

    private func normalizedURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let withScheme: String
        if trimmed.range(of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#, options: .regularExpression) != nil {
            withScheme = trimmed
        } else {
            withScheme = "https://\(trimmed)"
        }

        if let url = URL(string: withScheme), let host = url.host, !host.isEmpty {
            return url
        }
        if let encoded = withScheme.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed),
           let url = URL(string: encoded),
           let host = url.host,
           !host.isEmpty
        {
            return url
        }
        return nil
    }

    private func showTodoPanel() {
        hideError()
        webView?.isHidden = true
        if todoPanelView == nil {
            let panel = SplitTodayTodoPanelView()
            panel.translatesAutoresizingMaskIntoConstraints = false
            contentContainer.addSubview(panel)
            NSLayoutConstraint.activate([
                panel.topAnchor.constraint(equalTo: contentContainer.topAnchor),
                panel.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
                panel.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
                panel.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
            ])
            todoPanelView = panel
        }
        todoPanelView?.isHidden = false
        todoPanelView?.reloadTodos()
    }

    private func showWebView(urlString: String) {
        todoPanelView?.isHidden = true

        if webView == nil {
            let config = WKWebViewConfiguration()
            config.allowsInlineMediaPlayback = true
            let wv = WKWebView(frame: .zero, configuration: config)
            wv.navigationDelegate = self
            wv.allowsBackForwardNavigationGestures = true
            wv.backgroundColor = SettingsStyle.pageBackgroundColor
            wv.translatesAutoresizingMaskIntoConstraints = false
            contentContainer.addSubview(wv)
            NSLayoutConstraint.activate([
                wv.topAnchor.constraint(equalTo: contentContainer.topAnchor),
                wv.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
                wv.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
                wv.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
            ])
            progressObservation = wv.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                DispatchQueue.main.async {
                    guard let self else { return }
                    let progress = Float(view.estimatedProgress)
                    self.progressView.isHidden = progress >= 1.0
                    self.progressView.setProgress(progress, animated: true)
                }
            }
            webView = wv
        }

        webView?.isHidden = false
        guard let url = normalizedURL(from: urlString) else {
            showError(message: "网址格式无效：\(urlString)")
            return
        }

        hideError()
        if lastRequestedURLString != url.absoluteString {
            lastRequestedURLString = url.absoluteString
            webView?.load(URLRequest(url: url))
        }
        updateNavButtons()
    }

    private func updateNavButtons() {
        let canBack = webView?.canGoBack ?? false
        backButton.isEnabled = canBack
        backButton.alpha = canBack ? 1.0 : 0.35
    }

    @objc private func goBackTapped() {
        webView?.goBack()
    }

    private func detachStockDetailVC() {
        guard let vc = embeddedStockVC else { return }
        vc.willMove(toParent: nil)
        vc.view.removeFromSuperview()
        vc.removeFromParent()
        embeddedStockVC = nil
        embeddedStockId = nil
    }

    private func resolveStockQuote(quoteId: String, code: String, name: String) -> MarketQuote {
        if let found = MarketStore.shared.watchlist.first(where: { $0.id == quoteId || (!code.isEmpty && $0.code.caseInsensitiveCompare(code) == .orderedSame) }) {
            return found
        }
        let catalogs = MarketService.shared.allIndicesCatalog + MarketService.shared.hotStocksCatalog + MarketService.shared.hotCommoditiesCatalog
        if let found = catalogs.first(where: { $0.id == quoteId || (!code.isEmpty && $0.code.caseInsensitiveCompare(code) == .orderedSame) }) {
            return found
        }
        let region: MarketRegion
        if quoteId.hasPrefix("sh") {
            region = .cnSH
        } else if quoteId.hasPrefix("sz") || quoteId.hasPrefix("bj") {
            region = .cnSZ
        } else if quoteId.hasPrefix("hk") {
            region = .hk
        } else if quoteId.hasPrefix("us") {
            region = .us
        } else {
            region = .commodity
        }
        return MarketQuote(
            id: quoteId,
            code: code,
            name: name,
            shortName: String(name.prefix(4)),
            kind: .stock,
            region: region,
            price: 0,
            prevClose: 0,
            open: 0,
            high: 0,
            low: 0,
            change: 0,
            changePercent: 0,
            volumeText: "--",
            turnoverRateText: "--",
            peText: "--",
            marketCapText: "--"
        )
    }

    private func showStockDetail(quoteId: String, code: String, name: String) {
        hideError()
        webView?.isHidden = true
        todoPanelView?.isHidden = true

        if embeddedStockId == quoteId, let vc = embeddedStockVC {
            vc.view.isHidden = false
            vc.reloadFromSplitPane()
            return
        }

        detachStockDetailVC()
        let quote = resolveStockQuote(quoteId: quoteId, code: code, name: name)
        let stockVC = MarketStockDetailViewController(quote: quote)
        if let host = hostViewController {
            host.addChild(stockVC)
        }
        stockVC.view.translatesAutoresizingMaskIntoConstraints = false
        contentContainer.addSubview(stockVC.view)
        NSLayoutConstraint.activate([
            stockVC.view.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            stockVC.view.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            stockVC.view.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            stockVC.view.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
        ])
        if let host = hostViewController {
            stockVC.didMove(toParent: host)
        }
        embeddedStockVC = stockVC
        embeddedStockId = quoteId
    }

    @objc private func reloadTapped() {
        if case .stock = currentSource {
            embeddedStockVC?.reloadFromSplitPane()
            return
        }
        hideError()
        if webView?.url != nil {
            webView?.reload()
        } else if let urlString = currentSource.urlString, let url = normalizedURL(from: urlString) {
            lastRequestedURLString = url.absoluteString
            webView?.load(URLRequest(url: url))
        }
    }

    @objc private func switchTapped() {
        onSwitchSource?()
    }

    @objc private func maximizeTapped() {
        onToggleMaximize?()
    }

    // MARK: - WKNavigationDelegate

    func webView(_: WKWebView, didStartProvisionalNavigation _: WKNavigation!) {
        hideError()
    }

    func webView(_ webView: WKWebView, didFinish _: WKNavigation!) {
        hideError()
        updateNavButtons()
        if let pageTitle = webView.title, !pageTitle.isEmpty, case .web = currentSource {
            titleLabel.text = pageTitle
        }
    }

    func webView(
        _: WKWebView,
        didFailProvisionalNavigation _: WKNavigation!,
        withError error: Error
    ) {
        let nsError = error as NSError
        if nsError.code == NSURLErrorCancelled || (nsError.domain == "WebKitErrorDomain" && nsError.code == 102) {
            return
        }
        showError(message: "页面无法打开，请检查网址或网络后重试")
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if let url = navigationAction.request.url,
           let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "blob", "data"].contains(scheme)
        {
            decisionHandler(.cancel)
            return
        }

        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

// MARK: - 分屏内嵌「今日待办」轻量面板

private final class SplitTodayTodoPanelView: UIView, UITextFieldDelegate {
    private var items: [HomeTodoItem] = []

    private let scrollView = UIScrollView()
    private let listStackView = UIStackView()
    private let inputBar = UIView()
    private let inputField = UITextField()
    private let addButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleTodoDataChanged),
            name: HomeTodoDataStore.didChangeNotification,
            object: nil
        )
        reloadTodos()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupUI() {
        backgroundColor = SettingsStyle.pageBackgroundColor

        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        listStackView.axis = .vertical
        listStackView.spacing = 6
        listStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(listStackView)

        inputBar.backgroundColor = SettingsStyle.cardBackgroundColor
        inputBar.translatesAutoresizingMaskIntoConstraints = false

        let topSep = UIView()
        topSep.backgroundColor = SettingsStyle.separatorColor
        topSep.translatesAutoresizingMaskIntoConstraints = false

        let fieldBg = UIView()
        fieldBg.backgroundColor = .tertiarySystemGroupedBackground
        fieldBg.layer.cornerRadius = 8
        fieldBg.translatesAutoresizingMaskIntoConstraints = false

        inputField.placeholder = "边看边记一条今日待办..."
        inputField.font = .systemFont(ofSize: 13)
        inputField.textColor = .label
        inputField.returnKeyType = .done
        inputField.delegate = self
        inputField.translatesAutoresizingMaskIntoConstraints = false
        fieldBg.addSubview(inputField)

        addButton.setTitle("添加", for: .normal)
        addButton.setTitleColor(.white, for: .normal)
        addButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        addButton.backgroundColor = AppTheme.primaryColor
        addButton.layer.cornerRadius = 8
        addButton.applyContentInsets(UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
        addButton.addTarget(self, action: #selector(addTapped), for: .touchUpInside)
        addButton.translatesAutoresizingMaskIntoConstraints = false

        inputBar.addSubview(topSep)
        inputBar.addSubview(fieldBg)
        inputBar.addSubview(addButton)

        addSubview(scrollView)
        addSubview(inputBar)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: inputBar.topAnchor),

            listStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 10),
            listStackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            listStackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
            listStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -10),

            inputBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            inputBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            inputBar.bottomAnchor.constraint(equalTo: bottomAnchor),
            inputBar.heightAnchor.constraint(equalToConstant: 48),

            topSep.topAnchor.constraint(equalTo: inputBar.topAnchor),
            topSep.leadingAnchor.constraint(equalTo: inputBar.leadingAnchor),
            topSep.trailingAnchor.constraint(equalTo: inputBar.trailingAnchor),
            topSep.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

            fieldBg.leadingAnchor.constraint(equalTo: inputBar.leadingAnchor, constant: 12),
            fieldBg.centerYAnchor.constraint(equalTo: inputBar.centerYAnchor),
            fieldBg.heightAnchor.constraint(equalToConstant: 34),

            inputField.leadingAnchor.constraint(equalTo: fieldBg.leadingAnchor, constant: 10),
            inputField.trailingAnchor.constraint(equalTo: fieldBg.trailingAnchor, constant: -10),
            inputField.topAnchor.constraint(equalTo: fieldBg.topAnchor),
            inputField.bottomAnchor.constraint(equalTo: fieldBg.bottomAnchor),

            addButton.leadingAnchor.constraint(equalTo: fieldBg.trailingAnchor, constant: 8),
            addButton.trailingAnchor.constraint(equalTo: inputBar.trailingAnchor, constant: -12),
            addButton.centerYAnchor.constraint(equalTo: inputBar.centerYAnchor),
            addButton.heightAnchor.constraint(equalToConstant: 34),
        ])
    }

    @objc private func handleTodoDataChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.reloadTodos()
        }
    }

    func reloadTodos() {
        let today = Date()
        items = HomeTodoDataStore.shared.loadTodayItems(on: today)

        for view in listStackView.arrangedSubviews {
            listStackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if items.isEmpty {
            let emptyLabel = UILabel()
            emptyLabel.text = "今天还没有待办，在下方随手记一条吧"
            emptyLabel.font = .systemFont(ofSize: 13)
            emptyLabel.textColor = .tertiaryLabel
            emptyLabel.textAlignment = .center
            emptyLabel.heightAnchor.constraint(equalToConstant: 60).isActive = true
            listStackView.addArrangedSubview(emptyLabel)
            return
        }

        for (index, item) in items.enumerated() {
            let card = makeRow(item: item, index: index, today: today)
            listStackView.addArrangedSubview(card)
        }
    }

    private func makeRow(item: HomeTodoItem, index: Int, today: Date) -> UIView {
        let isCompleted = item.isCompleted(on: today)
        let card = UIView()
        card.backgroundColor = SettingsStyle.cardBackgroundColor
        card.layer.cornerRadius = 10
        card.translatesAutoresizingMaskIntoConstraints = false

        let toggleBtn = UIButton(type: .system)
        toggleBtn.tag = index
        toggleBtn.setImage(UIImage(systemName: isCompleted ? "checkmark.circle.fill" : "circle"), for: .normal)
        toggleBtn.tintColor = isCompleted ? AppTheme.primaryColor : .tertiaryLabel
        toggleBtn.addTarget(self, action: #selector(toggleTapped(_:)), for: .touchUpInside)
        toggleBtn.translatesAutoresizingMaskIntoConstraints = false

        let titleBtn = UIButton(type: .custom)
        titleBtn.tag = index
        titleBtn.contentHorizontalAlignment = .left
        titleBtn.titleLabel?.numberOfLines = 0
        titleBtn.addTarget(self, action: #selector(toggleTapped(_:)), for: .touchUpInside)
        titleBtn.translatesAutoresizingMaskIntoConstraints = false

        let attrs: [NSAttributedString.Key: Any] = isCompleted
            ? [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.secondaryLabel,
                .strikethroughStyle: NSUnderlineStyle.single.rawValue,
            ]
            : [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.label,
            ]
        titleBtn.setAttributedTitle(NSAttributedString(string: item.title, attributes: attrs), for: .normal)

        card.addSubview(toggleBtn)
        card.addSubview(titleBtn)

        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
            toggleBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            toggleBtn.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            toggleBtn.widthAnchor.constraint(equalToConstant: 24),
            toggleBtn.heightAnchor.constraint(equalToConstant: 24),

            titleBtn.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            titleBtn.leadingAnchor.constraint(equalTo: toggleBtn.trailingAnchor, constant: 8),
            titleBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            titleBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
        ])

        return card
    }

    @objc private func toggleTapped(_ sender: UIButton) {
        guard items.indices.contains(sender.tag) else { return }
        HomeTodoDataStore.shared.toggleItem(id: items[sender.tag].id, on: Date())
        reloadTodos()
    }

    @objc private func addTapped() {
        guard let text = inputField.text,
              HomeTodoDataStore.shared.addItem(title: text) != nil
        else {
            return
        }
        inputField.text = ""
        reloadTodos()
    }

    func textFieldShouldReturn(_: UITextField) -> Bool {
        addTapped()
        return true
    }
}
