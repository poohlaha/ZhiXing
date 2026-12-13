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
    case todayTodo

    private enum CodingKeys: String, CodingKey {
        case type
        case title
        case url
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
        case .todayTodo:
            return "今日待办"
        }
    }

    var urlString: String? {
        switch self {
        case let .web(_, url), let .aiModel(_, url):
            return url
        case .todayTodo:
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

/// 分屏工作台本地状态管理（记忆上次双窗内容源与分屏比例）
final class SplitScreenStore {
    static let shared = SplitScreenStore()

    private let storageKey = "appSplitScreenState"

    private init() {}

    func loadState() -> SplitScreenState {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(SplitScreenState.self, from: data)
        {
            let clamped = min(max(decoded.splitRatio, SplitScreenState.minRatio), SplitScreenState.maxRatio)
            return SplitScreenState(
                primarySource: decoded.primarySource,
                secondarySource: decoded.secondarySource,
                splitRatio: clamped
            )
        }

        return SplitScreenState(
            primarySource: defaultPrimarySource(),
            secondarySource: defaultSecondarySource(),
            splitRatio: 0.5
        )
    }

    func saveState(_ state: SplitScreenState) {
        let normalized = SplitScreenState(
            primarySource: state.primarySource,
            secondarySource: state.secondarySource,
            splitRatio: min(max(state.splitRatio, SplitScreenState.minRatio), SplitScreenState.maxRatio)
        )
        guard let data = try? JSONEncoder().encode(normalized) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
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
}
