//
//  MarketModels.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 颜色与深浅色主题

enum MarketTheme {
    /// 涨跌配色（支持红涨绿跌 / 绿涨红跌全局切换）
    static var upColor: UIColor {
        let greenUp = MarketStore.shared.isGreenUp
        return UIColor { trait in
            if greenUp {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 1)
                    : UIColor(red: 0.09, green: 0.63, blue: 0.35, alpha: 1)
            } else {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 1.0, green: 0.36, blue: 0.36, alpha: 1)
                    : UIColor(red: 0.90, green: 0.27, blue: 0.27, alpha: 1)
            }
        }
    }

    static var downColor: UIColor {
        let greenUp = MarketStore.shared.isGreenUp
        return UIColor { trait in
            if greenUp {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 1.0, green: 0.36, blue: 0.36, alpha: 1)
                    : UIColor(red: 0.90, green: 0.27, blue: 0.27, alpha: 1)
            } else {
                return trait.userInterfaceStyle == .dark
                    ? UIColor(red: 0.13, green: 0.77, blue: 0.37, alpha: 1)
                    : UIColor(red: 0.09, green: 0.63, blue: 0.35, alpha: 1)
            }
        }
    }

    static var upSoftBackground: UIColor {
        upColor.withAlphaComponent(0.12)
    }

    static var downSoftBackground: UIColor {
        downColor.withAlphaComponent(0.12)
    }

    static var pageBackground: UIColor {
        .systemGroupedBackground
    }

    static var cardBackground: UIColor {
        .secondarySystemGroupedBackground
    }

    static var softFill: UIColor {
        .tertiarySystemFill
    }

    static var primaryColor: UIColor {
        AppTheme.primaryColor
    }

    static var primarySoftBackground: UIColor {
        AppTheme.primaryColor.withAlphaComponent(0.14)
    }

    static func changeColor(for value: Double) -> UIColor {
        if value > 0.0001 { return upColor }
        if value < -0.0001 { return downColor }
        return .secondaryLabel
    }

    static func changeSoftBackground(for value: Double) -> UIColor {
        if value > 0.0001 { return upSoftBackground }
        if value < -0.0001 { return downSoftBackground }
        return softFill
    }

    static func formatPercent(_ value: Double) -> String {
        let sign = value > 0 ? "+" : ""
        return String(format: "%@%.2f%%", sign, value)
    }

    static func formatSigned(_ value: Double, decimals: Int = 2) -> String {
        let sign = value > 0 ? "+" : ""
        return String(format: "%@%.\(decimals)f", sign, value)
    }
}

// MARK: - 核心标的类型与行情模型

enum MarketItemKind: String, Codable {
    case stock
    case fund
    case index
    case commodity
}

enum MarketRegion: String, Codable {
    case cnSH
    case cnSZ
    case hk
    case us
    case jp
    case kr
    case fund
    case commodity

    var badgeText: String {
        switch self {
        case .cnSH: return "沪"
        case .cnSZ: return "深"
        case .hk: return "港"
        case .us: return "美"
        case .jp: return "日"
        case .kr: return "韩"
        case .fund: return "基"
        case .commodity: return "全球"
        }
    }

    var badgeTint: UIColor {
        switch self {
        case .cnSH, .cnSZ: return MarketTheme.primaryColor
        case .hk: return .systemOrange
        case .us: return .systemBlue
        case .jp: return .systemIndigo
        case .kr: return .systemPink
        case .fund: return .systemTeal
        case .commodity: return .systemYellow
        }
    }

    /// 判断当前是否处于该市场的实时交易时段（用于自动轮询刷新，休市自动停止省电）
    func isTradingNow(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        switch self {
        case .cnSH, .cnSZ, .fund:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 09:15–11:30（含集合竞价）或 13:00–14:59（15:00:00 准时收盘）
            return (mins >= 555 && mins <= 690) || (mins >= 780 && mins < 900)

        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 09:00–12:00 或 13:00–16:08（含收市竞价）
            return (mins >= 540 && mins <= 720) || (mins >= 780 && mins < 968)

        case .us:
            let tz = TimeZone(identifier: "America/New_York") ?? TimeZone(secondsFromGMT: -5 * 3600)!
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 美东 04:00–20:00（覆盖盘前、盘中与盘后）
            return mins >= 240 && mins <= 1200

        case .jp:
            let tz = TimeZone(identifier: "Asia/Tokyo") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return (mins >= 540 && mins <= 692) || (mins >= 750 && mins <= 935)

        case .kr:
            let tz = TimeZone(identifier: "Asia/Seoul") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 首尔 09:00–15:30
            return mins >= 540 && mins <= 930

        case .commodity:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            return weekday >= 2 && weekday <= 6
        }
    }

    /// 判断当前是否处于盘前集合竞价时段（沪深京 09:15–09:30，港股 09:00–09:30）
    func isPreMarketCallAuction(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        switch self {
        case .cnSH, .cnSZ:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 555 && mins < 570

        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins >= 540 && mins < 570

        default:
            return false
        }
    }

    /// 判断当前是否处于工作日开盘前（含待开盘与盘前集合竞价，即尚未进入 09:30 连续竞价）
    func isBeforeContinuousOpen(now: Date = Date()) -> Bool {
        let cal = Calendar(identifier: .gregorian)
        switch self {
        case .cnSH, .cnSZ:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins < 570

        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            return mins < 570

        default:
            return false
        }
    }

    /// 自动根据当前当地时间（含美东时区自动夏令时）生成交易/收盘状态文案
    func currentSessionStatusText(now: Date = Date()) -> String {
        switch self {
        case .cnSH, .cnSZ:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let md = String(format: "%02d-%02d", comps.month ?? 1, comps.day ?? 1)
            if weekday == 1 || weekday == 7 { return "休市 \(md)" }
            if (mins >= 570 && mins <= 690) || (mins >= 780 && mins < 897) {
                return String(format: "交易中 %@ %02d:%02d", md, comps.hour ?? 9, comps.minute ?? 30)
            }
            if mins >= 897 && mins < 900 {
                return String(format: "收盘竞价中 %@ %02d:%02d", md, comps.hour ?? 14, comps.minute ?? 57)
            }
            if mins > 690 && mins < 780 { return "午间休市" }
            if mins >= 555 && mins < 570 {
                return "盘前集合竞价中 \(md)"
            }
            if mins < 555 { return "待开盘" }
            return "已收盘 \(md)"

        case .hk:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let md = String(format: "%02d-%02d", comps.month ?? 1, comps.day ?? 1)
            if weekday == 1 || weekday == 7 { return "休市 \(md)" }
            if (mins >= 570 && mins <= 720) || (mins >= 780 && mins < 960) {
                return String(format: "交易中 %@ %02d:%02d", md, comps.hour ?? 9, comps.minute ?? 30)
            }
            if mins >= 960 && mins < 968 {
                return String(format: "收市竞价中 %@ %02d:%02d", md, comps.hour ?? 16, comps.minute ?? 0)
            }
            if mins > 720 && mins < 780 { return "午间休市" }
            if mins >= 540 && mins < 570 {
                return "盘前集合竞价中 \(md)"
            }
            if mins < 540 { return "待开盘" }
            return "已收盘 \(md)"

        case .us:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "America/New_York") ?? TimeZone(secondsFromGMT: -5 * 3600)!
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            if weekday == 1 || weekday == 7 { return "已收盘 美东16:00" }
            if mins >= 570 && mins <= 960 { return "交易中 美东" }
            if mins >= 240 && mins < 570 { return "盘前 美东" }
            if mins > 960 && mins <= 1200 { return "盘后 美东" }
            return "已收盘 美东16:00"

        case .jp:
            return isTradingNow(now: now) ? "交易中 东京" : "已收盘 东京15:30"

        case .kr:
            return isTradingNow(now: now) ? "交易中 首尔" : "已收盘 首尔15:30"

        case .fund:
            return "净值估算 15:00"

        case .commodity:
            return "全球实时"
        }
    }
}

struct MarketQuote: Codable, Equatable, Identifiable {
    /// 腾讯接口代码或基金唯一标识，如 `sh000001` / `hk00700` / `usNVDA` / `fund_005827`
    let id: String
    let code: String
    let name: String
    let shortName: String
    let kind: MarketItemKind
    let region: MarketRegion
    var price: Double
    var prevClose: Double
    var open: Double
    var high: Double
    var low: Double
    var change: Double
    var changePercent: Double
    var volumeText: String
    var turnoverRateText: String
    var peText: String
    var marketCapText: String
    var customStatusText: String?

    var statusText: String {
        customStatusText ?? region.currentSessionStatusText()
    }

    var priceDecimals: Int {
        kind == .fund ? 4 : 2
    }

    var formattedPrice: String {
        String(format: "%.\(priceDecimals)f", price)
    }
}

struct MarketHolding: Codable, Equatable {
    let itemId: String
    var shares: Double
    var costPrice: Double
}

struct MarketSector: Codable, Equatable {
    let id: String
    let name: String
    let changePercent: Double
    let leadStockName: String
    let leadStockChange: Double
    let upCount: Int
    let downCount: Int
    let mainNetInflowYi: Double
    let category: MarketChannel
}

enum MarketSectorRankCategory: Int, CaseIterable {
    case all = 0
    case industry = 1
    case concept = 2
    case area = 3

    var title: String {
        switch self {
        case .all: return "全部"
        case .industry: return "行业"
        case .concept: return "概念"
        case .area: return "地域"
        }
    }

    var clsTypes: [String] {
        switch self {
        case .all: return ["industry", "concept", "area"]
        case .industry: return ["industry"]
        case .concept: return ["concept"]
        case .area: return ["area"]
        }
    }
}

struct MarketSectorRankItem: Equatable {
    let code: String
    let displayCode: String
    let name: String
    let changePercent: Double
    let mainNetInflowYi: Double
    let upCount: Int
    let downCount: Int
    let limitUpCount: Int
    let leadStockName: String
    let leadStockChangePercent: Double

    func toMarketSector() -> MarketSector {
        MarketSector(
            id: code,
            name: name,
            changePercent: changePercent,
            leadStockName: leadStockName.isEmpty ? name : leadStockName,
            leadStockChange: leadStockChangePercent,
            upCount: upCount,
            downCount: downCount,
            mainNetInflowYi: mainNetInflowYi,
            category: .stock
        )
    }
}

struct MarketMovementStock: Codable, Equatable {
    let id: String
    let name: String
    let changePercent: Double
}

struct MarketMovementEvent: Codable, Equatable {
    let id: String
    let timeText: String
    /// 相对 09:30 的交易分钟偏移（0 = 09:30, 120 = 11:30/13:00, 240 = 15:00）
    let minuteOffset: Int
    let sectorName: String
    let sectorChangePercent: Double
    let content: String
    let stocks: [MarketMovementStock]
}

enum MarketCNBoardFilter: Int, CaseIterable {
    case all = 0
    case mainBoard = 1
    case chiNext = 2
    case star = 3
    case bse = 4

    var title: String {
        switch self {
        case .all: return "全部"
        case .mainBoard: return "沪深主板"
        case .chiNext: return "创业板"
        case .star: return "科创板"
        case .bse: return "北交所"
        }
    }
}

struct MarketCNRankItem: Equatable {
    let quote: MarketQuote
    let isStarBoard: Bool
    let min5Pct: Double
    let turnoverRatio: Double
    let amountYi: Double
    let mainNetFlowWan: Double?
    let marketCapYi: Double
    let floatCapYi: Double
    let peRatio: Double
    let pbRatio: Double
    let amplitudePct: Double
    let day5Pct: Double?
    let day20Pct: Double?
    let day60Pct: Double?
    let day120Pct: Double?
    let day250Pct: Double?
    let ytdPct: Double?
}

enum MarketETFCategory: Int, CaseIterable {
    case all = 0
    case cn = 1
    case crossBorder = 2
    case bond = 3
    case commodity = 4
    case money = 5

    var title: String {
        switch self {
        case .all: return "全部"
        case .cn: return "沪深"
        case .crossBorder: return "跨境"
        case .bond: return "债券"
        case .commodity: return "商品"
        case .money: return "货币"
        }
    }

    static func classify(code: String, name: String) -> MarketETFCategory {
        let digits = code.components(separatedBy: ".").first ?? code
        let n = name
        if n.contains("货币") || n.contains("添益") || n.contains("日利") || n.contains("快线") || n.contains("现金") || n.contains("理财")
            || (digits >= "511600" && digits <= "511999")
        {
            return .money
        }
        if n.contains("债") || n.contains("存单") || n.contains("城投") || n.contains("国开") || n.contains("政金") || n.contains("利率") || n.contains("信用")
            || (digits >= "511010" && digits <= "511599")
            || digits == "159649" || digits == "159650" || digits == "159651" || digits == "159816"
        {
            return .bond
        }
        if n.contains("黄金") || n.contains("金ETF") || n.contains("白银") || n.contains("豆粕") || n.contains("有色期货") || n.contains("能源化工") || n.contains("原油") || n.contains("商品")
            || (digits >= "518800" && digits <= "518899")
            || digits == "159934" || digits == "159937" || digits == "159980" || digits == "159981" || digits == "159985"
        {
            return .commodity
        }
        if n.contains("港") || n.contains("恒生") || n.contains("H股") || n.contains("纳指") || n.contains("纳斯达克")
            || n.contains("标普") || n.contains("日经") || n.contains("德国") || n.contains("法国") || n.contains("沙特")
            || n.contains("东南亚") || n.contains("亚太") || n.contains("美国") || n.contains("道琼斯") || n.contains("中概")
            || n.contains("跨境") || n.contains("QDII") || n.contains("香港") || n.contains("东证") || n.contains("泛欧")
            || (digits >= "513000" && digits <= "513999")
            || (digits >= "520000" && digits <= "520999")
        {
            return .crossBorder
        }
        return .cn
    }
}

struct MarketETFRankItem: Equatable {
    let quote: MarketQuote
    let category: MarketETFCategory
    let min5Pct: Double
    let premiumRate: Double
    let amountYi: Double
    let fundScaleYi: Double
    let day5Pct: Double
    let day20Pct: Double
    let day60Pct: Double
    let day120Pct: Double?
    let day250Pct: Double?
    let ytdPct: Double
    let indexGroupKey: String

    /// 提取跟踪指数名称分组键（如「半导体设备ETF易方达」「半导体设备ETF国泰」均归入「半导体设备」）
    static func makeIndexGroupKey(from name: String) -> String {
        let upper = name.uppercased()
        if let range = upper.range(of: "ETF") {
            let prefix = String(name[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !prefix.isEmpty {
                return prefix
            }
        }
        return name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct MarketUSRankItem: Equatable {
    let quote: MarketQuote
    /// 成交额（亿美元）
    let amountYi: Double
    /// 总市值（亿美元，nil 表示 ETF 无市值展示「--」）
    let marketCapYi: Double?
    /// 持有该股票占比最高的关联 ETF（"-" 表示无）
    let relatedETF: String
}

/// 美股首页指数条自定义股票持久化存储（四大指数固定不可删改，自定义美股支持添加、删除、拖拽排序）
final class MarketUSCustomStore {
    static let shared = MarketUSCustomStore()
    static let didChangeNotification = Notification.Name("MarketUSCustomStocksDidChange")

    private let storageKey = "zhixing_us_custom_stocks_v1"

    private init() {}

    func loadCustomQuotes() -> [MarketQuote] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([MarketQuote].self, from: data)
        else { return [] }
        return decoded
    }

    func saveCustomQuotes(_ quotes: [MarketQuote]) {
        if let data = try? JSONEncoder().encode(quotes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    func add(_ quote: MarketQuote) {
        var list = loadCustomQuotes()
        guard !list.contains(where: { $0.id == quote.id }) else { return }
        list.append(quote)
        saveCustomQuotes(list)
    }

    func remove(id: String) {
        var list = loadCustomQuotes()
        list.removeAll { $0.id == id }
        saveCustomQuotes(list)
    }
}

enum MarketChannel: Int, CaseIterable, Codable {
    case stock = 0
    case fund = 1
    case commodity = 2

    var title: String {
        switch self {
        case .stock: return "股票"
        case .fund: return "基金"
        case .commodity: return "黄金·期货·外汇"
        }
    }
}

struct MarketOverviewSnapshot: Codable {
    let mainNetInflowYi: Double
    let yesterdayMainNetInflowYi: Double?
    let sentimentScore: Int
    let sentimentLabel: String
    let yesterdayLimitUpPct: Double
    let limitUpCount: Int
    let limitDownCount: Int
    /// 真实 11 档分布（财联社）或 9 档兜底
    let histogramCounts: [Int]
    let upTotal: Int
    let flatTotal: Int
    let downTotal: Int
    let totalVolumeYi: Double
    let volumeDeltaYi: Double
    /// 财联社预测今日三市总成交额（亿元）
    let predictedVolumeYi: Double?

    init(
        mainNetInflowYi: Double,
        yesterdayMainNetInflowYi: Double? = nil,
        sentimentScore: Int,
        sentimentLabel: String,
        yesterdayLimitUpPct: Double,
        limitUpCount: Int,
        limitDownCount: Int,
        histogramCounts: [Int],
        upTotal: Int,
        flatTotal: Int,
        downTotal: Int,
        totalVolumeYi: Double,
        volumeDeltaYi: Double,
        predictedVolumeYi: Double? = nil
    ) {
        self.mainNetInflowYi = mainNetInflowYi
        self.yesterdayMainNetInflowYi = yesterdayMainNetInflowYi
        self.sentimentScore = sentimentScore
        self.sentimentLabel = sentimentLabel
        self.yesterdayLimitUpPct = yesterdayLimitUpPct
        self.limitUpCount = limitUpCount
        self.limitDownCount = limitDownCount
        self.histogramCounts = histogramCounts
        self.upTotal = upTotal
        self.flatTotal = flatTotal
        self.downTotal = downTotal
        self.totalVolumeYi = totalVolumeYi
        self.volumeDeltaYi = volumeDeltaYi
        self.predictedVolumeYi = predictedVolumeYi
    }
}

struct MarketSentimentDetail {
    let tabTitle: String
    let score: Int
    let tag: String
    let rotationSpeed: Int
    let positionAdvice: String
    let interpretation: String
}

struct MarketCapitalDayBar {
    let date: String
    let netYi: Double
    let indexChangePct: Double
}

struct MarketHeatTile {
    let name: String
    let netYi: Double
    let changePct: Double
}

struct MarketCandle {
    let date: String
    let open: Double
    let close: Double
    let high: Double
    let low: Double
    let volume: Double
}

// MARK: - 基金深度详情模型

struct FundPerfPoint {
    let date: String
    let fundReturn: Double
    let peerReturn: Double
    let benchmarkReturn: Double
}

struct FundPerfRow {
    let period: String
    let changePct: Double
    let indexText: String
    let rankText: String
}

struct FundNavRow {
    let date: String
    let unitNav: Double
    let accNav: Double
    let dayChangePct: Double
}

struct FundAipRow {
    let period: String
    let normalReturnPct: Double
}

struct FundDividendRow {
    let regDate: String
    let payDate: String
    let planText: String
    let estimate10wText: String
    let announceDate: String
}

struct FundAssetSlice {
    let name: String
    let percent: Double
    let color: UIColor
}

struct FundIndustryItem {
    let name: String
    let percent: Double
    let color: UIColor
}

struct FundHoldingStock {
    let quote: MarketQuote
    let weightPct: Double
    let quarterDeltaText: String
}

struct FundHoldingBond {
    let name: String
    let tags: [String]
    let weightPct: Double
    let quarterDeltaText: String
}

struct FundQuarterHoldings {
    let quarterDate: String
    let assets: [FundAssetSlice]
    let industries: [FundIndustryItem]
    let stocks: [FundHoldingStock]
    let bonds: [FundHoldingBond]
}

struct FundScalePoint {
    let quarterDate: String
    let scaleYi: Double
}

struct FundNoticeItem {
    enum Category: String, CaseIterable {
        case all = "全部"
        case operation = "发行运作"
        case report = "定期报告"
        case other = "其他公告"
    }

    let date: String
    let category: Category
    let title: String
}

struct FundManagerManagedFund {
    let quote: MarketQuote
    let tags: [String]
    let threeYearPct: Double
    let tenureReturnPct: Double
}

struct FundManagerProfile {
    let id: String
    let name: String
    let avatarText: String
    let avatarColorHex: String
    let avatarURL: String?
    let shortBio: String
    let fullBio: String
    let focusType: String
    let experienceText: String
    let experienceShort: String
    let avgAnnualReturnText: String
    let avgAnnualReturnValue: Double?
    let currentFundTenureText: String
    let currentFundTenureRange: String
    let currentFundReturnPct: Double
    let totalScaleText: String
    let investmentDist: [(String, String, Bool)]
    let managedFunds: [FundManagerManagedFund]
}

struct FundManagerTenure {
    let rangeText: String
    let durationText: String
    let periodReturnPct: Double
    let managerIds: [String]
    let isCurrent: Bool
}

struct FundRuleFeeRow {
    let condition: String
    let originalText: String?
    let discountedText: String
}

struct FundDetailBundle {
    let quote: MarketQuote
    let fundTypeText: String
    let riskLevelText: String
    let oneYearPct: Double
    let threeYearPct: Double
    let navDateText: String
    /// 单日限额（nil 表示不限额）
    let dailyQuotaYuan: Int?
    let maxDrawdownPct: Double
    let drawdownRecoveryText: String
    let perfSeries: [FundPerfPoint]
    let perfRows: [FundPerfRow]
    let navRows: [FundNavRow]
    let aipRows: [FundAipRow]
    let recentOneYearDividendSummary: String
    let dividendRows: [FundDividendRow]
    let quarters: [FundQuarterHoldings]
    let establishedDate: String
    let establishedAgeText: String
    let fullName: String
    let managerCompany: String
    let custodianBank: String
    let investmentPhilosophy: String
    let scaleYi: Double
    let scaleDeltaYi: Double
    let scaleHistory: [FundScalePoint]
    let individualHolderPct: Double
    let institutionHolderPct: Double
    let totalSharesYi: Double
    let individualSharesYi: Double
    let holderUpdateDate: String
    let notices: [FundNoticeItem]
    let currentManagers: [FundManagerProfile]
    let tenureHistory: [FundManagerTenure]
    let buyConfirmDate: String
    let buyProfitDate: String
    let buyFeeDiscountText: String
    let buyFeeRows: [FundRuleFeeRow]
    let sellFeeRows: [FundRuleFeeRow]
}
