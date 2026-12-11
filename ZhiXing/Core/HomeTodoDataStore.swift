//
//  HomeTodoDataStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import Foundation

/// 首页待办/随手记条目
struct HomeTodoItem: Codable, Identifiable {
    let id: UUID
    var title: String
    var isCompleted: Bool
    let createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}

/// 首页待办本地存储
final class HomeTodoDataStore {
    static let shared = HomeTodoDataStore()

    private let storageKey = "homeTodoItems"

    private init() {}

    /// 读取全部待办（未完成优先，其次按创建时间倒序）
    func loadItems() -> [HomeTodoItem] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let items = try? JSONDecoder().decode([HomeTodoItem].self, from: data)
        else {
            return []
        }

        return items.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted {
                return !lhs.isCompleted
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    /// 新增待办
    @discardableResult
    func addItem(title: String) -> HomeTodoItem? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        let newItem = HomeTodoItem(title: trimmed)
        var items = loadItems()
        items.insert(newItem, at: 0)
        persist(items)
        return newItem
    }

    /// 切换完成状态
    func toggleItem(id: UUID) {
        var items = loadItems()
        guard let index = items.firstIndex(where: { $0.id == id }) else {
            return
        }
        items[index].isCompleted.toggle()
        persist(items)
    }

    /// 删除单条待办
    func deleteItem(id: UUID) {
        var items = loadItems()
        items.removeAll { $0.id == id }
        persist(items)
    }

    /// 清理所有已完成待办
    func clearCompleted() {
        var items = loadItems()
        items.removeAll { $0.isCompleted }
        persist(items)
    }

    private func persist(_ items: [HomeTodoItem]) {
        guard let data = try? JSONEncoder().encode(items) else {
            return
        }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
