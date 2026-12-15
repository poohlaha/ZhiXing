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
            // 09:15–11:32（含集合竞价）或 13:00–15:05
            return (mins >= 555 && mins <= 692) || (mins >= 780 && mins <= 905)

        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            guard weekday >= 2, weekday <= 6 else { return false }
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            // 09:00–12:02 或 13:00–16:10
            return (mins >= 540 && mins <= 722) || (mins >= 780 && mins <= 970)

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
            if weekday == 1 || weekday == 7 { return "休市 15:00" }
            if (mins >= 570 && mins <= 690) || (mins >= 780 && mins <= 900) {
                return String(format: "交易中 %02d-%02d %02d:%02d", comps.month ?? 1, comps.day ?? 1, comps.hour ?? 9, comps.minute ?? 30)
            }
            if mins > 690 && mins < 780 { return "午间休市" }
            if mins >= 555 && mins < 570 {
                return String(format: "盘前集合竞价中 %02d-%02d", comps.month ?? 1, comps.day ?? 1)
            }
            if mins < 555 { return "待开盘" }
            return "已收盘 15:00"

        case .hk:
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let comps = cal.dateComponents(in: tz, from: now)
            let weekday = comps.weekday ?? 2
            let mins = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            if weekday == 1 || weekday == 7 { return "休市 16:00" }
            if (mins >= 570 && mins <= 720) || (mins >= 780 && mins <= 960) { return "交易中" }
            if mins > 720 && mins < 780 { return "午间休市" }
            if mins >= 540 && mins < 570 {
                return String(format: "盘前集合竞价中 %02d-%02d", comps.month ?? 1, comps.day ?? 1)
            }
            if mins < 540 { return "待开盘" }
            return "已收盘 16:00"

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

struct MarketSector: Equatable {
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

enum MarketChannel: Int, CaseIterable {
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

struct MarketOverviewSnapshot {
    let mainNetInflowYi: Double
    let sentimentScore: Int
    let sentimentLabel: String
    let yesterdayLimitUpPct: Double
    let limitUpCount: Int
    let limitDownCount: Int
    /// 9 档分布：涨停、>5%、5~1%、1~0%、平盘、0~-1%、-1~-5%、<-5%、跌停
    let histogramCounts: [Int]
    let upTotal: Int
    let flatTotal: Int
    let downTotal: Int
    let totalVolumeYi: Double
    let volumeDeltaYi: Double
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
