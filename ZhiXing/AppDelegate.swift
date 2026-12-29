//
//  AppDelegate.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_: UIApplication, didFinishLaunchingWithOptions _: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        TodoNotificationManager.shared.configureOnLaunch()
        return true
    }

    // MARK: UISceneSession Lifecycle

    func application(_: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options _: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_: UIApplication, didDiscardSceneSessions _: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }

    func applicationWillTerminate(_: UIApplication) {
        MonitorLiveActivityManager.shared.endAllActivitiesImmediately()
    }

    /// 全局默认锁定竖屏（手机横放时仍保持竖屏显示）；仅显式开启全屏横屏的特定页面放行横屏
    func application(
        _: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        guard let top = Self.topmostViewController(from: window?.rootViewController) else {
            return .portrait
        }
        let typeName = String(describing: type(of: top))
        if typeName == "FundPerformanceLandscapeViewController"
            || typeName == "MarketFundLandscapeTableViewController"
            || typeName == "SplitScreenViewController"
        {
            return top.supportedInterfaceOrientations
        }
        return .portrait
    }

    private static func topmostViewController(from root: UIViewController?) -> UIViewController? {
        guard let root else { return nil }
        if let presented = root.presentedViewController, !presented.isBeingDismissed {
            return topmostViewController(from: presented)
        }
        if let nav = root as? UINavigationController {
            return topmostViewController(from: nav.visibleViewController ?? nav.topViewController)
        }
        if let tab = root as? UITabBarController {
            return topmostViewController(from: tab.selectedViewController)
        }
        return root
    }
}
