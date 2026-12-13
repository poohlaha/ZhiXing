//
//  MarketStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import Foundation
import UserNotifications

/// 行情模块本地持久化仓库（自选、持仓、自定义指数顺序、涨跌配色、额度提醒订阅）
final class MarketStore {
    static let shared = MarketStore()

    static let didChangeNotification = Notification.Name("ZhiXing.MarketStoreDidChange")

    private let activeIndicesKey = "ZhiXing.Market.activeIndexIds.v1"
    private let watchlistKey = "ZhiXing.Market.watchlist.v1"
    private let holdingsKey = "ZhiXing.Market.holdings.v1"
    private let greenUpKey = "ZhiXing.Market.isGreenUp.v1"
    private let quotaRemindKey = "ZhiXing.Market.quotaRemindCodes.v1"
    private let recentFundsKey = "ZhiXing.Market.recentFundIds.v1"
    private let searchHistoryKey = "ZhiXing.Market.searchHistory.v1"
    private let stockGroupsKey = "ZhiXing.Market.stockGroups.v1"
    private let stockViewModeKey = "ZhiXing.Market.stockWatchViewMode.v1"
    private let stockColumnsKey = "ZhiXing.Market.stockWatchColumns.v1"
    private let fundSearchHistoryKey = "ZhiXing.Market.fundSearchHistory.v1"
    private let fundBrowseRecordsKey = "ZhiXing.Market.fundBrowseRecords.v1"
    private let fundReminderSettingsKey = "ZhiXing.Market.fundReminderSettings.v1"
    private let fundWatchMetaKey = "ZhiXing.Market.fundWatchMeta.v1"

    private let defaults = UserDefaults.standard

    private init() {}

    // MARK: - 红涨绿跌 / 绿涨红跌

    var isGreenUp: Bool {
        get { defaults.bool(forKey: greenUpKey) }
        set {
            defaults.set(newValue, forKey: greenUpKey)
            notifyChange()
        }
    }

    func toggleColorScheme() {
        isGreenUp.toggle()
    }

    // MARK: - 自定义大盘指数

    static let defaultActiveIndexIds: [String] = [
        "sh000001", // 上证指数
        "sz399001", // 深证成指
        "sz399006", // 创业板指
        "hkHSI", // 恒生指数
        "usIXIC", // 纳斯达克
        "usINX", // 标普500
    ]

    var activeIndexIds: [String] {
        get {
            guard let saved = defaults.stringArray(forKey: activeIndicesKey), !saved.isEmpty else {
                return Self.defaultActiveIndexIds
            }
            return saved
        }
        set {
            defaults.set(newValue, forKey: activeIndicesKey)
            notifyChange()
        }
    }

    func resetActiveIndices() {
        activeIndexIds = Self.defaultActiveIndexIds
    }

    // MARK: - 我的自选（默认完全为空）

    var watchlist: [MarketQuote] {
        get {
            guard let data = defaults.data(forKey: watchlistKey),
                  let items = try? JSONDecoder().decode([MarketQuote].self, from: data)
            else {
                return []
            }
            return items
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: watchlistKey)
            }
            notifyChange()
        }
    }

    func isWatched(_ id: String) -> Bool {
        watchlist.contains { $0.id == id }
    }

    @discardableResult
    func toggleWatch(_ quote: MarketQuote) -> Bool {
        var list = watchlist
        if let idx = list.firstIndex(where: { $0.id == quote.id }) {
            list.remove(at: idx)
            watchlist = list
            return false
        } else {
            list.insert(quote, at: 0)
            if quote.kind == .fund {
                recordFundWatchMeta(id: quote.id, nav: quote.price)
            }
            watchlist = list
            return true
        }
    }

    func removeWatch(id: String) {
        var list = watchlist
        list.removeAll { $0.id == id }
        watchlist = list
    }

    func updateWatchlistQuotes(_ refreshed: [MarketQuote]) {
        guard !refreshed.isEmpty else { return }
        let map = Dictionary(uniqueKeysWithValues: refreshed.map { ($0.id, $0) })
        var list = watchlist
        var changed = false
        for i in list.indices {
            if let updated = map[list[i].id] {
                list[i] = updated
                changed = true
            }
        }
        if changed, let data = try? JSONEncoder().encode(list) {
            defaults.set(data, forKey: watchlistKey)
        }
    }

    // MARK: - 我的持仓（默认空，填了才在自选展示总市值卡）

    var holdings: [String: MarketHolding] {
        get {
            guard let data = defaults.data(forKey: holdingsKey),
                  let dict = try? JSONDecoder().decode([String: MarketHolding].self, from: data)
            else {
                return [:]
            }
            return dict
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: holdingsKey)
            }
            notifyChange()
        }
    }

    func holding(for itemId: String) -> MarketHolding? {
        holdings[itemId]
    }

    func saveHolding(_ holding: MarketHolding, autoAddQuote: MarketQuote? = nil) {
        var dict = holdings
        dict[holding.itemId] = holding
        holdings = dict
        if let quote = autoAddQuote, !isWatched(quote.id) {
            _ = toggleWatch(quote)
        }
    }

    func removeHolding(for itemId: String) {
        var dict = holdings
        dict.removeValue(forKey: itemId)
        holdings = dict
    }

    // MARK: - 基金单日限额变动提醒

    var quotaRemindFundIds: Set<String> {
        get { Set(defaults.stringArray(forKey: quotaRemindKey) ?? []) }
        set {
            defaults.set(Array(newValue), forKey: quotaRemindKey)
            notifyChange()
        }
    }

    func isQuotaRemindEnabled(for fundId: String) -> Bool {
        quotaRemindFundIds.contains(fundId)
    }

    func setQuotaRemindEnabled(_ enabled: Bool, fund: MarketQuote, quotaYuan: Int?) {
        var set = quotaRemindFundIds
        if enabled {
            set.insert(fund.id)
            requestNotificationAndRecord(fund: fund, quotaYuan: quotaYuan)
        } else {
            set.remove(fund.id)
        }
        quotaRemindFundIds = set
    }

    private func requestNotificationAndRecord(fund: MarketQuote, quotaYuan: Int?) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }

        let limitDesc = quotaYuan.map { "\($0) 元" } ?? "不限额"
        _ = AppMessageDataStore.shared.addMessage(
            sourceKey: "market_quota_\(fund.id)_\(Int(Date().timeIntervalSince1970))",
            category: .system,
            title: "已开启基金限额变动提醒",
            body: "已订阅「\(fund.name)（\(fund.code)）」单日限额变动提醒，当前单日限额 \(limitDesc)。"
        )
    }

    // MARK: - 最近浏览基金（用于「选择要对比的基金」）

    var recentFundIds: [String] {
        get { defaults.stringArray(forKey: recentFundsKey) ?? [] }
        set {
            defaults.set(Array(newValue.prefix(20)), forKey: recentFundsKey)
        }
    }

    func recordRecentFund(id: String) {
        var list = recentFundIds
        list.removeAll { $0 == id }
        list.insert(id, at: 0)
        recentFundIds = list
    }

    // MARK: - 基金浏览记录（按日期分组）、基金搜索历史、基金提醒设置、加自选净值记录

    var fundBrowseRecords: [FundBrowseRecord] {
        get {
            guard let data = defaults.data(forKey: fundBrowseRecordsKey),
                  let items = try? JSONDecoder().decode([FundBrowseRecord].self, from: data)
            else { return [] }
            return items
        }
        set {
            if let data = try? JSONEncoder().encode(Array(newValue.prefix(40))) {
                defaults.set(data, forKey: fundBrowseRecordsKey)
            }
            notifyChange()
        }
    }

    func recordFundBrowse(_ quote: MarketQuote) {
        recordRecentFund(id: quote.id)
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "yyyy-MM-dd EEE"
        let dateStr = fmt.string(from: Date())
        var list = fundBrowseRecords
        list.removeAll { $0.id == quote.id && $0.dateString == dateStr }
        list.insert(FundBrowseRecord(id: quote.id, code: quote.code, name: quote.name, dateString: dateStr), at: 0)
        fundBrowseRecords = list
    }

    var fundSearchHistory: [String] {
        get { defaults.stringArray(forKey: fundSearchHistoryKey) ?? [] }
        set { defaults.set(Array(newValue.prefix(20)), forKey: fundSearchHistoryKey) }
    }

    func addFundSearchHistory(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var list = fundSearchHistory
        list.removeAll { $0 == trimmed }
        list.insert(trimmed, at: 0)
        fundSearchHistory = list
    }

    func clearFundSearchHistory() {
        fundSearchHistory = []
    }

    var fundWatchMeta: [String: FundWatchMeta] {
        get {
            guard let data = defaults.data(forKey: fundWatchMetaKey),
                  let map = try? JSONDecoder().decode([String: FundWatchMeta].self, from: data)
            else { return [:] }
            return map
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: fundWatchMetaKey)
            }
        }
    }

    private func recordFundWatchMeta(id: String, nav: Double) {
        var map = fundWatchMeta
        if map[id] == nil {
            map[id] = FundWatchMeta(addedAt: Date(), addedNav: nav)
            fundWatchMeta = map
        }
    }

    var fundReminderSettings: FundReminderSettings {
        get {
            guard let data = defaults.data(forKey: fundReminderSettingsKey),
                  let s = try? JSONDecoder().decode(FundReminderSettings.self, from: data)
            else { return FundReminderSettings() }
            return s
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: fundReminderSettingsKey)
            }
            notifyChange()
        }
    }

    // MARK: - 搜索历史（本地持久化，最多保留 20 条）

    var searchHistory: [String] {
        get { defaults.stringArray(forKey: searchHistoryKey) ?? [] }
        set { defaults.set(Array(newValue.prefix(20)), forKey: searchHistoryKey) }
    }

    func addSearchHistory(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var list = searchHistory
        list.removeAll { $0 == trimmed }
        list.insert(trimmed, at: 0)
        searchHistory = list
    }

    func clearSearchHistory() {
        searchHistory = []
    }

    // MARK: - 股票自选分组、视图模式与自定义列字段

    static let defaultStockGroups: [StockWatchGroup] = [
        StockWatchGroup(id: "all", name: "全部", isSystem: true, stockIds: []),
        StockWatchGroup(id: "cn", name: "沪深京", isSystem: true, stockIds: []),
        StockWatchGroup(id: "hk", name: "港股", isSystem: true, stockIds: []),
        StockWatchGroup(id: "us", name: "美股", isSystem: true, stockIds: []),
        StockWatchGroup(id: "hold", name: "持仓", isSystem: true, stockIds: []),
    ]

    static let defaultStockColumns: [StockWatchColumnConfig] = [
        StockWatchColumnConfig(key: "price", title: "最新价", isLocked: true, isEnabled: true),
        StockWatchColumnConfig(key: "pct", title: "涨跌幅", isLocked: true, isEnabled: true),
        StockWatchColumnConfig(key: "chg", title: "涨跌额", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "amp", title: "振幅", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "vol", title: "成交额", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "peS", title: "市盈率静", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "turn", title: "换手率", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "peD", title: "市盈率动", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "cap", title: "总市值", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "pb", title: "市净率", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "bps", title: "每股净资产", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "floatS", title: "流通股本", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "totalS", title: "总股本", isLocked: false, isEnabled: true),
        StockWatchColumnConfig(key: "eps", title: "每股收益", isLocked: false, isEnabled: true),
    ]

    var stockGroups: [StockWatchGroup] {
        get {
            guard let data = defaults.data(forKey: stockGroupsKey),
                  let items = try? JSONDecoder().decode([StockWatchGroup].self, from: data),
                  !items.isEmpty
            else {
                return Self.defaultStockGroups
            }
            return items
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: stockGroupsKey)
            }
            notifyChange()
        }
    }

    /// 0 = 简洁列表, 1 = 走势图表（默认）, 2 = 横滑列表
    var stockWatchViewMode: Int {
        get {
            defaults.object(forKey: stockViewModeKey) == nil ? 1 : defaults.integer(forKey: stockViewModeKey)
        }
        set {
            defaults.set(newValue, forKey: stockViewModeKey)
            notifyChange()
        }
    }

    var stockWatchColumns: [StockWatchColumnConfig] {
        get {
            guard let data = defaults.data(forKey: stockColumnsKey),
                  let items = try? JSONDecoder().decode([StockWatchColumnConfig].self, from: data),
                  !items.isEmpty
            else {
                return Self.defaultStockColumns
            }
            return items
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: stockColumnsKey)
            }
            notifyChange()
        }
    }

    @discardableResult
    func addStockGroup(name: String) -> StockWatchGroup {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(6))
        let group = StockWatchGroup(id: "grp_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 100 ... 999))", name: trimmed, isSystem: false, stockIds: [])
        var list = stockGroups
        list.append(group)
        stockGroups = list
        return group
    }

    func deleteStockGroup(id: String) {
        var list = stockGroups
        list.removeAll { $0.id == id && !$0.isSystem }
        stockGroups = list
    }

    func pinStockGroup(id: String) {
        var list = stockGroups
        guard let idx = list.firstIndex(where: { $0.id == id }), idx > 0 else { return }
        let item = list.remove(at: idx)
        list.insert(item, at: 0)
        stockGroups = list
    }

    func moveStockGroup(from source: Int, to destination: Int) {
        var list = stockGroups
        guard source >= 0, source < list.count, destination >= 0, destination < list.count else { return }
        let item = list.remove(at: source)
        list.insert(item, at: destination)
        stockGroups = list
    }

    func stocks(inGroup group: StockWatchGroup) -> [MarketQuote] {
        let allStocks = watchlist.filter { $0.kind != .fund }
        switch group.id {
        case "all":
            return allStocks
        case "cn":
            return allStocks.filter { $0.region == .cnSH || $0.region == .cnSZ }
        case "hk":
            return allStocks.filter { $0.region == .hk }
        case "us":
            return allStocks.filter { $0.region == .us }
        case "hold":
            let h = holdings
            return allStocks.filter { (h[$0.id]?.shares ?? 0) > 0 }
        default:
            let map = Dictionary(uniqueKeysWithValues: allStocks.map { ($0.id, $0) })
            return group.stockIds.compactMap { map[$0] }
        }
    }

    func setStockIds(_ ids: [String], forGroupId groupId: String) {
        var list = stockGroups
        guard let idx = list.firstIndex(where: { $0.id == groupId }) else { return }
        list[idx].stockIds = ids
        stockGroups = list
    }

    func addStock(_ quote: MarketQuote, toGroupId groupId: String) {
        if !isWatched(quote.id) {
            toggleWatch(quote)
        }
        var list = stockGroups
        guard let idx = list.firstIndex(where: { $0.id == groupId }), !list[idx].isSystem else { return }
        if !list[idx].stockIds.contains(quote.id) {
            list[idx].stockIds.insert(quote.id, at: 0)
            stockGroups = list
        }
    }

    func reorderStockWatchlist(orderedStockIds: [String]) {
        let all = watchlist
        let funds = all.filter { $0.kind == .fund }
        let stockMap = Dictionary(uniqueKeysWithValues: all.filter { $0.kind != .fund }.map { ($0.id, $0) })
        var reordered = orderedStockIds.compactMap { stockMap[$0] }
        let set = Set(orderedStockIds)
        for q in all where q.kind != .fund && !set.contains(q.id) {
            reordered.append(q)
        }
        watchlist = reordered + funds
    }

    private func notifyChange() {
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }
}

struct StockWatchGroup: Codable, Equatable {
    let id: String
    var name: String
    let isSystem: Bool
    var stockIds: [String]
}

struct StockWatchColumnConfig: Codable, Equatable {
    let key: String
    let title: String
    let isLocked: Bool
    var isEnabled: Bool
}

struct FundBrowseRecord: Codable, Equatable {
    let id: String
    let code: String
    let name: String
    let dateString: String
}

struct FundWatchMeta: Codable, Equatable {
    let addedAt: Date
    let addedNav: Double
}

struct FundAlertRule: Codable, Equatable {
    var thresholdPct: Double
    var isEnabled: Bool
}

struct FundReminderSettings: Codable, Equatable {
    var majorNoticeOn: Bool = true
    var opportunityOn: Bool = true
    var steadyRiseOn: Bool = true
    var holdingAlertOn: Bool = true
    var watchlistAlertOn: Bool = true
    /// key: "\(fundId)_\(tabIndex)"
    var holdingRules: [String: FundAlertRule] = [:]
    /// key: "\(fundId)_\(tabIndex)"
    var watchlistRules: [String: FundAlertRule] = [:]
}
