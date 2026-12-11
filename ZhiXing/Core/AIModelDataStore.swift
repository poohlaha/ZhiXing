//
//  AIModelDataStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import Foundation

/// AI 模型数据模型
struct AIModelItem: Codable, Equatable {
    let id: UUID
    var name: String
    var url: String
}

/// AI 模型本地数据管理类
/// 统一管理模型列表、默认模型和本地持久化，供模型管理与 AI 助手共享使用
final class AIModelDataStore {
    static let shared = AIModelDataStore()

    /// 模型列表或默认模型变更通知
    static let didChangeNotification = Notification.Name("AIModelDataStoreDidChange")

    private let modelsKey = "ai_model_items"
    private let defaultModelIDKey = "ai_default_model_id"
    private let legacySelectedNameKey = "assistantSelectedWebsiteName"

    /// 所有模型列表
    private(set) var models: [AIModelItem] = []

    /// 当前默认模型 ID
    private(set) var defaultModelID: UUID?

    /// 当前默认模型（兜底取列表第一个）
    var defaultModel: AIModelItem? {
        if let defaultModelID,
           let matched = models.first(where: { $0.id == defaultModelID })
        {
            return matched
        }

        return models.first
    }

    private init() {
        loadModels()
        loadDefaultModelID()
    }

    // MARK: - 增删改查

    /// 新增模型（原样保存用户输入的 URL）
    @discardableResult
    func addModel(
        name: String,
        url: String,
        isDefault: Bool
    ) -> AIModelItem {
        let item = AIModelItem(
            id: UUID(),
            name: name,
            url: url
        )

        models.append(item)

        if isDefault || defaultModelID == nil {
            defaultModelID = item.id
        }

        saveAndNotify()
        return item
    }

    /// 修改已有模型（原样保存用户输入的 URL）
    @discardableResult
    func updateModel(
        id: UUID,
        name: String,
        url: String,
        isDefault: Bool
    ) -> Bool {
        guard let index = models.firstIndex(where: { $0.id == id }) else {
            return false
        }

        models[index].name = name
        models[index].url = url

        if isDefault {
            defaultModelID = id
        } else if defaultModelID == id {
            // 如果关闭了当前默认模型的开关，兜底把第一个其他模型设为默认（若只有自身则保持默认）
            if let fallback = models.first(where: { $0.id != id }) {
                defaultModelID = fallback.id
            } else {
                defaultModelID = id
            }
        }

        saveAndNotify()
        return true
    }

    /// 删除模型（允许删空；若删掉的是默认模型，则自动把剩余第一个设为默认）
    @discardableResult
    func deleteModel(id: UUID) -> Bool {
        guard let index = models.firstIndex(where: { $0.id == id }) else {
            return false
        }

        models.remove(at: index)

        if defaultModelID == id {
            defaultModelID = models.first?.id
        }

        saveAndNotify()
        return true
    }

    /// 设置默认模型
    func setDefaultModel(id: UUID) {
        guard models.contains(where: { $0.id == id }),
              defaultModelID != id
        else {
            return
        }

        defaultModelID = id
        saveAndNotify()
    }

    // MARK: - 网址校验与规范化（与网址管理保持一致）

    /// 校验用户输入的访问地址是否合法（不修改原始输入）
    static func isValidURL(_ rawValue: String) -> Bool {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty,
              trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
        else {
            return false
        }

        let hasScheme = trimmed.range(
            of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#,
            options: .regularExpression
        ) != nil

        let validationString = hasScheme ? trimmed : "http://" + trimmed

        guard let url = URL(string: validationString),
              let scheme = url.scheme,
              !scheme.isEmpty,
              let host = url.host,
              !host.isEmpty
        else {
            return false
        }

        return host.lowercased() == "localhost" || host.contains(".")
    }

    /// 统一网址格式，用于重复判断
    static func normalizedURL(_ rawValue: String) -> String? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)

        let hasScheme = trimmed.range(
            of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#,
            options: .regularExpression
        ) != nil

        let input = hasScheme ? trimmed : "https://" + trimmed

        guard var components = URLComponents(string: input),
              let host = components.host
        else {
            return nil
        }

        components.scheme = components.scheme?.lowercased()
        components.host = host.lowercased()

        if components.scheme == "http", components.port == 80 {
            components.port = nil
        } else if components.scheme == "https", components.port == 443 {
            components.port = nil
        }

        if components.path == "/" {
            components.path = ""
        }

        return components.string
    }

    /// 判断主机名是否为本机或局域网地址
    private static func isLocalHost(_ host: String) -> Bool {
        let lower = host.lowercased()

        if lower == "localhost"
            || lower == "127.0.0.1"
            || lower == "0.0.0.0"
            || lower == "::1"
            || lower.hasSuffix(".local")
            || lower.hasPrefix("192.168.")
            || lower.hasPrefix("10.")
        {
            return true
        }

        // 172.16.0.0 - 172.31.255.255
        if lower.hasPrefix("172.") {
            let parts = lower.split(separator: ".")
            if parts.count == 4,
               let second = Int(parts[1]),
               (16 ... 31).contains(second)
            {
                return true
            }
        }

        return false
    }

    /// 将保存的原始地址转换为 WKWebView 可加载的 URL（仅加载时按需补全协议头）
    static func loadableURL(from rawValue: String) -> URL? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty else {
            return nil
        }

        let hasScheme = trimmed.range(
            of: #"^[a-zA-Z][a-zA-Z0-9+.-]*://"#,
            options: .regularExpression
        ) != nil

        if hasScheme {
            return URL(string: trimmed)
        }

        // 本机 / 局域网地址未写协议头时默认使用 http://，公网地址默认使用 https://
        if let probeURL = URL(string: "http://" + trimmed),
           let host = probeURL.host,
           isLocalHost(host)
        {
            return probeURL
        }

        return URL(string: "https://" + trimmed)
    }

    // MARK: - 本地持久化

    private func loadModels() {
        if let data = UserDefaults.standard.data(forKey: modelsKey),
           let decoded = try? JSONDecoder().decode([AIModelItem].self, from: data)
        {
            models = decoded
            return
        }

        // 首次使用预置 3 个常用模型
        models = [
            AIModelItem(
                id: UUID(),
                name: "Qoder CN",
                url: "https://qoder.cn/m/sessions"
            ),
            AIModelItem(
                id: UUID(),
                name: "ChatGPT",
                url: "https://chatgpt.com"
            ),
            AIModelItem(
                id: UUID(),
                name: "Gemini",
                url: "https://gemini.google.com"
            ),
        ]

        saveModels()
    }

    private func loadDefaultModelID() {
        if let savedIDString = UserDefaults.standard.string(forKey: defaultModelIDKey),
           let savedID = UUID(uuidString: savedIDString),
           models.contains(where: { $0.id == savedID })
        {
            defaultModelID = savedID
            return
        }

        // 兼容迁移：若之前在 AI 助手选过模型，优先沿用
        if let legacyName = UserDefaults.standard.string(forKey: legacySelectedNameKey),
           let matched = models.first(where: { $0.name == legacyName })
        {
            defaultModelID = matched.id
            saveDefaultModelID()
            return
        }

        // 默认选中 ChatGPT（若不存在则取第一个）
        defaultModelID = models.first(where: { $0.name == "ChatGPT" })?.id
            ?? models.first?.id

        saveDefaultModelID()
    }

    private func saveModels() {
        do {
            let data = try JSONEncoder().encode(models)
            UserDefaults.standard.set(data, forKey: modelsKey)
        } catch {
            print("保存模型列表失败：\(error)")
        }
    }

    private func saveDefaultModelID() {
        if let defaultModelID {
            UserDefaults.standard.set(
                defaultModelID.uuidString,
                forKey: defaultModelIDKey
            )
        } else {
            UserDefaults.standard.removeObject(forKey: defaultModelIDKey)
        }
    }

    private func saveAndNotify() {
        saveModels()
        saveDefaultModelID()

        NotificationCenter.default.post(
            name: Self.didChangeNotification,
            object: self
        )
    }
}
