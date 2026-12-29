//
//  CommonNavigationController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import UIKit

// MARK: - 公共导航控制器

class CommonNavigationController:
    UINavigationController,
    UINavigationControllerDelegate,
    UIGestureRecognizerDelegate
{
    static let didUpdateStackNotification = Notification.Name("ZhiXing.CommonNavigation.didUpdateStack")

    override var shouldAutorotate: Bool {
        if let presented = presentedViewController, !presented.isBeingDismissed {
            return presented.shouldAutorotate
        }
        if topViewController is SplitScreenViewController {
            return topViewController?.shouldAutorotate ?? false
        }
        return false
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        if let presented = presentedViewController, !presented.isBeingDismissed {
            return presented.supportedInterfaceOrientations
        }
        if let split = topViewController as? SplitScreenViewController {
            return split.supportedInterfaceOrientations
        }
        return .portrait
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        delegate = self
        interactivePopGestureRecognizer?.delegate = self
        setupNavigationBarAppearance()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleFontSizeChanged),
            name: AppFontManager.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassOrThemeChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassOrThemeChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func pushViewController(
        _ viewController: UIViewController,
        animated: Bool
    ) {
        if animated {
            interactivePopGestureRecognizer?.isEnabled = false
        }

        super.pushViewController(viewController, animated: animated)
    }

    @objc private func handleFontSizeChanged() {
        setupNavigationBarAppearance()

        for controller in viewControllers where controller.isViewLoaded {
            AppFontManager.shared.apply(to: controller.view)
        }
    }

    @objc private func handleGlassOrThemeChanged() {
        setupNavigationBarAppearance()
        for controller in viewControllers where controller.isViewLoaded {
            AppGlassTheme.applyAutoGlassIfEligible(to: controller)
        }
    }

    // MARK: - UINavigationControllerDelegate

    func navigationController(
        _: UINavigationController,
        willShow viewController: UIViewController,
        animated _: Bool
    ) {
        // 非根页面若未手动配置返回按钮，自动统一替换为公共无文字返回图标，避免出现系统 "Back"
        if viewControllers.first !== viewController,
           !viewController.navigationItem.hidesBackButton,
           viewController.navigationItem.leftBarButtonItem == nil
        {
            viewController.navigationItem.hidesBackButton = true
            let backAction = NavigationAction(
                imageName: "chevron.backward",
                accessibilityLabel: "返回",
                action: { [weak viewController] in
                    viewController?.navigationController?.popViewController(animated: true)
                },
                pointSize: 17,
                weight: .regular,
                tintColor: .label
            )
            viewController.navigationItem.leftBarButtonItem = makeBarButton(
                action: backAction,
                horizontalAlignment: .leading
            )
        }

        AppFontManager.shared.apply(to: viewController.view)
        AppGlassTheme.applyAutoGlassIfEligible(to: viewController)
    }

    func navigationController(
        _: UINavigationController,
        didShow viewController: UIViewController,
        animated _: Bool
    ) {
        interactivePopGestureRecognizer?.isEnabled = viewControllers.count > 1
        AppFontManager.shared.apply(to: viewController.view)
        AppGlassTheme.applyAutoGlassIfEligible(to: viewController)
        NotificationCenter.default.post(name: Self.didUpdateStackNotification, object: self)
    }

    // MARK: - UIGestureRecognizerDelegate

    func gestureRecognizerShouldBegin(
        _ gestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        guard gestureRecognizer === interactivePopGestureRecognizer else {
            return true
        }

        // 根页面禁止侧滑返回，避免导航栈卡死
        guard viewControllers.count > 1 else {
            return false
        }

        // 阅读窗口恢复页统一通过右上角胶囊关闭，避免误侧滑退出
        if let webVC = topViewController as? WebViewController,
           webVC.isRestoredFromReadingWindow
        {
            return false
        }

        return true
    }

    // MARK: - 导航栏外观

    private func setupNavigationBarAppearance() {
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.label,
            .font: UIFont.systemFont(
                ofSize: AppFontManager.shared.scaledSize(17),
                weight: .semibold
            ),
        ]
        let largeTitleAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.label,
        ]

        if AppGlassTheme.isEnabled {
            let standard = UINavigationBarAppearance()
            standard.configureWithTransparentBackground()
            standard.backgroundEffect = AppGlassTheme.blurEffect(level: .elevated)
            standard.backgroundColor = UIColor { tc in
                tc.userInterfaceStyle == .dark
                    ? UIColor(red: 0.055, green: 0.075, blue: 0.13, alpha: 0.56)
                    : UIColor.white.withAlphaComponent(0.46)
            }
            standard.shadowColor = .clear
            standard.titleTextAttributes = titleAttrs
            standard.largeTitleTextAttributes = largeTitleAttrs

            let scrollEdge = UINavigationBarAppearance()
            scrollEdge.configureWithTransparentBackground()
            scrollEdge.shadowColor = .clear
            scrollEdge.titleTextAttributes = titleAttrs
            scrollEdge.largeTitleTextAttributes = largeTitleAttrs

            navigationBar.standardAppearance = standard
            navigationBar.scrollEdgeAppearance = scrollEdge
            navigationBar.compactAppearance = standard
            navigationBar.isTranslucent = true
        } else {
            let appearance = UINavigationBarAppearance()
            appearance.configureWithDefaultBackground()
            appearance.titleTextAttributes = titleAttrs
            appearance.largeTitleTextAttributes = largeTitleAttrs
            appearance.shadowColor = .clear

            navigationBar.standardAppearance = appearance
            navigationBar.scrollEdgeAppearance = appearance
            navigationBar.compactAppearance = appearance
        }

        // 导航栏默认图标颜色
        navigationBar.tintColor = .label
    }

    // MARK: - 配置导航栏

    /// 统一配置指定页面的导航栏
    func configureNavigationBar(
        for viewController: UIViewController,
        title: String? = nil,
        leftAction: NavigationAction? = nil,
        showsBackButton: Bool = true,
        rightActions: [NavigationAction] = [],
        rightCustomView: UIView? = nil,
        onBack: (() -> Void)? = nil
    ) {
        let navigationItem = viewController.navigationItem

        // 设置标题
        if let title = title {
            navigationItem.title = title
        }

        // 隐藏系统默认返回按钮，统一使用自定义按钮
        navigationItem.hidesBackButton = true

        // 左侧按钮
        if let leftAction = leftAction {
            // 使用自定义左侧按钮（左对齐，与卡片左边距对齐）
            navigationItem.leftBarButtonItem = makeBarButton(
                action: leftAction,
                horizontalAlignment: .leading
            )

        } else if showsBackButton, viewControllers.first !== viewController {
            // 非根页面且允许显示返回按钮时，显示默认返回按钮
            let backAction = NavigationAction(
                imageName: "chevron.backward",
                accessibilityLabel: "返回",
                action: {
                    if let onBack = onBack {
                        onBack()
                    } else {
                        viewController.navigationController?
                            .popViewController(animated: true)
                    }
                },
                pointSize: 17,
                weight: .regular,
                tintColor: .label
            )

            navigationItem.leftBarButtonItem = makeBarButton(
                action: backAction,
                horizontalAlignment: .leading
            )

        } else {
            // 根页面或主动隐藏返回按钮时，不显示左侧按钮
            navigationItem.leftBarButtonItem = nil
        }

        // 右侧按钮
        if let rightCustomView = rightCustomView {
            navigationItem.rightBarButtonItems = [
                UIBarButtonItem(customView: rightCustomView),
            ]
        } else {
            let rightAlignment: UIControl.ContentHorizontalAlignment =
                rightActions.count == 1 ? .trailing : .center

            navigationItem.rightBarButtonItems = rightActions.map {
                makeBarButton(
                    action: $0,
                    horizontalAlignment: rightAlignment
                )
            }
        }
    }

    // MARK: - 创建导航栏按钮

    private func makeBarButton(
        action: NavigationAction,
        horizontalAlignment: UIControl.ContentHorizontalAlignment = .center
    ) -> UIBarButtonItem {
        let isBack = action.imageName == "chevron.backward"
        let button: UIButton = isBack
            ? GlassNavBarBackButton(defaultAlignment: horizontalAlignment)
            : UIButton(type: .system)

        let configuration = UIImage.SymbolConfiguration(
            pointSize: isBack ? 15.5 : action.pointSize,
            weight: isBack ? .semibold : action.weight
        )

        let image = UIImage(
            systemName: action.imageName,
            withConfiguration: configuration
        )

        button.setImage(image, for: .normal)
        if !isBack {
            button.contentHorizontalAlignment = horizontalAlignment
        }

        button.tintColor = action.tintColor

        button.accessibilityLabel = action.accessibilityLabel

        button.frame = CGRect(
            x: 0,
            y: 0,
            width: isBack ? 34 : 36,
            height: isBack ? 34 : 36
        )

        button.addAction(
            UIAction { _ in
                action.action()
            },
            for: .touchUpInside
        )

        return UIBarButtonItem(customView: button)
    }
}

/// 支持「实体 ↔ 液态玻璃」自动切换的导航栏圆形返回按钮
private final class GlassNavBarBackButton: UIButton {
    private let defaultAlignment: UIControl.ContentHorizontalAlignment

    init(defaultAlignment: UIControl.ContentHorizontalAlignment) {
        self.defaultAlignment = defaultAlignment
        super.init(frame: CGRect(x: 0, y: 0, width: 34, height: 34))
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshGlassStyle),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        refreshGlassStyle()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshGlassStyle()
        }
    }

    @objc private func refreshGlassStyle() {
        if AppGlassTheme.isEnabled {
            contentHorizontalAlignment = .center
            layer.cornerRadius = 17
            layer.cornerCurve = .continuous
            backgroundColor = AppGlassTheme.cardTintColor(level: .elevated)
            layer.borderWidth = 1.0
            layer.borderColor = AppGlassTheme.cardBorderColor(level: .regular).resolvedColor(with: traitCollection).cgColor
        } else {
            contentHorizontalAlignment = defaultAlignment
            layer.cornerRadius = 0
            backgroundColor = .clear
            layer.borderWidth = 0
            layer.borderColor = nil
        }
    }
}
