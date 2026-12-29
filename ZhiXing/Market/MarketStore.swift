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
    private let fundAccountSnapshotKey = "ZhiXing.Market.fundAccountSnapshot.v1"
    private let greenUpKey = "ZhiXing.Market.isGreenUp.v1"
    private let quotaRemindKey = "ZhiXing.Market.quotaRemindCodes.v1"
    private let quotaRemindDeniedKey = "ZhiXing.Market.quotaRemindDeniedCodes.v1"
    private let recentFundsKey = "ZhiXing.Market.recentFundIds.v1"
    private let searchHistoryKey = "ZhiXing.Market.stockSearchHistory.v2"
    private let legacySearchHistoryKey = "ZhiXing.Market.searchHistory.v1"
    private let stockGroupsKey = "ZhiXing.Market.stockGroups.v3"
    private let selectedStockGroupIdKey = "ZhiXing.Market.selectedStockGroupId.v1"
    private let stockFilterBarVisibleKey = "ZhiXing.Market.stockWatchFilterBarVisible.v1"
    private let selectedStockFilterRuleIdKey = "ZhiXing.Market.selectedStockFilterRuleId.v1"
    private let selectedUSSessionKey = "ZhiXing.Market.selectedUSSession.v1"
    private let legacyStockGroupsV2Key = "ZhiXing.Market.stockGroups.v2"
    private let legacyStockGroupsKey = "ZhiXing.Market.stockGroups.v1"
    private let stockViewModeKey = "ZhiXing.Market.stockWatchViewMode.v1"
    private let stockColumnsKey = "ZhiXing.Market.stockWatchColumns.v1"
    private let stockFilterRulesKey = "ZhiXing.Market.stockWatchFilterRules.v1"
    private let fundSearchHistoryKey = "ZhiXing.Market.fundSearchHistory.v1"
    private let fundBrowseRecordsKey = "ZhiXing.Market.fundBrowseRecords.v1"
    private let fundReminderSettingsKey = "ZhiXing.Market.fundReminderSettings.v1"
    private let fundWatchMetaKey = "ZhiXing.Market.fundWatchMeta.v1"
    private let stockPriceAlertsKey = "ZhiXing.Market.stockPriceAlerts.v1"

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
        let map = Dictionary(refreshed.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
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

    /// 支付宝总资产截图校准快照（含总金额、买入待确认、昨日/持有/累计收益）
    var fundAccountSnapshot: FundHoldingsAccountSnapshot? {
        get {
            guard let data = defaults.data(forKey: fundAccountSnapshotKey),
                  let snap = try? JSONDecoder().decode(FundHoldingsAccountSnapshot.self, from: data)
            else {
                return nil
            }
            return snap
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: fundAccountSnapshotKey)
            } else {
                defaults.removeObject(forKey: fundAccountSnapshotKey)
            }
            notifyChange()
        }
    }

    func saveFundHoldingsBatch(
        _ entries: [(holding: MarketHolding, quote: MarketQuote)],
        snapshot: FundHoldingsAccountSnapshot? = nil,
        replaceExistingFundHoldings: Bool = false
    ) {
        var dict = holdings
        if replaceExistingFundHoldings {
            dict = dict.filter { !$0.key.hasPrefix("fund_") }
        }
        var currentWatch = watchlist
        var watchChanged = false
        for entry in entries {
            dict[entry.holding.itemId] = entry.holding
            if let idx = currentWatch.firstIndex(where: { $0.id == entry.quote.id }) {
                if entry.quote.price > 0 {
                    currentWatch[idx].price = entry.quote.price
                    currentWatch[idx].changePercent = entry.quote.changePercent
                    watchChanged = true
                }
            } else {
                currentWatch.insert(entry.quote, at: 0)
                if entry.quote.kind == .fund {
                    recordFundWatchMeta(id: entry.quote.id, nav: entry.quote.price)
                }
                watchChanged = true
            }
        }
        if watchChanged {
            watchlist = currentWatch
        }
        if let data = try? JSONEncoder().encode(dict) {
            defaults.set(data, forKey: holdingsKey)
        }
        if let snapshot, let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: fundAccountSnapshotKey)
        }
        notifyChange()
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

    var quotaRemindDeniedFundIds: Set<String> {
        get { Set(defaults.stringArray(forKey: quotaRemindDeniedKey) ?? []) }
        set {
            defaults.set(Array(newValue), forKey: quotaRemindDeniedKey)
            notifyChange()
        }
    }

    func isQuotaRemindDenied(for fundId: String) -> Bool {
        quotaRemindDeniedFundIds.contains(fundId)
    }

    func setQuotaRemindDenied(_ denied: Bool, for fundId: String) {
        var set = quotaRemindDeniedFundIds
        if denied {
            set.insert(fundId)
        } else {
            set.remove(fundId)
        }
        quotaRemindDeniedFundIds = set
    }

    private let quotaLastSnapshotKey = "zx_market_quota_last_snapshot_v1"

    func setQuotaRemindEnabled(_ enabled: Bool, fund: MarketQuote, quotaYuan: Int?) {
        var set = quotaRemindFundIds
        var snaps = (UserDefaults.standard.dictionary(forKey: quotaLastSnapshotKey) as? [String: Int]) ?? [:]
        if enabled {
            set.insert(fund.id)
            snaps[fund.id] = quotaYuan ?? -1
            UserDefaults.standard.set(snaps, forKey: quotaLastSnapshotKey)
            requestNotificationAndRecord(fund: fund, quotaYuan: quotaYuan)
        } else {
            set.remove(fund.id)
            snaps.removeValue(forKey: fund.id)
            UserDefaults.standard.set(snaps, forKey: quotaLastSnapshotKey)
        }
        quotaRemindFundIds = set
    }

    /// 每次刷新基金实时数据时检查已订阅基金的额度/申购状态是否变更，若有变更立即推送系统通知栏通知 + 站内消息
    func checkAndNotifyQuotaChange(fund: MarketQuote, newQuotaYuan: Int?) {
        guard isQuotaRemindEnabled(for: fund.id) else { return }
        var snaps = (UserDefaults.standard.dictionary(forKey: quotaLastSnapshotKey) as? [String: Int]) ?? [:]
        let newVal = newQuotaYuan ?? -1
        guard let oldVal = snaps[fund.id] else {
            snaps[fund.id] = newVal
            UserDefaults.standard.set(snaps, forKey: quotaLastSnapshotKey)
            return
        }
        guard oldVal != newVal else { return }
        snaps[fund.id] = newVal
        UserDefaults.standard.set(snaps, forKey: quotaLastSnapshotKey)

        func desc(_ v: Int) -> String {
            if v == 0 { return "暂停申购" }
            if v < 0 { return "开放不限额申购" }
            return "单日限额 \(v) 元"
        }

        let title = "基金额度变动提醒"
        let body = "「\(fund.name)（\(fund.code)）」申购状态已变更为：\(desc(newVal))（原：\(desc(oldVal))）。"

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(
            identifier: "zx_quota_chg_\(fund.code)_\(Int(Date().timeIntervalSince1970))",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        )
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)

        _ = AppMessageDataStore.shared.addMessage(
            sourceKey: "market_quota_chg_\(fund.id)_\(newVal)_\(Int(Date().timeIntervalSince1970))",
            category: .system,
            title: title,
            body: body
        )
    }

    private func requestNotificationAndRecord(fund: MarketQuote, quotaYuan: Int?) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }

        let limitDesc: String = {
            guard let q = quotaYuan else { return "不限额" }
            return q == 0 ? "暂停申购（开放买入时将通知您）" : "\(q) 元"
        }()
        _ = AppMessageDataStore.shared.addMessage(
            sourceKey: "market_quota_\(fund.id)_\(Int(Date().timeIntervalSince1970))",
            category: .system,
            title: "已开启基金限额变动提醒",
            body: "已订阅「\(fund.name)（\(fund.code)）」申购额度变动提醒，当前状态：\(limitDesc)。"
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
        let now = Date()
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "yyyy-MM-dd EEE"
        let dateStr = fmt.string(from: now)
        let timeFmt = DateFormatter()
        timeFmt.dateFormat = "HH:mm"
        let timeStr = timeFmt.string(from: now)
        var list = fundBrowseRecords
        list.removeAll { $0.id == quote.id && $0.dateString == dateStr }
        list.insert(FundBrowseRecord(id: quote.id, code: quote.code, name: quote.name, dateString: dateStr, timeString: timeStr), at: 0)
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

    func removeFundSearchHistory(_ keyword: String) {
        var list = fundSearchHistory
        list.removeAll { $0 == keyword }
        fundSearchHistory = list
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

    // MARK: - 股票搜索历史（与基金搜索历史独立持久化，最多保留 20 条）

    var searchHistory: [String] {
        get {
            if let saved = defaults.stringArray(forKey: searchHistoryKey) {
                return saved
            }
            // 首次升级迁移：过滤掉旧版本混入的场外基金记录，仅保留股票/ETF/指数/期货历史
            let legacy = defaults.stringArray(forKey: legacySearchHistoryKey) ?? []
            let migrated = legacy.filter { !Self.looksLikeOffExchangeFundHistory($0) }
            defaults.set(Array(migrated.prefix(20)), forKey: searchHistoryKey)
            return migrated
        }
        set { defaults.set(Array(newValue.prefix(20)), forKey: searchHistoryKey) }
    }

    private static func looksLikeOffExchangeFundHistory(_ entry: String) -> Bool {
        let lower = entry.lowercased()
        if lower.hasSuffix(".sh") || lower.hasSuffix(".sz") || lower.hasSuffix(".hk") || lower.hasSuffix(".us") {
            return false
        }
        let fundHints = ["债券", "纯债", "联接", "混合", "货币", "定开", "中短债", "利率债", "增强", "qdii"]
        if fundHints.contains(where: { lower.contains($0) }) {
            return true
        }
        return false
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
        StockWatchGroup(id: "hk", name: "港股", isSystem: true, stockIds: []),
        StockWatchGroup(id: "cn", name: "沪深京", isSystem: true, stockIds: []),
        StockWatchGroup(id: "us", name: "美股", isSystem: true, stockIds: []),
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

    /// 记忆股票自选上次选中的分组 ID（下次进入自动恢复）
    var selectedStockGroupId: String {
        get { defaults.string(forKey: selectedStockGroupIdKey) ?? "all" }
        set { defaults.set(newValue, forKey: selectedStockGroupIdKey) }
    }

    /// 记忆股票自选漏斗筛选条的展开/收起状态（下次进入自动恢复）
    var stockWatchFilterBarVisible: Bool {
        get {
            if defaults.object(forKey: stockFilterBarVisibleKey) == nil { return true }
            return defaults.bool(forKey: stockFilterBarVisibleKey)
        }
        set { defaults.set(newValue, forKey: stockFilterBarVisibleKey) }
    }

    /// 记忆股票自选上次选中的筛选标签规则 ID（下次进入自动恢复）
    var selectedStockFilterRuleId: String? {
        get { defaults.string(forKey: selectedStockFilterRuleIdKey) }
        set {
            if let newValue, !newValue.isEmpty {
                defaults.set(newValue, forKey: selectedStockFilterRuleIdKey)
            } else {
                defaults.removeObject(forKey: selectedStockFilterRuleIdKey)
            }
        }
    }

    /// 记忆美股分时时段选择（自动切换 / 盘前 / 盘中 / 盘后 / 夜盘 / 全部），下次进入任意美股自动沿用
    var selectedUSSession: USMarketSession {
        get {
            if let raw = defaults.string(forKey: selectedUSSessionKey),
               let session = USMarketSession(rawValue: raw)
            {
                return session
            }
            return .auto
        }
        set { defaults.set(newValue.rawValue, forKey: selectedUSSessionKey) }
    }

    var stockGroups: [StockWatchGroup] {
        get {
            if let data = defaults.data(forKey: stockGroupsKey),
               let items = try? JSONDecoder().decode([StockWatchGroup].self, from: data),
               !items.isEmpty
            {
                return items
            }
            // 迁移 v2 / v1 中的用户自定义分组，默认系统分组为「全部 / 港股 / 沪深京 / 美股」
            let legacyData = defaults.data(forKey: legacyStockGroupsV2Key) ?? defaults.data(forKey: legacyStockGroupsKey)
            if let legacyData,
               let legacyItems = try? JSONDecoder().decode([StockWatchGroup].self, from: legacyData)
            {
                let customs = legacyItems.filter { !$0.isSystem }
                let migrated = Self.defaultStockGroups + customs
                if let encoded = try? JSONEncoder().encode(migrated) {
                    defaults.set(encoded, forKey: stockGroupsKey)
                }
                return migrated
            }
            return Self.defaultStockGroups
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

    static let defaultStockFilterRules: [StockWatchFilterRule] = [
        StockWatchFilterRule(id: "newHigh", prefix: "股价创", paramText: "30天", suffix: "新高", section: 0, isEnabled: true),
        StockWatchFilterRule(id: "pctUp", prefix: "涨幅达", paramText: "5%", suffix: "", section: 0, isEnabled: true),
        StockWatchFilterRule(id: "limitUpStreak", prefix: "连续涨停", paramText: nil, suffix: "", section: 0, isEnabled: true),
        StockWatchFilterRule(id: "upStreak", prefix: "连涨", paramText: ">=3", suffix: "天", section: 0, isEnabled: true),
        StockWatchFilterRule(id: "top10", prefix: "市场领涨Top10", paramText: nil, suffix: "", section: 0, isEnabled: true),
        StockWatchFilterRule(id: "netInflow", prefix: "今日主力资金净流入", paramText: ">=1亿", suffix: "", section: 1, isEnabled: true),
        StockWatchFilterRule(id: "inflowStreak", prefix: "主力资金连续", paramText: ">=3日", suffix: "净流入", section: 1, isEnabled: true),
    ]

    var stockWatchFilterRules: [StockWatchFilterRule] {
        get {
            guard let data = defaults.data(forKey: stockFilterRulesKey),
                  let items = try? JSONDecoder().decode([StockWatchFilterRule].self, from: data),
                  !items.isEmpty
            else {
                return Self.defaultStockFilterRules
            }
            return items
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: stockFilterRulesKey)
            }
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
        let manualSet = Set(group.stockIds)
        switch group.id {
        case "all":
            return allStocks
        case "cn":
            return allStocks.filter { $0.region == .cnSH || $0.region == .cnSZ || manualSet.contains($0.id) }
        case "hk":
            return allStocks.filter { $0.region == .hk || manualSet.contains($0.id) }
        case "us":
            return allStocks.filter { $0.region == .us || manualSet.contains($0.id) }
        case "hold":
            let h = holdings
            return allStocks.filter { (h[$0.id]?.shares ?? 0) > 0 }
        default:
            let map = Dictionary(allStocks.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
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
        guard groupId != "all" else { return }
        var list = stockGroups
        guard let idx = list.firstIndex(where: { $0.id == groupId }) else { return }
        if !list[idx].stockIds.contains(quote.id) {
            list[idx].stockIds.insert(quote.id, at: 0)
            stockGroups = list
        }
    }

    func renameStockGroup(id: String, name: String) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(6))
        guard !trimmed.isEmpty else { return }
        var list = stockGroups
        guard let idx = list.firstIndex(where: { $0.id == id }), !list[idx].isSystem else { return }
        list[idx].name = trimmed
        stockGroups = list
    }

    func removeStock(id: String, fromGroupId groupId: String) {
        var list = stockGroups
        guard let idx = list.firstIndex(where: { $0.id == groupId }) else { return }
        if list[idx].isSystem {
            removeWatch(id: id)
            return
        }
        list[idx].stockIds.removeAll { $0 == id }
        stockGroups = list
    }

    /// 批量更新股票所属分组（单次写入 + 单次刷新通知，且绝不误删自选）
    func updateStockGroupsMembership(quotes: [MarketQuote], selectedGroupIds: Set<String>) {
        guard !quotes.isEmpty else { return }
        var list = stockGroups
        var changed = false
        for q in quotes {
            if !isWatched(q.id) {
                toggleWatch(q)
            }
        }
        for i in list.indices where list[i].id != "all" && !list[i].isSystem {
            let shouldInclude = selectedGroupIds.contains(list[i].id)
            for q in quotes {
                let exists = list[i].stockIds.contains(q.id)
                if shouldInclude, !exists {
                    list[i].stockIds.insert(q.id, at: 0)
                    changed = true
                } else if !shouldInclude, exists {
                    list[i].stockIds.removeAll { $0 == q.id }
                    changed = true
                }
            }
        }
        if changed {
            stockGroups = list
        }
    }

    func removeStockFromAllGroups(id: String) {
        var list = stockGroups
        for i in list.indices where !list[i].isSystem {
            list[i].stockIds.removeAll { $0 == id }
        }
        stockGroups = list
        removeWatch(id: id)
    }

    // MARK: - 股票价格/涨跌幅提醒（持久化 + 系统通知 + 应用内通知中心）

    var stockPriceAlerts: [String: StockPriceAlert] {
        get {
            guard let data = defaults.data(forKey: stockPriceAlertsKey),
                  let map = try? JSONDecoder().decode([String: StockPriceAlert].self, from: data)
            else { return [:] }
            return map
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: stockPriceAlertsKey)
            }
            notifyChange()
        }
    }

    func stockPriceAlert(for stockId: String) -> StockPriceAlert? {
        stockPriceAlerts[stockId]
    }

    func saveStockPriceAlert(_ alert: StockPriceAlert, quote: MarketQuote) {
        var map = stockPriceAlerts
        if alert.hasAnyRule {
            map[quote.id] = alert
        } else {
            map.removeValue(forKey: quote.id)
        }
        stockPriceAlerts = map

        // 仅申请通知权限并持久化规则，不立刻推送通知；实际达到价位/涨跌幅条件时在 checkAndTriggerStockAlerts 中触发推送
        guard alert.hasAnyRule else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func checkAndTriggerStockAlerts(for quotes: [MarketQuote]) {
        var map = stockPriceAlerts
        guard !map.isEmpty else { return }
        var changed = false
        for q in quotes {
            guard var rule = map[q.id], rule.isEnabled, rule.hasAnyRule, q.price > 0 else { continue }
            var hitReasons: [String] = []
            if let up = rule.priceUp, q.price >= up {
                hitReasons.append(String(format: "股价已涨至 %.2f（目标 %.2f）", q.price, up))
                rule.priceUp = nil
            }
            if let down = rule.priceDown, q.price <= down {
                hitReasons.append(String(format: "股价已跌至 %.2f（目标 %.2f）", q.price, down))
                rule.priceDown = nil
            }
            if let pctUp = rule.pctUp, q.changePercent >= pctUp {
                hitReasons.append(String(format: "日涨幅达 +%.2f%%（目标 +%.2f%%）", q.changePercent, pctUp))
                rule.pctUp = nil
            }
            if let pctDown = rule.pctDown, q.changePercent <= -abs(pctDown) {
                hitReasons.append(String(format: "日跌幅达 %.2f%%（目标 -%.2f%%）", q.changePercent, abs(pctDown)))
                rule.pctDown = nil
            }
            guard !hitReasons.isEmpty else { continue }
            changed = true
            if rule.hasAnyRule {
                map[q.id] = rule
            } else {
                map.removeValue(forKey: q.id)
            }
            let body = "\(q.name)（\(q.code)）" + hitReasons.joined(separator: "；")
            _ = AppMessageDataStore.shared.addMessage(
                sourceKey: "stock_alert_hit_\(q.id)_\(Int(Date().timeIntervalSince1970))",
                category: .system,
                title: "行情预警触发 · \(q.name)",
                body: body
            )
            let content = UNMutableNotificationContent()
            content.title = "行情预警 · \(q.name)"
            content.body = body
            content.sound = .default
            content.userInfo = [
                "type": "stock_alert",
                "stockId": q.id,
            ]
            let req = UNNotificationRequest(
                identifier: "stock_alert_hit_\(q.id)_\(Int(Date().timeIntervalSince1970))",
                content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
            )
            UNUserNotificationCenter.current().add(req)
        }
        if changed {
            stockPriceAlerts = map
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

struct StockWatchFilterRule: Codable, Equatable {
    let id: String
    let prefix: String
    var paramText: String?
    let suffix: String
    /// 0 = 走势表现, 1 = 资金统计
    let section: Int
    var isEnabled: Bool

    var displayTitle: String {
        if let p = paramText {
            return "\(prefix)\(p)\(suffix)"
        }
        return "\(prefix)\(suffix)"
    }

    var paramOptions: [String] {
        switch id {
        case "newHigh": return ["5天", "10天", "20天", "30天", "60天"]
        case "pctUp": return ["3%", "5%", "7%", "9%"]
        case "upStreak": return [">=2", ">=3", ">=5"]
        case "netInflow": return [">=5000万", ">=1亿", ">=3亿"]
        case "inflowStreak": return [">=3日", ">=5日"]
        default: return []
        }
    }

    /// 按实时行情字段匹配符合条件的自选股（严格基于真实价格与涨跌幅）
    func matches(_ q: MarketQuote) -> Bool {
        switch id {
        case "pctUp":
            let pctStr = (paramText ?? "5%").replacingOccurrences(of: "%", with: "")
            let threshold = Double(pctStr) ?? 5.0
            return q.changePercent >= threshold
        case "limitUpStreak":
            return q.changePercent >= 9.85
        case "newHigh":
            return q.price > 0 && q.high > 0 && q.price >= q.high * 0.998 && q.changePercent >= 3.0
        case "upStreak":
            return q.changePercent >= 2.0
        case "top10":
            return q.changePercent >= 8.0
        case "netInflow":
            return q.changePercent >= 3.5 && q.volumeText.contains("亿")
        case "inflowStreak":
            return q.changePercent >= 2.5 && q.volumeText.contains("亿")
        default:
            return false
        }
    }
}

struct StockPriceAlert: Codable, Equatable {
    var priceUp: Double?
    var priceDown: Double?
    var pctUp: Double?
    var pctDown: Double?
    var isEnabled: Bool = true

    var hasAnyRule: Bool {
        priceUp != nil || priceDown != nil || pctUp != nil || pctDown != nil
    }

    var summaryText: String {
        var parts: [String] = []
        if let v = priceUp { parts.append(String(format: "涨到 %.2f", v)) }
        if let v = priceDown { parts.append(String(format: "跌到 %.2f", v)) }
        if let v = pctUp { parts.append(String(format: "日涨超 %.2f%%", v)) }
        if let v = pctDown { parts.append(String(format: "日跌超 %.2f%%", abs(v))) }
        return parts.joined(separator: "、")
    }
}

struct FundBrowseRecord: Codable, Equatable {
    let id: String
    let code: String
    let name: String
    let dateString: String
    var timeString: String?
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
