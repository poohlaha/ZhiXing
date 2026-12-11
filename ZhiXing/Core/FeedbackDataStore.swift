//
//  FeedbackDataStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 单条本地反馈记录
struct FeedbackRecord: Codable, Identifiable {
    let id: UUID
    let category: String
    let content: String
    let contact: String
    let imageFileNames: [String]
    let createdAt: Date

    init(
        id: UUID = UUID(),
        category: String,
        content: String,
        contact: String,
        imageFileNames: [String],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.category = category
        self.content = content
        self.contact = contact
        self.imageFileNames = imageFileNames
        self.createdAt = createdAt
    }
}

/// 反馈与投诉本地数据存储
final class FeedbackDataStore {
    static let shared = FeedbackDataStore()

    private let storageKey = "localFeedbackRecords"

    private init() {}

    /// 读取全部反馈记录（按提交时间倒序）
    func loadRecords() -> [FeedbackRecord] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let records = try? JSONDecoder().decode([FeedbackRecord].self, from: data)
        else {
            return []
        }

        return records.sorted { $0.createdAt > $1.createdAt }
    }

    /// 新增一条反馈记录并持久化附图
    @discardableResult
    func addRecord(
        category: String,
        content: String,
        contact: String,
        images: [UIImage]
    ) -> FeedbackRecord {
        let savedFileNames = saveImages(images)
        let record = FeedbackRecord(
            category: category,
            content: content,
            contact: contact,
            imageFileNames: savedFileNames
        )

        var records = loadRecords()
        records.insert(record, at: 0)
        persist(records)
        return record
    }

    /// 删除指定反馈记录及关联截图文件
    func deleteRecord(id: UUID) {
        var records = loadRecords()
        if let index = records.firstIndex(where: { $0.id == id }) {
            let removed = records.remove(at: index)
            deleteImages(fileNames: removed.imageFileNames)
            persist(records)
        }
    }

    /// 根据文件名读取反馈附图
    func loadImage(named fileName: String) -> UIImage? {
        let url = imagesDirectoryURL().appendingPathComponent(fileName)
        guard let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }

    // MARK: - 内部存储

    private func persist(_ records: [FeedbackRecord]) {
        guard let data = try? JSONEncoder().encode(records) else {
            return
        }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private func imagesDirectoryURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = docs.appendingPathComponent("FeedbackImages", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private func saveImages(_ images: [UIImage]) -> [String] {
        let dir = imagesDirectoryURL()
        var names: [String] = []

        for image in images {
            guard let jpegData = image.jpegData(compressionQuality: 0.78) else {
                continue
            }
            let fileName = "\(UUID().uuidString).jpg"
            let fileURL = dir.appendingPathComponent(fileName)
            do {
                try jpegData.write(to: fileURL, options: .atomic)
                names.append(fileName)
            } catch {
                continue
            }
        }

        return names
    }

    private func deleteImages(fileNames: [String]) {
        let dir = imagesDirectoryURL()
        for name in fileNames {
            let fileURL = dir.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: fileURL)
        }
    }
}
