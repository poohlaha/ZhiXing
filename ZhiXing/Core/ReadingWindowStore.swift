//
//  ReadingWindowStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import Foundation

/// 阅读窗口持久化数据
struct ReadingWindowRecord: Codable {
    let id: UUID
    let websiteURL: String
    let rootURL: String?
    let title: String
    let previewImageData: Data?
    let addedAt: Date?
}

/// 阅读窗口本地存储
final class ReadingWindowStore {
    static let shared = ReadingWindowStore()

    private let storageKey = "saved_reading_windows"

    private init() {}

    /// 保存全部阅读窗口
    func save(_ items: [ReadingWindowRecord]) {
        do {
            let data = try JSONEncoder().encode(items)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            print("保存阅读窗口失败：\(error)")
        }
    }

    /// 读取阅读窗口
    func load() -> [ReadingWindowRecord] {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return []
        }

        do {
            return try JSONDecoder().decode(
                [ReadingWindowRecord].self,
                from: data
            )
        } catch {
            print("读取阅读窗口失败：\(error)")
            return []
        }
    }
}
