import Foundation

extension Notification.Name {
    static let homeCardsDidChange = Notification.Name("ZhiXing.homeCardsDidChange")
}

/// 首页可管理卡片模块（支持排序、移除、添加与恢复默认）
enum HomeCardID: String, CaseIterable, Codable {
    case hero
    case flipClock
    case search
    case favorites
    case todo
    case ai
    case reading

    var title: String {
        switch self {
        case .hero: return "问候与天气"
        case .flipClock: return "机械翻页时钟"
        case .search: return "快捷搜索"
        case .favorites: return "常用网址"
        case .todo: return "今日待办"
        case .ai: return "AI 快捷直达"
        case .reading: return "继续阅读"
        }
    }

    var iconName: String {
        switch self {
        case .hero: return "sun.max.fill"
        case .flipClock: return "clock.fill"
        case .search: return "magnifyingglass"
        case .favorites: return "star.fill"
        case .todo: return "checkmark.circle.fill"
        case .ai: return "sparkles"
        case .reading: return "book.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .hero: return "昵称问候、公历日期与实时天气"
        case .flipClock: return "年月日、星期与 3D 翻页时分秒"
        case .search: return "搜索网址、AI 模型或直达链接"
        case .favorites: return "常用收藏网址 4 列宫格"
        case .todo: return "今日待办与快速记事"
        case .ai: return "一键直达常用 AI 模型"
        case .reading: return "最近阅读网页快捷恢复"
        }
    }
}

final class HomeCardStore {
    static let shared = HomeCardStore()

    private let defaults = UserDefaults.standard
    private let orderKey = "home_cards_order_v1"
    private let hiddenKey = "home_cards_hidden_v1"

    private let defaultOrder: [HomeCardID] = [
        .hero,
        .flipClock,
        .search,
        .favorites,
        .todo,
        .ai,
        .reading,
    ]

    private init() {}

    func allOrderedCards() -> [HomeCardID] {
        let saved = (defaults.stringArray(forKey: orderKey) ?? []).compactMap(HomeCardID.init(rawValue:))
        var result: [HomeCardID] = []
        for id in saved where !result.contains(id) {
            result.append(id)
        }
        for id in defaultOrder where !result.contains(id) {
            result.append(id)
        }
        return result
    }

    func hiddenCardSet() -> Set<HomeCardID> {
        Set((defaults.stringArray(forKey: hiddenKey) ?? []).compactMap(HomeCardID.init(rawValue:)))
    }

    func visibleCards() -> [HomeCardID] {
        let hidden = hiddenCardSet()
        return allOrderedCards().filter { !hidden.contains($0) }
    }

    func hiddenCards() -> [HomeCardID] {
        let hidden = hiddenCardSet()
        return allOrderedCards().filter { hidden.contains($0) }
    }

    func save(visible: [HomeCardID], hidden: [HomeCardID]) {
        let order = visible + hidden.filter { !visible.contains($0) }
        defaults.set(order.map(\.rawValue), forKey: orderKey)
        defaults.set(hidden.map(\.rawValue), forKey: hiddenKey)
        NotificationCenter.default.post(name: .homeCardsDidChange, object: nil)
    }

    func reset() {
        defaults.removeObject(forKey: orderKey)
        defaults.removeObject(forKey: hiddenKey)
        NotificationCenter.default.post(name: .homeCardsDidChange, object: nil)
    }
}
