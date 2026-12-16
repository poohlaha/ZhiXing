//
//  SplitScreenStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import Foundation

/// 分屏单窗内容源
enum SplitPaneSource: Codable, Equatable {
    case web(title: String, url: String)
    case aiModel(name: String, url: String)
    case stock(quoteId: String, code: String, name: String)
    case todayTodo

    private enum CodingKeys: String, CodingKey {
        case type
        case title
        case url
        case quoteId
        case code
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        switch type {
        case "web":
            let title = try container.decodeIfPresent(String.self, forKey: .title) ?? "网页"
            let url = try container.decodeIfPresent(String.self, forKey: .url) ?? ""
            self = .web(title: title, url: url)
        case "aiModel":
            let name = try container.decodeIfPresent(String.self, forKey: .title) ?? "AI 助手"
            let url = try container.decodeIfPresent(String.self, forKey: .url) ?? ""
            self = .aiModel(name: name, url: url)
        case "stock":
            let quoteId = try container.decodeIfPresent(String.self, forKey: .quoteId) ?? ""
            let code = try container.decodeIfPresent(String.self, forKey: .code) ?? ""
            let name = try container.decodeIfPresent(String.self, forKey: .title) ?? "股票"
            self = .stock(quoteId: quoteId, code: code, name: name)
        default:
            self = .todayTodo
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .web(title, url):
            try container.encode("web", forKey: .type)
            try container.encode(title, forKey: .title)
            try container.encode(url, forKey: .url)
        case let .aiModel(name, url):
            try container.encode("aiModel", forKey: .type)
            try container.encode(name, forKey: .title)
            try container.encode(url, forKey: .url)
        case let .stock(quoteId, code, name):
            try container.encode("stock", forKey: .type)
            try container.encode(quoteId, forKey: .quoteId)
            try container.encode(code, forKey: .code)
            try container.encode(name, forKey: .title)
        case .todayTodo:
            try container.encode("todayTodo", forKey: .type)
        }
    }

    var badgeText: String {
        switch self {
        case .web:
            return "网页"
        case .aiModel:
            return "AI"
        case .stock:
            return "股票"
        case .todayTodo:
            return "待办"
        }
    }

    var displayTitle: String {
        switch self {
        case let .web(title, _):
            return title.isEmpty ? "网页" : title
        case let .aiModel(name, _):
            return name.isEmpty ? "AI 助手" : name
        case let .stock(_, code, name):
            return name.isEmpty ? (code.isEmpty ? "自选股票" : code) : name
        case .todayTodo:
            return "今日待办"
        }
    }

    var urlString: String? {
        switch self {
        case let .web(_, url), let .aiModel(_, url):
            return url
        case .stock, .todayTodo:
            return nil
        }
    }
}

/// 分屏工作台持久化状态
struct SplitScreenState: Codable {
    var primarySource: SplitPaneSource
    var secondarySource: SplitPaneSource
    var splitRatio: Double

    static let minRatio: Double = 0.25
    static let maxRatio: Double = 0.75
}

/// 单个分屏工作台方案
struct SplitWorkspaceItem: Codable, Identifiable {
    let id: UUID
    var name: String
    var state: SplitScreenState
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        state: SplitScreenState,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.state = state
        self.updatedAt = updatedAt
    }
}

/// 分屏工作台本地状态管理（支持多组预设方案、记忆当前激活方案与比例）
final class SplitScreenStore {
    static let shared = SplitScreenStore()

    static let maxWorkspaceCount = 8

    private let legacyStorageKey = "appSplitScreenState"
    private let workspacesKey = "appSplitScreenWorkspaces"
    private let activeWorkspaceIdKey = "appSplitScreenActiveWorkspaceId"

    private init() {}

    /// 读取全部工作台方案（保证至少存在 1 组默认方案）
    func loadWorkspaces() -> [SplitWorkspaceItem] {
        if let data = UserDefaults.standard.data(forKey: workspacesKey),
           let decoded = try? JSONDecoder().decode([SplitWorkspaceItem].self, from: data),
           !decoded.isEmpty
        {
            return decoded.map { normalizedWorkspace($0) }
        }

        // 平滑迁移旧版单分屏状态
        let initialState = loadLegacyState() ?? SplitScreenState(
            primarySource: defaultPrimarySource(),
            secondarySource: defaultSecondarySource(),
            splitRatio: 0.5
        )
        let first = SplitWorkspaceItem(name: "工作台 1", state: initialState)
        persistWorkspaces([first])
        setActiveWorkspaceId(first.id)
        return [first]
    }

    /// 获取当前激活的工作台方案
    func activeWorkspace() -> SplitWorkspaceItem {
        let workspaces = loadWorkspaces()
        if let activeIdString = UserDefaults.standard.string(forKey: activeWorkspaceIdKey),
           let activeId = UUID(uuidString: activeIdString),
           let matched = workspaces.first(where: { $0.id == activeId })
        {
            return matched
        }
        let first = workspaces[0]
        setActiveWorkspaceId(first.id)
        return first
    }

    /// 切换当前激活方案
    func setActiveWorkspaceId(_ id: UUID) {
        UserDefaults.standard.set(id.uuidString, forKey: activeWorkspaceIdKey)
    }

    /// 兼容旧调用：读取当前激活方案状态
    func loadState() -> SplitScreenState {
        activeWorkspace().state
    }

    /// 兼容旧调用：保存当前激活方案状态
    func saveState(_ state: SplitScreenState) {
        var workspace = activeWorkspace()
        workspace.state = normalizedState(state)
        workspace.updatedAt = Date()
        updateWorkspace(workspace)
    }

    /// 更新指定工作台方案
    func updateWorkspace(_ updated: SplitWorkspaceItem) {
        var workspaces = loadWorkspaces()
        if let index = workspaces.firstIndex(where: { $0.id == updated.id }) {
            workspaces[index] = normalizedWorkspace(updated)
        } else {
            workspaces.append(normalizedWorkspace(updated))
        }
        persistWorkspaces(workspaces)
    }

    /// 新建工作台方案（未超上限时创建并设为当前激活）
    @discardableResult
    func createWorkspace(
        name: String? = nil,
        state: SplitScreenState? = nil
    ) -> SplitWorkspaceItem? {
        var workspaces = loadWorkspaces()
        guard workspaces.count < Self.maxWorkspaceCount else {
            return nil
        }

        let resolvedName: String
        if let custom = name?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            resolvedName = custom
        } else {
            resolvedName = nextDefaultWorkspaceName(existing: workspaces)
        }

        let resolvedState = normalizedState(
            state ?? SplitScreenState(
                primarySource: defaultPrimarySource(),
                secondarySource: defaultSecondarySource(),
                splitRatio: 0.5
            )
        )
        let newItem = SplitWorkspaceItem(name: resolvedName, state: resolvedState)
        workspaces.append(newItem)
        persistWorkspaces(workspaces)
        setActiveWorkspaceId(newItem.id)
        return newItem
    }

    /// 重命名指定工作台
    func renameWorkspace(id: UUID, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var workspaces = loadWorkspaces()
        guard let index = workspaces.firstIndex(where: { $0.id == id }) else { return }
        workspaces[index].name = trimmed
        workspaces[index].updatedAt = Date()
        persistWorkspaces(workspaces)
    }

    /// 删除指定工作台（至少保留 1 组）
    @discardableResult
    func deleteWorkspace(id: UUID) -> Bool {
        var workspaces = loadWorkspaces()
        guard workspaces.count > 1 else { return false }
        workspaces.removeAll { $0.id == id }
        persistWorkspaces(workspaces)

        if UserDefaults.standard.string(forKey: activeWorkspaceIdKey) == id.uuidString,
           let fallback = workspaces.first
        {
            setActiveWorkspaceId(fallback.id)
        }
        return true
    }

    /// 默认 AI 助手源（优先取默认模型，兜底取今日待办）
    func defaultSecondarySource() -> SplitPaneSource {
        if let model = AIModelDataStore.shared.defaultModel ?? AIModelDataStore.shared.models.first {
            return .aiModel(name: model.name, url: model.url)
        }
        return .todayTodo
    }

    /// 默认主窗口源（优先取第一个常用收藏网址，兜底取任意网址或今日待办）
    func defaultPrimarySource() -> SplitPaneSource {
        let sites = WebsiteDataStore.shared.websiteItems
        if let site = sites.first(where: { $0.isFavorite }) ?? sites.first {
            return .web(title: site.name, url: site.url)
        }
        return .todayTodo
    }

    // MARK: - 私有辅助

    private func loadLegacyState() -> SplitScreenState? {
        guard let data = UserDefaults.standard.data(forKey: legacyStorageKey),
              let decoded = try? JSONDecoder().decode(SplitScreenState.self, from: data)
        else {
            return nil
        }
        return normalizedState(decoded)
    }

    private func normalizedState(_ state: SplitScreenState) -> SplitScreenState {
        SplitScreenState(
            primarySource: state.primarySource,
            secondarySource: state.secondarySource,
            splitRatio: min(max(state.splitRatio, SplitScreenState.minRatio), SplitScreenState.maxRatio)
        )
    }

    private func normalizedWorkspace(_ item: SplitWorkspaceItem) -> SplitWorkspaceItem {
        SplitWorkspaceItem(
            id: item.id,
            name: item.name,
            state: normalizedState(item.state),
            updatedAt: item.updatedAt
        )
    }

    private func nextDefaultWorkspaceName(existing: [SplitWorkspaceItem]) -> String {
        let existingNames = Set(existing.map(\.name))
        var num = 1
        while existingNames.contains("工作台 \(num)") {
            num += 1
        }
        return "工作台 \(num)"
    }

    private func persistWorkspaces(_ items: [SplitWorkspaceItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: workspacesKey)
    }
}
