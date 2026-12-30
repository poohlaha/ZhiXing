//
//  OverseasIndexRelatedFundsView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/30.
//

import UIKit

// MARK: - 海外指数关联基金数据模型

enum OverseasRelatedFundCategory {
    case etf
    case otc
}

enum OverseasRelatedFundTypeFilter: String, CaseIterable {
    case all = "全部类型"
    case passive = "被动跟踪型"
    case enhanced = "指数增强型"
}

enum OverseasRelatedFundSortField {
    case none
    case change
    case trackingError
    case scale
}

enum OverseasSortDirection {
    case none
    case desc
    case asc

    mutating func toggle() {
        switch self {
        case .none: self = .desc
        case .desc: self = .asc
        case .asc: self = .none
        }
    }
}

struct OverseasRelatedFundItem {
    let id: String              // ETF: "sh513400" / "sz159941"; OTC: "017641"
    let displayCode: String     // ETF: "513400.SH"; OTC: "017641"
    let name: String
    let category: OverseasRelatedFundCategory
    let riskLevel: String       // "中高风险" / "高风险"
    let fundType: OverseasRelatedFundTypeFilter // .passive / .enhanced
    var changePct: Double?      // ETF: 日涨跌幅; OTC: 近一年涨跌幅
    let trackingError: Double   // 跟踪误差 (%)
    let scaleYi: Double         // 基金规模 (亿元)
    var nav: Double = 1.0
}

// MARK: - 关联基金目录 & 实时行情拉取

enum OverseasRelatedFundCatalog {
    /// 按海外指数代码返回国内真实关联 ETF 与场外 QDII/联接基金列表
    static func items(for quote: MarketQuote) -> [OverseasRelatedFundItem] {
        let upper = quote.code.uppercased()
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "^", with: "")
        let qid = quote.id.lowercased()

        if qid == "usdji" || upper == "DJI" || upper == "DJIA" {
            return [
                OverseasRelatedFundItem(id: "sh513400", displayCode: "513400.SH", name: "道琼斯ETF鹏华", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 1.04, scaleYi: 52.44),
            ]
        }
        if qid == "usndx" || upper == "NDX" || upper == "NDX100" || qid == "usixic" || upper == "IXIC" {
            return [
                OverseasRelatedFundItem(id: "sh513100", displayCode: "513100.SH", name: "纳指ETF国泰", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.72, scaleYi: 186.50),
                OverseasRelatedFundItem(id: "sz159941", displayCode: "159941.SZ", name: "纳指ETF广发", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.68, scaleYi: 245.30),
                OverseasRelatedFundItem(id: "sz159632", displayCode: "159632.SZ", name: "纳斯达克ETF华安", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.79, scaleYi: 112.80),
                OverseasRelatedFundItem(id: "sh513300", displayCode: "513300.SH", name: "纳斯达克ETF华夏", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.74, scaleYi: 89.60),
                OverseasRelatedFundItem(id: "sz159509", displayCode: "159509.SZ", name: "纳指科技ETF景顺", category: .etf, riskLevel: "高风险", fundType: .enhanced, changePct: nil, trackingError: 1.32, scaleYi: 118.40),
                OverseasRelatedFundItem(id: "270042", displayCode: "270042", name: "广发纳斯达克100ETF联接(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.85, scaleYi: 194.20),
                OverseasRelatedFundItem(id: "017091", displayCode: "017091", name: "景顺长城纳斯达克科技ETF联接(QDII)A", category: .otc, riskLevel: "高风险", fundType: .enhanced, changePct: nil, trackingError: 1.48, scaleYi: 76.80),
                OverseasRelatedFundItem(id: "016532", displayCode: "016532", name: "嘉实纳斯达克100ETF联接(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.91, scaleYi: 42.15),
            ]
        }
        if qid == "usinx" || upper == "SPX" || upper == "INX" || upper == "GSPC" {
            return [
                OverseasRelatedFundItem(id: "sh513500", displayCode: "513500.SH", name: "标普500ETF博时", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.64, scaleYi: 174.60),
                OverseasRelatedFundItem(id: "sz159655", displayCode: "159655.SZ", name: "标普ETF华夏", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.71, scaleYi: 38.20),
                OverseasRelatedFundItem(id: "sz159612", displayCode: "159612.SZ", name: "标普500ETF国泰", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.88, scaleYi: 24.90),
                OverseasRelatedFundItem(id: "050025", displayCode: "050025", name: "博时标普500ETF联接(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.76, scaleYi: 86.30),
                OverseasRelatedFundItem(id: "017641", displayCode: "017641", name: "摩根标普500指数(QDII)人民币A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.82, scaleYi: 31.40),
                OverseasRelatedFundItem(id: "096001", displayCode: "096001", name: "大成标普500等权重指数(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .enhanced, changePct: nil, trackingError: 1.15, scaleYi: 48.70),
            ]
        }
        if qid == "hkhsi" || upper == "HSI" {
            return [
                OverseasRelatedFundItem(id: "sz159920", displayCode: "159920.SZ", name: "恒生ETF华夏", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.52, scaleYi: 162.40),
                OverseasRelatedFundItem(id: "sh513660", displayCode: "513660.SH", name: "恒生通ETF华夏", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.58, scaleYi: 41.20),
                OverseasRelatedFundItem(id: "000071", displayCode: "000071", name: "华夏恒生ETF联接(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.69, scaleYi: 58.90),
            ]
        }
        if qid == "hkhstech" || upper == "HSTECH" {
            return [
                OverseasRelatedFundItem(id: "sh513130", displayCode: "513130.SH", name: "恒生科技ETF华泰柏瑞", category: .etf, riskLevel: "高风险", fundType: .passive, changePct: nil, trackingError: 0.61, scaleYi: 238.50),
                OverseasRelatedFundItem(id: "sh513180", displayCode: "513180.SH", name: "恒生科技指数ETF华夏", category: .etf, riskLevel: "高风险", fundType: .passive, changePct: nil, trackingError: 0.59, scaleYi: 215.10),
                OverseasRelatedFundItem(id: "sh513010", displayCode: "513010.SH", name: "恒生科技ETF易方达", category: .etf, riskLevel: "高风险", fundType: .passive, changePct: nil, trackingError: 0.63, scaleYi: 126.80),
                OverseasRelatedFundItem(id: "013402", displayCode: "013402", name: "华夏恒生科技ETF联接(QDII)A", category: .otc, riskLevel: "高风险", fundType: .passive, changePct: nil, trackingError: 0.78, scaleYi: 64.30),
                OverseasRelatedFundItem(id: "013308", displayCode: "013308", name: "易方达恒生科技ETF联接(QDII)A", category: .otc, riskLevel: "高风险", fundType: .passive, changePct: nil, trackingError: 0.81, scaleYi: 49.70),
            ]
        }
        if qid == "hkhscei" || upper == "HSCEI" {
            return [
                OverseasRelatedFundItem(id: "sh510900", displayCode: "510900.SH", name: "H股ETF易方达", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.55, scaleYi: 82.60),
                OverseasRelatedFundItem(id: "110031", displayCode: "110031", name: "易方达恒生国企ETF联接(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.74, scaleYi: 28.40),
            ]
        }
        if qid == "hkhscci" || upper == "HSCCI" {
            return [
                OverseasRelatedFundItem(id: "sh513690", displayCode: "513690.SH", name: "港股红利ETF博时", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.66, scaleYi: 45.80),
            ]
        }
        if qid == "jpn225" || upper == "N225" || upper == "NI225" {
            return [
                OverseasRelatedFundItem(id: "sh513520", displayCode: "513520.SH", name: "日经ETF华夏", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.73, scaleYi: 19.80),
                OverseasRelatedFundItem(id: "sh513880", displayCode: "513880.SH", name: "日经225ETF华安", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.78, scaleYi: 16.40),
                OverseasRelatedFundItem(id: "sz159866", displayCode: "159866.SZ", name: "日经ETF工银", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.81, scaleYi: 11.20),
                OverseasRelatedFundItem(id: "007280", displayCode: "007280", name: "摩根日本精选股票(QDII)A", category: .otc, riskLevel: "高风险", fundType: .enhanced, changePct: nil, trackingError: 1.65, scaleYi: 14.30),
            ]
        }
        if upper == "TPX" || upper == "TOPIX" {
            return [
                OverseasRelatedFundItem(id: "sh513800", displayCode: "513800.SH", name: "日本东证指数ETF南方", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.82, scaleYi: 9.45),
            ]
        }
        if upper == "GDAXI" || upper == "DAX" {
            return [
                OverseasRelatedFundItem(id: "sh513030", displayCode: "513030.SH", name: "德国ETF华安", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.86, scaleYi: 18.70),
                OverseasRelatedFundItem(id: "000614", displayCode: "000614", name: "华安德国(DAX)ETF联接(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.94, scaleYi: 12.10),
            ]
        }
        if upper == "FCHI" || upper == "CAC" {
            return [
                OverseasRelatedFundItem(id: "sh513080", displayCode: "513080.SH", name: "法国CAC40ETF华安", category: .etf, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.92, scaleYi: 11.60),
            ]
        }
        if qid == "krks11" || upper == "KS11" || upper == "KOSPI" {
            return [
                OverseasRelatedFundItem(id: "sh513310", displayCode: "513310.SH", name: "中韩半导体ETF华泰柏瑞", category: .etf, riskLevel: "高风险", fundType: .passive, changePct: nil, trackingError: 1.18, scaleYi: 14.90),
            ]
        }
        if upper == "FTSE" || upper == "UKX" {
            return [
                OverseasRelatedFundItem(id: "539003", displayCode: "539003", name: "建信富时100指数(QDII)A", category: .otc, riskLevel: "中高风险", fundType: .passive, changePct: nil, trackingError: 0.95, scaleYi: 5.80),
            ]
        }
        if upper == "SENSEX" || upper == "BSESN" {
            return [
                OverseasRelatedFundItem(id: "sz164824", displayCode: "164824.SZ", name: "印度基金LOF工银", category: .etf, riskLevel: "高风险", fundType: .enhanced, changePct: nil, trackingError: 1.42, scaleYi: 15.60),
                OverseasRelatedFundItem(id: "006105", displayCode: "006105", name: "宏利印度股票(QDII)", category: .otc, riskLevel: "高风险", fundType: .enhanced, changePct: nil, trackingError: 1.85, scaleYi: 11.20),
            ]
        }
        if upper == "VNINDEX" {
            return [
                OverseasRelatedFundItem(id: "008763", displayCode: "008763", name: "天弘越南市场股票(QDII)A", category: .otc, riskLevel: "高风险", fundType: .enhanced, changePct: nil, trackingError: 1.72, scaleYi: 32.40),
            ]
        }
        if upper == "STI" {
            return [
                OverseasRelatedFundItem(id: "sh513730", displayCode: "513730.SH", name: "东南亚科技ETF华泰柏瑞", category: .etf, riskLevel: "高风险", fundType: .passive, changePct: nil, trackingError: 1.12, scaleYi: 8.60),
            ]
        }
        return []
    }

    static func tipPrefix(for quote: MarketQuote) -> String {
        switch quote.region {
        case .us: return "美指"
        case .hk: return "港股"
        case .jp: return "日股"
        case .kr: return "中韩"
        default: return "跨境"
        }
    }

    /// 并发拉取 ETF 实时日涨跌幅 与 场外基金近一年涨跌幅
    static func fetchLiveMetrics(for items: [OverseasRelatedFundItem], completion: @escaping ([OverseasRelatedFundItem]) -> Void) {
        guard !items.isEmpty else {
            completion([])
            return
        }
        var updated = items
        let lock = NSLock()
        let group = DispatchGroup()

        let etfItems = items.filter { $0.category == .etf }
        if !etfItems.isEmpty {
            let quotes = etfItems.map { item -> MarketQuote in
                let rawCode = String(item.id.dropFirst(2))
                let reg: MarketRegion = item.id.hasPrefix("sh") ? .cnSH : .cnSZ
                return MarketQuote(
                    id: item.id, code: rawCode, name: item.name, shortName: item.name,
                    kind: .stock, region: reg, price: 0, prevClose: 0, open: 0, high: 0, low: 0,
                    change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
                )
            }
            group.enter()
            MarketService.shared.fetchLiveQuotes(for: quotes) { liveList in
                let byId = Dictionary(uniqueKeysWithValues: liveList.map { ($0.id, $0) })
                lock.lock()
                for i in updated.indices where updated[i].category == .etf {
                    if let q = byId[updated[i].id], q.price > 0 {
                        updated[i].changePct = q.changePercent
                        updated[i].nav = q.price
                    }
                }
                lock.unlock()
                group.leave()
            }
        }

        let otcItems = items.filter { $0.category == .otc }
        for item in otcItems {
            let fundQuote = MarketQuote(
                id: "fund_\(item.id)", code: item.id, name: item.name, shortName: item.name,
                kind: .fund, region: .fund, price: item.nav, prevClose: item.nav,
                open: item.nav, high: item.nav, low: item.nav, change: 0, changePercent: 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            group.enter()
            MarketService.shared.fetchLiveFundDetailBundle(for: fundQuote) { bundle in
                lock.lock()
                if let idx = updated.firstIndex(where: { $0.id == item.id && $0.category == .otc }) {
                    updated[idx].changePct = bundle.oneYearPct
                    if bundle.quote.price > 0 {
                        updated[idx].nav = bundle.quote.price
                    }
                }
                lock.unlock()
                group.leave()
            }
        }

        group.notify(queue: .main) {
            completion(updated)
        }
    }
}

// MARK: - 关联基金 Tab 视图（兼容浅色 / 深色 / 液态玻璃）

final class OverseasIndexRelatedFundsView: UIView {
    var onSelectETF: ((OverseasRelatedFundItem) -> Void)?
    var onSelectOTCFund: ((OverseasRelatedFundItem) -> Void)?
    var onTapTrackingErrorInfo: (() -> Void)?

    private var allItems: [OverseasRelatedFundItem] = []
    private var selectedCategory: OverseasRelatedFundCategory = .etf
    private var typeFilter: OverseasRelatedFundTypeFilter = .all
    private var sortField: OverseasRelatedFundSortField = .none
    private var sortDirection: OverseasSortDirection = .none
    private var isTipExpanded = false
    private var tipPrefixText = "跨境"

    private let rootStack = UIStackView()
    private let etfPillBtn = UIButton(type: .custom)
    private let otcPillBtn = UIButton(type: .custom)

    // 可折叠 T+0 说明卡片（仅 ETF 模式展示，对齐图2/图3）
    private let tipContainerCard = UIView()
    private let tipHeaderBtn = UIControl()
    private let tipTitleLbl = UILabel()
    private let tipChevron = UIImageView()
    private let tipDiagramView = OverseasETFT0DiagramView()

    // 统一的「筛选排序 + 基金列表/空状态」主卡片（对齐图2 & 基金详情细线/浅灰底规范）
    private let mainListCard = UIView()
    private let typeDropdownBtn = UIButton(type: .custom)
    private let changeSortBtn = OverseasSortHeaderButton(title: "日涨跌幅")
    private let errorSortBtn = OverseasSortHeaderButton(title: "跟踪误差")
    private let scaleSortBtn = OverseasSortHeaderButton(title: "基金规模")
    private let headerDivider = UIView()

    // 卡片内部基金列表 & 空状态
    private let cardsStack = UIStackView()
    private let emptyStateView = OverseasEmptyFundContentView()

    /// 与基金详情页一致的极浅灰指标底色（半透明以融入全屏天气背景）
    private static let fundDetailSoftGrayBg = UIColor {
        $0.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.05)
            : UIColor.black.withAlphaComponent(0.032)
    }

    private static var fundDetailHairlineColor: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.black.withAlphaComponent(0.06)
        }
    }

    private static var fundDetailHairlineHeight: CGFloat {
        1.0 / UIScreen.main.scale
    }

    // 全部类型下拉菜单浮层（对齐图7）
    private var dropdownDismissOverlay: UIControl?
    private var dropdownMenuCard: UIView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        applyAppearance()
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: AppGlassTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: MarketStore.didChangeNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyAppearance()
            renderFundCards()
        }
    }

    @objc private func handleAppearanceChanged() {
        applyAppearance()
        renderFundCards()
    }

    func configure(for quote: MarketQuote, items: [OverseasRelatedFundItem]) {
        tipPrefixText = OverseasRelatedFundCatalog.tipPrefix(for: quote)
        tipTitleLbl.text = "\(tipPrefixText)ETF支持盘中实时买，当天买当天就能卖。"
        allItems = items
        renderAll()
    }

    // MARK: - UI 搭建

    private func setupUI() {
        rootStack.axis = .vertical
        rootStack.spacing = 10
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rootStack)
        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: topAnchor),
            rootStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            rootStack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        // 1. 顶行：ETF基金 / 场外基金 双胶囊按钮
        let pillsRow = UIStackView(arrangedSubviews: [etfPillBtn, otcPillBtn, UIView()])
        pillsRow.axis = .horizontal
        pillsRow.spacing = 10
        pillsRow.alignment = .center

        configureCategoryPill(etfPillBtn, title: "ETF基金")
        configureCategoryPill(otcPillBtn, title: "场外基金")
        etfPillBtn.addTarget(self, action: #selector(selectETFCategory), for: .touchUpInside)
        otcPillBtn.addTarget(self, action: #selector(selectOTCCategory), for: .touchUpInside)
        rootStack.addArrangedSubview(pillsRow)

        // 2. 可折叠 T+0 说明卡片（图2 & 图3）
        tipContainerCard.layer.cornerRadius = 14
        tipContainerCard.translatesAutoresizingMaskIntoConstraints = false
        let tipStack = UIStackView()
        tipStack.axis = .vertical
        tipStack.spacing = 10
        tipStack.translatesAutoresizingMaskIntoConstraints = false
        tipContainerCard.addSubview(tipStack)
        NSLayoutConstraint.activate([
            tipStack.topAnchor.constraint(equalTo: tipContainerCard.topAnchor, constant: 12),
            tipStack.leadingAnchor.constraint(equalTo: tipContainerCard.leadingAnchor, constant: 14),
            tipStack.trailingAnchor.constraint(equalTo: tipContainerCard.trailingAnchor, constant: -14),
            tipStack.bottomAnchor.constraint(equalTo: tipContainerCard.bottomAnchor, constant: -12),
        ])

        tipTitleLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
        tipTitleLbl.textColor = .label
        tipTitleLbl.numberOfLines = 1
        tipTitleLbl.adjustsFontSizeToFitWidth = true
        tipTitleLbl.minimumScaleFactor = 0.85
        tipTitleLbl.isUserInteractionEnabled = false

        tipChevron.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold))
        tipChevron.tintColor = .secondaryLabel
        tipChevron.contentMode = .scaleAspectFit
        tipChevron.isUserInteractionEnabled = false
        tipChevron.setContentHuggingPriority(.required, for: .horizontal)

        let tipHeaderRow = UIStackView(arrangedSubviews: [tipTitleLbl, UIView(), tipChevron])
        tipHeaderRow.axis = .horizontal
        tipHeaderRow.alignment = .center
        tipHeaderRow.spacing = 8
        tipHeaderRow.isUserInteractionEnabled = false
        tipHeaderRow.translatesAutoresizingMaskIntoConstraints = false
        tipHeaderBtn.addSubview(tipHeaderRow)
        NSLayoutConstraint.activate([
            tipHeaderRow.topAnchor.constraint(equalTo: tipHeaderBtn.topAnchor),
            tipHeaderRow.leadingAnchor.constraint(equalTo: tipHeaderBtn.leadingAnchor),
            tipHeaderRow.trailingAnchor.constraint(equalTo: tipHeaderBtn.trailingAnchor),
            tipHeaderRow.bottomAnchor.constraint(equalTo: tipHeaderBtn.bottomAnchor),
        ])
        tipHeaderBtn.addTarget(self, action: #selector(toggleTipExpanded), for: .touchUpInside)
        tipStack.addArrangedSubview(tipHeaderBtn)

        tipDiagramView.isHidden = true
        tipDiagramView.heightAnchor.constraint(equalToConstant: 128).isActive = true
        tipStack.addArrangedSubview(tipDiagramView)
        rootStack.addArrangedSubview(tipContainerCard)

        // 3. 合并主卡片：筛选排序栏 + 基金详情同款细线 + 基金列表/空状态（图2 & 图3）
        mainListCard.layer.cornerRadius = 14
        let mainCardStack = UIStackView()
        mainCardStack.axis = .vertical
        mainCardStack.spacing = 0
        mainCardStack.translatesAutoresizingMaskIntoConstraints = false
        mainListCard.addSubview(mainCardStack)
        NSLayoutConstraint.activate([
            mainCardStack.topAnchor.constraint(equalTo: mainListCard.topAnchor),
            mainCardStack.leadingAnchor.constraint(equalTo: mainListCard.leadingAnchor),
            mainCardStack.trailingAnchor.constraint(equalTo: mainListCard.trailingAnchor),
            mainCardStack.bottomAnchor.constraint(equalTo: mainListCard.bottomAnchor),
        ])

        let filterRow = UIStackView()
        filterRow.axis = .horizontal
        filterRow.distribution = .equalSpacing
        filterRow.alignment = .center
        filterRow.translatesAutoresizingMaskIntoConstraints = false
        let filterWrap = UIView()
        filterWrap.addSubview(filterRow)
        NSLayoutConstraint.activate([
            filterRow.topAnchor.constraint(equalTo: filterWrap.topAnchor, constant: 10),
            filterRow.leadingAnchor.constraint(equalTo: filterWrap.leadingAnchor, constant: 14),
            filterRow.trailingAnchor.constraint(equalTo: filterWrap.trailingAnchor, constant: -14),
            filterRow.bottomAnchor.constraint(equalTo: filterWrap.bottomAnchor, constant: -10),
        ])

        typeDropdownBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        typeDropdownBtn.addTarget(self, action: #selector(toggleTypeDropdown), for: .touchUpInside)

        changeSortBtn.addTarget(self, action: #selector(tapSortChange), for: .touchUpInside)
        errorSortBtn.addTarget(self, action: #selector(tapSortError), for: .touchUpInside)
        scaleSortBtn.addTarget(self, action: #selector(tapSortScale), for: .touchUpInside)

        filterRow.addArrangedSubview(typeDropdownBtn)
        filterRow.addArrangedSubview(changeSortBtn)
        filterRow.addArrangedSubview(errorSortBtn)
        filterRow.addArrangedSubview(scaleSortBtn)
        mainCardStack.addArrangedSubview(filterWrap)

        // 与基金详情页完全一致的 0.5pt 浅色细线（左右留 14pt 边距）
        let dividerWrap = UIView()
        headerDivider.backgroundColor = Self.fundDetailHairlineColor
        headerDivider.translatesAutoresizingMaskIntoConstraints = false
        dividerWrap.addSubview(headerDivider)
        NSLayoutConstraint.activate([
            headerDivider.topAnchor.constraint(equalTo: dividerWrap.topAnchor),
            headerDivider.bottomAnchor.constraint(equalTo: dividerWrap.bottomAnchor),
            headerDivider.leadingAnchor.constraint(equalTo: dividerWrap.leadingAnchor, constant: 14),
            headerDivider.trailingAnchor.constraint(equalTo: dividerWrap.trailingAnchor, constant: -14),
            headerDivider.heightAnchor.constraint(equalToConstant: Self.fundDetailHairlineHeight),
        ])
        mainCardStack.addArrangedSubview(dividerWrap)

        cardsStack.axis = .vertical
        cardsStack.spacing = 0
        mainCardStack.addArrangedSubview(cardsStack)

        emptyStateView.isHidden = true
        mainCardStack.addArrangedSubview(emptyStateView)

        rootStack.addArrangedSubview(mainListCard)
    }

    private func configureCategoryPill(_ btn: UIButton, title: String) {
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        btn.layer.cornerRadius = 16
        btn.applyContentInsets(UIEdgeInsets(top: 7, left: 16, bottom: 7, right: 16))
        btn.heightAnchor.constraint(equalToConstant: 32).isActive = true
    }

    // MARK: - 交互事件

    @objc private func selectETFCategory() {
        guard selectedCategory != .etf else { return }
        dismissTypeDropdown()
        selectedCategory = .etf
        renderAll()
    }

    @objc private func selectOTCCategory() {
        guard selectedCategory != .otc else { return }
        dismissTypeDropdown()
        selectedCategory = .otc
        renderAll()
    }

    @objc private func toggleTipExpanded() {
        isTipExpanded.toggle()
        UIView.animate(withDuration: 0.22) {
            self.tipDiagramView.isHidden = !self.isTipExpanded
            self.tipChevron.transform = self.isTipExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
            self.superview?.layoutIfNeeded()
        }
    }

    @objc private func tapSortChange() {
        updateSort(field: .change)
    }

    @objc private func tapSortError() {
        updateSort(field: .trackingError)
    }

    @objc private func tapSortScale() {
        updateSort(field: .scale)
    }

    private func updateSort(field: OverseasRelatedFundSortField) {
        dismissTypeDropdown()
        if sortField == field {
            sortDirection.toggle()
            if sortDirection == .none { sortField = .none }
        } else {
            sortField = field
            sortDirection = (field == .trackingError) ? .asc : .desc
        }
        updateSortHeaders()
        renderFundCards()
    }

    // MARK: - 全部类型下拉菜单（对齐图7）

    @objc private func toggleTypeDropdown() {
        if dropdownMenuCard != nil {
            dismissTypeDropdown()
            return
        }
        guard let hostWindow = window else { return }
        let overlay = UIControl(frame: hostWindow.bounds)
        overlay.backgroundColor = .clear
        overlay.addTarget(self, action: #selector(dismissTypeDropdown), for: .touchUpInside)
        hostWindow.addSubview(overlay)

        let btnRect = typeDropdownBtn.convert(typeDropdownBtn.bounds, to: hostWindow)
        let menuW: CGFloat = 132
        let rowH: CGFloat = 44
        let menuH = CGFloat(OverseasRelatedFundTypeFilter.allCases.count) * rowH + 8
        let menuX = max(12, min(hostWindow.bounds.width - menuW - 12, btnRect.minX - 6))
        let menuY = btnRect.maxY + 8

        let menuShadow = UIView(frame: CGRect(x: menuX, y: menuY, width: menuW, height: menuH))
        menuShadow.backgroundColor = .clear
        menuShadow.layer.shadowColor = UIColor.black.cgColor
        menuShadow.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.36 : 0.14
        menuShadow.layer.shadowRadius = 16
        menuShadow.layer.shadowOffset = CGSize(width: 0, height: 6)

        let menu = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        menu.frame = menuShadow.bounds
        menu.layer.cornerRadius = 14
        menu.clipsToBounds = true
        menu.layer.borderWidth = 0.5
        menu.layer.borderColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.16)
                : UIColor.white.withAlphaComponent(0.75)
        }.cgColor
        menuShadow.addSubview(menu)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        menu.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: menu.contentView.topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: menu.contentView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: menu.contentView.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: menu.contentView.bottomAnchor, constant: -4),
        ])

        for (idx, opt) in OverseasRelatedFundTypeFilter.allCases.enumerated() {
            if idx > 0 {
                let sepWrap = UIView()
                let sep = UIView()
                sep.backgroundColor = Self.fundDetailHairlineColor
                sep.translatesAutoresizingMaskIntoConstraints = false
                sepWrap.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.topAnchor.constraint(equalTo: sepWrap.topAnchor),
                    sep.bottomAnchor.constraint(equalTo: sepWrap.bottomAnchor),
                    sep.leadingAnchor.constraint(equalTo: sepWrap.leadingAnchor, constant: 14),
                    sep.trailingAnchor.constraint(equalTo: sepWrap.trailingAnchor, constant: -14),
                    sep.heightAnchor.constraint(equalToConstant: Self.fundDetailHairlineHeight),
                ])
                stack.addArrangedSubview(sepWrap)
            }
            let itemBtn = UIButton(type: .system)
            itemBtn.setTitle(opt.rawValue, for: .normal)
            let isSelected = (opt == typeFilter)
            itemBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: isSelected ? .semibold : .regular)
            itemBtn.setTitleColor(isSelected ? MarketTheme.primaryColor : .label, for: .normal)
            itemBtn.contentHorizontalAlignment = .leading
            itemBtn.applyContentInsets(UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 12))
            itemBtn.heightAnchor.constraint(equalToConstant: rowH).isActive = true
            itemBtn.addAction(UIAction { [weak self] _ in
                self?.typeFilter = opt
                self?.dismissTypeDropdown()
                self?.updateTypeDropdownTitle()
                self?.renderFundCards()
            }, for: .touchUpInside)
            stack.addArrangedSubview(itemBtn)
        }

        overlay.addSubview(menuShadow)
        menuShadow.alpha = 0
        menuShadow.transform = CGAffineTransform(translationX: 0, y: -6).scaledBy(x: 0.96, y: 0.96)
        UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut]) {
            menuShadow.alpha = 1
            menuShadow.transform = .identity
        }
        dropdownDismissOverlay = overlay
        dropdownMenuCard = menuShadow
    }

    @objc private func dismissTypeDropdown() {
        dropdownDismissOverlay?.removeFromSuperview()
        dropdownDismissOverlay = nil
        dropdownMenuCard = nil
    }

    // MARK: - 渲染

    private func applyAppearance() {
        styleCardSurface(tipContainerCard, cornerRadius: 14)
        styleCardSurface(mainListCard, cornerRadius: 14)
        headerDivider.backgroundColor = Self.fundDetailHairlineColor
        tipDiagramView.applyAppearance()
        updateCategoryPillsAppearance()
        updateTypeDropdownTitle()
        updateSortHeaders()
    }

    private func styleCardSurface(_ v: UIView, cornerRadius: CGFloat) {
        v.layer.cornerRadius = cornerRadius
        v.backgroundColor = StockDetailUI.translucentCardBg
        v.layer.borderWidth = AppGlassTheme.isEnabled ? 0.75 : 0.5
        v.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
    }

    private func updateCategoryPillsAppearance() {
        let isETF = (selectedCategory == .etf)
        let inactiveBg: UIColor = AppGlassTheme.isEnabled
            ? UIColor.label.withAlphaComponent(0.08)
            : MarketTheme.softFill
        etfPillBtn.backgroundColor = isETF ? MarketTheme.primaryColor : inactiveBg
        etfPillBtn.setTitleColor(isETF ? .white : .secondaryLabel, for: .normal)
        otcPillBtn.backgroundColor = !isETF ? MarketTheme.primaryColor : inactiveBg
        otcPillBtn.setTitleColor(!isETF ? .white : .secondaryLabel, for: .normal)
    }

    private func updateTypeDropdownTitle() {
        let attr = NSMutableAttributedString(string: "\(typeFilter.rawValue) ", attributes: [
            .font: UIFont.systemFont(ofSize: 12.5, weight: typeFilter == .all ? .regular : .semibold),
            .foregroundColor: typeFilter == .all ? UIColor.secondaryLabel : MarketTheme.primaryColor,
        ])
        let att = NSTextAttachment()
        att.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .semibold))?
            .withTintColor(typeFilter == .all ? .secondaryLabel : MarketTheme.primaryColor, renderingMode: .alwaysOriginal)
        attr.append(NSAttributedString(attachment: att))
        typeDropdownBtn.setAttributedTitle(attr, for: .normal)
    }

    private func updateSortHeaders() {
        changeSortBtn.setTitleText(selectedCategory == .etf ? "日涨跌幅" : "近一年涨跌幅")
        changeSortBtn.direction = (sortField == .change) ? sortDirection : .none
        errorSortBtn.direction = (sortField == .trackingError) ? sortDirection : .none
        scaleSortBtn.direction = (sortField == .scale) ? sortDirection : .none
    }

    private func renderAll() {
        tipContainerCard.isHidden = (selectedCategory != .etf)
        updateCategoryPillsAppearance()
        updateTypeDropdownTitle()
        updateSortHeaders()
        renderFundCards()
    }

    private func filteredAndSortedItems() -> [OverseasRelatedFundItem] {
        var list = allItems.filter { $0.category == selectedCategory }
        if typeFilter != .all {
            list = list.filter { $0.fundType == typeFilter }
        }
        guard sortField != .none, sortDirection != .none else { return list }
        let asc = (sortDirection == .asc)
        return list.sorted { a, b in
            switch sortField {
            case .change:
                let va = a.changePct ?? -9999
                let vb = b.changePct ?? -9999
                return asc ? (va < vb) : (va > vb)
            case .trackingError:
                return asc ? (a.trackingError < b.trackingError) : (a.trackingError > b.trackingError)
            case .scale:
                return asc ? (a.scaleYi < b.scaleYi) : (a.scaleYi > b.scaleYi)
            case .none:
                return false
            }
        }
    }

    private func renderFundCards() {
        cardsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let list = filteredAndSortedItems()
        emptyStateView.isHidden = !list.isEmpty
        cardsStack.isHidden = list.isEmpty
        guard !list.isEmpty else { return }

        for (idx, item) in list.enumerated() {
            if idx > 0 {
                let sepWrap = UIView()
                let sep = UIView()
                sep.backgroundColor = Self.fundDetailHairlineColor
                sep.translatesAutoresizingMaskIntoConstraints = false
                sepWrap.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.topAnchor.constraint(equalTo: sepWrap.topAnchor),
                    sep.bottomAnchor.constraint(equalTo: sepWrap.bottomAnchor),
                    sep.leadingAnchor.constraint(equalTo: sepWrap.leadingAnchor, constant: 14),
                    sep.trailingAnchor.constraint(equalTo: sepWrap.trailingAnchor, constant: -14),
                    sep.heightAnchor.constraint(equalToConstant: Self.fundDetailHairlineHeight),
                ])
                cardsStack.addArrangedSubview(sepWrap)
            }
            cardsStack.addArrangedSubview(makeFundRow(item))
        }
    }

    /// 合并主卡片内的单只基金行（整行可点击进详情，无「查看详情」按钮，指标区使用基金详情同款极浅灰底）
    private func makeFundRow(_ item: OverseasRelatedFundItem) -> UIView {
        let row = UIView()
        row.backgroundColor = .clear
        row.isUserInteractionEnabled = true
        row.addGestureRecognizer(ClosureTapGesture { [weak self] in
            if item.category == .etf {
                self?.onSelectETF?(item)
            } else {
                self?.onSelectOTCFund?(item)
            }
        })

        // Row 1: 名称 + 代码
        let nameAttr = NSMutableAttributedString(string: item.name, attributes: [
            .font: UIFont.systemFont(ofSize: 15, weight: .semibold),
            .foregroundColor: UIColor.label,
        ])
        nameAttr.append(NSAttributedString(string: "  \(item.displayCode)", attributes: [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]))
        let nameLbl = UILabel()
        nameLbl.attributedText = nameAttr
        nameLbl.numberOfLines = 1
        nameLbl.lineBreakMode = .byTruncatingTail
        nameLbl.isUserInteractionEnabled = false

        // Row 2: 风险标签 + 类型标签
        let riskBadge = makeTagBadge(
            text: item.riskLevel,
            fg: UIColor(red: 0.85, green: 0.45, blue: 0.14, alpha: 1),
            bg: UIColor(red: 0.96, green: 0.62, blue: 0.24, alpha: 0.14)
        )
        let typeBadge = makeTagBadge(
            text: item.fundType.rawValue,
            fg: MarketTheme.primaryColor,
            bg: MarketTheme.primaryColor.withAlphaComponent(0.12)
        )
        let tagsRow = UIStackView(arrangedSubviews: [riskBadge, typeBadge, UIView()])
        tagsRow.axis = .horizontal
        tagsRow.spacing = 6
        tagsRow.alignment = .center
        tagsRow.isUserInteractionEnabled = false

        // Row 3: 3 列指标（日涨跌幅/近一年涨跌幅 | 跟踪误差ⓘ | 基金规模），使用与基金详情图3完全一致的极浅灰底
        let changeTitle = (item.category == .etf) ? "日涨跌幅" : "近一年涨跌幅"
        let changeVal: String
        let changeColor: UIColor
        if let pct = item.changePct {
            changeVal = MarketTheme.formatPercent(pct)
            changeColor = MarketTheme.changeColor(for: pct)
        } else {
            changeVal = "--"
            changeColor = .secondaryLabel
        }
        let col1 = makeMetricCol(title: changeTitle, value: changeVal, valueColor: changeColor, align: .leading, infoAction: nil)
        let col2 = makeMetricCol(
            title: "跟踪误差",
            value: String(format: "%.2f%%", item.trackingError),
            valueColor: .label,
            align: .center,
            infoAction: { [weak self] in self?.onTapTrackingErrorInfo?() }
        )
        let col3 = makeMetricCol(
            title: "基金规模",
            value: String(format: "%.2f亿", item.scaleYi),
            valueColor: .label,
            align: .trailing,
            infoAction: nil
        )

        let metricsRow = UIStackView(arrangedSubviews: [col1, col2, col3])
        metricsRow.axis = .horizontal
        metricsRow.distribution = .fillEqually
        metricsRow.alignment = .center

        let metricsBox = UIView()
        metricsBox.backgroundColor = Self.fundDetailSoftGrayBg
        metricsBox.layer.cornerRadius = 10
        metricsBox.translatesAutoresizingMaskIntoConstraints = false
        metricsRow.translatesAutoresizingMaskIntoConstraints = false
        metricsBox.addSubview(metricsRow)
        NSLayoutConstraint.activate([
            metricsRow.topAnchor.constraint(equalTo: metricsBox.topAnchor, constant: 10),
            metricsRow.leadingAnchor.constraint(equalTo: metricsBox.leadingAnchor, constant: 12),
            metricsRow.trailingAnchor.constraint(equalTo: metricsBox.trailingAnchor, constant: -12),
            metricsRow.bottomAnchor.constraint(equalTo: metricsBox.bottomAnchor, constant: -10),
        ])

        let rowStack = UIStackView(arrangedSubviews: [nameLbl, tagsRow, metricsBox])
        rowStack.axis = .vertical
        rowStack.spacing = 7
        rowStack.setCustomSpacing(10, after: tagsRow)
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(rowStack)
        NSLayoutConstraint.activate([
            rowStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 14),
            rowStack.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            rowStack.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            rowStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -14),
        ])
        return row
    }

    private func makeTagBadge(text: String, fg: UIColor, bg: UIColor) -> UIView {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: 10.5, weight: .medium)
        lbl.textColor = fg
        lbl.translatesAutoresizingMaskIntoConstraints = false
        let wrap = UIView()
        wrap.backgroundColor = bg
        wrap.layer.cornerRadius = 4
        wrap.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 2.5),
            lbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -2.5),
            lbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 6),
            lbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -6),
        ])
        return wrap
    }

    private func makeMetricCol(
        title: String,
        value: String,
        valueColor: UIColor,
        align: UIStackView.Alignment,
        infoAction: (() -> Void)?
    ) -> UIView {
        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 11.5)
        titleLbl.textColor = .secondaryLabel
        titleLbl.isUserInteractionEnabled = false

        let headerView: UIView
        if let infoAction {
            let infoBtn = UIButton(type: .system)
            infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)), for: .normal)
            infoBtn.tintColor = .tertiaryLabel
            infoBtn.addAction(UIAction { _ in infoAction() }, for: .touchUpInside)
            let h = UIStackView(arrangedSubviews: [titleLbl, infoBtn])
            h.axis = .horizontal
            h.spacing = 3
            h.alignment = .center
            headerView = h
        } else {
            headerView = titleLbl
        }

        let valLbl = UILabel()
        valLbl.text = value
        valLbl.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .bold)
        valLbl.textColor = valueColor
        valLbl.isUserInteractionEnabled = false

        let col = UIStackView(arrangedSubviews: [headerView, valLbl])
        col.axis = .vertical
        col.alignment = align
        col.spacing = 5
        col.isUserInteractionEnabled = (infoAction != nil)
        return col
    }
}

// MARK: - 排序列头按钮（双三角上下排序指示）

private final class OverseasSortHeaderButton: UIControl {
    private let titleLbl = UILabel()
    private let upIcon = UIImageView()
    private let downIcon = UIImageView()

    var direction: OverseasSortDirection = .none {
        didSet { updateArrows() }
    }

    init(title: String) {
        super.init(frame: .zero)
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        titleLbl.textColor = .secondaryLabel
        titleLbl.isUserInteractionEnabled = false

        let cfg = UIImage.SymbolConfiguration(pointSize: 6.5, weight: .bold)
        upIcon.image = UIImage(systemName: "arrowtriangle.up.fill", withConfiguration: cfg)
        downIcon.image = UIImage(systemName: "arrowtriangle.down.fill", withConfiguration: cfg)
        upIcon.contentMode = .scaleAspectFit
        downIcon.contentMode = .scaleAspectFit
        upIcon.isUserInteractionEnabled = false
        downIcon.isUserInteractionEnabled = false

        let arrows = UIStackView(arrangedSubviews: [upIcon, downIcon])
        arrows.axis = .vertical
        arrows.spacing = -1
        arrows.alignment = .center
        arrows.isUserInteractionEnabled = false

        let row = UIStackView(arrangedSubviews: [titleLbl, arrows])
        row.axis = .horizontal
        row.spacing = 3
        row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        updateArrows()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setTitleText(_ text: String) {
        titleLbl.text = text
    }

    private func updateArrows() {
        let inactive = UIColor.tertiaryLabel.withAlphaComponent(0.55)
        let active = MarketTheme.primaryColor
        titleLbl.textColor = (direction == .none) ? .secondaryLabel : active
        titleLbl.font = .systemFont(ofSize: 12.5, weight: direction == .none ? .regular : .semibold)
        upIcon.tintColor = (direction == .asc) ? active : inactive
        downIcon.tintColor = (direction == .desc) ? active : inactive
    }
}

// MARK: - T+0 买卖示意图（对齐图3，兼容浅色/深色/玻璃）

private final class OverseasETFT0DiagramView: UIView {
    private let curveLayer = CAShapeLayer()
    private let fillLayer = CAGradientLayer()
    private let fillMask = CAShapeLayer()
    private let buyBubble = UILabel()
    private let sellBubble = UILabel()
    private let buyDot = UILabel()
    private let sellDot = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 12
        clipsToBounds = true

        fillLayer.startPoint = CGPoint(x: 0.5, y: 0)
        fillLayer.endPoint = CGPoint(x: 0.5, y: 1)
        fillLayer.mask = fillMask
        layer.addSublayer(fillLayer)

        curveLayer.fillColor = UIColor.clear.cgColor
        curveLayer.lineWidth = 2.2
        curveLayer.lineCap = .round
        layer.addSublayer(curveLayer)

        styleBubble(buyBubble, text: "当日实时价格马上买")
        styleBubble(sellBubble, text: "当天赚当天就能撤")
        styleDot(buyDot, text: "买")
        styleDot(sellDot, text: "卖")

        addSubview(buyBubble)
        addSubview(sellBubble)
        addSubview(buyDot)
        addSubview(sellDot)
        applyAppearance()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func styleBubble(_ lbl: UILabel, text: String) {
        lbl.text = text
        lbl.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbl.textAlignment = .center
        lbl.layer.cornerRadius = 12
        lbl.clipsToBounds = true
    }

    private func styleDot(_ lbl: UILabel, text: String) {
        lbl.text = text
        lbl.font = .systemFont(ofSize: 11, weight: .bold)
        lbl.textColor = .white
        lbl.textAlignment = .center
        lbl.layer.cornerRadius = 12
        lbl.clipsToBounds = true
    }

    func applyAppearance() {
        let accent = MarketTheme.primaryColor
        backgroundColor = accent.withAlphaComponent(traitCollection.userInterfaceStyle == .dark ? 0.12 : 0.06)
        curveLayer.strokeColor = accent.cgColor
        fillLayer.colors = [
            accent.withAlphaComponent(0.22).cgColor,
            accent.withAlphaComponent(0.0).cgColor,
        ]
        let bubbleBg = traitCollection.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.white.withAlphaComponent(0.88)
        buyBubble.backgroundColor = bubbleBg
        sellBubble.backgroundColor = bubbleBg
        buyBubble.textColor = .label
        sellBubble.textColor = .label
        buyDot.backgroundColor = accent
        sellDot.backgroundColor = accent
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        let h = bounds.height
        guard w > 40, h > 40 else { return }
        fillLayer.frame = bounds

        let p0 = CGPoint(x: 16, y: h * 0.72)
        let pBuy = CGPoint(x: w * 0.28, y: h * 0.76)
        let pSell = CGPoint(x: w * 0.72, y: h * 0.44)
        let pEnd = CGPoint(x: w - 16, y: h * 0.56)

        let path = UIBezierPath()
        path.move(to: p0)
        path.addCurve(to: pBuy, controlPoint1: CGPoint(x: w * 0.14, y: h * 0.70), controlPoint2: CGPoint(x: w * 0.20, y: h * 0.78))
        path.addCurve(to: pSell, controlPoint1: CGPoint(x: w * 0.44, y: h * 0.74), controlPoint2: CGPoint(x: w * 0.56, y: h * 0.46))
        path.addCurve(to: pEnd, controlPoint1: CGPoint(x: w * 0.84, y: h * 0.43), controlPoint2: CGPoint(x: w * 0.92, y: h * 0.52))
        curveLayer.path = path.cgPath

        let fillPath = UIBezierPath(cgPath: path.cgPath)
        fillPath.addLine(to: CGPoint(x: pEnd.x, y: h))
        fillPath.addLine(to: CGPoint(x: p0.x, y: h))
        fillPath.close()
        fillMask.path = fillPath.cgPath

        buyDot.frame = CGRect(x: pBuy.x - 12, y: pBuy.y - 12, width: 24, height: 24)
        sellDot.frame = CGRect(x: pSell.x - 12, y: pSell.y - 12, width: 24, height: 24)
        buyBubble.frame = CGRect(x: max(10, pBuy.x - 66), y: pBuy.y - 44, width: 132, height: 24)
        sellBubble.frame = CGRect(x: min(w - 134, pSell.x - 62), y: max(8, pSell.y - 42), width: 124, height: 24)
    }
}

// MARK: - 无数据空状态视图（嵌入主卡片内，对齐图6）

private final class OverseasEmptyFundContentView: UIView {
    private let iconWrap = UIView()
    private let titleLbl = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        iconWrap.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconWrap.widthAnchor.constraint(equalToConstant: 74),
            iconWrap.heightAnchor.constraint(equalToConstant: 74),
        ])

        let bgCircle = UIView()
        bgCircle.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.10)
        bgCircle.layer.cornerRadius = 37
        bgCircle.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.addSubview(bgCircle)

        let mag = UIImageView(image: UIImage(
            systemName: "magnifyingglass",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 30, weight: .semibold)
        ))
        mag.tintColor = MarketTheme.primaryColor
        mag.translatesAutoresizingMaskIntoConstraints = false
        iconWrap.addSubview(mag)
        NSLayoutConstraint.activate([
            bgCircle.topAnchor.constraint(equalTo: iconWrap.topAnchor),
            bgCircle.leadingAnchor.constraint(equalTo: iconWrap.leadingAnchor),
            bgCircle.trailingAnchor.constraint(equalTo: iconWrap.trailingAnchor),
            bgCircle.bottomAnchor.constraint(equalTo: iconWrap.bottomAnchor),
            mag.centerXAnchor.constraint(equalTo: iconWrap.centerXAnchor),
            mag.centerYAnchor.constraint(equalTo: iconWrap.centerYAnchor),
        ])

        titleLbl.text = "暂无关联基金数据"
        titleLbl.font = .systemFont(ofSize: 13.5, weight: .medium)
        titleLbl.textColor = .secondaryLabel
        titleLbl.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [iconWrap, titleLbl])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 42),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -42),
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - 海外指数「资讯」卡片式分页列表视图（对齐图4 & 图5，支持触底自动分页与点击加载更多）

final class OverseasIndexNewsTabView: UIView {
    var onOpenURL: ((String, String) -> Void)?
    var onLoadMore: (() -> Void)?

    private var items: [StockDynamicArticle] = []
    private var hasMore = true
    private var isLoadingMore = false

    private let cardContainer = UIView()
    private let rowsStack = UIStackView()
    private let emptyLbl = UILabel()
    private let footerBtn = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        cardContainer.layer.cornerRadius = 14
        cardContainer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardContainer)

        rowsStack.axis = .vertical
        rowsStack.spacing = 0
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        cardContainer.addSubview(rowsStack)

        emptyLbl.text = "暂无相关资讯"
        emptyLbl.font = .systemFont(ofSize: 13.5)
        emptyLbl.textColor = .secondaryLabel
        emptyLbl.textAlignment = .center
        emptyLbl.isHidden = true
        emptyLbl.translatesAutoresizingMaskIntoConstraints = false
        cardContainer.addSubview(emptyLbl)

        footerBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        footerBtn.setTitleColor(.secondaryLabel, for: .normal)
        footerBtn.heightAnchor.constraint(equalToConstant: 42).isActive = true
        footerBtn.addAction(UIAction { [weak self] _ in
            self?.triggerLoadMoreIfNeeded()
        }, for: .touchUpInside)

        NSLayoutConstraint.activate([
            cardContainer.topAnchor.constraint(equalTo: topAnchor),
            cardContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            cardContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            rowsStack.topAnchor.constraint(equalTo: cardContainer.topAnchor, constant: 4),
            rowsStack.leadingAnchor.constraint(equalTo: cardContainer.leadingAnchor, constant: 14),
            rowsStack.trailingAnchor.constraint(equalTo: cardContainer.trailingAnchor, constant: -14),
            rowsStack.bottomAnchor.constraint(equalTo: cardContainer.bottomAnchor, constant: -4),

            emptyLbl.centerXAnchor.constraint(equalTo: cardContainer.centerXAnchor),
            emptyLbl.centerYAnchor.constraint(equalTo: cardContainer.centerYAnchor),
            cardContainer.heightAnchor.constraint(greaterThanOrEqualToConstant: 120),
        ])
        applyAppearance()
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: AppGlassTheme.didChangeNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyAppearance()
        }
    }

    @objc private func handleAppearanceChanged() {
        applyAppearance()
    }

    func applyAppearance() {
        cardContainer.backgroundColor = StockDetailUI.translucentCardBg
        cardContainer.layer.borderWidth = AppGlassTheme.isEnabled ? 0.75 : 0.5
        cardContainer.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
    }

    func triggerLoadMoreIfNeeded() {
        guard !isHidden, hasMore, !isLoadingMore else { return }
        isLoadingMore = true
        footerBtn.setTitle("正在加载更多资讯...", for: .normal)
        onLoadMore?()
    }

    func configure(news: [StockDynamicArticle], hasMore: Bool) {
        items = news
        self.hasMore = hasMore
        isLoadingMore = false
        rebuildRows()
    }

    func append(news: [StockDynamicArticle], hasMore: Bool) {
        let existingKeys = Set(items.map { $0.urlString ?? $0.title })
        let fresh = news.filter { !existingKeys.contains($0.urlString ?? $0.title) }
        items.append(contentsOf: fresh)
        self.hasMore = hasMore && !fresh.isEmpty
        isLoadingMore = false
        rebuildRows()
    }

    private func rebuildRows() {
        rowsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        emptyLbl.isHidden = !items.isEmpty
        guard !items.isEmpty else { return }

        for (idx, item) in items.enumerated() {
            if idx > 0 {
                let sep = UIView()
                sep.backgroundColor = UIColor { trait in
                    trait.userInterfaceStyle == .dark
                        ? UIColor.white.withAlphaComponent(0.08)
                        : UIColor.black.withAlphaComponent(0.06)
                }
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                rowsStack.addArrangedSubview(sep)
            }
            let row = UIControl()
            row.addAction(UIAction { [weak self] _ in
                if let u = item.urlString, !u.isEmpty {
                    self?.onOpenURL?(item.title, u)
                }
            }, for: .touchUpInside)

            let tLbl = UILabel()
            tLbl.text = item.title
            tLbl.font = .systemFont(ofSize: 15, weight: .medium)
            tLbl.textColor = .label
            tLbl.numberOfLines = 2
            tLbl.isUserInteractionEnabled = false

            let metaLbl = UILabel()
            metaLbl.text = "\(item.source)   \(item.dateText)"
            metaLbl.font = .systemFont(ofSize: 12)
            metaLbl.textColor = .tertiaryLabel
            metaLbl.isUserInteractionEnabled = false

            let v = UIStackView(arrangedSubviews: [tLbl, metaLbl])
            v.axis = .vertical
            v.spacing = 6
            v.isUserInteractionEnabled = false
            v.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(v)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: row.topAnchor, constant: 13),
                v.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                v.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                v.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -13),
            ])
            rowsStack.addArrangedSubview(row)
        }

        let footerSep = UIView()
        footerSep.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.black.withAlphaComponent(0.06)
        }
        footerSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        rowsStack.addArrangedSubview(footerSep)
        footerBtn.setTitle(hasMore ? "点击或上拉加载更多" : "已加载全部资讯", for: .normal)
        footerBtn.isEnabled = hasMore
        rowsStack.addArrangedSubview(footerBtn)
    }
}
