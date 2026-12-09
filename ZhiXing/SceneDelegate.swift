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
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        // Use this method to optionally configure and attach the UIWindow `window` to the provided UIWindowScene `scene`.
        // If using a storyboard, the `window` property will automatically be initialized and attached to the scene.
        // This delegate does not imply the connecting scene or session are new (see `application:configurationForConnectingSceneSession` instead).

        // 确保当前连接的是 UIWindowScene, 如果不是窗口场景，则不继续执行
        guard let windowScene = (scene as? UIWindowScene) else { return }

        // 创建 App 主窗口，并关联当前场景
        let window = UIWindow(windowScene: windowScene)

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

        // 创建底部四个 Tab 的主控制器
        let mainTabBarController = MainTabBarController()

        // 设置根控制器
        // App 启动后首先显示 MainTabBarController
        window.rootViewController = mainTabBarController

        // 保存窗口引用，避免窗口被释放
        self.window = window

        // 显示窗口
        window.makeKeyAndVisible()
    }

    /// 场景断开连接时调用
    /// 当前不需要额外处理，保留系统生命周期方法
    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
        // This occurs shortly after the scene enters the background, or when its session is discarded.
        // Release any resources associated with this scene that can be re-created the next time the scene connects.
        // The scene may re-connect later, as its session was not necessarily discarded (see `application:didDiscardSceneSessions` instead).
    }

    /// 场景变为活跃状态时调用
    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene has moved from an inactive state to an active state.
        // Use this method to restart any tasks that were paused (or not yet started) when the scene was inactive.
    }

    /// 场景即将失去活跃状态时调用
    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
        // This may occur due to temporary interruptions (ex. an incoming phone call).
    }

    /// App 即将进入前台时调用
    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
        // Use this method to undo the changes made on entering the background.
    }

    /// App 即将进入后台时调用
    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
        // Use this method to save data, release shared resources, and store enough scene-specific state information
        // to restore the scene back to its current state.
    }
}
