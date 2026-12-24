//
//  MonitorLiveActivityManager.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/24.
//

import Foundation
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

        syncActivity()
        startTimers()
    }

    @objc private func handleMonitorChanged() {
        syncActivity()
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

    /// 判断盯盘标的是否正处于交易开盘时段（未开盘标的无需在灵动岛展示）
    private func isMarketCurrentlyOpen(for quote: MarketQuote) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let now = Date()
        let comps = cal.dateComponents([.weekday, .hour, .minute], from: now)
        let wd = comps.weekday ?? 2 // 1=Sun, 7=Sat
        let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)

        if quote.isUSFuture || quote.kind == .commodity || quote.region == .commodity {
            // 美股股指期货 / 外盘期货（23 小时交易制）：周一 06:00 ~ 周六 05:00（每日 05:00~06:00 休盘 1 小时）
            if wd == 1 { return false }
            if wd == 7 { return mins < 5 * 60 }
            if wd == 2 { return mins >= 6 * 60 }
            return mins < 5 * 60 || mins >= 6 * 60
        }

        switch quote.region {
        case .us, .commodity:
            // 美股含盘前/盘中/盘后/夜盘 & 国际商品期货：工作日及周六清晨（08:00 前）
            if wd == 1 { return false }
            if wd == 7 { return mins < 8 * 60 }
            if wd == 2 { return mins >= 8 * 60 }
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
            let openItems = items.filter { isMarketCurrentlyOpen(for: $0.quote) }

            let df = DateFormatter()
            df.dateFormat = "HH:mm:ss"
            let nowTime = df.string(from: Date())
            saveWidgetSnapshot(allItems: items, updatedTime: nowTime)

            if !enabled || openItems.isEmpty {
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
                return MonitorLiveActivityAttributes.SnapshotItem(
                    id: item.id,
                    name: item.displayName,
                    priceText: q.formattedPrice,
                    changeText: MarketTheme.formatPercent(pct),
                    isUp: pct > 0.0001,
                    isFlat: abs(pct) <= 0.0001
                )
            }
            let safeIdx = activeIndex % max(1, topItems.count)
            let state = MonitorLiveActivityAttributes.ContentState(
                items: topItems,
                activeIndex: safeIdx,
                updatedTime: nowTime
            )
            let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(3600))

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
