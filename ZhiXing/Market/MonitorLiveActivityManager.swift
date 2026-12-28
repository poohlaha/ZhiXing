//
//  MonitorLiveActivityManager.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/24.
//

import Foundation
import UIKit
#if canImport(ActivityKit)
    import ActivityKit
#endif
#if canImport(WidgetKit)
    import WidgetKit
#endif

/// 实时盯盘灵动岛（Dynamic Island）与锁屏 Live Activity 管理器
final class MonitorLiveActivityManager {
    static let shared = MonitorLiveActivityManager()

    private var isObserving = false
    private var rotateTimer: Timer?
    private var refreshTimer: Timer?
    private var activeIndex = 0
    private var sparkCache: [String: [Double]] = [:]
    private var sparkFetchingIds: Set<String> = []

    private init() {}

    func startObserving() {
        guard !isObserving else { return }
        isObserving = true

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMonitorChanged),
            name: FloatingMonitorStore.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )

        syncActivity()
        refreshWatchedQuotes()
        startTimers()
    }

    @objc private func handleMonitorChanged() {
        syncActivity()
    }

    @objc private func handleAppDidBecomeActive() {
        refreshWatchedQuotes()
        startTimers()
    }

    private func startTimers() {
        rotateTimer?.invalidate()
        rotateTimer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            let count = FloatingMonitorStore.shared.loadItems().count
            guard count > 1 else { return }
            self.activeIndex = (self.activeIndex + 1) % min(count, 4)
            self.syncActivity()
        }

        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            self?.refreshWatchedQuotes()
        }
    }

    private func refreshWatchedQuotes() {
        let items = FloatingMonitorStore.shared.loadItems()
        guard !items.isEmpty else { return }
        MarketService.shared.fetchLiveQuotes(for: items.map(\.quote)) { [weak self] latest in
            guard !latest.isEmpty else { return }
            FloatingMonitorStore.shared.updateQuotes(latest)
            self?.syncActivity()
        }
    }

    func syncActivity() {
        #if canImport(ActivityKit)
            if #available(iOS 16.2, *) {
                syncLiveActivityiOS16()
            }
        #endif
    }

    /// 杀掉 App 时立即结束灵动岛与锁屏实时活动，避免残留显示
    func endAllActivitiesImmediately() {
        rotateTimer?.invalidate()
        refreshTimer?.invalidate()
        #if canImport(ActivityKit)
            if #available(iOS 16.2, *) {
                let activities = Activity<MonitorLiveActivityAttributes>.activities
                guard !activities.isEmpty else { return }
                let sem = DispatchSemaphore(value: 0)
                Task.detached(priority: .userInitiated) {
                    for activity in activities {
                        await activity.end(nil, dismissalPolicy: .immediate)
                    }
                    sem.signal()
                }
                _ = sem.wait(timeout: .now() + 0.8)
            }
        #endif
    }

    /// 判断盯盘标的是否正处于交易开盘时段（严格按实时时钟与各交易所本地时区/节假日计算，不依赖可能过期的 customStatusText 缓存）
    private func isMarketCurrentlyOpen(for quote: MarketQuote) -> Bool {
        if quote.isSuspendedNow || quote.region.isMarketHoliday() { return false }
        if let st = quote.customStatusText, st.contains("停牌") {
            return false
        }

        let now = Date()
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let comps = cal.dateComponents([.weekday, .hour, .minute], from: now)
        let wd = comps.weekday ?? 2 // 1=Sun, 7=Sat
        let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)

        // 海外大盘指数（含伦敦富时100、欧股、美股大盘指数、日经225等）优先按交易所本地时区精确判断，
        // 避免 region == .commodity 的富时100/欧洲指数被误当成 23 小时外盘期货
        if let sched = quote.globalIndexSchedule {
            var localCal = Calendar(identifier: .gregorian)
            localCal.timeZone = TimeZone(identifier: sched.tzIdentifier) ?? .current
            let lc = localCal.dateComponents([.month, .day, .weekday, .hour, .minute], from: now)
            let lm = lc.month ?? 1
            let ld = lc.day ?? 1
            let isJapan = quote.region == .jp || sched.tzIdentifier == "Asia/Tokyo"
            // 元旦全球休市；欧美/港/韩圣诞节(12/25)与节礼日(12/26)休市，日本圣诞节正常开市
            if lm == 1 && ld == 1 {
                return false
            }
            if !isJapan && lm == 12 && (ld == 25 || ld == 26) {
                return false
            }
            let lwd = lc.weekday ?? 2
            guard lwd >= 2, lwd <= 6 else { return false }
            let lmins = (lc.hour ?? 0) * 60 + (lc.minute ?? 0)
            // 日本东证午休 11:30~12:30 JST（北京时间 10:30~11:30）
            if isJapan && lmins > 11 * 60 + 30 && lmins < 12 * 60 + 30 {
                return false
            }
            func parseHM(_ hm: String) -> Int {
                let p = hm.split(separator: ":").compactMap { Int($0) }
                return p.count == 2 ? p[0] * 60 + p[1] : 0
            }
            return lmins >= parseHM(sched.startHM) && lmins <= parseHM(sched.endHM)
        }

        if quote.isUSFuture || quote.kind == .commodity || quote.region == .commodity {
            // 美股股指期货 / 外盘期货（23 小时交易制）：周一 06:00 ~ 周六 05:00（每日 05:00~06:00 休盘 1 小时）
            if wd == 1 { return false }
            if wd == 7 { return mins < 5 * 60 }
            if wd == 2 { return mins >= 6 * 60 }
            return mins < 5 * 60 || mins >= 6 * 60
        }

        switch quote.region {
        case .us:
            var usCal = Calendar(identifier: .gregorian)
            usCal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
            let uc = usCal.dateComponents([.weekday, .hour, .minute], from: now)
            let uwd = uc.weekday ?? 2 // 1=Sun, 7=Sat
            let umins = (uc.hour ?? 0) * 60 + (uc.minute ?? 0)
            // 美股大盘指数（含标普100等权/纳斯达克/道琼斯/标普500）无盘前盘后夜盘，严格仅美东工作日 09:30~16:00 开盘
            if quote.kind == .index || quote.kind == .fund || quote.name.contains("指数") || quote.name.contains("标普") || quote.name.contains("纳斯达克") || quote.name.contains("道琼斯") || quote.name.contains("等权") {
                guard uwd >= 2, uwd <= 6 else { return false }
                return umins >= 9 * 60 + 30 && umins <= 16 * 60
            }
            // 美股个股：仅美东工作日盘前/盘中/盘后（04:00~20:00），避开休市时段显示收盘旧数据
            guard uwd >= 2, uwd <= 6 else { return false }
            return umins >= 4 * 60 && umins <= 20 * 60
        case .commodity:
            return true
        case .hk:
            guard wd >= 2, wd <= 6 else { return false }
            return (mins >= 9 * 60 + 30 && mins <= 12 * 60) || (mins >= 13 * 60 && mins <= 16 * 60)
        case .jp:
            guard wd >= 2, wd <= 6 else { return false }
            return (mins >= 8 * 60 && mins <= 10 * 60 + 30) || (mins >= 11 * 60 + 30 && mins <= 14 * 60 + 30)
        case .kr:
            guard wd >= 2, wd <= 6 else { return false }
            return mins >= 8 * 60 && mins <= 14 * 60 + 30
        default:
            // A 股 / 场内 ETF / 场外基金：09:30~11:30, 13:00~15:00
            guard wd >= 2, wd <= 6 else { return false }
            return (mins >= 9 * 60 + 30 && mins <= 11 * 60 + 30) || (mins >= 13 * 60 && mins <= 15 * 60)
        }
    }

    #if canImport(ActivityKit)
        @available(iOS 16.2, *)
        private func syncLiveActivityiOS16() {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
            let items = FloatingMonitorStore.shared.loadItems()
            let enabled = FloatingMonitorStore.shared.isEnabled
            let showIsland = FloatingMonitorStore.shared.showInDynamicIsland
            let showNotify = FloatingMonitorStore.shared.showInNotificationBar
            let openItems = items.filter { isMarketCurrentlyOpen(for: $0.quote) }

            let df = DateFormatter()
            df.dateFormat = "HH:mm:ss"
            let nowTime = df.string(from: Date())
            saveWidgetSnapshot(allItems: items, updatedTime: nowTime)

            if !enabled || (!showIsland && !showNotify) || openItems.isEmpty {
                Task {
                    for activity in Activity<MonitorLiveActivityAttributes>.activities {
                        await activity.end(nil, dismissalPolicy: .immediate)
                    }
                }
                return
            }

            let topItems: [MonitorLiveActivityAttributes.SnapshotItem] = Array(openItems.prefix(4)).map { item in
                let q = item.quote
                let pct = q.changePercent
                let rawSpark = sparkCache[item.id] ?? []
                let miniSpark: [Double]? = {
                    guard rawSpark.count >= 2 else { return nil }
                    let maxPts = 16
                    if rawSpark.count <= maxPts { return rawSpark }
                    let step = Double(rawSpark.count - 1) / Double(maxPts - 1)
                    return (0 ..< maxPts).map { rawSpark[Int(round(Double($0) * step))] }
                }()
                return MonitorLiveActivityAttributes.SnapshotItem(
                    id: item.id,
                    name: item.displayName,
                    priceText: q.formattedPrice,
                    changeText: MarketTheme.formatPercent(pct),
                    isUp: pct > 0.0001,
                    isFlat: abs(pct) <= 0.0001,
                    sparkline: miniSpark
                )
            }
            let safeIdx = activeIndex % max(1, topItems.count)
            let state = MonitorLiveActivityAttributes.ContentState(
                items: topItems,
                activeIndex: safeIdx,
                updatedTime: nowTime,
                showInDynamicIsland: showIsland,
                showInNotificationBar: showNotify
            )
            // 根据当前开盘标的缩短 staleDate（最长 5 分钟），避免收盘后灵动岛长时间滞留过期标的
            let staleAt: Date = {
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
                let hasOnlyCN = openItems.allSatisfy { $0.quote.region == .cnSH || $0.quote.region == .cnSZ || $0.quote.region == .fund }
                if hasOnlyCN {
                    var c = cal.dateComponents([.year, .month, .day], from: Date())
                    c.hour = 15; c.minute = 0; c.second = 5
                    if let close15 = cal.date(from: c), close15 > Date() {
                        return min(close15, Date().addingTimeInterval(300))
                    }
                }
                return Date().addingTimeInterval(300)
            }()
            let content = ActivityContent(state: state, staleDate: staleAt)

            if let existing = Activity<MonitorLiveActivityAttributes>.activities.first {
                Task {
                    await existing.update(content)
                }
            } else {
                let attr = MonitorLiveActivityAttributes(title: "实时盯盘")
                _ = try? Activity.request(attributes: attr, content: content, pushType: nil)
            }
        }

        /// 同步全部盯盘快照到共享存储并刷新桌面小组件（含精简分时曲线数据）
        @available(iOS 16.2, *)
        private func saveWidgetSnapshot(allItems: [FloatingMonitorItem], updatedTime: String) {
            func downsample(_ vals: [Double], maxPoints: Int = 24) -> [Double]? {
                guard vals.count >= 2 else { return nil }
                if vals.count <= maxPoints { return vals }
                let step = Double(vals.count - 1) / Double(maxPoints - 1)
                return (0 ..< maxPoints).map { vals[Int(round(Double($0) * step))] }
            }

            let capped = Array(allItems.prefix(12))
            let missing = capped.filter { (sparkCache[$0.id]?.count ?? 0) < 2 && !sparkFetchingIds.contains($0.id) }
            if !missing.isEmpty {
                for item in missing.prefix(6) {
                    sparkFetchingIds.insert(item.id)
                    let q = item.quote
                    MarketService.shared.fetchMinutePoints(for: q) { [weak self] candles in
                        guard let self else { return }
                        let vals = candles.map(\.close).filter { $0 > 0 }
                        if vals.count >= 2 {
                            self.sparkFetchingIds.remove(item.id)
                            self.sparkCache[item.id] = vals
                            self.syncActivity()
                        } else {
                            StockDetailService.shared.fetchChartCandles(for: q, period: .min) { [weak self] detailCandles in
                                guard let self else { return }
                                self.sparkFetchingIds.remove(item.id)
                                let detailVals = detailCandles.map(\.close).filter { $0 > 0 }
                                guard detailVals.count >= 2 else { return }
                                self.sparkCache[item.id] = detailVals
                                self.syncActivity()
                            }
                        }
                    }
                }
            }

            let snapshots: [MonitorLiveActivityAttributes.SnapshotItem] = capped.map { item in
                let q = item.quote
                let pct = q.changePercent
                let rawSpark = sparkCache[item.id] ?? []
                return MonitorLiveActivityAttributes.SnapshotItem(
                    id: item.id,
                    name: item.displayName,
                    priceText: q.formattedPrice,
                    changeText: MarketTheme.formatPercent(pct),
                    isUp: pct > 0.0001,
                    isFlat: abs(pct) <= 0.0001,
                    sparkline: downsample(rawSpark)
                )
            }
            let payload = MonitorLiveActivityAttributes.ContentState(
                items: snapshots,
                activeIndex: 0,
                updatedTime: updatedTime
            )
            if let data = try? JSONEncoder().encode(payload) {
                if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.personal.ZhiXing") {
                    try? data.write(to: groupURL.appendingPathComponent("monitor_snapshot.json"), options: .atomic)
                }
                if let shared = UserDefaults(suiteName: "group.com.personal.ZhiXing") {
                    shared.set(data, forKey: "ZhiXing.Widget.MonitorSnapshot.v1")
                    shared.synchronize()
                }
                #if targetEnvironment(simulator)
                    try? data.write(to: URL(fileURLWithPath: "/tmp/zhixing_monitor_snapshot.json"), options: .atomic)
                #endif
            }
            #if canImport(WidgetKit)
                WidgetCenter.shared.reloadAllTimelines()
            #endif
        }
    #endif
}
