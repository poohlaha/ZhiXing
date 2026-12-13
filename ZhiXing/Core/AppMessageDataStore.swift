//
//  AppMessageDataStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import Foundation
import UserNotifications

/// 站内消息类型
enum AppMessageCategory: String, Codable {
    case todoReminder = "todoReminder"
    case system = "system"

    var displayTitle: String {
        switch self {
        case .todoReminder:
            return "待办事项"
        case .system:
            return "系统消息"
        }
    }
}

/// 站内消息条目
struct AppMessageItem: Codable, Identifiable {
    let id: UUID
    /// 外部去重键（如本地通知 identifier，防止同一条提醒重复入库）
    let sourceKey: String?
    let category: AppMessageCategory
    let title: String
    let body: String
    let createdAt: Date
    var isRead: Bool
    /// 关联待办 ID（点击消息可直达查看）
    let relatedTodoId: UUID?
    /// 关联待办日期（用于进入「我的待办」时自动定位到当天）
    let relatedTodoDate: Date?

    init(
        id: UUID = UUID(),
        sourceKey: String? = nil,
        category: AppMessageCategory = .todoReminder,
        title: String,
        body: String,
        createdAt: Date = Date(),
        isRead: Bool = false,
        relatedTodoId: UUID? = nil,
        relatedTodoDate: Date? = nil
    ) {
        self.id = id
        self.sourceKey = sourceKey
        self.category = category
        self.title = title
        self.body = body
        self.createdAt = createdAt
        self.isRead = isRead
        self.relatedTodoId = relatedTodoId
        self.relatedTodoDate = relatedTodoDate
    }
}

/// 站内消息中心本地存储（线程安全，防止已读/已删通知重复入库）
final class AppMessageDataStore {
    static let shared = AppMessageDataStore()

    static let didChangeNotification = Notification.Name("AppMessageDataStoreDidChange")

    private let storageKey = "appMessageItems"
    private let ingestedKeysStorageKey = "appMessageIngestedSourceKeys"
    private let maxStoredCount = 200
    private let maxIngestedKeysCount = 500
    private let lock = NSLock()

    private init() {}

    /// 读取全部消息（按时间倒序）
    func loadMessages() -> [AppMessageItem] {
        lock.lock()
        defer { lock.unlock() }
        return loadMessagesLocked()
    }

    /// 未读消息数
    func unreadCount() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return loadMessagesLocked().filter { !$0.isRead }.count
    }

    /// 写入一条消息（支持按 sourceKey 永久去重，已删除/清空过的不再重复入库）
    @discardableResult
    func addMessage(
        sourceKey: String? = nil,
        category: AppMessageCategory = .todoReminder,
        title: String,
        body: String,
        createdAt: Date = Date(),
        relatedTodoId: UUID? = nil,
        relatedTodoDate: Date? = nil
    ) -> AppMessageItem? {
        lock.lock()

        var items = loadMessagesLocked()
        var ingestedKeys = loadIngestedKeysLocked()

        if let sourceKey, !sourceKey.isEmpty {
            if ingestedKeys.contains(sourceKey) || items.contains(where: { $0.sourceKey == sourceKey }) {
                lock.unlock()
                return nil
            }
            ingestedKeys.append(sourceKey)
            if ingestedKeys.count > maxIngestedKeysCount {
                ingestedKeys = Array(ingestedKeys.suffix(maxIngestedKeysCount))
            }
            saveIngestedKeysLocked(ingestedKeys)
        }

        let newItem = AppMessageItem(
            sourceKey: sourceKey,
            category: category,
            title: title,
            body: body,
            createdAt: createdAt,
            isRead: false,
            relatedTodoId: relatedTodoId,
            relatedTodoDate: relatedTodoDate
        )
        items.insert(newItem, at: 0)
        if items.count > maxStoredCount {
            items = Array(items.prefix(maxStoredCount))
        }
        saveMessagesLocked(items)
        lock.unlock()

        postDidChangeNotification()
        return newItem
    }

    /// 标记单条已读
    func markAsRead(id: UUID) {
        lock.lock()
        var items = loadMessagesLocked()
        guard let index = items.firstIndex(where: { $0.id == id }) else {
            lock.unlock()
            return
        }
        let sourceKey = items[index].sourceKey
        let wasUnread = !items[index].isRead
        if wasUnread {
            items[index].isRead = true
            saveMessagesLocked(items)
        }
        lock.unlock()

        if let sourceKey, !sourceKey.isEmpty {
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [sourceKey])
        }
        if wasUnread {
            postDidChangeNotification()
        }
    }

    /// 全部标记已读
    func markAllAsRead() {
        lock.lock()
        var items = loadMessagesLocked()
        let sourceKeys = items.compactMap(\.sourceKey).filter { !$0.isEmpty }
        var changed = false
        for index in items.indices where !items[index].isRead {
            items[index].isRead = true
            changed = true
        }
        if changed {
            saveMessagesLocked(items)
        }
        lock.unlock()

        if !sourceKeys.isEmpty {
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: sourceKeys)
        }
        if changed {
            postDidChangeNotification()
        }
    }

    /// 删除单条消息
    func deleteMessage(id: UUID) {
        lock.lock()
        var items = loadMessagesLocked()
        let removedKeys = items.filter { $0.id == id }.compactMap(\.sourceKey).filter { !$0.isEmpty }
        items.removeAll { $0.id == id }
        saveMessagesLocked(items)
        lock.unlock()

        if !removedKeys.isEmpty {
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: removedKeys)
        }
        postDidChangeNotification()
    }

    /// 清空全部消息
    func clearAll() {
        lock.lock()
        let items = loadMessagesLocked()
        let removedKeys = items.compactMap(\.sourceKey).filter { !$0.isEmpty }
        if !removedKeys.isEmpty {
            var ingestedKeys = loadIngestedKeysLocked()
            for key in removedKeys where !ingestedKeys.contains(key) {
                ingestedKeys.append(key)
            }
            if ingestedKeys.count > maxIngestedKeysCount {
                ingestedKeys = Array(ingestedKeys.suffix(maxIngestedKeysCount))
            }
            saveIngestedKeysLocked(ingestedKeys)
        }
        saveMessagesLocked([])
        lock.unlock()

        if !removedKeys.isEmpty {
            UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: removedKeys)
        }
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        postDidChangeNotification()
    }

    // MARK: - 内部存储读写（调用前需持有 lock）

    private func loadMessagesLocked() -> [AppMessageItem] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let items = try? JSONDecoder().decode([AppMessageItem].self, from: data)
        else {
            return []
        }
        return items.sorted { $0.createdAt > $1.createdAt }
    }

    private func saveMessagesLocked(_ items: [AppMessageItem]) {
        guard let data = try? JSONEncoder().encode(items) else {
            return
        }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func loadIngestedKeysLocked() -> [String] {
        UserDefaults.standard.stringArray(forKey: ingestedKeysStorageKey) ?? []
    }

    private func saveIngestedKeysLocked(_ keys: [String]) {
        UserDefaults.standard.set(keys, forKey: ingestedKeysStorageKey)
    }

    private func postDidChangeNotification() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }
}
