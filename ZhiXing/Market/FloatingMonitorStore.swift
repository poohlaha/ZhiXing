//
//  FloatingMonitorStore.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/21.
//

import CoreGraphics
import Foundation

/// 悬浮盯盘球光波动画样式
enum FloatingMonitorRippleStyle: String, CaseIterable {
    case water
    case breathe
    case pulse
    case none

    var displayName: String {
        switch self {
        case .water: return "水波纹"
        case .breathe: return "呼吸光晕"
        case .pulse: return "双环脉冲"
        case .none: return "关闭光波"
        }
    }
}

/// 悬浮盯盘标的条目
struct FloatingMonitorItem: Codable, Equatable, Identifiable {
    let id: String
    var quote: MarketQuote
    var customName: String?

    var displayName: String {
        if let custom = customName?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        return quote.name
    }
}

/// 悬浮盯盘数据与位置持久化仓库
final class FloatingMonitorStore {
    static let shared = FloatingMonitorStore()

    static let didChangeNotification = Notification.Name("ZhiXing.FloatingMonitor.didChange")

    private static let itemsKey = "ZhiXing.FloatingMonitor.items.v1"
    private static let initializedKey = "ZhiXing.FloatingMonitor.initialized.v1"
    private static let posXKey = "ZhiXing.FloatingMonitor.posX.v1"
    private static let posYKey = "ZhiXing.FloatingMonitor.posY.v1"
    private static let enabledKey = "ZhiXing.FloatingMonitor.enabled.v1"
    private static let rippleStyleKey = "ZhiXing.FloatingMonitor.rippleStyle.v1"
    private static let showInIslandKey = "ZhiXing.FloatingMonitor.showInDynamicIsland.v1"
    private static let showInNotifyBarKey = "ZhiXing.FloatingMonitor.showInNotificationBar.v1"

    private init() {}

    /// 是否显示悬浮盯盘球（默认开启）
    var isEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: Self.enabledKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: Self.enabledKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.enabledKey)
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    /// 是否在灵动岛上显示（默认开启）
    var showInDynamicIsland: Bool {
        get {
            if UserDefaults.standard.object(forKey: Self.showInIslandKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: Self.showInIslandKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.showInIslandKey)
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    /// 是否在通知栏/锁屏实时活动显示（默认开启）
    var showInNotificationBar: Bool {
        get {
            if UserDefaults.standard.object(forKey: Self.showInNotifyBarKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: Self.showInNotifyBarKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.showInNotifyBarKey)
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    /// 悬浮球光波动画样式（默认水波纹）
    var rippleStyle: FloatingMonitorRippleStyle {
        get {
            guard let raw = UserDefaults.standard.string(forKey: Self.rippleStyleKey),
                  let style = FloatingMonitorRippleStyle(rawValue: raw)
            else { return .water }
            return style
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: Self.rippleStyleKey)
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    func loadItems() -> [FloatingMonitorItem] {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Self.itemsKey),
           let decoded = try? JSONDecoder().decode([FloatingMonitorItem].self, from: data)
        {
            return decoded
        }
        if !defaults.bool(forKey: Self.initializedKey) {
            defaults.set(true, forKey: Self.initializedKey)
            let seedIDs = ["sh000001", "usIXIC", "hkHSI", "jpN225"]
            let map = Dictionary(uniqueKeysWithValues: MarketService.shared.allIndicesCatalog.map { ($0.id, $0) })
            let seeded = seedIDs.compactMap { map[$0] }.map { FloatingMonitorItem(id: $0.id, quote: $0, customName: nil) }
            saveItems(seeded, notify: false)
            return seeded
        }
        return []
    }

    func saveItems(_ items: [FloatingMonitorItem], notify: Bool = true) {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: Self.itemsKey)
        }
        if notify {
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }

    func add(quote: MarketQuote, customName: String? = nil) {
        var items = loadItems()
        if let idx = items.firstIndex(where: { $0.id == quote.id }) {
            items[idx].quote = quote
            if let customName {
                items[idx].customName = customName
            }
        } else {
            items.append(FloatingMonitorItem(id: quote.id, quote: quote, customName: customName))
        }
        saveItems(items)
    }

    func updateCustomName(id: String, customName: String?) {
        var items = loadItems()
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].customName = (trimmed?.isEmpty == false) ? trimmed : nil
        saveItems(items)
    }

    func updateQuotes(_ latestQuotes: [MarketQuote]) {
        guard !latestQuotes.isEmpty else { return }
        let map = Dictionary(uniqueKeysWithValues: latestQuotes.map { ($0.id, $0) })
        var items = loadItems()
        var changed = false
        for i in items.indices {
            if let updated = map[items[i].id] {
                items[i].quote = updated
                changed = true
            }
        }
        if changed {
            saveItems(items, notify: false)
        }
    }

    func remove(at index: Int) {
        var items = loadItems()
        guard index >= 0, index < items.count else { return }
        items.remove(at: index)
        saveItems(items)
    }

    func move(from source: Int, to destination: Int) {
        var items = loadItems()
        guard source != destination,
              source >= 0, source < items.count,
              destination >= 0, destination < items.count
        else { return }
        let item = items.remove(at: source)
        items.insert(item, at: destination)
        saveItems(items)
    }

    /// 持久化悬浮按钮相对容器的归一化坐标 (0...1)，跨旋转/重启保留用户摆放习惯
    func loadSavedCenter() -> CGPoint? {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: Self.posXKey) != nil,
              defaults.object(forKey: Self.posYKey) != nil
        else { return nil }
        return CGPoint(x: defaults.double(forKey: Self.posXKey), y: defaults.double(forKey: Self.posYKey))
    }

    func saveCenter(_ normalized: CGPoint) {
        let defaults = UserDefaults.standard
        defaults.set(Double(normalized.x), forKey: Self.posXKey)
        defaults.set(Double(normalized.y), forKey: Self.posYKey)
    }
}
