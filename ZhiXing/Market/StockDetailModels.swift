//
//  StockDetailModels.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import UIKit

// MARK: - 图表枚举与设置

enum StockDetailChartPeriod: String, CaseIterable {
    case min = "分时"
    case fiveDay = "五日"
    case day = "日K"
    case week = "周K"
    case month = "月K"
    case quarter = "季K"
    case year = "年K"
    case m1 = "1分"
    case m5 = "5分"
    case m15 = "15分"
    case m30 = "30分"
    case m60 = "60分"

    var isIntraday: Bool {
        self == .min || self == .fiveDay
    }

    var isMinuteSub: Bool {
        switch self {
        case .m1, .m5, .m15, .m30, .m60: return true
        default: return false
        }
    }

    var isMoreSub: Bool {
        switch self {
        case .quarter, .year, .m1, .m5, .m15, .m30, .m60: return true
        default: return false
        }
    }

    /// 东方财富 klt 参数
    var eastMoneyKlt: Int {
        switch self {
        case .min, .fiveDay: return 1
        case .day: return 101
        case .week: return 102
        case .month, .quarter, .year: return 103
        case .m1: return 1
        case .m5: return 5
        case .m15: return 15
        case .m30: return 30
        case .m60: return 60
        }
    }
}

enum StockMainIndicator: String, CaseIterable {
    case ma = "MA"
    case boll = "BOLL"
    case ema = "EMA"
}

enum StockSubIndicator: String, CaseIterable {
    case volume = "成交量"
    case mainFlow = "主力资金"
    case kdj = "KDJ"
    case macd = "MACD"
    case rsi = "RSI"
    case wr = "WR"
    case dmi = "DMI"
    case cci = "CCI"
    case bias = "BIAS"

    static var portraitMenuCases: [StockSubIndicator] {
        [.volume, .mainFlow, .macd, .kdj]
    }

    static var fullscreenSidebarCases: [StockSubIndicator] {
        [.volume, .kdj, .macd, .rsi, .wr, .dmi, .cci, .bias]
    }
}

enum StockCandleStyle: String {
    case solid = "实心蜡烛"
    case hollow = "空心蜡烛"
}

enum StockAdjustType: Int {
    case qfq = 1
    case none = 0

    var title: String {
        self == .qfq ? "前复权" : "不复权"
    }
}

struct StockChartSettings {
    var showMA5 = true
    var showMA10 = true
    var showMA20 = true
    var candleStyle: StockCandleStyle = .solid
    var adjustType: StockAdjustType = .qfq
}

// MARK: - 盘口、AH 溢价与相关板块

struct StockOrderBookLevel {
    let price: Double
    let hands: Int
}

struct StockPankouDetail {
    var isLive: Bool
    var high: Double
    var open: Double
    var low: Double
    var prevClose: Double
    var volumeText: String
    var turnoverRateText: String
    var amountText: String
    var amplitudeText: String
    var peStaticText: String
    var epsText: String
    var peTTMText: String
    var bvpsText: String
    var floatSharesText: String
    var totalMarketCapText: String
    var floatMarketCapText: String
    var pbText: String
    var industryName: String
    var industryCode: String?
    var industryChangePct: Double
    var hkName: String?
    var hkCode: String?
    var hkPrice: Double?
    var hkChangePct: Double?
    var hkPremiumPct: Double?
    var ahSideLabel: String? // "港股" 或 "A股"
    var ahRatioTitle: String? // "港股折价" / "港股溢价" / "A股溢价"
    var ahPairQuoteId: String?
    var relatedETFId: String?
    var relatedETFName: String?
    var relatedETFChangePct: Double?
    var relatedETFWeightText: String?
    var bids: [StockOrderBookLevel] = [] // 买1 ~ 买5
    var asks: [StockOrderBookLevel] = [] // 卖1 ~ 卖5
    var mainNetInflow: Double
    var superLargeNet: Double
    var largeNet: Double
    var mediumNet: Double
    var smallNet: Double
    var mainInflow: Double
    var mainOutflow: Double
    var retailInflow: Double
    var retailOutflow: Double
    // 扩展字段：停牌状态、52周高低、美股指数涨跌家数、场内 ETF 实时盘口与净值指标
    var isSuspended: Bool = false
    var fiftyTwoWeekHigh: Double?
    var fiftyTwoWeekLow: Double?
    var indexUpCount: Int?
    var indexFlatCount: Int?
    var indexDownCount: Int?
    var etfScaleText: String?
    var etfPremiumPct: Double?
    var etfUnitNavText: String?
    var etfAccNavText: String?
    var etfSharesText: String?
    var etfIOPVText: String?
    var etfTrackIndexId: String?
    var etfTrackIndexName: String?
    var etfTrackIndexPct: Double?
    var etfTrackErrorText: String?
}

/// 实时逐笔成交明细（图3：时间倒序，买红/卖绿/中性灰）
struct StockTickItem {
    let time: String // "13:52"
    let price: Double
    let hands: Int
    let direction: String // "B" / "S" / "M"
}

/// 美股盘前 / 盘后 / 夜盘可展开实时行情条（图5）
struct USExtendedSessionRow {
    let sessionTag: String // "盘前" / "盘后" / "夜盘"
    let price: Double
    let change: Double
    let changePercent: Double
    let timeText: String // "20:00 美东" / "01:03 美东"
    let high: Double
    let low: Double
    let amountText: String
    let volumeText: String
}

/// 跨市场联动报价（图5：如韩股报价 / 港股报价 / 台股报价 / 美股报价）
struct CrossMarketQuoteLink {
    let marketTitle: String
    let targetQuote: MarketQuote
    let priceText: String
    let changePercent: Double
}

struct StockBoardChip {
    let code: String
    let name: String
    let changePct: Double
}

struct QuickMarketPopupItem {
    let key: String
    let tabTitle: String
    let name: String
    let secID: String
    var price: Double
    var change: Double
    var changePct: Double
    var prevClose: Double
    var points: [MarketCandle]
}

// MARK: - 资金流向

struct StockIntradayFlowPoint {
    let time: String
    let mainNetYi: Double
    let pricePct: Double
}

struct StockDayFlowBar {
    let date: String
    let mainNetYi: Double
}

struct StockCapitalFlowSnapshot {
    let mainInflowYi: Double
    let mainOutflowYi: Double
    let retailInflowYi: Double
    let retailOutflowYi: Double
    let superLargeYi: Double
    let largeYi: Double
    let mediumYi: Double
    let smallYi: Double
    let intradayPoints: [StockIntradayFlowPoint]
    let recent20Days: [StockDayFlowBar]

    var mainNetYi: Double { mainInflowYi - mainOutflowYi }

    var mainRatioPct: Double {
        let total = mainInflowYi + mainOutflowYi + retailInflowYi + retailOutflowYi
        guard total > 0.0001 else { return 50.0 }
        return ((mainInflowYi + mainOutflowYi) / total) * 100.0
    }
}

// MARK: - 动态（新闻 / 公告 / 研报）

struct StockDynamicArticle {
    let title: String
    let source: String
    let dateText: String
    let tag: String
    let summary: String
    let urlString: String?
    let ratingText: String?
    let targetPrice: Double?
}

struct StockReportStats {
    let buyCount: Int
    let overweightCount: Int
    let neutralCount: Int
    let underweightCount: Int
    let sellCount: Int
    let targetLow: Double
    let targetAvg: Double
    let targetHigh: Double
    let featuredCards: [StockDynamicArticle]

    var totalCount: Int {
        buyCount + overweightCount + neutralCount + underweightCount + sellCount
    }
}

// MARK: - 简况（基本信息 / 财务分析 / 股本股东 / 题材概念）

struct StockMainBizSlice {
    let name: String
    let ratioPct: Double
    let revenueText: String
}

struct StockPeerItem {
    let rank: Int
    let name: String
    let code: String
    let valueText: String
    let numericValue: Double
    let isCurrentStock: Bool
}

struct StockExecutiveItem {
    let name: String
    let title: String
    let sharesText: String
}

struct StockFinancialPeriodSummary {
    let period: String
    let revenueText: String
    let revenueYoY: Double
    let netProfitText: String
    let netProfitYoY: Double
    let epsText: String
    let epsYoY: Double
    let grossMargin: Double
    let netMargin: Double
    let roe: Double
    let debtRatio: Double
    let cashFlowPerShare: Double
}

struct StockDividendItem {
    let planText: String
    let exDateText: String
}

struct StockFinancingSummary {
    let totalDividendText: String
    let totalFinancingText: String
    let dividendCountText: String
    let divFinRatioText: String
    let latestDate: String
    let latestAmount: String
    let latestPrice: String
    let latestDiscount: String
}

struct StockFinancialPdfYearRow {
    let year: String
    let q1Url: String?
    let midUrl: String?
    let q3Url: String?
    let annualUrl: String?
}

struct StockShareholderCountPoint {
    let date: String
    let countWan: Double
    let changePct: Double
    let price: Double
}

struct StockTopShareholderItem {
    let name: String
    let sharesText: String
    let ratioText: String
    let changeText: String
    let changeDirection: Int // 1 up/new, -1 down, 0 flat
}

struct StockInstHoldingItem {
    let category: String // "fund", "social", "foreign", "other"
    let name: String
    let sharesText: String
    let ratioText: String
}

struct StockConceptDetailItem {
    let name: String
    let changePct: Double
    let similarityPct: Int
    let logicText: String
    let relatedStocks: [(name: String, priceText: String, pctText: String, isUp: Bool)]
}

struct StockProfileSnapshot {
    // 基本信息
    let fullName: String
    let exchangeName: String
    let address: String
    let introText: String
    let listDate: String
    let issuePriceText: String
    let sinceIpoChangeText: String
    let industryName: String
    let industryChangePct: Double
    let industryRankText: String
    let mainBizPeriods: [String]
    let mainBizByProduct: [String: [StockMainBizSlice]]
    let mainBizByIndustry: [StockMainBizSlice]
    let mainBizByRegion: [StockMainBizSlice]
    let peerMarketCapList: [StockPeerItem]
    let peerChangePctList: [StockPeerItem]
    let executives: [StockExecutiveItem]

    // 财务分析
    let financialPeriods: [StockFinancialPeriodSummary]
    let peHistory: [Double]
    let pbHistory: [Double]
    let psHistory: [Double]
    let dividends: [StockDividendItem]
    let financing: StockFinancingSummary
    let reportPdfRows: [StockFinancialPdfYearRow]

    // 股本股东
    let totalSharesText: String
    let floatSharesText: String
    let floatRatioPct: Double
    let restrictedSharesText: String
    let restrictedRatioPct: Double
    let shareholderCounts: [StockShareholderCountPoint]
    let controllingShareholder: String
    let controllingRatioText: String
    let actualController: String
    let actualControllerRatioText: String
    let topFloatDate: String
    let topFloatSummary: String
    let topFloatHolders: [StockTopShareholderItem]
    let topFloatExited: [StockTopShareholderItem]
    let topAllSummary: String
    let topAllHolders: [StockTopShareholderItem]
    let topAllExited: [StockTopShareholderItem]
    let instHoldSummary: String
    let instHoldItems: [StockInstHoldingItem]

    /// 题材概念
    let concepts: [StockConceptDetailItem]
}

// MARK: - 1图看懂聚合模型

struct StockFinanceRadarDim {
    let name: String
    let grade: String
    let summary: String
    let bars: [(beatText: String, metricText: String, percent: Double)]
}

struct StockOneChartSnapshot {
    let tagline: String
    let fiveDayChangePct: Double
    let quadrantStrengths: [Int] // 1..3 for 公司经营/行业动向/题材热点/行情推动
    let quadrantBullets: [[String]]
    let financeRankLabel: String
    let financeDims: [StockFinanceRadarDim]
    let popularityRank: Int
    let popularityScore: Double
    let indexName: String
    let indexSimilarityPct: Double
    let valuationZoneText: String
}

// MARK: - ETF 持仓（前10大重仓个股）

struct StockETFHoldingItem {
    let code: String
    let name: String
    let marketCode: String
    let weightPct: Double
    let changePct: Double?
    let weightChangeType: String
    let weightChangePct: Double?
    let linkedQuote: MarketQuote?
}

struct StockETFHoldingsSnapshot {
    let reportDate: String
    let holdings: [StockETFHoldingItem]

    var top10WeightSum: Double {
        holdings.prefix(10).reduce(0) { $0 + $1.weightPct }
    }

    var concentrationLabel: String {
        let total = top10WeightSum
        if total >= 60 { return "集中度较高" }
        if total >= 30 { return "集中度适中" }
        return "集中度较分散"
    }
}

// MARK: - ETF 简况（业绩回顾 / 基金信息 / 基金经理 / 持仓分布）

struct StockETFPeriodReturnItem {
    let key: String // Z, Y, 3Y, 6Y, 1N, 2N, 3N, 5N, 10N, LN, JN
    let shortLabel: String // 近1周
    let fullLabel: String // 近一周
    let returnPct: Double?
    let peerAvgPct: Double?
    let rank: Int?
    let peerTotal: Int?

    var ratingText: String? {
        guard let r = rank, let t = peerTotal, t > 0 else { return nil }
        let ratio = Double(r) / Double(t)
        if ratio <= 0.25 { return "优秀" }
        if ratio <= 0.50 { return "良好" }
        if ratio <= 0.75 { return "一般" }
        return "较差"
    }
}

struct StockETFNavHistoryItem {
    let date: String
    let unitNav: Double
    let accNav: Double
    let dailyChangePct: Double?
}

struct StockETFProfileSnapshot {
    let periodReturns: [StockETFPeriodReturnItem]
    let navHistory: [StockETFNavHistoryItem]
    let fullName: String
    let establishDate: String
    let investType: String
    let latestSharesText: String
    let latestScaleText: String
    let fundCompany: String
    let custodianBank: String
    let managers: [FundManagerProfile]
    let assetDate: String
    let assetSlices: [FundAssetSlice]
    let industryDate: String
    let industries: [FundIndustryItem]
}
