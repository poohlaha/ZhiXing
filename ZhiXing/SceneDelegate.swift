//
//  SceneDelegate.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 管理 App 的窗口和当前场景。
/// App 启动时, 会通过 SceneDelegate 创建主窗口, 并将 MainTabBarController 设置为根控制器
class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    /// 当前 App 窗口, 所有页面最终都会显示在这个 UIWindow 上
    var window: UIWindow?

    /// 场景连接成功时调用
    /// 这里负责初始化窗口，并显示 App 的主界面
    func scene(_ scene: UIScene, willConnectTo _: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        // Use this method to optionally configure and attach the UIWindow `window` to the provided UIWindowScene `scene`.
        // If using a storyboard, the `window` property will automatically be initialized and attached to the scene.
        // This delegate does not imply the connecting scene or session are new (see `application:configurationForConnectingSceneSession` instead).

        // 确保当前连接的是 UIWindowScene, 如果不是窗口场景，则不继续执行
        guard let windowScene = (scene as? UIWindowScene) else { return }

        // 安装全局液态玻璃 UI 弹窗/页面自动适配钩子
        AppGlassTheme.installGlobalHooks()

        // 创建 App 主窗口，并关联当前场景
        let window = UIWindow(windowScene: windowScene)
        window.tintColor = AppTheme.primaryColor

        // 读取用户保存的深色模式设置
        let defaults = UserDefaults.standard

        // 获取是否跟随系统，默认关闭
        let isFollowSystem = defaults.object(forKey: "appFollowSystemDarkMode") as? Bool ?? false

        // 获取用户手动选择的深色模式，默认关闭
        let isDarkMode = defaults.object(forKey: "appDarkModeEnabled") as? Bool ?? false

        // 根据用户设置确定 App 外观
        if isFollowSystem {
            // 跟随 iPhone 系统外观
            window.overrideUserInterfaceStyle = .unspecified
        } else if isDarkMode {
            // 手动启用深色模式
            window.overrideUserInterfaceStyle = .dark
        } else {
            // 手动启用普通模式
            window.overrideUserInterfaceStyle = .light
        }

        // 根据登录状态与生物识别开关决定启动首屏
        window.rootViewController = makeInitialRootViewController()

        // 监听退出登录通知，切回手机号登录页
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUserDidLogout),
            name: AuthSessionManager.didLogoutNotification,
            object: nil
        )

        // 监听主题色变更通知，实时刷新全局窗口与全部 Tab 页面
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleThemeColorChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )

        // 保存窗口引用，避免窗口被释放
        self.window = window

        // 显示窗口
        window.makeKeyAndVisible()

        // 延迟启动灵动岛 Live Activity，避免冷启动首帧与 SpringBoard 竞争导致闪退
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            MonitorLiveActivityManager.shared.startObserving()
        }

        // 冷启动时若通过灵动岛 / 小组件深度链接进入，延迟跳转至对应标的详情页
        if let launchURL = connectionOptions.urlContexts.first?.url {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                self?.handleDeepLink(launchURL)
            }
        }
    }

    // MARK: - 根页面路由

    private func makeInitialRootViewController() -> UIViewController {
        let session = AuthSessionManager.shared

        if !session.isLoggedIn {
            return makeLoginViewController(mode: .phoneLogin)
        }

        if session.shouldRequireBiometricOnLaunch {
            return makeLoginViewController(mode: .biometricAuto)
        }

        return MainTabBarController()
    }

    private func makeLoginViewController(
        mode: LoginViewController.Mode
    ) -> LoginViewController {
        let loginVC = LoginViewController(mode: mode)

        loginVC.onLoginSuccess = { [weak self] fromPhoneLogin in
            self?.enterMainInterface(shouldPromptBiometric: fromPhoneLogin)
        }

        return loginVC
    }

    private func enterMainInterface(shouldPromptBiometric: Bool) {
        let mainTabBarController = MainTabBarController()

        switchRootViewController(to: mainTabBarController, animated: true) {
            if shouldPromptBiometric {
                mainTabBarController.promptBiometricSetupIfNeeded()
            }
        }
    }

    @objc private func handleUserDidLogout() {
        let loginVC = makeLoginViewController(mode: .phoneLogin)
        switchRootViewController(to: loginVC, animated: true)
    }

    @objc private func handleThemeColorChanged() {
        guard let window else { return }
        window.tintColor = AppTheme.primaryColor

        guard let oldTab = window.rootViewController as? MainTabBarController else { return }
        let selectedIdx = oldTab.selectedIndex
        let newTab = MainTabBarController()
        newTab.selectedIndex = selectedIdx

        // 若用户正停留在「主题配色」页，重建后平滑保留原导航栈，避免跳丢
        if let oldNav = oldTab.selectedViewController as? UINavigationController,
           oldNav.topViewController is ThemeColorSettingsViewController,
           let vcs = newTab.viewControllers,
           vcs.indices.contains(selectedIdx),
           let nav = vcs[selectedIdx] as? UINavigationController,
           selectedIdx == vcs.count - 1
        {
            let hadSettings = oldNav.viewControllers.contains { $0 is SettingsViewController }
            let themeVC = ThemeColorSettingsViewController()
            themeVC.hidesBottomBarWhenPushed = true
            if hadSettings {
                let settingsVC = SettingsViewController()
                settingsVC.hidesBottomBarWhenPushed = true
                nav.setViewControllers([nav.viewControllers.first, settingsVC, themeVC].compactMap { $0 }, animated: false)
            } else {
                nav.setViewControllers([nav.viewControllers.first, themeVC].compactMap { $0 }, animated: false)
            }
        }

        UIView.transition(
            with: window,
            duration: 0.28,
            options: [.transitionCrossDissolve, .allowAnimatedContent],
            animations: {
                window.rootViewController = newTab
            }
        )
    }

    private func switchRootViewController(
        to viewController: UIViewController,
        animated _: Bool,
        completion: (() -> Void)? = nil
    ) {
        guard let window else {
            completion?()
            return
        }

        UIView.performWithoutAnimation {
            window.rootViewController = viewController
            window.layoutIfNeeded()
        }

        completion?()
    }

    /// 场景断开连接时调用
    func sceneDidDisconnect(_: UIScene) {
        NotificationCenter.default.removeObserver(self)
        MonitorLiveActivityManager.shared.endAllActivitiesImmediately()
    }

    /// 点击灵动岛 / 锁屏 Live Activity 唤醒 App 并直达对应标的详情页（zhixing://quote/<id>）
    func scene(_: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url else { return }
        handleDeepLink(url)
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "zhixing",
              let tab = window?.rootViewController as? UITabBarController
        else { return }

        if url.host == "quote" {
            let rawId = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let quoteId = rawId.removingPercentEncoding ?? rawId
            let matched: MarketQuote? = FloatingMonitorStore.shared.loadItems().first(where: { $0.id == quoteId })?.quote
                ?? MarketStore.shared.watchlist.first(where: { $0.id == quoteId })
                ?? MarketService.shared.allIndicesCatalog.first(where: { $0.id == quoteId })
            if let quote = matched {
                let targetTab = quote.kind == .fund ? 3 : 2
                if let mainTab = tab as? MainTabBarController {
                    mainTab.selectTabAndSyncBar(targetTab, popToRoot: true, animated: false)
                } else if targetTab < (tab.viewControllers?.count ?? 0) {
                    tab.selectedIndex = targetTab
                }
                guard let nav = tab.selectedViewController as? UINavigationController else { return }
                if nav.presentedViewController != nil {
                    nav.dismiss(animated: false)
                }
                if nav.viewControllers.count > 1 {
                    nav.popToRootViewController(animated: false)
                }
                let detailVC: UIViewController = quote.kind == .fund
                    ? MarketFundDetailViewController(quote: quote)
                    : MarketStockDetailViewController(quote: quote)
                detailVC.hidesBottomBarWhenPushed = true
                nav.pushViewController(detailVC, animated: true)
                return
            }
        }

        if (tab.viewControllers?.count ?? 0) > 2 {
            tab.selectedIndex = 2
        }
    }

    private var privacyBlurView: UIView?

    private func removePrivacyBlur() {
        guard let blur = privacyBlurView else { return }
        privacyBlurView = nil
        blur.removeFromSuperview()
    }

    /// 场景变为活跃状态时调用
    func sceneDidBecomeActive(_: UIScene) {
        removePrivacyBlur()
    }

    /// 场景即将失去活跃状态时调用（仿支付宝多任务高斯模糊遮罩，不泛白）
    func sceneWillResignActive(_: UIScene) {
        guard privacyBlurView == nil, let window else { return }
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
        let snapshot = renderer.image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        let imgView = UIImageView(frame: window.bounds)
        imgView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        imgView.contentMode = .scaleAspectFill
        if let ciInput = CIImage(image: snapshot),
           let filter = CIFilter(name: "CIGaussianBlur")
        {
            filter.setValue(ciInput.clampedToExtent(), forKey: kCIInputImageKey)
            filter.setValue(18.0, forKey: kCIInputRadiusKey)
            let context = CIContext(options: [.useSoftwareRenderer: false])
            if let output = filter.outputImage,
               let cg = context.createCGImage(output, from: ciInput.extent)
            {
                imgView.image = UIImage(cgImage: cg)
            } else {
                imgView.image = snapshot
            }
        } else {
            imgView.image = snapshot
        }
        window.addSubview(imgView)
        privacyBlurView = imgView
    }

    /// App 即将进入前台时调用
    func sceneWillEnterForeground(_: UIScene) {
        removePrivacyBlur()
        guard AuthSessionManager.shared.shouldRequireBiometricAfterBackground(),
              let rootViewController = window?.rootViewController,
              !(rootViewController is LoginViewController),
              !(rootViewController.presentedViewController is LoginViewController)
        else {
            return
        }

        let lockVC = LoginViewController(mode: .biometricAuto)
        lockVC.modalPresentationStyle = .fullScreen
        lockVC.onLoginSuccess = { [weak lockVC] _ in
            lockVC?.dismiss(animated: true)
        }

        rootViewController.present(lockVC, animated: false)
    }

    /// App 即将进入后台时调用
    func sceneDidEnterBackground(_: UIScene) {
        AuthSessionManager.shared.markEnteredBackground()
    }
}
