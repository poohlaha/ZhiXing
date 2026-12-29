//
//  TodoNotificationManager.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import Foundation
import UIKit
import UserNotifications

/// 待办本地通知提醒管理器
/// - 具体时间待办：按设定的 HH:mm 准点提醒
/// - 全天待办：默认当天早上 09:00 提醒
/// - 重复待办（每天/工作日/周末/节假日/自定义星期）：按未来命中日期滚动排程，勾选当天完成后自动跳过当天提醒
final class TodoNotificationManager: NSObject {
    static let shared = TodoNotificationManager()

    /// 全天待办默认提醒时间（09:00）
    static let defaultAllDayHour = 9
    static let defaultAllDayMinute = 0

    private let todoReminderEnabledKey = "appTodoNotificationGlobalEnabled"
    private let allDayHourKey = "appTodoAllDayReminderHour"
    private let allDayMinuteKey = "appTodoAllDayReminderMinute"

    private let identifierPrefix = "zhixing.todo."
    private let maxScheduledNotifications = 56
    private let maxOccurrencesPerRepeatingItem = 7

    /// 全局「待办事项通知」总开关（默认开启）
    var isTodoReminderEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: todoReminderEnabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: todoReminderEnabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: todoReminderEnabledKey)
            if newValue {
                syncNotifications(for: HomeTodoDataStore.shared.loadItems(), requestPermissionIfNeeded: true)
            } else {
                removeAllTodoNotifications()
            }
        }
    }

    /// 全天待办提醒小时（0-23，默认 9）
    var allDayReminderHour: Int {
        get {
            guard UserDefaults.standard.object(forKey: allDayHourKey) != nil else {
                return Self.defaultAllDayHour
            }
            return min(max(UserDefaults.standard.integer(forKey: allDayHourKey), 0), 23)
        }
        set {
            UserDefaults.standard.set(min(max(newValue, 0), 23), forKey: allDayHourKey)
        }
    }

    /// 全天待办提醒分钟（0-59，默认 0）
    var allDayReminderMinute: Int {
        get {
            guard UserDefaults.standard.object(forKey: allDayMinuteKey) != nil else {
                return Self.defaultAllDayMinute
            }
            return min(max(UserDefaults.standard.integer(forKey: allDayMinuteKey), 0), 59)
        }
        set {
            UserDefaults.standard.set(min(max(newValue, 0), 59), forKey: allDayMinuteKey)
        }
    }

    /// 更新全天待办默认提醒时间并重新排程
    func updateAllDayReminderTime(hour: Int, minute: Int) {
        allDayReminderHour = hour
        allDayReminderMinute = minute
        if isTodoReminderEnabled {
            syncNotifications(for: HomeTodoDataStore.shared.loadItems(), requestPermissionIfNeeded: false)
        }
    }

    /// 全天提醒时间格式化文本（如 09:00）
    var allDayReminderTimeText: String {
        String(format: "%02d:%02d", allDayReminderHour, allDayReminderMinute)
    }

    override private init() {
        super.init()
    }

    /// 在应用启动时注册前台通知代理并刷新排程与已送达消息
    func configureOnLaunch() {
        UNUserNotificationCenter.current().delegate = self
        syncDeliveredNotifications()
        syncNotifications(for: HomeTodoDataStore.shared.loadItems(), requestPermissionIfNeeded: false)
    }

    /// 同步系统通知栏中已送达但尚未入库的待办通知到站内消息中心
    func syncDeliveredNotifications() {
        UNUserNotificationCenter.current().getDeliveredNotifications { [weak self] notifications in
            guard let self else { return }
            for notification in notifications {
                self.recordNotificationAsMessage(notification)
            }
        }
    }

    /// 检查当前系统通知授权状态
    func checkAuthorizationStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                completion(settings.authorizationStatus)
            }
        }
    }

    /// 按需申请系统通知权限
    func requestAuthorizationIfNeeded(completion: ((Bool) -> Void)? = nil) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async { completion?(true) }
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    DispatchQueue.main.async { completion?(granted) }
                }
            case .denied:
                DispatchQueue.main.async { completion?(false) }
            @unknown default:
                DispatchQueue.main.async { completion?(false) }
            }
        }
    }

    /// 根据当前全部待办同步本地通知队列
    func syncNotifications(
        for items: [HomeTodoItem],
        requestPermissionIfNeeded: Bool = true,
        now: Date = Date(),
        calendar: Calendar = .current
    ) {
        guard isTodoReminderEnabled else {
            removeAllTodoNotifications()
            return
        }

        let hasEnabledItems = items.contains { $0.reminderEnabled }
        let center = UNUserNotificationCenter.current()

        center.getNotificationSettings { [weak self] settings in
            guard let self else { return }
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                self.replacePendingTodoNotifications(for: items, now: now, calendar: calendar)
            case .notDetermined:
                guard hasEnabledItems, requestPermissionIfNeeded else { return }
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    guard granted else { return }
                    self.replacePendingTodoNotifications(for: items, now: now, calendar: calendar)
                }
            case .denied:
                self.removeAllTodoNotifications()
            @unknown default:
                break
            }
        }
    }

    /// 移除所有由本模块创建的待办通知
    func removeAllTodoNotifications() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let ids = requests.map(\.identifier).filter { $0.hasPrefix(self.identifierPrefix) }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }

    // MARK: - 内部排程计算

    private struct PendingReminder {
        let identifier: String
        let item: HomeTodoItem
        let fireDate: Date
    }

    private func replacePendingTodoNotifications(
        for items: [HomeTodoItem],
        now: Date,
        calendar: Calendar
    ) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let oldIDs = requests.map(\.identifier).filter { $0.hasPrefix(self.identifierPrefix) }
            if !oldIDs.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: oldIDs)
            }

            let reminders = self.buildUpcomingReminders(for: items, now: now, calendar: calendar)
            for reminder in reminders {
                let content = UNMutableNotificationContent()
                content.title = reminder.item.isAllDay ? "今日待办提醒" : "待办时间到了"
                content.body = reminder.item.title
                content.sound = .default
                content.userInfo = [
                    "todoId": reminder.item.id.uuidString,
                    "todoDate": reminder.fireDate.timeIntervalSince1970,
                ]

                let comps = calendar.dateComponents(
                    [.year, .month, .day, .hour, .minute],
                    from: reminder.fireDate
                )
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                let request = UNNotificationRequest(
                    identifier: reminder.identifier,
                    content: content,
                    trigger: trigger
                )
                center.add(request)
            }
        }
    }

    private func buildUpcomingReminders(
        for items: [HomeTodoItem],
        now: Date,
        calendar: Calendar
    ) -> [PendingReminder] {
        var candidates: [PendingReminder] = []

        for item in items where item.reminderEnabled {
            if item.repeatRule == .none {
                guard !item.isCompleted else { continue }
                let fireDate = fireDateFor(day: item.scheduledDate, item: item, calendar: calendar)
                guard fireDate > now else { continue }
                let id = "\(identifierPrefix)\(item.id.uuidString)"
                candidates.append(PendingReminder(identifier: id, item: item, fireDate: fireDate))
            } else {
                let startDay = max(calendar.startOfDay(for: now), calendar.startOfDay(for: item.scheduledDate))
                let maxLookaheadDays = (item.repeatRule == .legalHolidays) ? 365 : 60
                var foundCount = 0

                for offset in 0 ..< maxLookaheadDays {
                    guard foundCount < maxOccurrencesPerRepeatingItem,
                          let candidateDay = calendar.date(byAdding: .day, value: offset, to: startDay)
                    else {
                        break
                    }
                    guard item.occurs(on: candidateDay, calendar: calendar),
                          !item.isCompleted(on: candidateDay, calendar: calendar)
                    else {
                        continue
                    }

                    let fireDate = fireDateFor(day: candidateDay, item: item, calendar: calendar)
                    guard fireDate > now else { continue }

                    let dayKey = HomeTodoDataStore.dayKey(for: candidateDay, calendar: calendar)
                    let id = "\(identifierPrefix)\(item.id.uuidString).\(dayKey)"
                    candidates.append(PendingReminder(identifier: id, item: item, fireDate: fireDate))
                    foundCount += 1
                }
            }
        }

        return candidates
            .sorted { $0.fireDate < $1.fireDate }
            .prefix(maxScheduledNotifications)
            .map { $0 }
    }

    private func fireDateFor(day: Date, item: HomeTodoItem, calendar: Calendar) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day], from: day)
        if item.isAllDay {
            comps.hour = allDayReminderHour
            comps.minute = allDayReminderMinute
        } else {
            let timeComps = calendar.dateComponents([.hour, .minute], from: item.scheduledDate)
            comps.hour = timeComps.hour ?? allDayReminderHour
            comps.minute = timeComps.minute ?? allDayReminderMinute
        }
        comps.second = 0
        return calendar.date(from: comps) ?? day
    }

    private func recordNotificationAsMessage(_ notification: UNNotification) {
        let request = notification.request
        guard request.identifier.hasPrefix(identifierPrefix) else { return }

        let content = request.content
        let todoIdString = content.userInfo["todoId"] as? String
        let todoId = todoIdString.flatMap { UUID(uuidString: $0) }
        let todoDate: Date?
        if let timestamp = content.userInfo["todoDate"] as? TimeInterval {
            todoDate = Date(timeIntervalSince1970: timestamp)
        } else {
            todoDate = notification.date
        }

        AppMessageDataStore.shared.addMessage(
            sourceKey: request.identifier,
            category: .todoReminder,
            title: content.title.isEmpty ? "待办提醒" : content.title,
            body: content.body,
            createdAt: notification.date,
            relatedTodoId: todoId,
            relatedTodoDate: todoDate
        )
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension TodoNotificationManager: UNUserNotificationCenterDelegate {
    /// 应用在前台时同样展示横幅与声音提醒，并同步写入消息中心
    func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        recordNotificationAsMessage(notification)
        completionHandler([.banner, .list, .sound])
    }

    /// 用户点击系统通知进入 App 时同步写入消息中心，若为股票提醒通知则直接跳转该股票详情页
    func userNotificationCenter(
        _: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        recordNotificationAsMessage(response.notification)
        let info = response.notification.request.content.userInfo
        if let type = info["type"] as? String, type == "stock_alert",
           let stockId = info["stockId"] as? String
        {
            DispatchQueue.main.async {
                Self.openStockDetail(stockId: stockId)
            }
        }
        completionHandler()
    }

    private static func openStockDetail(stockId: String) {
        let quote: MarketQuote? =
            MarketStore.shared.watchlist.first(where: { $0.id == stockId })
                ?? MarketService.shared.allIndicesCatalog.first(where: { $0.id == stockId })
                ?? MarketService.shared.hotStocksCatalog.first(where: { $0.id == stockId })
        guard let quote,
              let scene = UIApplication.shared.connectedScenes
                  .compactMap({ $0 as? UIWindowScene })
                  .first(where: { $0.activationState == .foregroundActive })
                  ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
              ?? scene.windows.first?.rootViewController
        else { return }

        if let mainTab = root as? MainTabBarController {
            let targetTab = quote.kind == .fund ? 3 : 2
            mainTab.selectTabAndSyncBar(targetTab, popToRoot: true, animated: false)
            if let nav = mainTab.selectedViewController as? UINavigationController {
                let detailVC: UIViewController = quote.kind == .fund
                    ? MarketFundDetailViewController(quote: quote)
                    : MarketStockDetailViewController(quote: quote)
                detailVC.hidesBottomBarWhenPushed = true
                nav.pushViewController(detailVC, animated: true)
                return
            }
        }
        if let nav = findTopNavigationController(from: root) {
            let detailVC: UIViewController = quote.kind == .fund
                ? MarketFundDetailViewController(quote: quote)
                : MarketStockDetailViewController(quote: quote)
            detailVC.hidesBottomBarWhenPushed = true
            nav.pushViewController(detailVC, animated: true)
        }
    }

    private static func findTopNavigationController(from vc: UIViewController) -> UINavigationController? {
        if let presented = vc.presentedViewController,
           let nav = findTopNavigationController(from: presented)
        {
            return nav
        }
        if let tab = vc as? UITabBarController, let selected = tab.selectedViewController {
            return findTopNavigationController(from: selected)
        }
        if let nav = vc as? UINavigationController {
            return nav
        }
        for child in vc.children {
            if let nav = findTopNavigationController(from: child) {
                return nav
            }
        }
        return vc.navigationController
    }
}
