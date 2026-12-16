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
    func scene(_ scene: UIScene, willConnectTo _: UISceneSession, options _: UIScene.ConnectionOptions) {
        // Use this method to optionally configure and attach the UIWindow `window` to the provided UIWindowScene `scene`.
        // If using a storyboard, the `window` property will automatically be initialized and attached to the scene.
        // This delegate does not imply the connecting scene or session are new (see `application:configurationForConnectingSceneSession` instead).

        // 确保当前连接的是 UIWindowScene, 如果不是窗口场景，则不继续执行
        guard let windowScene = (scene as? UIWindowScene) else { return }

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

        // 若用户正停留在「我的 -> 设置 -> 主题色」，重建后平滑保留在当前页，避免跳丢
        if let vcs = newTab.viewControllers,
           vcs.indices.contains(selectedIdx),
           let nav = vcs[selectedIdx] as? UINavigationController,
           selectedIdx == vcs.count - 1
        {
            let settingsVC = SettingsViewController()
            settingsVC.hidesBottomBarWhenPushed = true
            let themeVC = ThemeColorSettingsViewController()
            themeVC.hidesBottomBarWhenPushed = true
            nav.setViewControllers([nav.viewControllers.first, settingsVC, themeVC].compactMap { $0 }, animated: false)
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
    }

    /// 场景变为活跃状态时调用
    func sceneDidBecomeActive(_: UIScene) {}

    /// 场景即将失去活跃状态时调用
    func sceneWillResignActive(_: UIScene) {}

    /// App 即将进入前台时调用
    func sceneWillEnterForeground(_: UIScene) {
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
