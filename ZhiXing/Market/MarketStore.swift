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

    private func notifyChange() {
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }
}
