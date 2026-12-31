//
//  MarketStockWatchlistViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 0. 三点跳动图标加载条（无文字，与首页下拉刷新三点风格一致）

private final class WatchlistDotsLoadingView: UIView {
    private var dots: [UIView] = []
    private var isAnimating = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        for _ in 0 ..< 3 {
            let dot = UIView()
            dot.backgroundColor = UIColor.secondaryLabel.withAlphaComponent(0.65)
            dot.layer.cornerRadius = 2.5
            dot.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 5),
                dot.heightAnchor.constraint(equalToConstant: 5),
            ])
            dots.append(dot)
            stack.addArrangedSubview(dot)
        }

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func startAnimating() {
        isHidden = false
        guard !isAnimating else { return }
        isAnimating = true
        let now = CACurrentMediaTime()
        for (i, dot) in dots.enumerated() {
            dot.layer.removeAllAnimations()
            let bounce = CAKeyframeAnimation(keyPath: "transform.translation.y")
            bounce.values = [0, -5.0, 0, 0]
            bounce.keyTimes = [0, 0.28, 0.56, 1.0]
            bounce.duration = 0.78
            bounce.beginTime = now + Double(i) * 0.14
            bounce.repeatCount = .infinity
            bounce.timingFunctions = [
                CAMediaTimingFunction(name: .easeOut),
                CAMediaTimingFunction(name: .easeIn),
                CAMediaTimingFunction(name: .linear),
            ]
            bounce.isRemovedOnCompletion = false

            let opacity = CAKeyframeAnimation(keyPath: "opacity")
            opacity.values = [0.45, 1.0, 0.45, 0.45]
            opacity.keyTimes = [0, 0.28, 0.56, 1.0]
            opacity.duration = 0.78
            opacity.beginTime = now + Double(i) * 0.14
            opacity.repeatCount = .infinity
            opacity.isRemovedOnCompletion = false

            dot.layer.add(bounce, forKey: "dotBounce")
            dot.layer.add(opacity, forKey: "dotOpacity")
        }
    }

    func stopAnimating() {
        isAnimating = false
        isHidden = true
        dots.forEach { $0.layer.removeAllAnimations() }
    }
}

// MARK: - 1. 顶部指数分时曲线 + 红绿成交量柱视图

private final class WatchlistIndexCurveView: UIView {
    var candles: [MarketCandle] = [] { didSet { updateLoadingState(); setNeedsDisplay() } }
    var prevClose: Double = 0 { didSet { setNeedsDisplay() } }
    var isPreMarketEmpty: Bool = false { didSet { updateLoadingState(); setNeedsDisplay() } }
    var showVolumeBars: Bool = true { didSet { setNeedsDisplay() } }
    /// 全天交易分钟数（盘中传入 242/331/391 按时间比例延伸；已收盘传 0 铺满全天）
    var totalTradingSlots: Int = 242 { didSet { setNeedsDisplay() } }
    var midTimeText: String = "11:30/13:00"
    var endTimeText: String = "15:00"

    private let loadingSpinner = UIActivityIndicatorView(style: .medium)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
        loadingSpinner.hidesWhenStopped = true
        loadingSpinner.color = .secondaryLabel
        loadingSpinner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(loadingSpinner)
        NSLayoutConstraint.activate([
            loadingSpinner.centerXAnchor.constraint(equalTo: centerXAnchor),
            loadingSpinner.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -14),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func updateLoadingState() {
        if !isPreMarketEmpty, candles.isEmpty {
            loadingSpinner.startAnimating()
        } else {
            loadingSpinner.stopAnimating()
        }
    }

    override func draw(_ rect: CGRect) {
        guard rect.width > 20, rect.height > 40 else { return }
        let w = rect.width
        let priceH = showVolumeBars ? (rect.height * 0.62) : (rect.height - 20)
        let axisY = priceH + 4
        let volTop = priceH + 20
        let volH = max(12, rect.height - volTop - 2)

        // 极淡网格线（4×4，清透不抢主曲线）
        let gridPath = UIBezierPath()
        let rowYs: [CGFloat] = [12, 12 + (priceH - 12) * 0.25, 12 + (priceH - 12) * 0.75, priceH]
        for y in rowYs {
            gridPath.move(to: CGPoint(x: 0, y: y))
            gridPath.addLine(to: CGPoint(x: w, y: y))
        }
        for col in 1 ..< 4 {
            let x = w * CGFloat(col) / 4.0
            gridPath.move(to: CGPoint(x: x, y: 12))
            gridPath.addLine(to: CGPoint(x: x, y: priceH))
            if showVolumeBars {
                gridPath.move(to: CGPoint(x: x, y: volTop))
                gridPath.addLine(to: CGPoint(x: x, y: volTop + volH))
            }
        }
        UIColor.separator.withAlphaComponent(0.10).setStroke()
        gridPath.lineWidth = 0.4
        gridPath.stroke()

        // 昨收虚线
        let midY = 12 + (priceH - 12) * 0.5
        let dash = UIBezierPath()
        dash.move(to: CGPoint(x: 0, y: midY))
        dash.addLine(to: CGPoint(x: w, y: midY))
        dash.setLineDash([3, 3], count: 2, phase: 0)
        UIColor.secondaryLabel.withAlphaComponent(0.32).setStroke()
        dash.lineWidth = 0.6
        dash.stroke()

        let smallAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]

        // 时间轴
        ("09:30" as NSString).draw(at: CGPoint(x: 2, y: axisY), withAttributes: smallAttrs)
        let midW = (midTimeText as NSString).size(withAttributes: smallAttrs).width
        (midTimeText as NSString).draw(at: CGPoint(x: (w - midW) / 2, y: axisY), withAttributes: smallAttrs)
        let endW = (endTimeText as NSString).size(withAttributes: smallAttrs).width
        (endTimeText as NSString).draw(at: CGPoint(x: w - endW - 2, y: axisY), withAttributes: smallAttrs)

        if isPreMarketEmpty {
            let emptyText = "暂未开盘" as NSString
            let emptyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12),
                .foregroundColor: UIColor.tertiaryLabel,
            ]
            let sz = emptyText.size(withAttributes: emptyAttrs)
            emptyText.draw(at: CGPoint(x: (w - sz.width) / 2, y: midY - sz.height / 2), withAttributes: emptyAttrs)
            return
        }
        guard !candles.isEmpty else { return }

        let pts = candles
        let slotCount = totalTradingSlots > 0 ? max(totalTradingSlots, pts.count) : pts.count
        let denom = CGFloat(max(1, slotCount - 1))

        let closes = pts.map(\.close)
        let ref = prevClose > 0 ? prevClose : (closes.first ?? 1)
        let rawDelta = closes.map { abs($0 - ref) }.max() ?? 0
        let maxDelta = max(ref * 0.001, rawDelta * 1.06)
        let highVal = ref + maxDelta
        let lowVal = ref - maxDelta
        let pctRange = ref > 0 ? maxDelta / ref * 100 : 0.1

        // 分时主题色曲线（严格按全天交易分钟数比例绘制，开盘初期从左侧 09:30 实时向右延伸）
        if pts.count == 1 {
            let ratio = CGFloat((pts[0].close - lowVal) / max(0.0001, highVal - lowVal))
            let y = priceH - 4 - ratio * (priceH - 20)
            MarketTheme.primaryColor.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0, y: y - 2, width: 4, height: 4)).fill()
        } else {
            let linePath = UIBezierPath()
            for (i, c) in pts.enumerated() {
                let x = CGFloat(i) / denom * w
                let ratio = CGFloat((c.close - lowVal) / max(0.0001, highVal - lowVal))
                let y = priceH - 4 - ratio * (priceH - 20)
                if i == 0 {
                    linePath.move(to: CGPoint(x: x, y: y))
                } else {
                    linePath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            MarketTheme.primaryColor.setStroke()
            linePath.lineWidth = 1.4
            linePath.lineJoinStyle = .round
            linePath.stroke()
        }

        // 高低价与涨跌幅文字
        let highStr = String(format: "%.2f", highVal)
        let lowStr = String(format: "%.2f", lowVal)
        let pHighStr = String(format: "+%.2f%%", pctRange)
        let pLowStr = String(format: "-%.2f%%", pctRange)
        (highStr as NSString).draw(at: CGPoint(x: 2, y: 0), withAttributes: smallAttrs)
        (lowStr as NSString).draw(at: CGPoint(x: 2, y: priceH - 12), withAttributes: smallAttrs)
        let pHighW = (pHighStr as NSString).size(withAttributes: smallAttrs).width
        let pLowW = (pLowStr as NSString).size(withAttributes: smallAttrs).width
        (pHighStr as NSString).draw(at: CGPoint(x: w - pHighW - 2, y: 0), withAttributes: smallAttrs)
        (pLowStr as NSString).draw(at: CGPoint(x: w - pLowW - 2, y: priceH - 12), withAttributes: smallAttrs)

        // 底部成交量细条（按全天槽位计算固定细柱宽度，道琼斯等美股指数不展示）
        guard showVolumeBars else { return }
        let maxVol = max(1.0, pts.map(\.volume).max() ?? 1.0)
        let barW = max(1.0, min(1.35, w / CGFloat(max(240, slotCount)) * 0.7))
        for (i, c) in pts.enumerated() {
            let x = CGFloat(i) / denom * w
            let h = max(1.5, CGFloat(c.volume / maxVol) * volH)
            let isUp = i == 0 ? c.close >= ref : c.close >= pts[i - 1].close
            (isUp ? MarketTheme.upColor : MarketTheme.downColor).withAlphaComponent(0.68).setFill()
            UIRectFill(CGRect(x: x, y: volTop + volH - h, width: barW, height: h))
        }
    }
}

// MARK: - 2. 股票自选主页面

final class MarketStockWatchlistViewController: UIViewController {
    /// 全部 10 个分组大盘指数实时缓存（全部3 + 港股3 + 沪深京4 + 美股3）
    private var indexQuotesCache: [String: MarketQuote] = [:]
    private var topIndexCandles: [String: [MarketCandle]] = [:]
    private var cnIndexBreadth: [String: (up: Int, flat: Int, down: Int)] = MarketService.shared.cachedCNIndexBreadth
    private var selectedTopIndex = 0
    private var liveOverview: MarketOverviewSnapshot = MarketService.shared.marketOverviewSnapshot()

    private static let allTrackedIndexIds: [String] = [
        "sh000001", "sz399001", "sh000300", "sz399006",
        "hkHSI", "hkHSCEI", "hkHSCCI",
        "usDJI", "usIXIC", "usNDX",
    ]

    /// 按当前选中的分组返回对应的顶部指数集合（图6-15）
    private var currentTopIndexQuotes: [MarketQuote] {
        let ids: [String]
        switch activeGroupId {
        case "hk":
            ids = ["hkHSI", "hkHSCEI", "hkHSCCI"]
        case "cn":
            ids = ["sh000001", "sz399001", "sh000300", "sz399006"]
        case "us":
            ids = ["usDJI", "usIXIC", "usNDX"]
        default:
            ids = ["sh000001", "hkHSI", "usDJI"]
        }
        return ids.compactMap { indexQuotesCache[$0] }
    }

    /// 自选分时线缓存 & 美股盘前/盘后/夜盘扩展报价缓存
    private var stockSparklines: [String: [Double]] = [:]
    private var sparklineInFlightIds = Set<String>()
    private var usExtendedQuotes: [String: USExtendedQuote] = [:]

    /// 状态
    private var activeGroupId: String = MarketStore.shared.selectedStockGroupId {
        didSet {
            if oldValue != activeGroupId {
                MarketStore.shared.selectedStockGroupId = activeGroupId
            }
        }
    }

    private var sortKey: String?
    private var sortDir: Int = 0 // -1 降序, 1 升序
    /// 简洁列表 / 走势图表模式下右侧第二列当前展示字段（默认 "pct" 涨跌幅）
    private var activeRightColumnKey: String = "pct"
    private var selectedFilterRuleId: String? = MarketStore.shared.selectedStockFilterRuleId {
        didSet {
            if oldValue != selectedFilterRuleId {
                MarketStore.shared.selectedStockFilterRuleId = selectedFilterRuleId
            }
        }
    }

    private var filterBarVisible: Bool = MarketStore.shared.stockWatchFilterBarVisible {
        didSet {
            if oldValue != filterBarVisible {
                MarketStore.shared.stockWatchFilterBarVisible = filterBarVisible
            }
        }
    }

    private var liveTimer: Timer?
    private var isRefreshing = false
    private var isSyncingHorizScroll = false

    /// 顶部天蓝渐变氛围背景（与行情首页一致）
    private let skyBackdropView = MarketSkyHeaderBackdropView()

    // 顶部指数条
    private let idxBar = UIView()
    private let idxLeftBtn = UIControl()
    private let idxNameLbl = UILabel()
    private let idxPriceLbl = UILabel()
    private let idxPctLbl = UILabel()
    private let idxArrowIcon = UIImageView()

    // 主卡片
    private let mainCard = UIView()
    private let groupScrollView = UIScrollView()
    private let groupTabsStack = UIStackView()
    private let pageContentContainer = UIView()
    private var panPreviewView: UIView?
    private var panTargetGroupIndex: Int?
    private var panDirection: Int = 0 // 1 = 下一组（左滑）, -1 = 上一组（右滑）
    private let viewModeBtn = UIButton(type: .system)
    private let filterBtn = UIButton(type: .system)
    private let undoColBtn = UIButton(type: .system)
    private let sortPriceCtrl = SectorSortHeaderControl(title: "最新价")
    private let sortPctCtrl = SectorSortHeaderControl(title: "涨跌幅")
    private let horizHeaderScroll = UIScrollView()
    private let horizHeaderStack = UIStackView()
    private weak var horizBodyScroll: UIScrollView?
    private let filterBarContainer = UIView()
    private let filterBarScroll = UIScrollView()
    private let filterBarStack = UIStackView()
    private let filterSettingsBtn = UIButton(type: .system)
    private var filterBarHeightConstraint: NSLayoutConstraint?

    /// 港股和美股分组隐藏漏斗筛选图标与筛选条
    private var supportsFilterBar: Bool {
        activeGroupId != "hk" && activeGroupId != "us"
    }

    private let listScrollView = UIScrollView()
    private let pullRefreshHeader = MarketDotsRefreshHeaderView()
    private let listStack = UIStackView()

    // 遮罩与下拉弹层
    private let dimOverlay = UIControl()
    private let idxDropdown = UIView()
    private let idxStatsStack = UIStackView()
    private let idxCurveView = WatchlistIndexCurveView()
    private let idxSegStack = UIStackView()

    private let groupDropdown = UIView()
    private let dropdownGroupScroll = UIScrollView()
    private let dropdownGroupTabsStack = UIStackView()
    private let groupGridStack = UIStackView()

    private let viewPopover = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "股票自选"
        view.backgroundColor = MarketTheme.pageBackground

        seedTopIndices()
        ensureValidActiveGroup()

        setupNavBar()
        setupLayout()
        setupOverlays()
        renderAll()
        refreshLiveData()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStoreChanged),
            name: MarketStore.didChangeNotification,
            object: nil
        )
    }

    deinit {
        liveTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        let navApp = UINavigationBarAppearance()
        navApp.configureWithTransparentBackground()
        navApp.titleTextAttributes = [.foregroundColor: UIColor.label]
        navigationItem.standardAppearance = navApp
        navigationItem.scrollEdgeAppearance = navApp
        ensureValidActiveGroup()
        renderAll()
        refreshLiveData()
        startLiveTimer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        liveTimer?.invalidate()
        liveTimer = nil
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            let isDark = traitCollection.userInterfaceStyle == .dark
            filterSettingsBtn.layer.borderColor = isDark
                ? UIColor.white.withAlphaComponent(0.12).cgColor
                : UIColor.clear.cgColor
        }
    }

    private func seedTopIndices() {
        let catalog = Dictionary(uniqueKeysWithValues: MarketService.shared.allIndicesCatalog.map { ($0.id, $0) })
        for id in Self.allTrackedIndexIds {
            if let q = catalog[id] {
                indexQuotesCache[id] = q
            }
        }
    }

    private func ensureValidActiveGroup() {
        let groups = MarketStore.shared.stockGroups
        if !groups.contains(where: { $0.id == activeGroupId }), let first = groups.first {
            activeGroupId = first.id
        }
    }

    private func startLiveTimer() {
        liveTimer?.invalidate()
        let t = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self, self.view.window != nil else { return }
            let watched = MarketStore.shared.watchlist.filter { $0.kind != .fund }
            let trading = watched.contains { $0.region.isTradingNow() }
                || self.currentTopIndexQuotes.contains { $0.region.isTradingNow() }
                || !self.idxDropdown.isHidden
            guard trading else { return }
            self.refreshLiveData()
        }
        RunLoop.main.add(t, forMode: .common)
        liveTimer = t
    }

    // MARK: - 导航栏

    private func setupNavBar() {
        let searchBtn = UIBarButtonItem(
            image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)),
            style: .plain,
            target: self,
            action: #selector(openSearch)
        )
        searchBtn.tintColor = .label
        navigationItem.rightBarButtonItem = searchBtn
    }

    // MARK: - 页面布局

    private func setupLayout() {
        // 0. 全屏柔和天蓝渐变氛围背景（与基金首页完全一致，贯通整页）
        skyBackdropView.showsWeatherEffects = false
        skyBackdropView.isFullPageMode = true
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // 1. 顶部指数快览条
        idxBar.backgroundColor = .clear
        idxBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(idxBar)

        idxNameLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
        idxPriceLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        idxPctLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        idxArrowIcon.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
        )
        idxArrowIcon.tintColor = .secondaryLabel
        idxArrowIcon.contentMode = .scaleAspectFit

        let idxLeftStack = UIStackView(arrangedSubviews: [idxNameLbl, idxPriceLbl, idxPctLbl, idxArrowIcon])
        idxLeftStack.axis = .horizontal
        idxLeftStack.alignment = .center
        idxLeftStack.spacing = 6
        idxLeftStack.isUserInteractionEnabled = false
        idxLeftStack.translatesAutoresizingMaskIntoConstraints = false
        idxLeftBtn.addSubview(idxLeftStack)
        idxLeftBtn.addTarget(self, action: #selector(toggleIndexDropdown), for: .touchUpInside)
        idxLeftBtn.translatesAutoresizingMaskIntoConstraints = false

        let fundLinkBtn = UIButton(type: .system)
        fundLinkBtn.setTitle("基金自选 ›", for: .normal)
        fundLinkBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        fundLinkBtn.setTitleColor(.secondaryLabel, for: .normal)
        fundLinkBtn.addTarget(self, action: #selector(openFundWatchlist), for: .touchUpInside)
        fundLinkBtn.translatesAutoresizingMaskIntoConstraints = false

        idxBar.addSubview(idxLeftBtn)
        idxBar.addSubview(fundLinkBtn)

        // 2. 白色圆角主卡片
        mainCard.backgroundColor = StockDetailUI.translucentCardBg
        mainCard.layer.borderWidth = 0.5
        mainCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        mainCard.layer.cornerRadius = 20
        mainCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        mainCard.clipsToBounds = true
        mainCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mainCard)

        // 2a. 可左右滑动的分组栏 + 固定右侧 ≡+ 按钮
        let groupBar = UIView()
        groupBar.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(groupBar)

        groupScrollView.showsHorizontalScrollIndicator = false
        groupScrollView.alwaysBounceHorizontal = true
        groupScrollView.delegate = self
        groupScrollView.translatesAutoresizingMaskIntoConstraints = false
        groupBar.addSubview(groupScrollView)

        groupTabsStack.axis = .horizontal
        groupTabsStack.spacing = 18
        groupTabsStack.alignment = .fill
        groupTabsStack.translatesAutoresizingMaskIntoConstraints = false
        groupScrollView.addSubview(groupTabsStack)

        let groupMoreBtn = UIButton(type: .system)
        groupMoreBtn.setImage(
            UIImage(systemName: "text.badge.plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .medium)),
            for: .normal
        )
        groupMoreBtn.tintColor = .secondaryLabel
        groupMoreBtn.backgroundColor = FundSurfaceTheme.subtleFill
        groupMoreBtn.layer.cornerRadius = 8
        groupMoreBtn.layer.cornerCurve = .continuous
        groupMoreBtn.clipsToBounds = true
        groupMoreBtn.addTarget(self, action: #selector(openGroupDropdown), for: .touchUpInside)
        groupMoreBtn.translatesAutoresizingMaskIntoConstraints = false
        groupBar.addSubview(groupMoreBtn)

        // 2b. 分组页面内容容器（透明融入全屏柔和背景，支持左右滑动切组）
        pageContentContainer.backgroundColor = .clear
        pageContentContainer.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(pageContentContainer)

        let groupPan = UIPanGestureRecognizer(target: self, action: #selector(handleGroupPan(_:)))
        groupPan.delegate = self
        pageContentContainer.addGestureRecognizer(groupPan)

        // 工具图标 + 排序列头（去掉 i 图标；最新价固定位置不随第二列标题长度晃动）
        let subHeader = UIView()
        subHeader.translatesAutoresizingMaskIntoConstraints = false
        pageContentContainer.addSubview(subHeader)

        let editBtn = UIButton(type: .system)
        editBtn.setImage(Self.makeEditListIcon(size: 13.5), for: .normal)
        editBtn.tintColor = .secondaryLabel
        editBtn.addTarget(self, action: #selector(openColumnEdit), for: .touchUpInside)
        viewModeBtn.tintColor = .secondaryLabel
        viewModeBtn.addTarget(self, action: #selector(openViewPopover), for: .touchUpInside)
        filterBtn.setImage(Self.makeFunnelIcon(selected: filterBarVisible, size: 14), for: .normal)
        filterBtn.addTarget(self, action: #selector(toggleFilterBar), for: .touchUpInside)

        undoColBtn.setImage(
            UIImage(systemName: "arrow.uturn.backward", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .medium)),
            for: .normal
        )
        undoColBtn.tintColor = .label
        undoColBtn.isHidden = true
        undoColBtn.addTarget(self, action: #selector(resetRightColumn), for: .touchUpInside)

        let toolsStack = UIStackView(arrangedSubviews: [editBtn, viewModeBtn, filterBtn, undoColBtn])
        toolsStack.axis = .horizontal
        toolsStack.spacing = 14
        toolsStack.alignment = .center
        toolsStack.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(toolsStack)

        sortPriceCtrl.addAction(UIAction { [weak self] _ in self?.toggleSort("price") }, for: .touchUpInside)
        sortPctCtrl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.toggleSort(self.activeRightColumnKey)
        }, for: .touchUpInside)
        sortPriceCtrl.translatesAutoresizingMaskIntoConstraints = false
        sortPctCtrl.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(sortPriceCtrl)
        subHeader.addSubview(sortPctCtrl)

        // 横滑列表专用可横滑列头（与下方数据列左右联动，默认展示最新价/涨跌幅/涨跌额等）
        horizHeaderScroll.showsHorizontalScrollIndicator = false
        horizHeaderScroll.delegate = self
        horizHeaderScroll.isHidden = true
        horizHeaderScroll.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(horizHeaderScroll)

        horizHeaderStack.axis = .horizontal
        horizHeaderStack.alignment = .fill
        horizHeaderStack.spacing = 0
        horizHeaderStack.translatesAutoresizingMaskIntoConstraints = false
        horizHeaderScroll.addSubview(horizHeaderStack)

        // 2c. 筛选标签栏 + 右侧固定设置按钮（透明融入整页柔和背景）
        filterBarContainer.backgroundColor = .clear
        filterBarContainer.clipsToBounds = true
        filterBarContainer.translatesAutoresizingMaskIntoConstraints = false
        pageContentContainer.addSubview(filterBarContainer)
        let fbH = filterBarContainer.heightAnchor.constraint(equalToConstant: filterBarVisible ? 48 : 0)
        filterBarHeightConstraint = fbH

        filterBarScroll.showsHorizontalScrollIndicator = false
        filterBarScroll.translatesAutoresizingMaskIntoConstraints = false
        filterBarContainer.addSubview(filterBarScroll)

        filterBarStack.axis = .horizontal
        filterBarStack.spacing = 8
        filterBarStack.alignment = .center
        filterBarStack.translatesAutoresizingMaskIntoConstraints = false
        filterBarScroll.addSubview(filterBarStack)

        filterSettingsBtn.setImage(Self.makeHexagonSettingsIcon(size: 16), for: .normal)
        filterSettingsBtn.tintColor = UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor.label.withAlphaComponent(0.85) : UIColor.secondaryLabel
        }
        filterSettingsBtn.backgroundColor = .clear
        filterSettingsBtn.layer.cornerRadius = 10
        filterSettingsBtn.layer.borderWidth = 0
        filterSettingsBtn.addTarget(self, action: #selector(openFilterSettings), for: .touchUpInside)
        filterSettingsBtn.translatesAutoresizingMaskIntoConstraints = false
        filterBarContainer.addSubview(filterSettingsBtn)

        // 2d. 列表滚动区（透明融入全屏柔和背景，顶部接入三点跳动下拉刷新头）
        listScrollView.alwaysBounceVertical = true
        listScrollView.backgroundColor = .clear
        listScrollView.delegate = self
        listScrollView.translatesAutoresizingMaskIntoConstraints = false
        pageContentContainer.addSubview(listScrollView)

        pullRefreshHeader.translatesAutoresizingMaskIntoConstraints = false
        listScrollView.addSubview(pullRefreshHeader)

        listStack.axis = .vertical
        listStack.spacing = 0
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listScrollView.addSubview(listStack)

        NSLayoutConstraint.activate([
            idxBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            idxBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            idxBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            idxBar.heightAnchor.constraint(equalToConstant: 36),

            idxLeftStack.topAnchor.constraint(equalTo: idxLeftBtn.topAnchor),
            idxLeftStack.leadingAnchor.constraint(equalTo: idxLeftBtn.leadingAnchor),
            idxLeftStack.trailingAnchor.constraint(equalTo: idxLeftBtn.trailingAnchor),
            idxLeftStack.bottomAnchor.constraint(equalTo: idxLeftBtn.bottomAnchor),

            idxLeftBtn.leadingAnchor.constraint(equalTo: idxBar.leadingAnchor, constant: 16),
            idxLeftBtn.centerYAnchor.constraint(equalTo: idxBar.centerYAnchor),

            fundLinkBtn.trailingAnchor.constraint(equalTo: idxBar.trailingAnchor, constant: -14),
            fundLinkBtn.centerYAnchor.constraint(equalTo: idxBar.centerYAnchor),

            mainCard.topAnchor.constraint(equalTo: idxBar.bottomAnchor, constant: 2),
            mainCard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mainCard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mainCard.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            groupBar.topAnchor.constraint(equalTo: mainCard.topAnchor),
            groupBar.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            groupBar.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            groupBar.heightAnchor.constraint(equalToConstant: 44),

            groupMoreBtn.trailingAnchor.constraint(equalTo: groupBar.trailingAnchor, constant: -12),
            groupMoreBtn.centerYAnchor.constraint(equalTo: groupBar.centerYAnchor),
            groupMoreBtn.widthAnchor.constraint(equalToConstant: 28),
            groupMoreBtn.heightAnchor.constraint(equalToConstant: 26),

            groupScrollView.topAnchor.constraint(equalTo: groupBar.topAnchor),
            groupScrollView.leadingAnchor.constraint(equalTo: groupBar.leadingAnchor),
            groupScrollView.trailingAnchor.constraint(equalTo: groupMoreBtn.leadingAnchor, constant: -10),
            groupScrollView.bottomAnchor.constraint(equalTo: groupBar.bottomAnchor),

            groupTabsStack.topAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.topAnchor),
            groupTabsStack.leadingAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.leadingAnchor, constant: 14),
            groupTabsStack.trailingAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.trailingAnchor, constant: -14),
            groupTabsStack.bottomAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.bottomAnchor),
            groupTabsStack.heightAnchor.constraint(equalTo: groupScrollView.frameLayoutGuide.heightAnchor),

            pageContentContainer.topAnchor.constraint(equalTo: groupBar.bottomAnchor),
            pageContentContainer.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            pageContentContainer.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            pageContentContainer.bottomAnchor.constraint(equalTo: mainCard.bottomAnchor),

            subHeader.topAnchor.constraint(equalTo: pageContentContainer.topAnchor),
            subHeader.leadingAnchor.constraint(equalTo: pageContentContainer.leadingAnchor),
            subHeader.trailingAnchor.constraint(equalTo: pageContentContainer.trailingAnchor),
            subHeader.heightAnchor.constraint(equalToConstant: 38),

            toolsStack.leadingAnchor.constraint(equalTo: subHeader.leadingAnchor, constant: 14),
            toolsStack.centerYAnchor.constraint(equalTo: subHeader.centerYAnchor),

            sortPctCtrl.trailingAnchor.constraint(equalTo: subHeader.trailingAnchor, constant: -14),
            sortPctCtrl.centerYAnchor.constraint(equalTo: subHeader.centerYAnchor),
            sortPctCtrl.heightAnchor.constraint(equalToConstant: 34),

            sortPriceCtrl.trailingAnchor.constraint(equalTo: subHeader.trailingAnchor, constant: -96),
            sortPriceCtrl.centerYAnchor.constraint(equalTo: subHeader.centerYAnchor),
            sortPriceCtrl.heightAnchor.constraint(equalToConstant: 34),

            horizHeaderScroll.topAnchor.constraint(equalTo: subHeader.topAnchor),
            horizHeaderScroll.bottomAnchor.constraint(equalTo: subHeader.bottomAnchor),
            horizHeaderScroll.leadingAnchor.constraint(equalTo: subHeader.leadingAnchor, constant: 132),
            horizHeaderScroll.trailingAnchor.constraint(equalTo: subHeader.trailingAnchor, constant: -10),

            horizHeaderStack.topAnchor.constraint(equalTo: horizHeaderScroll.contentLayoutGuide.topAnchor),
            horizHeaderStack.leadingAnchor.constraint(equalTo: horizHeaderScroll.contentLayoutGuide.leadingAnchor),
            horizHeaderStack.trailingAnchor.constraint(equalTo: horizHeaderScroll.contentLayoutGuide.trailingAnchor),
            horizHeaderStack.bottomAnchor.constraint(equalTo: horizHeaderScroll.contentLayoutGuide.bottomAnchor),
            horizHeaderStack.heightAnchor.constraint(equalTo: horizHeaderScroll.frameLayoutGuide.heightAnchor),

            filterBarContainer.topAnchor.constraint(equalTo: subHeader.bottomAnchor),
            filterBarContainer.leadingAnchor.constraint(equalTo: pageContentContainer.leadingAnchor),
            filterBarContainer.trailingAnchor.constraint(equalTo: pageContentContainer.trailingAnchor),
            fbH,

            filterSettingsBtn.trailingAnchor.constraint(equalTo: filterBarContainer.trailingAnchor, constant: -10),
            filterSettingsBtn.centerYAnchor.constraint(equalTo: filterBarContainer.centerYAnchor),
            filterSettingsBtn.widthAnchor.constraint(equalToConstant: 36),
            filterSettingsBtn.heightAnchor.constraint(equalToConstant: 36),

            filterBarScroll.topAnchor.constraint(equalTo: filterBarContainer.topAnchor),
            filterBarScroll.leadingAnchor.constraint(equalTo: filterBarContainer.leadingAnchor),
            filterBarScroll.trailingAnchor.constraint(equalTo: filterSettingsBtn.leadingAnchor, constant: -6),
            filterBarScroll.bottomAnchor.constraint(equalTo: filterBarContainer.bottomAnchor),

            filterBarStack.topAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.topAnchor),
            filterBarStack.leadingAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.leadingAnchor, constant: 12),
            filterBarStack.trailingAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.trailingAnchor, constant: -8),
            filterBarStack.bottomAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.bottomAnchor),
            filterBarStack.heightAnchor.constraint(equalTo: filterBarScroll.frameLayoutGuide.heightAnchor),

            listScrollView.topAnchor.constraint(equalTo: filterBarContainer.bottomAnchor),
            listScrollView.leadingAnchor.constraint(equalTo: pageContentContainer.leadingAnchor),
            listScrollView.trailingAnchor.constraint(equalTo: pageContentContainer.trailingAnchor),
            listScrollView.bottomAnchor.constraint(equalTo: pageContentContainer.bottomAnchor),

            pullRefreshHeader.bottomAnchor.constraint(equalTo: listScrollView.contentLayoutGuide.topAnchor),
            pullRefreshHeader.leadingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.leadingAnchor),
            pullRefreshHeader.trailingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.trailingAnchor),
            pullRefreshHeader.heightAnchor.constraint(equalToConstant: MarketDotsRefreshHeaderView.headerHeight),

            listStack.topAnchor.constraint(equalTo: listScrollView.contentLayoutGuide.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listScrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])
    }

    private func makeToolIconButton(systemName: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: systemName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .regular)), for: .normal)
        b.tintColor = .secondaryLabel
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    // MARK: - 遮罩与 3 个弹层（指数曲线下拉 / 分组下拉 / 视图切换气泡）

    private func setupOverlays() {
        dimOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.38)
        dimOverlay.isHidden = true
        dimOverlay.addTarget(self, action: #selector(closeAllOverlays), for: .touchUpInside)
        dimOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(dimOverlay)

        // 1. 顶部指数分时曲线下拉面板（磨砂玻璃悬浮卡片，融入顶部天空背景）
        idxDropdown.backgroundColor = .clear
        idxDropdown.layer.cornerRadius = 20
        idxDropdown.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        idxDropdown.clipsToBounds = true
        idxDropdown.layer.borderWidth = 0.5
        idxDropdown.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        idxDropdown.isHidden = true
        idxDropdown.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(idxDropdown)

        // 与顶部背景完全一致的柔和天空向下延伸（强制不透明，完全遮挡后方自选股列表）
        let idxSkyBackdrop = MarketSkyHeaderBackdropView()
        idxSkyBackdrop.showsWeatherEffects = false
        idxSkyBackdrop.isFullPageMode = true
        idxSkyBackdrop.isOpaqueBackdrop = true
        idxSkyBackdrop.translatesAutoresizingMaskIntoConstraints = false
        idxDropdown.addSubview(idxSkyBackdrop)
        NSLayoutConstraint.activate([
            idxSkyBackdrop.topAnchor.constraint(equalTo: idxDropdown.topAnchor),
            idxSkyBackdrop.leadingAnchor.constraint(equalTo: idxDropdown.leadingAnchor),
            idxSkyBackdrop.trailingAnchor.constraint(equalTo: idxDropdown.trailingAnchor),
            idxSkyBackdrop.heightAnchor.constraint(equalTo: view.heightAnchor),
        ])

        idxStatsStack.axis = .horizontal
        idxStatsStack.spacing = 6
        idxStatsStack.alignment = .center

        idxCurveView.isUserInteractionEnabled = true
        idxCurveView.addGestureRecognizer(ClosureTapGesture { [weak self] in
            guard let self else { return }
            let quotes = self.currentTopIndexQuotes
            guard !quotes.isEmpty else { return }
            let safeIdx = max(0, min(quotes.count - 1, self.selectedTopIndex))
            let target = quotes[safeIdx]
            self.closeAllOverlays()
            let detail: UIViewController = target.isCNIndex ? CNIndexDetailViewController(quote: target) : MarketStockDetailViewController(quote: target)
            self.navigationController?.pushViewController(detail, animated: true)
        })
        idxCurveView.translatesAutoresizingMaskIntoConstraints = false
        idxCurveView.heightAnchor.constraint(equalToConstant: 158).isActive = true

        let segWrap = UIView()
        segWrap.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? MarketTheme.softFill
                : UIColor(red: 0.96, green: 0.965, blue: 0.975, alpha: 1)
        }
        segWrap.layer.cornerRadius = 18
        idxSegStack.axis = .horizontal
        idxSegStack.distribution = .fillEqually
        idxSegStack.spacing = 4
        idxSegStack.translatesAutoresizingMaskIntoConstraints = false
        segWrap.addSubview(idxSegStack)
        NSLayoutConstraint.activate([
            idxSegStack.topAnchor.constraint(equalTo: segWrap.topAnchor, constant: 3),
            idxSegStack.leadingAnchor.constraint(equalTo: segWrap.leadingAnchor, constant: 3),
            idxSegStack.trailingAnchor.constraint(equalTo: segWrap.trailingAnchor, constant: -3),
            idxSegStack.bottomAnchor.constraint(equalTo: segWrap.bottomAnchor, constant: -3),
            segWrap.heightAnchor.constraint(equalToConstant: 36),
        ])

        let idxDropStack = UIStackView(arrangedSubviews: [idxStatsStack, idxCurveView, segWrap])
        idxDropStack.axis = .vertical
        idxDropStack.spacing = 10
        idxDropStack.translatesAutoresizingMaskIntoConstraints = false
        idxDropdown.addSubview(idxDropStack)

        // 2. 分组下拉面板（顶部栏与 mainCard.groupBar 像素级完全重合，展开/收起零抖动）
        groupDropdown.backgroundColor = MarketTheme.cardBackground
        groupDropdown.layer.cornerRadius = 20
        groupDropdown.clipsToBounds = true
        groupDropdown.isHidden = true
        groupDropdown.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(groupDropdown)

        let ddTopBar = UIView()
        ddTopBar.translatesAutoresizingMaskIntoConstraints = false
        groupDropdown.addSubview(ddTopBar)

        dropdownGroupScroll.showsHorizontalScrollIndicator = false
        dropdownGroupScroll.alwaysBounceHorizontal = true
        dropdownGroupScroll.translatesAutoresizingMaskIntoConstraints = false
        ddTopBar.addSubview(dropdownGroupScroll)

        dropdownGroupTabsStack.axis = .horizontal
        dropdownGroupTabsStack.spacing = 18
        dropdownGroupTabsStack.alignment = .fill
        dropdownGroupTabsStack.translatesAutoresizingMaskIntoConstraints = false
        dropdownGroupScroll.addSubview(dropdownGroupTabsStack)

        let ddCloseBtn = UIButton(type: .system)
        ddCloseBtn.setImage(
            UIImage(systemName: "text.badge.plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)),
            for: .normal
        )
        ddCloseBtn.tintColor = .secondaryLabel
        ddCloseBtn.backgroundColor = MarketTheme.cardBackground
        ddCloseBtn.addTarget(self, action: #selector(closeAllOverlays), for: .touchUpInside)
        ddCloseBtn.translatesAutoresizingMaskIntoConstraints = false
        ddTopBar.addSubview(ddCloseBtn)

        NSLayoutConstraint.activate([
            ddTopBar.topAnchor.constraint(equalTo: groupDropdown.topAnchor),
            ddTopBar.leadingAnchor.constraint(equalTo: groupDropdown.leadingAnchor),
            ddTopBar.trailingAnchor.constraint(equalTo: groupDropdown.trailingAnchor),
            ddTopBar.heightAnchor.constraint(equalToConstant: 44),

            ddCloseBtn.trailingAnchor.constraint(equalTo: ddTopBar.trailingAnchor, constant: -6),
            ddCloseBtn.centerYAnchor.constraint(equalTo: ddTopBar.centerYAnchor),
            ddCloseBtn.widthAnchor.constraint(equalToConstant: 38),
            ddCloseBtn.heightAnchor.constraint(equalToConstant: 36),

            dropdownGroupScroll.topAnchor.constraint(equalTo: ddTopBar.topAnchor),
            dropdownGroupScroll.leadingAnchor.constraint(equalTo: ddTopBar.leadingAnchor),
            dropdownGroupScroll.trailingAnchor.constraint(equalTo: ddCloseBtn.leadingAnchor, constant: -2),
            dropdownGroupScroll.bottomAnchor.constraint(equalTo: ddTopBar.bottomAnchor),

            dropdownGroupTabsStack.topAnchor.constraint(equalTo: dropdownGroupScroll.contentLayoutGuide.topAnchor),
            dropdownGroupTabsStack.leadingAnchor.constraint(equalTo: dropdownGroupScroll.contentLayoutGuide.leadingAnchor, constant: 14),
            dropdownGroupTabsStack.trailingAnchor.constraint(equalTo: dropdownGroupScroll.contentLayoutGuide.trailingAnchor, constant: -14),
            dropdownGroupTabsStack.bottomAnchor.constraint(equalTo: dropdownGroupScroll.contentLayoutGuide.bottomAnchor),
            dropdownGroupTabsStack.heightAnchor.constraint(equalTo: dropdownGroupScroll.frameLayoutGuide.heightAnchor),
        ])

        groupGridStack.axis = .vertical
        groupGridStack.spacing = 12

        let mgrBtn = makeSoftActionButton(title: "⚙ 管理分组", action: #selector(openGroupManager))
        let addBtn = makeSoftActionButton(title: "＋ 添加分组", action: #selector(openAddGroupModal))
        let ddBtns = UIStackView(arrangedSubviews: [mgrBtn, addBtn])
        ddBtns.axis = .horizontal
        ddBtns.distribution = .fillEqually
        ddBtns.spacing = 10

        let gDropStack = UIStackView(arrangedSubviews: [groupGridStack, ddBtns])
        gDropStack.axis = .vertical
        gDropStack.spacing = 14
        gDropStack.translatesAutoresizingMaskIntoConstraints = false
        groupDropdown.addSubview(gDropStack)

        // 3. 视图模式气泡菜单（统一 16×16 图标尺寸 + 文字严格左对齐 + 未选中浅灰）
        viewPopover.backgroundColor = MarketTheme.cardBackground
        viewPopover.layer.cornerRadius = 12
        viewPopover.layer.shadowColor = UIColor.black.cgColor
        viewPopover.layer.shadowOpacity = 0.16
        viewPopover.layer.shadowRadius = 14
        viewPopover.layer.shadowOffset = CGSize(width: 0, height: 6)
        viewPopover.isHidden = true
        viewPopover.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(viewPopover)

        let modes: [(Int, UIImage?, String)] = [
            (0, Self.makeThreeVerticalBarsIcon(size: 15), "简洁列表"),
            (1, UIImage(systemName: "chart.xyaxis.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)), "走势图表"),
            (2, UIImage(systemName: "list.bullet", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)), "横滑列表"),
        ]
        let vpStack = UIStackView()
        vpStack.axis = .vertical
        vpStack.translatesAutoresizingMaskIntoConstraints = false
        for (idx, iconImg, title) in modes {
            let row = UIControl()
            row.tag = 4400 + idx

            let iv = UIImageView(image: iconImg)
            iv.contentMode = .scaleAspectFit
            iv.tag = 4410
            iv.isUserInteractionEnabled = false
            iv.translatesAutoresizingMaskIntoConstraints = false

            let lbl = UILabel()
            lbl.text = title
            lbl.font = .systemFont(ofSize: 13.5, weight: .regular)
            lbl.tag = 4420
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false

            row.addSubview(iv)
            row.addSubview(lbl)
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 42),
                iv.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                iv.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                iv.widthAnchor.constraint(equalToConstant: 16),
                iv.heightAnchor.constraint(equalToConstant: 16),
                lbl.leadingAnchor.constraint(equalTo: iv.trailingAnchor, constant: 10),
                lbl.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])
            row.addAction(UIAction { [weak self] _ in
                MarketStore.shared.stockWatchViewMode = idx
                self?.closeAllOverlays()
                self?.renderAll()
            }, for: .touchUpInside)
            vpStack.addArrangedSubview(row)
        }
        viewPopover.addSubview(vpStack)

        NSLayoutConstraint.activate([
            dimOverlay.topAnchor.constraint(equalTo: idxBar.topAnchor),
            dimOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            idxDropdown.topAnchor.constraint(equalTo: view.topAnchor),
            idxDropdown.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            idxDropdown.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            idxDropStack.topAnchor.constraint(equalTo: idxBar.bottomAnchor, constant: 6),
            idxDropStack.leadingAnchor.constraint(equalTo: idxDropdown.leadingAnchor, constant: 14),
            idxDropStack.trailingAnchor.constraint(equalTo: idxDropdown.trailingAnchor, constant: -14),
            idxDropStack.bottomAnchor.constraint(equalTo: idxDropdown.bottomAnchor, constant: -14),

            groupDropdown.topAnchor.constraint(equalTo: mainCard.topAnchor),
            groupDropdown.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            groupDropdown.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            gDropStack.topAnchor.constraint(equalTo: ddTopBar.bottomAnchor, constant: 10),
            gDropStack.leadingAnchor.constraint(equalTo: groupDropdown.leadingAnchor, constant: 14),
            gDropStack.trailingAnchor.constraint(equalTo: groupDropdown.trailingAnchor, constant: -14),
            gDropStack.bottomAnchor.constraint(equalTo: groupDropdown.bottomAnchor, constant: -16),

            viewPopover.topAnchor.constraint(equalTo: mainCard.topAnchor, constant: 84),
            viewPopover.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            viewPopover.widthAnchor.constraint(equalToConstant: 138),

            vpStack.topAnchor.constraint(equalTo: viewPopover.topAnchor, constant: 4),
            vpStack.leadingAnchor.constraint(equalTo: viewPopover.leadingAnchor),
            vpStack.trailingAnchor.constraint(equalTo: viewPopover.trailingAnchor),
            vpStack.bottomAnchor.constraint(equalTo: viewPopover.bottomAnchor, constant: -4),
        ])
    }

    private func makeSoftActionButton(title: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .regular)
        b.setTitleColor(.label, for: .normal)
        b.backgroundColor = MarketTheme.softFill
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 40).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    // MARK: - 实时数据拉取

    private func beginPullRefresh() {
        pullRefreshHeader.state = .refreshing
        UIView.animate(withDuration: 0.22) {
            self.listScrollView.contentInset.top = MarketDotsRefreshHeaderView.headerHeight
        }
        refreshLiveData()
    }

    private func endPullRefresh() {
        guard pullRefreshHeader.state == .refreshing || listScrollView.contentInset.top > 0 else { return }
        UIView.animate(withDuration: 0.24, animations: {
            self.listScrollView.contentInset.top = 0
        }) { _ in
            self.pullRefreshHeader.state = .idle
            self.pullRefreshHeader.updatePullProgress(0)
        }
    }

    @objc private func handleStoreChanged() {
        ensureValidActiveGroup()
        renderAll()
    }

    private func refreshLiveData() {
        guard !isRefreshing else {
            endPullRefresh()
            return
        }
        isRefreshing = true

        let watchedStocks = MarketStore.shared.watchlist.filter { $0.kind != .fund }
        let trackedIndices = Self.allTrackedIndexIds.compactMap { indexQuotesCache[$0] }
        let combined = trackedIndices + watchedStocks

        MarketService.shared.fetchLiveQuotes(for: combined) { [weak self] updated in
            guard let self else { return }
            self.isRefreshing = false
            self.endPullRefresh()

            let map = Dictionary(updated.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
            for id in Self.allTrackedIndexIds {
                if let u = map[id] {
                    self.indexQuotesCache[id] = u
                }
            }

            let updatedStocks = watchedStocks.compactMap { map[$0.id] }
            if !updatedStocks.isEmpty {
                MarketStore.shared.updateWatchlistQuotes(updatedStocks)
                MarketStore.shared.checkAndTriggerStockAlerts(for: updatedStocks)
            }
            self.renderAll()
        }

        // 拉取当前分组及全部分组大盘指数的真实分时线（当前分组优先）
        let activeIds = Set(currentTopIndexQuotes.map(\.id))
        let orderedIndices = currentTopIndexQuotes + trackedIndices.filter { !activeIds.contains($0.id) }
        for idxQ in orderedIndices {
            MarketService.shared.fetchMinutePoints(for: idxQ) { [weak self] candles in
                guard let self, !candles.isEmpty else { return }
                self.topIndexCandles[idxQ.id] = candles
                self.renderTopIndexArea()
            }
        }

        // 拉取全市场统计与 A 股四大指数成分股涨平跌家数
        MarketService.shared.fetchLiveMarketOverview { [weak self] snap in
            self?.liveOverview = snap
            self?.renderTopIndexArea()
        }
        MarketService.shared.fetchCNIndexBreadth { [weak self] map in
            guard let self, !map.isEmpty else { return }
            self.cnIndexBreadth.merge(map) { _, new in new }
            self.renderTopIndexArea()
        }

        // 拉取自选美股盘前 / 盘后 / 夜盘实时扩展报价（对齐图3 EQWL 行下方扩展行情）
        MarketService.shared.fetchUSExtendedQuotes(for: watchedStocks) { [weak self] extMap in
            guard let self, !extMap.isEmpty else { return }
            self.usExtendedQuotes.merge(extMap) { _, new in new }
            self.renderStockList()
        }

        // 拉取自选股真实迷你分时线（当前分组优先，覆盖全部自选股不再受前15只限制）
        let curGroup = currentGroupStocks()
        let curSet = Set(curGroup.map(\.id))
        let orderedStocks = curGroup + watchedStocks.filter { !curSet.contains($0.id) }
        fetchSparklinesIfNeeded(for: orderedStocks, force: true)
    }

    private func fetchSparklinesIfNeeded(for stocks: [MarketQuote], force: Bool) {
        for stock in stocks {
            if !force, stockSparklines[stock.id] != nil { continue }
            guard !sparklineInFlightIds.contains(stock.id) else { continue }
            sparklineInFlightIds.insert(stock.id)
            MarketService.shared.fetchMinutePoints(for: stock) { [weak self] candles in
                guard let self else { return }
                self.sparklineInFlightIds.remove(stock.id)
                guard !candles.isEmpty else { return }
                let closes = candles.map(\.close)
                if stock.region == .us, !MarketRegion.us.isTradingNow(),
                   let existing = self.stockSparklines[stock.id], existing.count >= 10
                {
                    let minP = closes.min() ?? 0
                    let maxP = closes.max() ?? 0
                    if closes.count < 10 || abs(maxP - minP) < 0.00001 {
                        return
                    }
                }
                self.stockSparklines[stock.id] = closes
                if MarketStore.shared.stockWatchViewMode == 1 {
                    self.renderStockList()
                }
            }
        }
    }

    // MARK: - 渲染

    private func renderAll() {
        renderTopIndexArea()
        renderGroupTabs()
        renderSortHeaders()
        renderFilterBar()
        renderStockList()
        updateViewPopoverSelection()
    }

    private func renderTopIndexArea() {
        let quotes = currentTopIndexQuotes
        guard !quotes.isEmpty else { return }
        let safeIdx = max(0, min(quotes.count - 1, selectedTopIndex))
        let q = quotes[safeIdx]
        let col = MarketTheme.changeColor(for: q.changePercent)

        idxNameLbl.text = q.name
        idxPriceLbl.text = q.formattedPrice
        idxPriceLbl.textColor = col
        idxPctLbl.text = MarketTheme.formatPercent(q.changePercent)
        idxPctLbl.textColor = col

        let isBeforeOpen = q.region.isBeforeContinuousOpen()

        // 下拉面板统计胶囊（沪深指数：成交 xxx手 + 上涨/平盘/下跌；港股/美股指数：成交 + 最高 + 最低）
        idxStatsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let pills: [(String, String, UIColor)]
        if q.region == .cnSH || q.region == .cnSZ {
            if isBeforeOpen {
                pills = [
                    ("状态", q.statusText, .label),
                    ("成交", "--", .label),
                    ("上涨", "-", MarketTheme.upColor),
                    ("平盘", "-", .label),
                    ("下跌", "-", MarketTheme.downColor),
                ]
            } else if let b = cnIndexBreadth[q.id] {
                pills = [
                    ("成交", q.volumeText, .label),
                    ("上涨", "\(b.up)", MarketTheme.upColor),
                    ("平盘", "\(b.flat)", .label),
                    ("下跌", "\(b.down)", MarketTheme.downColor),
                ]
            } else {
                pills = [
                    ("成交", q.volumeText, .label),
                    ("上涨", "-", MarketTheme.upColor),
                    ("平盘", "-", .label),
                    ("下跌", "-", MarketTheme.downColor),
                ]
            }
        } else {
            let cs = topIndexCandles[q.id] ?? []
            let candleHigh = cs.map(\.high).max() ?? 0
            let candleLow = cs.map(\.low).filter { $0 > 0 }.min() ?? 0
            let effHigh = max(q.high, candleHigh)
            let effLow: Double = {
                if q.low > 0, candleLow > 0 { return min(q.low, candleLow) }
                return q.low > 0 ? q.low : candleLow
            }()
            let highCol: UIColor = (q.prevClose > 0 && effHigh < q.prevClose) ? MarketTheme.downColor : MarketTheme.upColor
            let lowCol: UIColor = (q.prevClose > 0 && effLow >= q.prevClose) ? MarketTheme.upColor : MarketTheme.downColor
            pills = [
                ("成交", isBeforeOpen ? "--" : q.volumeText, .label),
                ("最高", (isBeforeOpen || effHigh <= 0) ? "--" : String(format: "%.2f", effHigh), highCol),
                ("最低", (isBeforeOpen || effLow <= 0) ? "--" : String(format: "%.2f", effLow), lowCol),
            ]
        }
        for (k, v, vc) in pills {
            let lbl = UILabel()
            let attr = NSMutableAttributedString(string: "\(k) ", attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.secondaryLabel])
            attr.append(NSAttributedString(string: v, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: vc]))
            lbl.attributedText = attr
            let wrap = UIView()
            wrap.backgroundColor = MarketTheme.softFill
            wrap.layer.cornerRadius = 6
            lbl.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 4),
                lbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 7),
                lbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -7),
                lbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -4),
            ])
            idxStatsStack.addArrangedSubview(wrap)
        }
        idxStatsStack.addArrangedSubview(UIView())

        // 分时曲线（道琼斯等美股指数不展示底部成交量柱；盘中含午休按全天槽位延伸，已收盘铺满全天）
        let isInProgress = q.region.isIntradaySessionInProgress()
        idxCurveView.prevClose = q.prevClose
        idxCurveView.isPreMarketEmpty = isBeforeOpen
        idxCurveView.showVolumeBars = (q.region != .us)
        if q.region == .hk {
            idxCurveView.totalTradingSlots = isInProgress ? 331 : 0
            idxCurveView.midTimeText = "12:00/13:00"
            idxCurveView.endTimeText = "16:00"
        } else if q.region == .us {
            idxCurveView.totalTradingSlots = isInProgress ? 391 : 0
            idxCurveView.midTimeText = "12:45"
            idxCurveView.endTimeText = "16:00"
        } else {
            idxCurveView.totalTradingSlots = isInProgress ? 242 : 0
            idxCurveView.midTimeText = "11:30/13:00"
            idxCurveView.endTimeText = "15:00"
        }
        idxCurveView.candles = isBeforeOpen ? [] : (topIndexCandles[q.id] ?? [])

        // 底部指数分段切换（3 个或 4 个，适配 沪深京 4 指数）
        let segFontSize: CGFloat = quotes.count >= 4 ? 12 : 12.5
        idxSegStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, item) in quotes.enumerated() {
            let on = i == safeIdx
            let b = UIButton(type: .system)
            b.setTitle(item.name, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: segFontSize, weight: on ? .bold : .medium)
            b.titleLabel?.adjustsFontSizeToFitWidth = true
            b.titleLabel?.minimumScaleFactor = 0.8
            b.backgroundColor = on ? .label : .clear
            b.setTitleColor(on ? .systemBackground : .secondaryLabel, for: .normal)
            b.layer.cornerRadius = 15
            b.addAction(UIAction { [weak self] _ in
                self?.selectedTopIndex = i
                self?.renderTopIndexArea()
            }, for: .touchUpInside)
            idxSegStack.addArrangedSubview(b)
        }
    }

    private func renderGroupTabs() {
        let groups = MarketStore.shared.stockGroups
        groupTabsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        dropdownGroupTabsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for g in groups {
            let isSelected = g.id == activeGroupId
            let makeTabItem: (Bool) -> UIView = { closeOverlay in
                let container = UIView()
                let btn = UIButton(type: .system)
                btn.setTitle(g.name, for: .normal)
                btn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: isSelected ? .bold : .medium)
                btn.setTitleColor(isSelected ? .label : .secondaryLabel, for: .normal)
                btn.translatesAutoresizingMaskIntoConstraints = false
                btn.addAction(UIAction { [weak self] _ in
                    self?.activeGroupId = g.id
                    self?.selectedTopIndex = 0
                    if closeOverlay { self?.closeAllOverlays() }
                    self?.renderAll()
                }, for: .touchUpInside)

                container.addSubview(btn)
                NSLayoutConstraint.activate([
                    btn.topAnchor.constraint(equalTo: container.topAnchor),
                    btn.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                    btn.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                    btn.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                ])

                if isSelected {
                    let line = UIView()
                    line.backgroundColor = UIColor(red: 0.90, green: 0.22, blue: 0.21, alpha: 1)
                    line.layer.cornerRadius = 1.5
                    line.translatesAutoresizingMaskIntoConstraints = false
                    container.addSubview(line)
                    NSLayoutConstraint.activate([
                        line.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                        line.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                        line.widthAnchor.constraint(equalToConstant: 22),
                        line.heightAnchor.constraint(equalToConstant: 3),
                    ])
                    if !closeOverlay {
                        TopNavMotion.animateRebuiltUnderline(line, in: self.groupTabsStack, key: "stock_watchlist_group")
                    }
                }
                return container
            }
            let tabItem = makeTabItem(false)
            groupTabsStack.addArrangedSubview(tabItem)
            dropdownGroupTabsStack.addArrangedSubview(makeTabItem(true))
            if isSelected {
                DispatchQueue.main.async { [weak self, weak tabItem] in
                    guard let self, let tabItem, self.groupScrollView.bounds.width > 0 else { return }
                    self.groupScrollView.layoutIfNeeded()
                    let targetRect = tabItem.convert(tabItem.bounds, to: self.groupScrollView).insetBy(dx: -16, dy: 0)
                    self.groupScrollView.scrollRectToVisible(targetRect, animated: false)
                    TopNavMotion.applyEdgeFade(to: self.groupScrollView, fadeWidth: 26)
                }
            }
        }

        // 同时更新分组下拉 3 列网格
        groupGridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let cols = 3
        let rows = (groups.count + cols - 1) / cols
        for r in 0 ..< rows {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 8
            for c in 0 ..< cols {
                let idx = r * cols + c
                if idx < groups.count {
                    let g = groups[idx]
                    let cnt = MarketStore.shared.stocks(inGroup: g).count
                    let on = g.id == activeGroupId
                    let b = UIButton(type: .system)
                    b.setTitle("\(g.name) (\(cnt))", for: .normal)
                    b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .bold : .regular)
                    b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
                    b.contentHorizontalAlignment = .leading
                    b.addAction(UIAction { [weak self] _ in
                        self?.activeGroupId = g.id
                        self?.selectedTopIndex = 0
                        self?.closeAllOverlays()
                        self?.renderAll()
                    }, for: .touchUpInside)
                    rowStack.addArrangedSubview(b)
                } else {
                    rowStack.addArrangedSubview(UIView())
                }
            }
            groupGridStack.addArrangedSubview(rowStack)
        }
    }

    private func renderSortHeaders() {
        let isHoriz = (MarketStore.shared.stockWatchViewMode == 2)
        sortPriceCtrl.isHidden = isHoriz
        sortPctCtrl.isHidden = isHoriz
        horizHeaderScroll.isHidden = !isHoriz
        undoColBtn.isHidden = isHoriz || (activeRightColumnKey == "pct")

        // 确保当前选中的右侧列仍在已启用列中，否则重置为涨跌幅
        let activeCols = MarketStore.shared.stockWatchColumns.filter { $0.isEnabled && $0.key != "price" }
        if !activeCols.contains(where: { $0.key == activeRightColumnKey }) {
            activeRightColumnKey = "pct"
            undoColBtn.isHidden = true
        }
        let rightColTitle = activeCols.first(where: { $0.key == activeRightColumnKey })?.title ?? "涨跌幅"
        sortPctCtrl.title = rightColTitle

        if isHoriz {
            let enabledCols = MarketStore.shared.stockWatchColumns.filter(\.isEnabled)
            horizHeaderStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for col in enabledCols {
                let wrap = UIView()
                wrap.translatesAutoresizingMaskIntoConstraints = false
                let ctrl = SectorSortHeaderControl(title: col.title)
                if sortKey == col.key, sortDir != 0 {
                    ctrl.sortState = (sortDir == 1) ? .ascending : .descending
                } else {
                    ctrl.sortState = .none
                }
                ctrl.addAction(UIAction { [weak self] _ in
                    self?.toggleSort(col.key)
                }, for: .touchUpInside)
                ctrl.translatesAutoresizingMaskIntoConstraints = false
                wrap.addSubview(ctrl)
                NSLayoutConstraint.activate([
                    wrap.widthAnchor.constraint(equalToConstant: 82),
                    wrap.heightAnchor.constraint(equalToConstant: 38),
                    ctrl.topAnchor.constraint(equalTo: wrap.topAnchor),
                    ctrl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
                    ctrl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -2),
                ])
                horizHeaderStack.addArrangedSubview(wrap)
            }
        } else {
            if sortKey == "price", sortDir != 0 {
                sortPriceCtrl.sortState = (sortDir == 1) ? .ascending : .descending
            } else {
                sortPriceCtrl.sortState = .none
            }
            if sortKey == activeRightColumnKey, sortDir != 0 {
                sortPctCtrl.sortState = (sortDir == 1) ? .ascending : .descending
            } else {
                sortPctCtrl.sortState = .none
            }
        }
    }

    private func currentGroupStocks() -> [MarketQuote] {
        guard let group = MarketStore.shared.stockGroups.first(where: { $0.id == activeGroupId }) else { return [] }
        return MarketStore.shared.stocks(inGroup: group)
    }

    private func renderFilterBar() {
        let allowFilter = supportsFilterBar
        filterBtn.isHidden = !allowFilter
        if !allowFilter {
            filterBarHeightConstraint?.constant = 0
            return
        }
        filterBarHeightConstraint?.constant = filterBarVisible ? 48 : 0
        filterBtn.setImage(Self.makeFunnelIcon(selected: filterBarVisible, size: 14), for: .normal)
        let base = currentGroupStocks()
        let enabledRules = MarketStore.shared.stockWatchFilterRules.filter(\.isEnabled)
        if let selId = selectedFilterRuleId, !enabledRules.contains(where: { $0.id == selId }) {
            selectedFilterRuleId = nil
        }

        filterBarStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for rule in enabledRules {
            let matchedCnt = base.filter { rule.matches($0) }.count
            let isOn = (selectedFilterRuleId == rule.id)
            let pill = WatchlistGradientFilterPill(title: rule.displayTitle, count: matchedCnt, isSelected: isOn)
            pill.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.selectedFilterRuleId = (self.selectedFilterRuleId == rule.id) ? nil : rule.id
                self.renderFilterBar()
                self.renderStockList()
            }, for: .touchUpInside)
            filterBarStack.addArrangedSubview(pill)
        }
    }

    /// 图2（未选中深灰框漏斗） / 图3（选中红蓝渐变实心漏斗）
    private static func makeFunnelIcon(selected: Bool, size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let w = size
            let h = size
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 1.4, y: 1.8))
            path.addLine(to: CGPoint(x: w - 1.4, y: 1.8))
            path.addLine(to: CGPoint(x: w * 0.62, y: h * 0.48))
            path.addLine(to: CGPoint(x: w * 0.62, y: h - 1.4))
            path.addLine(to: CGPoint(x: w * 0.38, y: h * 0.78))
            path.addLine(to: CGPoint(x: w * 0.38, y: h * 0.48))
            path.close()

            if selected {
                let cg = ctx.cgContext
                cg.saveGState()
                path.addClip()
                let colors = [
                    UIColor(red: 0.99, green: 0.16, blue: 0.32, alpha: 1).cgColor,
                    UIColor(red: 0.99, green: 0.48, blue: 0.58, alpha: 1).cgColor,
                    UIColor(red: 0.45, green: 0.74, blue: 0.99, alpha: 1).cgColor,
                ] as CFArray
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.48, 1.0]) {
                    cg.drawLinearGradient(
                        grad,
                        start: CGPoint(x: w * 0.25, y: 1.5),
                        end: CGPoint(x: w * 0.68, y: h - 1.2),
                        options: []
                    )
                }
                cg.restoreGState()
            } else {
                UIColor(white: 0.48, alpha: 1).setStroke()
                path.lineWidth = 1.4
                path.lineJoinStyle = .round
                path.stroke()
            }
        }.withRenderingMode(.alwaysOriginal)
    }

    /// 图4 右侧固定六边形螺母设置图标
    private static func makeHexagonSettingsIcon(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { _ in
            let cx = size / 2
            let cy = size / 2
            let r = size * 0.44
            let hex = UIBezierPath()
            for i in 0 ..< 6 {
                let angle = CGFloat(i) * (.pi / 3) - .pi / 6
                let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
                if i == 0 { hex.move(to: pt) } else { hex.addLine(to: pt) }
            }
            hex.close()
            hex.lineWidth = 1.3
            hex.lineJoinStyle = .round
            UIColor.black.setStroke()
            hex.stroke()

            let innerR = size * 0.14
            let circle = UIBezierPath(ovalIn: CGRect(x: cx - innerR, y: cy - innerR, width: innerR * 2, height: innerR * 2))
            circle.lineWidth = 1.3
            circle.stroke()
        }.withRenderingMode(.alwaysTemplate)
    }

    /// 图2 左侧第一个工具图标：斜铅笔 + 三根横线
    private static func makeEditListIcon(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size + 2, height: size))
        return renderer.image { _ in
            UIColor.black.setStroke()
            // 左侧斜铅笔
            let pen = UIBezierPath()
            pen.move(to: CGPoint(x: 1.5, y: size - 2.0))
            pen.addLine(to: CGPoint(x: 2.5, y: size - 5.2))
            pen.addLine(to: CGPoint(x: 6.2, y: 1.8))
            pen.addLine(to: CGPoint(x: 8.2, y: 3.1))
            pen.addLine(to: CGPoint(x: 4.5, y: size - 3.9))
            pen.close()
            pen.lineWidth = 1.15
            pen.lineJoinStyle = .round
            pen.stroke()

            // 右侧三根横线
            let lines = UIBezierPath()
            let ys: [CGFloat] = [size * 0.42, size * 0.65, size * 0.88]
            for (idx, y) in ys.enumerated() {
                let startX: CGFloat = idx == 0 ? 8.2 : 6.4
                lines.move(to: CGPoint(x: startX, y: y))
                lines.addLine(to: CGPoint(x: size + 0.8, y: y))
            }
            lines.lineWidth = 1.2
            lines.lineCapStyle = .round
            lines.stroke()
        }.withRenderingMode(.alwaysTemplate)
    }

    private static func makeThreeVerticalBarsIcon(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(UIColor.black.cgColor)
            let barW: CGFloat = 1.4
            let barH: CGFloat = size * 0.78
            let y = (size - barH) / 2
            let gap = (size - barW * 3) / 4
            for i in 0 ..< 3 {
                let x = gap + CGFloat(i) * (barW + gap)
                let rect = CGRect(x: x, y: y, width: barW, height: barH)
                UIBezierPath(roundedRect: rect, cornerRadius: barW / 2).fill()
            }
        }.withRenderingMode(.alwaysTemplate)
    }

    private func updateViewPopoverSelection() {
        let mode = MarketStore.shared.stockWatchViewMode
        switch mode {
        case 0:
            viewModeBtn.setImage(Self.makeThreeVerticalBarsIcon(size: 13.5), for: .normal)
        case 2:
            viewModeBtn.setImage(UIImage(systemName: "list.bullet", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .regular)), for: .normal)
        default:
            viewModeBtn.setImage(UIImage(systemName: "chart.xyaxis.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .regular)), for: .normal)
        }
        for i in 0 ..< 3 {
            if let row = viewPopover.viewWithTag(4400 + i) {
                let selected = (i == mode)
                let col = selected ? UIColor.label : UIColor.secondaryLabel.withAlphaComponent(0.65)
                if let iv = row.viewWithTag(4410) as? UIImageView {
                    iv.tintColor = col
                }
                if let lbl = row.viewWithTag(4420) as? UILabel {
                    lbl.font = .systemFont(ofSize: 13.5, weight: selected ? .semibold : .regular)
                    lbl.textColor = col
                }
            }
        }
    }

    private func renderStockList() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let groupBase = currentGroupStocks()
        let activeRule = supportsFilterBar
            ? selectedFilterRuleId.flatMap { id in
                MarketStore.shared.stockWatchFilterRules.first(where: { $0.id == id && $0.isEnabled })
            }
            : nil
        var items = activeRule != nil ? groupBase.filter { activeRule!.matches($0) } : groupBase

        if let sortKey, sortDir != 0 {
            items.sort { a, b in
                let lhs = numericSortValue(sortKey, for: a)
                let rhs = numericSortValue(sortKey, for: b)
                return sortDir == -1 ? lhs > rhs : lhs < rhs
            }
        }

        // 若选中了筛选条件，顶部展示图6样式的筛选结果摘要条（含「关闭筛选」和「刷新最新符合条件的自选股 ↻」）
        if let rule = activeRule {
            listStack.addArrangedSubview(makeFilterResultBanner(rule: rule, count: items.count))
            if items.isEmpty {
                let emptyLbl = UILabel()
                emptyLbl.text = "暂无符合条件的自选股"
                emptyLbl.font = .systemFont(ofSize: 14)
                emptyLbl.textColor = .tertiaryLabel
                emptyLbl.textAlignment = .center
                let wrap = UIView()
                emptyLbl.translatesAutoresizingMaskIntoConstraints = false
                wrap.addSubview(emptyLbl)
                NSLayoutConstraint.activate([
                    emptyLbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 64),
                    emptyLbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 20),
                    emptyLbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -20),
                    emptyLbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -64),
                ])
                listStack.addArrangedSubview(wrap)
                return
            }
        } else if items.isEmpty {
            listStack.addArrangedSubview(makeEmptyView())
            return
        }

        let mode = MarketStore.shared.stockWatchViewMode
        if mode == 2 {
            listStack.addArrangedSubview(makeHorizontalTable(items: items))
        } else {
            let showSpark = (mode == 1)
            if showSpark {
                fetchSparklinesIfNeeded(for: items, force: false)
            }
            for q in items {
                listStack.addArrangedSubview(makeStockRow(q, showSparkline: showSpark))
            }
        }

        // 底部双操作按钮 + 免责声明（完全通透融入全屏柔和背景）
        let actionsWrap = UIView()
        actionsWrap.backgroundColor = .clear

        let cardBottom = UIView()
        cardBottom.backgroundColor = .clear
        cardBottom.layer.cornerRadius = 16
        cardBottom.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardBottom.clipsToBounds = true
        cardBottom.translatesAutoresizingMaskIntoConstraints = false
        actionsWrap.addSubview(cardBottom)

        let b1 = makeSoftActionButton(title: "+ 兴趣找股", action: #selector(openInterestDiscovery))
        let b2 = makeSoftActionButton(title: "+ 添加股票", action: #selector(openAddStockActionSheet))
        let row = UIStackView(arrangedSubviews: [b1, b2])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        cardBottom.addSubview(row)

        let note = UILabel()
        note.text = "行情由第三方提供，详见使用声明"
        note.font = .systemFont(ofSize: 11.5)
        note.textColor = .tertiaryLabel
        note.textAlignment = .center
        note.translatesAutoresizingMaskIntoConstraints = false
        actionsWrap.addSubview(note)

        NSLayoutConstraint.activate([
            cardBottom.topAnchor.constraint(equalTo: actionsWrap.topAnchor),
            cardBottom.leadingAnchor.constraint(equalTo: actionsWrap.leadingAnchor),
            cardBottom.trailingAnchor.constraint(equalTo: actionsWrap.trailingAnchor),

            row.topAnchor.constraint(equalTo: cardBottom.topAnchor, constant: 14),
            row.leadingAnchor.constraint(equalTo: cardBottom.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: cardBottom.trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: cardBottom.bottomAnchor, constant: -14),

            note.topAnchor.constraint(equalTo: cardBottom.bottomAnchor, constant: 16),
            note.leadingAnchor.constraint(equalTo: actionsWrap.leadingAnchor, constant: 16),
            note.trailingAnchor.constraint(equalTo: actionsWrap.trailingAnchor, constant: -16),
            note.bottomAnchor.constraint(equalTo: actionsWrap.bottomAnchor, constant: -24),
        ])
        listStack.addArrangedSubview(actionsWrap)
    }

    private func makeStockRow(_ q: MarketQuote, showSparkline: Bool) -> UIView {
        let ctrl = UIControl()
        ctrl.backgroundColor = .clear

        let nameLbl = UILabel()
        nameLbl.text = q.name
        nameLbl.font = .systemFont(ofSize: 15.5, weight: .regular)
        nameLbl.lineBreakMode = .byTruncatingTail

        let codeLbl = UILabel()
        codeLbl.text = q.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        codeLbl.textColor = .secondaryLabel

        let codeRow = MarketTheme.makeCodeRow(for: q, codeLabel: codeLbl)
        let leftStack = UIStackView(arrangedSubviews: [nameLbl, codeRow])
        leftStack.axis = .vertical
        leftStack.spacing = 2
        leftStack.isUserInteractionEnabled = false
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(leftStack)

        let priceLbl = UILabel()
        priceLbl.text = q.formattedPrice
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .semibold)
        priceLbl.textColor = MarketTheme.changeColor(for: q.changePercent)
        priceLbl.textAlignment = .right
        priceLbl.adjustsFontSizeToFitWidth = true
        priceLbl.minimumScaleFactor = 0.78
        priceLbl.isUserInteractionEnabled = false
        priceLbl.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(priceLbl)

        let isSusp = q.isSuspendedNow
        let isFlat = abs(q.changePercent) < 0.0001
        let pctBtn = UIButton(type: .system)
        let badgeRaw = isSusp ? "停牌" : columnValue(activeRightColumnKey, for: q)
        pctBtn.setAttributedTitle(makeStyledPctBadgeTitle(badgeRaw, color: .white), for: .normal)
        pctBtn.titleLabel?.adjustsFontSizeToFitWidth = true
        pctBtn.titleLabel?.minimumScaleFactor = 0.72
        pctBtn.backgroundColor = (isSusp || isFlat) ? MarketTheme.suspendedGrayColor : MarketTheme.changeColor(for: q.changePercent)
        pctBtn.layer.cornerRadius = 6
        pctBtn.clipsToBounds = true
        pctBtn.translatesAutoresizingMaskIntoConstraints = false
        pctBtn.addAction(UIAction { [weak self] _ in
            self?.cycleRightColumn()
        }, for: .touchUpInside)
        ctrl.addSubview(pctBtn)

        let ext = (q.region == .us && q.kind != .index) ? usExtendedQuotes[q.id] : nil
        let mainCenterYOffset: CGFloat = ext != nil ? -7 : 0

        var constraints: [NSLayoutConstraint] = [
            ctrl.heightAnchor.constraint(greaterThanOrEqualToConstant: ext != nil ? 62 : 48),
            pctBtn.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14),
            pctBtn.centerYAnchor.constraint(equalTo: ctrl.centerYAnchor, constant: mainCenterYOffset),
            pctBtn.widthAnchor.constraint(equalToConstant: 72),
            pctBtn.heightAnchor.constraint(equalToConstant: 27),

            priceLbl.trailingAnchor.constraint(equalTo: pctBtn.leadingAnchor, constant: -10),
            priceLbl.centerYAnchor.constraint(equalTo: ctrl.centerYAnchor, constant: mainCenterYOffset),
            priceLbl.widthAnchor.constraint(equalToConstant: 68),

            leftStack.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14),
            leftStack.centerYAnchor.constraint(equalTo: ctrl.centerYAnchor, constant: mainCenterYOffset),
        ]

        if let ext {
            let extPriceLbl = UILabel()
            extPriceLbl.text = String(format: "%.3f", ext.price)
            extPriceLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            extPriceLbl.textColor = .label
            extPriceLbl.textAlignment = .right
            extPriceLbl.isUserInteractionEnabled = false
            extPriceLbl.translatesAutoresizingMaskIntoConstraints = false

            let extPctLbl = UILabel()
            extPctLbl.text = MarketTheme.formatPercent(ext.changePercent)
            extPctLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            extPctLbl.textColor = .label
            extPctLbl.isUserInteractionEnabled = false
            extPctLbl.translatesAutoresizingMaskIntoConstraints = false

            let extTagLbl = UILabel()
            extTagLbl.text = " \(ext.sessionTag) "
            extTagLbl.font = .systemFont(ofSize: 9.5, weight: .regular)
            extTagLbl.textColor = .secondaryLabel
            extTagLbl.backgroundColor = MarketTheme.softFill
            extTagLbl.layer.cornerRadius = 3
            extTagLbl.clipsToBounds = true
            extTagLbl.isUserInteractionEnabled = false
            extTagLbl.translatesAutoresizingMaskIntoConstraints = false

            ctrl.addSubview(extPriceLbl)
            ctrl.addSubview(extPctLbl)
            ctrl.addSubview(extTagLbl)
            constraints.append(contentsOf: [
                extTagLbl.trailingAnchor.constraint(equalTo: pctBtn.trailingAnchor),
                extTagLbl.topAnchor.constraint(equalTo: pctBtn.bottomAnchor, constant: 3),
                extTagLbl.heightAnchor.constraint(equalToConstant: 14),

                extPctLbl.trailingAnchor.constraint(equalTo: extTagLbl.leadingAnchor, constant: -4),
                extPctLbl.centerYAnchor.constraint(equalTo: extTagLbl.centerYAnchor),

                extPriceLbl.trailingAnchor.constraint(equalTo: priceLbl.trailingAnchor),
                extPriceLbl.centerYAnchor.constraint(equalTo: extTagLbl.centerYAnchor),
            ])
        }

        if showSparkline {
            let isCallAuction = q.region.isPreMarketCallAuction()
            let hideCurve = isCallAuction || isSusp
            let pts = hideCurve ? [] : (stockSparklines[q.id] ?? [])
            let spark = MarketMiniSparklineView()
            spark.isUp = q.changePercent >= 0
            spark.isDashedPlaceholder = hideCurve
            spark.prevClose = q.prevClose > 0 ? q.prevClose : nil
            spark.showAreaFill = true
            if q.isSuspendedNow || isCallAuction || q.isHolidayNow() {
                spark.progressRatio = 1.0
            } else if let sched = q.globalIndexSchedule, let tz = TimeZone(identifier: sched.tzIdentifier) {
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = tz
                let comps = cal.dateComponents([.weekday, .hour, .minute], from: Date())
                let wd = comps.weekday ?? 2
                let p = sched.startHM.split(separator: ":").compactMap { Int($0) }
                let startMin = p.count == 2 ? (p[0] * 60 + p[1]) : 540
                let effectiveSlots: Int = {
                    if let earlyClose = MarketRegion.exchangeEarlyCloseMinutes(tzIdentifier: sched.tzIdentifier) {
                        return max(60, earlyClose - startMin)
                    }
                    return sched.slots
                }()
                let curMin = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
                if wd >= 2, wd <= 6, curMin >= startMin, curMin < startMin + effectiveSlots {
                    spark.progressRatio = max(0.05, min(1.0, CGFloat(curMin - startMin + 1) / CGFloat(effectiveSlots)))
                } else {
                    spark.progressRatio = 1.0
                }
            } else if q.isUSFuture {
                // 美股指期货（NQ00Y/ES00Y/YM00Y）：完整覆盖美东 23 小时四盘段（盘前/盘中/盘后/夜盘），与详情页曲线比例严格对齐
                let now = Date()
                if USMarketSession.isWeekend(now: now) || MarketRegion.us.isMarketHoliday(now: now) {
                    spark.progressRatio = 1.0
                } else {
                    let em = USMarketSession.currentETMinutes(now: now)
                    if em >= 240, em < 570 {
                        spark.progressRatio = max(0.05, min(1.0, CGFloat(em - 240 + 1) / 330.0)) // 盘前 04:00~09:30
                    } else if em >= 570, em < 960 {
                        spark.progressRatio = max(0.05, min(1.0, CGFloat(em - 570 + 1) / 390.0)) // 盘中 09:30~16:00
                    } else if em >= 960, em < 1200 {
                        spark.progressRatio = max(0.05, min(1.0, CGFloat(em - 960 + 1) / 240.0)) // 盘后 16:00~20:00
                    } else if em >= 1200 {
                        spark.progressRatio = max(0.05, min(1.0, CGFloat(em - 1200 + 1) / 480.0)) // 夜盘 20:00~24:00
                    } else {
                        spark.progressRatio = max(0.05, min(1.0, CGFloat(em + 240 + 1) / 480.0)) // 夜盘 00:00~04:00
                    }
                }
            } else if q.region == .us, !q.region.isMarketHoliday() {
                // 美股按当前美东实时盘段（盘前 04:00~09:30 / 盘中 09:30~16:00 / 盘后 16:00~20:00）真实已过时间计算进度，与详情页对齐
                var etCal = Calendar(identifier: .gregorian)
                etCal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
                let ec = etCal.dateComponents([.weekday, .hour, .minute], from: Date())
                let ewd = ec.weekday ?? 2
                let em = (ec.hour ?? 0) * 60 + (ec.minute ?? 0)
                if ewd >= 2, ewd <= 6, em >= 240, em < 570 {
                    spark.progressRatio = max(0.05, min(1.0, CGFloat(em - 240 + 1) / 330.0))
                } else if ewd >= 2, ewd <= 6, em >= 570, em < 960 {
                    spark.progressRatio = max(0.05, min(1.0, CGFloat(em - 570 + 1) / 390.0))
                } else if ewd >= 2, ewd <= 6, em >= 960, em < 1200 {
                    spark.progressRatio = max(0.05, min(1.0, CGFloat(em - 960 + 1) / 240.0))
                } else {
                    spark.progressRatio = 1.0
                }
            } else if q.region.isIntradaySessionInProgress(), !pts.isEmpty {
                let totalSlots: CGFloat = {
                    switch q.region {
                    case .hk: return 331
                    case .us: return 391
                    default: return 242
                    }
                }()
                spark.progressRatio = max(0.05, min(1.0, CGFloat(pts.count) / totalSlots))
            } else {
                spark.progressRatio = 1.0
            }
            spark.values = pts
            spark.isUserInteractionEnabled = false
            spark.translatesAutoresizingMaskIntoConstraints = false
            ctrl.addSubview(spark)
            constraints.append(contentsOf: [
                spark.trailingAnchor.constraint(equalTo: priceLbl.leadingAnchor, constant: -10),
                spark.centerYAnchor.constraint(equalTo: ctrl.centerYAnchor),
                spark.widthAnchor.constraint(equalToConstant: 58),
                spark.heightAnchor.constraint(equalToConstant: 26),
                leftStack.trailingAnchor.constraint(lessThanOrEqualTo: spark.leadingAnchor, constant: -8),
            ])
        } else {
            constraints.append(leftStack.trailingAnchor.constraint(lessThanOrEqualTo: priceLbl.leadingAnchor, constant: -8))
        }

        NSLayoutConstraint.activate(constraints)

        ctrl.addAction(UIAction { [weak self] _ in
            let detail: UIViewController = q.isCNIndex ? CNIndexDetailViewController(quote: q) : MarketStockDetailViewController(quote: q)
            self?.navigationController?.pushViewController(detail, animated: true)
        }, for: .touchUpInside)

        let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleRowLongPress(_:)))
        lp.minimumPressDuration = 0.4
        ctrl.accessibilityIdentifier = q.id
        ctrl.addGestureRecognizer(lp)
        return ctrl
    }

    private func makeHorizontalTable(items: [MarketQuote]) -> UIView {
        let enabledCols = MarketStore.shared.stockWatchColumns.filter(\.isEnabled)
        let container = UIView()
        container.backgroundColor = MarketTheme.cardBackground

        let leftStack = UIStackView()
        leftStack.axis = .vertical
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        let rightScroll = UIScrollView()
        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        horizBodyScroll = rightScroll

        let rightStack = UIStackView()
        rightStack.axis = .vertical
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightStack)

        let colWidth: CGFloat = 82

        // 去掉「名称代码」灰色表头，直接展示数据行并与顶部 horizHeaderScroll 严格对齐联动（支持美股夜盘/盘前/盘后扩展行）
        for q in items {
            let ext = (q.region == .us && q.kind != .index) ? usExtendedQuotes[q.id] : nil
            let rowHeight: CGFloat = ext != nil ? 62 : 48
            let mainCenterYOffset: CGFloat = ext != nil ? -7 : 0

            let lCtrl = UIControl()
            lCtrl.heightAnchor.constraint(equalToConstant: rowHeight).isActive = true
            let n = UILabel(); n.text = q.name; n.font = .systemFont(ofSize: 15.5, weight: .regular); n.lineBreakMode = .byTruncatingTail
            let c = UILabel(); c.text = q.code; c.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular); c.textColor = .secondaryLabel
            let ls = UIStackView(arrangedSubviews: [n, c]); ls.axis = .vertical; ls.spacing = 2; ls.isUserInteractionEnabled = false; ls.translatesAutoresizingMaskIntoConstraints = false
            lCtrl.addSubview(ls)
            NSLayoutConstraint.activate([
                ls.leadingAnchor.constraint(equalTo: lCtrl.leadingAnchor, constant: 14),
                ls.trailingAnchor.constraint(equalTo: lCtrl.trailingAnchor, constant: -6),
                ls.centerYAnchor.constraint(equalTo: lCtrl.centerYAnchor, constant: mainCenterYOffset),
            ])
            lCtrl.addAction(UIAction { [weak self] _ in
                let detail: UIViewController = q.isCNIndex ? CNIndexDetailViewController(quote: q) : MarketStockDetailViewController(quote: q)
                self?.navigationController?.pushViewController(detail, animated: true)
            }, for: .touchUpInside)
            let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleRowLongPress(_:)))
            lp.minimumPressDuration = 0.4
            lCtrl.accessibilityIdentifier = q.id
            lCtrl.addGestureRecognizer(lp)
            leftStack.addArrangedSubview(lCtrl)

            let rRowCtrl = UIControl()
            rRowCtrl.heightAnchor.constraint(equalToConstant: rowHeight).isActive = true
            let rRow = UIStackView()
            rRow.axis = .horizontal
            rRow.alignment = .center
            rRow.isUserInteractionEnabled = false
            rRow.translatesAutoresizingMaskIntoConstraints = false
            rRowCtrl.addSubview(rRow)
            NSLayoutConstraint.activate([
                rRow.topAnchor.constraint(equalTo: rRowCtrl.topAnchor),
                rRow.leadingAnchor.constraint(equalTo: rRowCtrl.leadingAnchor),
                rRow.trailingAnchor.constraint(equalTo: rRowCtrl.trailingAnchor),
                rRow.bottomAnchor.constraint(equalTo: rRowCtrl.bottomAnchor),
            ])
            rRowCtrl.addAction(UIAction { [weak self] _ in
                let detail: UIViewController = q.isCNIndex ? CNIndexDetailViewController(quote: q) : MarketStockDetailViewController(quote: q)
                self?.navigationController?.pushViewController(detail, animated: true)
            }, for: .touchUpInside)
            for col in enabledCols {
                if col.key == "pct" {
                    let cellWrap = UIView()
                    cellWrap.translatesAutoresizingMaskIntoConstraints = false
                    let pill = UILabel()
                    let isSusp = q.isSuspendedNow
                    let isFlat = abs(q.changePercent) < 0.0001
                    let badgeText = isSusp ? "停牌" : MarketTheme.formatPercent(q.changePercent)
                    pill.attributedText = makeStyledPctBadgeTitle(badgeText, color: .white)
                    pill.textAlignment = .center
                    pill.backgroundColor = (isSusp || isFlat) ? MarketTheme.suspendedGrayColor : MarketTheme.changeColor(for: q.changePercent)
                    pill.layer.cornerRadius = 6
                    pill.clipsToBounds = true
                    pill.translatesAutoresizingMaskIntoConstraints = false
                    cellWrap.addSubview(pill)
                    var cellCons: [NSLayoutConstraint] = [
                        cellWrap.widthAnchor.constraint(equalToConstant: colWidth),
                        cellWrap.heightAnchor.constraint(equalToConstant: rowHeight),
                        pill.trailingAnchor.constraint(equalTo: cellWrap.trailingAnchor, constant: -2),
                        pill.centerYAnchor.constraint(equalTo: cellWrap.centerYAnchor, constant: mainCenterYOffset),
                        pill.widthAnchor.constraint(equalToConstant: 72),
                        pill.heightAnchor.constraint(equalToConstant: 27),
                    ]
                    if let ext {
                        let extPctLbl = UILabel()
                        extPctLbl.text = MarketTheme.formatPercent(ext.changePercent)
                        extPctLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
                        extPctLbl.textColor = .label
                        extPctLbl.translatesAutoresizingMaskIntoConstraints = false

                        let extTagLbl = UILabel()
                        extTagLbl.text = " \(ext.sessionTag) "
                        extTagLbl.font = .systemFont(ofSize: 9.5, weight: .regular)
                        extTagLbl.textColor = .secondaryLabel
                        extTagLbl.backgroundColor = MarketTheme.softFill
                        extTagLbl.layer.cornerRadius = 3
                        extTagLbl.clipsToBounds = true
                        extTagLbl.translatesAutoresizingMaskIntoConstraints = false

                        cellWrap.addSubview(extPctLbl)
                        cellWrap.addSubview(extTagLbl)
                        cellCons.append(contentsOf: [
                            extTagLbl.trailingAnchor.constraint(equalTo: pill.trailingAnchor),
                            extTagLbl.topAnchor.constraint(equalTo: pill.bottomAnchor, constant: 3),
                            extTagLbl.heightAnchor.constraint(equalToConstant: 14),
                            extPctLbl.trailingAnchor.constraint(equalTo: extTagLbl.leadingAnchor, constant: -3),
                            extPctLbl.centerYAnchor.constraint(equalTo: extTagLbl.centerYAnchor),
                        ])
                    }
                    NSLayoutConstraint.activate(cellCons)
                    rRow.addArrangedSubview(cellWrap)
                } else if col.key == "price", let ext {
                    let cellWrap = UIView()
                    cellWrap.translatesAutoresizingMaskIntoConstraints = false
                    let l = UILabel()
                    l.text = columnValue(col.key, for: q)
                    l.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .semibold)
                    l.textAlignment = .right
                    l.adjustsFontSizeToFitWidth = true
                    l.minimumScaleFactor = 0.78
                    l.textColor = MarketTheme.changeColor(for: q.changePercent)
                    l.translatesAutoresizingMaskIntoConstraints = false

                    let extPriceLbl = UILabel()
                    extPriceLbl.text = String(format: "%.3f", ext.price)
                    extPriceLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
                    extPriceLbl.textColor = .label
                    extPriceLbl.textAlignment = .right
                    extPriceLbl.translatesAutoresizingMaskIntoConstraints = false

                    cellWrap.addSubview(l)
                    cellWrap.addSubview(extPriceLbl)
                    NSLayoutConstraint.activate([
                        cellWrap.widthAnchor.constraint(equalToConstant: colWidth),
                        cellWrap.heightAnchor.constraint(equalToConstant: rowHeight),
                        l.leadingAnchor.constraint(equalTo: cellWrap.leadingAnchor),
                        l.trailingAnchor.constraint(equalTo: cellWrap.trailingAnchor, constant: -4),
                        l.centerYAnchor.constraint(equalTo: cellWrap.centerYAnchor, constant: mainCenterYOffset),
                        extPriceLbl.trailingAnchor.constraint(equalTo: l.trailingAnchor),
                        extPriceLbl.topAnchor.constraint(equalTo: l.bottomAnchor, constant: 5),
                    ])
                    rRow.addArrangedSubview(cellWrap)
                } else {
                    let l = UILabel()
                    l.text = columnValue(col.key, for: q)
                    l.font = col.key == "price"
                        ? .monospacedDigitSystemFont(ofSize: 15.5, weight: .semibold)
                        : .monospacedDigitSystemFont(ofSize: 14.5, weight: .regular)
                    l.textAlignment = .right
                    l.adjustsFontSizeToFitWidth = true
                    l.minimumScaleFactor = 0.78
                    if col.key == "price" || col.key == "chg" {
                        l.textColor = MarketTheme.changeColor(for: q.changePercent)
                    } else {
                        l.textColor = .label
                    }
                    l.widthAnchor.constraint(equalToConstant: colWidth).isActive = true
                    rRow.addArrangedSubview(l)
                }
            }
            rightStack.addArrangedSubview(rRowCtrl)
        }

        container.addSubview(leftStack)
        container.addSubview(rightScroll)
        NSLayoutConstraint.activate([
            leftStack.topAnchor.constraint(equalTo: container.topAnchor),
            leftStack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            leftStack.widthAnchor.constraint(equalToConstant: 132),
            leftStack.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            rightScroll.topAnchor.constraint(equalTo: container.topAnchor),
            rightScroll.leadingAnchor.constraint(equalTo: leftStack.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -10),
            rightScroll.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            rightStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor),
            rightStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor),
            rightStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
        rightScroll.contentOffset = CGPoint(x: horizHeaderScroll.contentOffset.x, y: 0)
        return container
    }

    private func numericSortValue(_ key: String, for q: MarketQuote) -> Double {
        switch key {
        case "price": return q.price
        case "pct": return q.changePercent
        case "chg": return q.change
        case "amp": return q.prevClose > 0 ? (q.high - q.low) / q.prevClose * 100 : 0
        case "vol": return Self.parseChineseAmount(q.volumeText)
        case "cap": return Self.parseChineseAmount(q.marketCapText)
        case "peS", "peD": return Double(q.peText) ?? 0
        case "turn": return Double(q.turnoverRateText.replacingOccurrences(of: "%", with: "")) ?? 0
        default: return q.changePercent
        }
    }

    private static func parseChineseAmount(_ text: String) -> Double {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasSuffix("万亿") {
            return (Double(s.replacingOccurrences(of: "万亿", with: "")) ?? 0) * 1e12
        } else if s.hasSuffix("亿股") || s.hasSuffix("亿手") || s.hasSuffix("亿") {
            let num = s.replacingOccurrences(of: "亿股", with: "")
                .replacingOccurrences(of: "亿手", with: "")
                .replacingOccurrences(of: "亿", with: "")
            return (Double(num) ?? 0) * 1e8
        } else if s.hasSuffix("万股") || s.hasSuffix("万手") || s.hasSuffix("万") {
            let num = s.replacingOccurrences(of: "万股", with: "")
                .replacingOccurrences(of: "万手", with: "")
                .replacingOccurrences(of: "万", with: "")
            return (Double(num) ?? 0) * 1e4
        }
        return Double(s) ?? 0
    }

    /// 涨跌幅胶囊富文本：数字部分加粗，百分号 `%` 细体且更小（对齐图2）
    private func makeStyledPctBadgeTitle(_ text: String, color: UIColor) -> NSAttributedString {
        let numAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold),
            .foregroundColor: color,
        ]
        guard text.hasSuffix("%") else {
            return NSAttributedString(string: text, attributes: numAttrs)
        }
        let numPart = String(text.dropLast())
        let attr = NSMutableAttributedString(string: numPart, attributes: numAttrs)
        attr.append(NSAttributedString(string: "%", attributes: [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: color,
        ]))
        return attr
    }

    private func columnValue(_ key: String, for q: MarketQuote) -> String {
        switch key {
        case "price": return q.formattedPrice
        case "pct": return MarketTheme.formatPercent(q.changePercent)
        case "chg": return MarketTheme.formatSigned(q.change)
        case "amp":
            let amp = q.prevClose > 0 ? (q.high - q.low) / q.prevClose * 100 : 0
            return String(format: "%.2f%%", max(0, amp))
        case "vol": return q.volumeText
        case "peS", "peD": return q.peText
        case "turn": return q.turnoverRateText
        case "cap": return q.marketCapText
        default: return "--"
        }
    }

    /// 图6：选中筛选条件后的结果摘要卡片（含「关闭筛选」和「刷新最新符合条件的自选股 ↻」）
    private func makeFilterResultBanner(rule: StockWatchFilterRule, count: Int) -> UIView {
        let wrap = UIView()
        wrap.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor.secondarySystemBackground : UIColor(red: 0.99, green: 0.985, blue: 0.99, alpha: 1)
        }

        let titleLbl = UILabel()
        titleLbl.text = "\(count)只自选股\(rule.displayTitle)"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("关闭筛选", for: .normal)
        closeBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .regular)
        closeBtn.setTitleColor(.secondaryLabel, for: .normal)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addAction(UIAction { [weak self] _ in
            self?.selectedFilterRuleId = nil
            self?.renderFilterBar()
            self?.renderStockList()
        }, for: .touchUpInside)

        let refreshBtn = UIButton(type: .system)
        refreshBtn.setTitle("刷新最新符合条件的自选股 ↻", for: .normal)
        refreshBtn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
        refreshBtn.setTitleColor(.secondaryLabel, for: .normal)
        refreshBtn.backgroundColor = MarketTheme.softFill
        refreshBtn.layer.cornerRadius = 11
        refreshBtn.applyContentInsets(UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10))
        refreshBtn.translatesAutoresizingMaskIntoConstraints = false
        refreshBtn.addAction(UIAction { [weak self] _ in
            self?.refreshLiveData()
        }, for: .touchUpInside)

        wrap.addSubview(titleLbl)
        wrap.addSubview(closeBtn)
        wrap.addSubview(refreshBtn)
        NSLayoutConstraint.activate([
            titleLbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 14),
            titleLbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            titleLbl.trailingAnchor.constraint(lessThanOrEqualTo: closeBtn.leadingAnchor, constant: -10),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),

            refreshBtn.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            refreshBtn.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            refreshBtn.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -12),
        ])
        return wrap
    }

    /// 图7：分组下无股票时的空状态（淡蓝圆底文档放大镜插画 + 「你还没有添加股票哦」+ 黑色胶囊「添加股票」）
    private func makeEmptyView() -> UIView {
        let box = UIView()
        box.backgroundColor = .clear
        let illus = WatchlistEmptyIllustrationView()
        illus.translatesAutoresizingMaskIntoConstraints = false

        let t = UILabel()
        t.text = "你还没有添加股票哦"
        t.font = .systemFont(ofSize: 14.5, weight: .regular)
        t.textColor = .secondaryLabel
        t.textAlignment = .center

        let btn = UIButton(type: .system)
        btn.setTitle("添加股票", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        btn.setTitleColor(.systemBackground, for: .normal)
        btn.backgroundColor = .label
        btn.layer.cornerRadius = 22
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.addTarget(self, action: #selector(openAddStockActionSheet), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [illus, t, btn])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 18
        stack.setCustomSpacing(28, after: t)
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            illus.widthAnchor.constraint(equalToConstant: 108),
            illus.heightAnchor.constraint(equalToConstant: 108),
            btn.widthAnchor.constraint(equalToConstant: 146),
            btn.heightAnchor.constraint(equalToConstant: 44),
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 72),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -28),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -60),
        ])
        return box
    }

    // MARK: - 交互事件

    @objc private func toggleIndexDropdown() {
        let willOpen = idxDropdown.isHidden
        closeAllOverlays()
        if willOpen {
            dimOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.32)
            dimOverlay.isHidden = false
            idxDropdown.isHidden = false
            idxBar.backgroundColor = .clear
            view.bringSubviewToFront(dimOverlay)
            view.bringSubviewToFront(idxDropdown)
            view.bringSubviewToFront(idxBar)
            idxArrowIcon.image = UIImage(
                systemName: "chevron.up",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
            )
            renderTopIndexArea()
        }
    }

    @objc private func openGroupDropdown() {
        let willOpen = groupDropdown.isHidden
        closeAllOverlays()
        if willOpen {
            dimOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.38)
            dimOverlay.isHidden = false
            groupDropdown.isHidden = false
            view.bringSubviewToFront(dimOverlay)
            view.bringSubviewToFront(groupDropdown)
            renderGroupTabs()
        }
    }

    @objc private func openViewPopover() {
        let willOpen = viewPopover.isHidden
        closeAllOverlays()
        if willOpen {
            dimOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.38)
            dimOverlay.isHidden = false
            viewPopover.isHidden = false
            view.bringSubviewToFront(dimOverlay)
            view.bringSubviewToFront(viewPopover)
            updateViewPopoverSelection()
        }
    }

    @objc private func closeAllOverlays() {
        dimOverlay.isHidden = true
        idxDropdown.isHidden = true
        groupDropdown.isHidden = true
        viewPopover.isHidden = true
        idxBar.backgroundColor = .clear
        idxArrowIcon.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
        )
    }

    /// 图9：跟手左右滑动切换分组（稍微拖动即实时露出相邻分组内容）
    @objc private func handleGroupPan(_ gr: UIPanGestureRecognizer) {
        let groups = MarketStore.shared.stockGroups
        guard let curIdx = groups.firstIndex(where: { $0.id == activeGroupId }) else { return }
        let width = max(1, mainCard.bounds.width)
        let tx = gr.translation(in: mainCard).x
        let vx = gr.velocity(in: mainCard).x

        switch gr.state {
        case .began:
            panPreviewView?.removeFromSuperview()
            panPreviewView = nil
            panTargetGroupIndex = nil
            panDirection = 0

        case .changed:
            let dir = tx < 0 ? 1 : -1 // 左滑看下一组(1)，右滑看上一组(-1)
            let nextIdx = curIdx + dir
            guard nextIdx >= 0, nextIdx < groups.count else {
                // 边界阻尼
                pageContentContainer.transform = CGAffineTransform(translationX: tx * 0.18, y: 0)
                panPreviewView?.removeFromSuperview()
                panPreviewView = nil
                panTargetGroupIndex = nil
                return
            }

            if panTargetGroupIndex != nextIdx || panPreviewView == nil {
                panPreviewView?.removeFromSuperview()
                let preview = makeGroupPreviewView(for: groups[nextIdx])
                preview.frame = pageContentContainer.frame
                mainCard.insertSubview(preview, belowSubview: pageContentContainer)
                panPreviewView = preview
                panTargetGroupIndex = nextIdx
                panDirection = dir
            }

            let clamped = max(-width, min(width, tx))
            pageContentContainer.transform = CGAffineTransform(translationX: clamped, y: 0)
            let offsetX = (dir == 1 ? width : -width) + clamped
            panPreviewView?.transform = CGAffineTransform(translationX: offsetX, y: 0)

        case .ended, .cancelled:
            let preview = panPreviewView
            let targetIdx = panTargetGroupIndex
            let dir = panDirection
            let shouldCommit = (targetIdx != nil) && (abs(tx) > width * 0.20 || (dir == 1 && vx < -420) || (dir == -1 && vx > 420))

            if shouldCommit, let targetIdx {
                let endX = dir == 1 ? -width : width
                UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseOut], animations: {
                    self.pageContentContainer.transform = CGAffineTransform(translationX: endX, y: 0)
                    preview?.transform = .identity
                }) { _ in
                    self.pageContentContainer.transform = .identity
                    preview?.removeFromSuperview()
                    self.panPreviewView = nil
                    self.panTargetGroupIndex = nil
                    self.activeGroupId = groups[targetIdx].id
                    self.selectedTopIndex = 0
                    self.renderAll()
                    self.scrollActiveGroupTabVisible(index: targetIdx)
                }
            } else {
                let backX = dir == 1 ? width : -width
                UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseOut], animations: {
                    self.pageContentContainer.transform = .identity
                    preview?.transform = CGAffineTransform(translationX: backX, y: 0)
                }) { _ in
                    preview?.removeFromSuperview()
                    self.panPreviewView = nil
                    self.panTargetGroupIndex = nil
                }
            }

        default:
            break
        }
    }

    /// 构造相邻分组轻量预览页（供跟手滑动实时露出）
    private func makeGroupPreviewView(for group: StockWatchGroup) -> UIView {
        let wrap = UIView()
        wrap.backgroundColor = MarketTheme.cardBackground
        wrap.clipsToBounds = true

        let stocks = MarketStore.shared.stocks(inGroup: group)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 38),
            stack.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
        ])

        if stocks.isEmpty {
            stack.addArrangedSubview(makeEmptyView())
        } else {
            let showSpark = (MarketStore.shared.stockWatchViewMode == 1)
            for q in stocks.prefix(10) {
                stack.addArrangedSubview(makeStockRow(q, showSparkline: showSpark))
            }
        }
        return wrap
    }

    private func scrollActiveGroupTabVisible(index: Int) {
        guard index < groupTabsStack.arrangedSubviews.count else { return }
        let target = groupTabsStack.arrangedSubviews[index]
        let rect = target.convert(target.bounds, to: groupScrollView)
        let targetX = max(0, min(
            groupScrollView.contentSize.width - groupScrollView.bounds.width,
            rect.midX - groupScrollView.bounds.width * 0.5
        ))
        if groupScrollView.contentSize.width > groupScrollView.bounds.width {
            groupScrollView.setContentOffset(CGPoint(x: targetX, y: 0), animated: true)
        }
    }

    @objc private func handleRowLongPress(_ gr: UILongPressGestureRecognizer) {
        guard gr.state == .began,
              let anchor = gr.view,
              let stockId = anchor.accessibilityIdentifier,
              let quote = currentGroupStocks().first(where: { $0.id == stockId })
        else { return }
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        showRowActionMenu(for: quote, anchor: anchor)
    }

    /// 图8：长按行弹出悬浮白胶囊菜单（添加到 | 编辑 | 提醒 | 删除）
    private func showRowActionMenu(for quote: MarketQuote, anchor: UIView) {
        view.viewWithTag(98301)?.removeFromSuperview()

        let overlay = UIControl(frame: view.bounds)
        overlay.tag = 98301
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.06)
        overlay.addAction(UIAction { [weak overlay] _ in
            UIView.animate(withDuration: 0.15, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }, for: .touchUpInside)
        view.addSubview(overlay)

        let capsule = UIView()
        capsule.backgroundColor = MarketTheme.cardBackground
        capsule.layer.cornerRadius = 24
        capsule.layer.shadowColor = UIColor.black.cgColor
        capsule.layer.shadowOpacity = 0.15
        capsule.layer.shadowRadius = 14
        capsule.layer.shadowOffset = CGSize(width: 0, height: 6)
        capsule.layer.borderWidth = 0.5
        capsule.layer.borderColor = UIColor.separator.withAlphaComponent(0.25).cgColor
        capsule.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(capsule)

        let actions: [(String, () -> Void)] = [
            ("添加到", { [weak self] in self?.presentAddToGroupSheet(for: [quote]) }),
            ("编辑", { [weak self] in self?.openCurrentGroupStockEdit(preselectStockId: quote.id) }),
            ("提醒", { [weak self] in self?.presentStockAlertSheet(for: quote) }),
            ("删除", { [weak self] in self?.showDeleteConfirmModal(for: quote) }),
        ]

        let hStack = UIStackView()
        hStack.axis = .horizontal
        hStack.alignment = .center
        hStack.spacing = 0
        hStack.translatesAutoresizingMaskIntoConstraints = false
        capsule.addSubview(hStack)

        for (idx, item) in actions.enumerated() {
            if idx > 0 {
                let div = UIView()
                div.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
                div.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    div.widthAnchor.constraint(equalToConstant: 0.6),
                    div.heightAnchor.constraint(equalToConstant: 18),
                ])
                hStack.addArrangedSubview(div)
            }
            let btn = UIButton(type: .system)
            btn.setTitle(item.0, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .regular)
            btn.setTitleColor(.label, for: .normal)
            btn.applyContentInsets(UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16))
            btn.addAction(UIAction { [weak overlay] _ in
                overlay?.removeFromSuperview()
                item.1()
            }, for: .touchUpInside)
            hStack.addArrangedSubview(btn)
        }

        let anchorRect = anchor.convert(anchor.bounds, to: view)
        let menuH: CGFloat = 48
        let topY = min(view.bounds.height - menuH - 40, max(view.safeAreaInsets.top + 12, anchorRect.maxY - 6))

        NSLayoutConstraint.activate([
            capsule.topAnchor.constraint(equalTo: overlay.topAnchor, constant: topY),
            capsule.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            capsule.heightAnchor.constraint(equalToConstant: menuH),

            hStack.topAnchor.constraint(equalTo: capsule.topAnchor),
            hStack.bottomAnchor.constraint(equalTo: capsule.bottomAnchor),
            hStack.leadingAnchor.constraint(equalTo: capsule.leadingAnchor, constant: 6),
            hStack.trailingAnchor.constraint(equalTo: capsule.trailingAnchor, constant: -6),
        ])

        overlay.alpha = 0
        UIView.animate(withDuration: 0.16) { overlay.alpha = 1 }
    }

    /// 图9：删除确认弹框（主题色双胶囊按钮：仅从本组删除 / 同时删除）
    private func showDeleteConfirmModal(for quote: MarketQuote) {
        view.viewWithTag(98302)?.removeFromSuperview()

        let overlay = UIControl(frame: view.bounds)
        overlay.tag = 98302
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        overlay.addAction(UIAction { [weak overlay] _ in
            UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }, for: .touchUpInside)
        view.addSubview(overlay)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 18
        card.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(card)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)),
            for: .normal
        )
        closeBtn.tintColor = .tertiaryLabel
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addAction(UIAction { [weak overlay] _ in
            UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }, for: .touchUpInside)
        card.addSubview(closeBtn)

        let titleLbl = UILabel()
        titleLbl.text = "删除\(quote.name)"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.textAlignment = .center
        titleLbl.numberOfLines = 2

        let subLbl = UILabel()
        subLbl.text = "是否同时从其他自选分组中一并删除？"
        subLbl.font = .systemFont(ofSize: 14)
        subLbl.textColor = .secondaryLabel
        subLbl.textAlignment = .center
        subLbl.numberOfLines = 0

        let leftBtn = UIButton(type: .system)
        leftBtn.setTitle("仅从本组删除", for: .normal)
        leftBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        leftBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        leftBtn.backgroundColor = .clear
        leftBtn.layer.cornerRadius = 22
        leftBtn.layer.borderWidth = 1.1
        leftBtn.layer.borderColor = MarketTheme.primaryColor.cgColor
        leftBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        leftBtn.addAction(UIAction { [weak self, weak overlay] _ in
            guard let self else { return }
            MarketStore.shared.removeStock(id: quote.id, fromGroupId: self.activeGroupId)
            overlay?.removeFromSuperview()
            self.renderAll()
        }, for: .touchUpInside)

        let rightBtn = UIButton(type: .system)
        rightBtn.setTitle("同时删除", for: .normal)
        rightBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        rightBtn.setTitleColor(.white, for: .normal)
        rightBtn.backgroundColor = MarketTheme.primaryColor
        rightBtn.layer.cornerRadius = 22
        rightBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        rightBtn.addAction(UIAction { [weak self, weak overlay] _ in
            MarketStore.shared.removeStockFromAllGroups(id: quote.id)
            overlay?.removeFromSuperview()
            self?.renderAll()
        }, for: .touchUpInside)

        let btnRow = UIStackView(arrangedSubviews: [leftBtn, rightBtn])
        btnRow.axis = .horizontal
        btnRow.distribution = .fillEqually
        btnRow.spacing = 12

        let vStack = UIStackView(arrangedSubviews: [titleLbl, subLbl, btnRow])
        vStack.axis = .vertical
        vStack.spacing = 14
        vStack.setCustomSpacing(24, after: subLbl)
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: min(312, view.bounds.width - 48)),

            closeBtn.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            closeBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            closeBtn.widthAnchor.constraint(equalToConstant: 28),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 28),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            vStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])

        overlay.alpha = 0
        UIView.animate(withDuration: 0.18) { overlay.alpha = 1 }
    }

    func presentAddToGroupSheet(for quotes: [MarketQuote]) {
        let sheet = MarketAddToGroupSheetViewController(quotes: quotes)
        sheet.modalPresentationStyle = .overFullScreen
        present(sheet, animated: false)
    }

    func presentStockAlertSheet(for quote: MarketQuote) {
        let vc = MarketStockAlertSheetViewController(quote: quote)
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func toggleFilterBar() {
        filterBarVisible.toggle()
        if !filterBarVisible {
            selectedFilterRuleId = nil
        }
        filterBarHeightConstraint?.constant = filterBarVisible ? 48 : 0
        renderFilterBar()
        renderStockList()
        view.layoutIfNeeded()
    }

    /// 图1：简洁列表 / 走势图表模式下点击每行第二列胶囊，依次循环切换已启用的编辑列，末尾回到涨跌幅
    private func cycleRightColumn() {
        guard MarketStore.shared.stockWatchViewMode != 2 else { return }
        let enabledNonPrice = MarketStore.shared.stockWatchColumns.filter { $0.isEnabled && $0.key != "price" }
        guard !enabledNonPrice.isEmpty else { return }
        if let curIdx = enabledNonPrice.firstIndex(where: { $0.key == activeRightColumnKey }) {
            let nextIdx = (curIdx + 1) % enabledNonPrice.count
            activeRightColumnKey = enabledNonPrice[nextIdx].key
        } else {
            activeRightColumnKey = enabledNonPrice[0].key
        }
        renderSortHeaders()
        renderStockList()
    }

    @objc private func resetRightColumn() {
        activeRightColumnKey = "pct"
        if sortKey != "price" {
            sortKey = nil
            sortDir = 0
        }
        renderSortHeaders()
        renderStockList()
    }

    @objc private func openFilterSettings() {
        closeAllOverlays()
        navigationController?.pushViewController(MarketWatchlistFilterSettingsViewController(), animated: true)
    }

    private func toggleSort(_ key: String) {
        if sortKey != key {
            sortKey = key
            sortDir = -1
        } else if sortDir == -1 {
            sortDir = 1
        } else {
            sortKey = nil
            sortDir = 0
        }
        renderSortHeaders()
        renderStockList()
    }

    @objc private func openSearch() {
        closeAllOverlays()
        navigationController?.pushViewController(MarketSearchViewController(), animated: true)
    }

    @objc private func openInterestDiscovery() {
        closeAllOverlays()
        let vc = StockInterestDiscoveryViewController(targetGroupId: activeGroupId)
        vc.onOpenStockDetail = { [weak self] quote in
            let detail = MarketStockDetailViewController(quote: quote)
            detail.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(detail, animated: true)
        }
        present(vc, animated: false)
    }

    @objc private func openAddStockActionSheet() {
        closeAllOverlays()
        var opts: [StockAddActionSheetViewController.Option] = [
            .init(title: "搜索添加股票") { [weak self] in
                self?.navigationController?.pushViewController(MarketSearchViewController(), animated: true)
            },
            .init(title: "识图批量导入股票") { [weak self] in
                guard let self else { return }
                let vc = StockBatchImportViewController(targetGroupId: self.activeGroupId)
                vc.hidesBottomBarWhenPushed = true
                self.navigationController?.pushViewController(vc, animated: true)
            },
        ]
        if activeGroupId != "all",
           let grp = MarketStore.shared.stockGroups.first(where: { $0.id == activeGroupId })
        {
            opts.append(.init(title: "从全部自选股票中选择") { [weak self] in
                guard let self else { return }
                let vc = StockPickFromAllWatchlistViewController(groupId: grp.id, groupName: grp.name)
                vc.hidesBottomBarWhenPushed = true
                self.navigationController?.pushViewController(vc, animated: true)
            })
        }
        let sheet = StockAddActionSheetViewController(options: opts)
        present(sheet, animated: false)
    }

    @objc private func openFundWatchlist() {
        closeAllOverlays()
        navigationController?.pushViewController(MarketFundWatchlistViewController(), animated: true)
    }

    @objc private func openGroupManager() {
        closeAllOverlays()
        navigationController?.pushViewController(MarketWatchlistGroupManageViewController(), animated: true)
    }

    @objc private func openColumnEdit() {
        closeAllOverlays()
        navigationController?.pushViewController(MarketWatchlistColumnEditViewController(), animated: true)
    }

    @objc private func openCurrentGroupStockEdit() {
        openCurrentGroupStockEdit(preselectStockId: nil)
    }

    private func openCurrentGroupStockEdit(preselectStockId: String?) {
        closeAllOverlays()
        // 进入手动编辑/排序时清除列排序，确保返回后严格按手动拖动顺序展示
        sortKey = nil
        sortDir = 0
        let grp = MarketStore.shared.stockGroups.first(where: { $0.id == activeGroupId })
        navigationController?.pushViewController(
            MarketWatchlistStockEditViewController(group: grp, initialSelectedStockId: preselectStockId),
            animated: true
        )
    }

    @objc private func openAddGroupModal() {
        closeAllOverlays()
        MarketStockWatchlistViewController.presentAddGroupAlert(on: self) { [weak self] newGroup in
            self?.activeGroupId = newGroup.id
            self?.renderAll()
        }
    }

    static func presentAddGroupAlert(on vc: UIViewController, onCreated: @escaping (StockWatchGroup) -> Void) {
        let alert = UIAlertController(title: "请输入分组名称", message: nil, preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "最多6个字符"
            tf.clearButtonMode = .whileEditing
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in
            let raw = (alert.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !raw.isEmpty else { return }
            let created = MarketStore.shared.addStockGroup(name: String(raw.prefix(6)))
            onCreated(created)
        })
        vc.present(alert, animated: true)
    }
}

extension MarketStockWatchlistViewController: UIScrollViewDelegate, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let v = pan.velocity(in: pageContentContainer)
        guard abs(v.x) > abs(v.y) * 1.15 else { return false }
        // 若触摸在顶部筛选条内部，优先让筛选条横向滑动
        let loc = pan.location(in: pageContentContainer)
        if !filterBarContainer.isHidden, filterBarContainer.frame.height > 1, filterBarContainer.frame.contains(loc) {
            return false
        }
        // 横滑列表模式下：仅当内部数据列滑到最左（右滑切上一组）或最右（左滑切下一组）时才触发切组
        if MarketStore.shared.stockWatchViewMode == 2, let body = horizBodyScroll {
            let maxX = max(0, body.contentSize.width - body.bounds.width)
            if v.x > 0 { return body.contentOffset.x <= 1 }
            if v.x < 0 { return body.contentOffset.x >= maxX - 1 }
        }
        return true
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView === groupScrollView {
            TopNavMotion.applyEdgeFade(to: groupScrollView, fadeWidth: 26)
            return
        }
        if scrollView === listScrollView {
            if pullRefreshHeader.state != .refreshing {
                let pullDistance = max(0, -scrollView.contentOffset.y)
                let trigger = MarketDotsRefreshHeaderView.triggerHeight
                pullRefreshHeader.updatePullProgress(pullDistance / trigger)
                if scrollView.isDragging {
                    if pullDistance >= trigger, pullRefreshHeader.state != .ready {
                        pullRefreshHeader.state = .ready
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } else if pullDistance < trigger, pullRefreshHeader.state == .ready {
                        pullRefreshHeader.state = .idle
                    }
                }
            }
            return
        }
        guard !isSyncingHorizScroll else { return }
        if scrollView === horizHeaderScroll, let body = horizBodyScroll {
            isSyncingHorizScroll = true
            body.contentOffset = CGPoint(x: scrollView.contentOffset.x, y: body.contentOffset.y)
            isSyncingHorizScroll = false
        } else if scrollView === horizBodyScroll {
            isSyncingHorizScroll = true
            horizHeaderScroll.contentOffset = CGPoint(x: scrollView.contentOffset.x, y: 0)
            isSyncingHorizScroll = false
        }
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate _: Bool) {
        guard scrollView === listScrollView else { return }
        if pullRefreshHeader.state == .ready {
            beginPullRefresh()
        }
    }
}

// MARK: - 3. 自选管理（管理分组：添加/删除自定义分组、编辑组内股票、置顶、拖动排序）

final class MarketWatchlistGroupManageViewController: UIViewController {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var groups: [StockWatchGroup] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "自选管理"
        view.backgroundColor = MarketTheme.pageBackground

        let doneBtn = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(doneTapped))
        doneBtn.tintColor = MarketTheme.primaryColor
        navigationItem.rightBarButtonItem = doneBtn

        setupLayout()
        reloadGroups()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadGroups()
    }

    private func setupLayout() {
        let allBtn = UIButton(type: .system)
        allBtn.setTitle("≡ 管理全部股票", for: .normal)
        allBtn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        allBtn.setTitleColor(.label, for: .normal)
        allBtn.backgroundColor = MarketTheme.cardBackground
        allBtn.layer.cornerRadius = 10
        allBtn.heightAnchor.constraint(equalToConstant: 42).isActive = true
        allBtn.addTarget(self, action: #selector(manageAllStocks), for: .touchUpInside)

        let addBtn = UIButton(type: .system)
        addBtn.setTitle("＋ 添加新的分组", for: .normal)
        addBtn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        addBtn.setTitleColor(.label, for: .normal)
        addBtn.backgroundColor = MarketTheme.cardBackground
        addBtn.layer.cornerRadius = 10
        addBtn.heightAnchor.constraint(equalToConstant: 42).isActive = true
        addBtn.addTarget(self, action: #selector(addGroupTapped), for: .touchUpInside)

        let topRow = UIStackView(arrangedSubviews: [allBtn, addBtn])
        topRow.axis = .horizontal
        topRow.distribution = .fillEqually
        topRow.spacing = 10
        topRow.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topRow)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        // 表头
        let head = UIView()
        head.translatesAutoresizingMaskIntoConstraints = false
        let h1 = makeHeaderLbl("分组名称")
        let h2 = makeHeaderLbl("编辑组内股票")
        let h3 = makeHeaderLbl("置顶")
        let h4 = makeHeaderLbl("排序")
        let hRight = UIStackView(arrangedSubviews: [h2, h3, h4])
        hRight.axis = .horizontal
        hRight.spacing = 16
        let hRow = UIStackView(arrangedSubviews: [h1, UIView(), hRight])
        hRow.axis = .horizontal
        hRow.alignment = .center
        hRow.translatesAutoresizingMaskIntoConstraints = false
        head.addSubview(hRow)
        card.addSubview(head)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.separatorStyle = .none
        tableView.backgroundColor = MarketTheme.cardBackground
        tableView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(tableView)

        NSLayoutConstraint.activate([
            topRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            topRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            topRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            card.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 10),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            card.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            head.topAnchor.constraint(equalTo: card.topAnchor),
            head.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            head.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            head.heightAnchor.constraint(equalToConstant: 36),

            hRow.leadingAnchor.constraint(equalTo: head.leadingAnchor, constant: 16),
            hRow.trailingAnchor.constraint(equalTo: head.trailingAnchor, constant: -16),
            hRow.centerYAnchor.constraint(equalTo: head.centerYAnchor),

            tableView.topAnchor.constraint(equalTo: head.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])
    }

    private func makeHeaderLbl(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 12)
        l.textColor = .secondaryLabel
        return l
    }

    private func reloadGroups() {
        groups = MarketStore.shared.stockGroups
        tableView.reloadData()
    }

    @objc private func doneTapped() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func manageAllStocks() {
        navigationController?.pushViewController(MarketWatchlistStockEditViewController(group: nil), animated: true)
    }

    @objc private func addGroupTapped() {
        MarketStockWatchlistViewController.presentAddGroupAlert(on: self) { [weak self] _ in
            self?.reloadGroups()
        }
    }
}

extension MarketWatchlistGroupManageViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { groups.count }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat { 50 }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        let g = groups[indexPath.row]
        let cnt = MarketStore.shared.stocks(inGroup: g).count
        cell.selectionStyle = .none
        cell.backgroundColor = MarketTheme.cardBackground

        let nameLbl = UILabel()
        nameLbl.text = "\(g.name)(\(cnt))"
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .regular)
        nameLbl.textColor = .label
        nameLbl.translatesAutoresizingMaskIntoConstraints = false

        let editBtn = UIButton(type: .system)
        editBtn.setImage(UIImage(systemName: "square.and.pencil", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)), for: .normal)
        editBtn.tintColor = .secondaryLabel
        editBtn.translatesAutoresizingMaskIntoConstraints = false
        editBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketWatchlistStockEditViewController(group: g), animated: true)
        }, for: .touchUpInside)

        let pinBtn = UIButton(type: .system)
        pinBtn.setImage(UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)), for: .normal)
        pinBtn.tintColor = .secondaryLabel
        pinBtn.translatesAutoresizingMaskIntoConstraints = false
        pinBtn.addAction(UIAction { [weak self] _ in
            MarketStore.shared.pinStockGroup(id: g.id)
            self?.reloadGroups()
        }, for: .touchUpInside)

        // 放入 contentView（不使用 editingAccessoryView），彻底消除右侧与排序柄之间的系统竖线
        cell.contentView.addSubview(nameLbl)
        cell.contentView.addSubview(editBtn)
        cell.contentView.addSubview(pinBtn)
        NSLayoutConstraint.activate([
            nameLbl.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 16),
            nameLbl.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            nameLbl.trailingAnchor.constraint(lessThanOrEqualTo: editBtn.leadingAnchor, constant: -8),

            pinBtn.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
            pinBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            pinBtn.widthAnchor.constraint(equalToConstant: 30),
            pinBtn.heightAnchor.constraint(equalToConstant: 30),

            editBtn.trailingAnchor.constraint(equalTo: pinBtn.leadingAnchor, constant: -24),
            editBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            editBtn.widthAnchor.constraint(equalToConstant: 30),
            editBtn.heightAnchor.constraint(equalToConstant: 30),
        ])
        return cell
    }

    func tableView(_: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        groups[indexPath.row].isSystem ? .none : .delete
    }

    func tableView(_: UITableView, shouldIndentWhileEditingRowAt indexPath: IndexPath) -> Bool {
        !groups[indexPath.row].isSystem
    }

    func tableView(_: UITableView, canMoveRowAt _: IndexPath) -> Bool { true }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        MarketStore.shared.moveStockGroup(from: sourceIndexPath.row, to: destinationIndexPath.row)
        groups = MarketStore.shared.stockGroups
    }

    func tableView(_: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete {
            MarketStore.shared.deleteStockGroup(id: groups[indexPath.row].id)
            reloadGroups()
        }
    }
}

// MARK: - 4. 编辑分组（对齐图11：分组名重命名 + 添加其他股票 + 名称代码/提醒/置顶/排序 + 底部全选/删除/添加到）

final class MarketWatchlistStockEditViewController: UIViewController {
    private var group: StockWatchGroup?
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var stocks: [MarketQuote] = []
    private var selectedIds = Set<String>()

    private let groupNameLbl = UILabel()
    private let renameBtn = UIButton(type: .system)
    private let selectAllCircle = UIImageView()
    private let deleteBtn = UIButton(type: .system)
    private let addToBtn = UIButton(type: .system)

    init(group: StockWatchGroup?, initialSelectedStockId: String? = nil) {
        self.group = group
        if let id = initialSelectedStockId {
            selectedIds.insert(id)
        }
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "编辑分组"
        view.backgroundColor = MarketTheme.pageBackground

        let doneBtn = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(doneTapped))
        doneBtn.tintColor = MarketTheme.primaryColor
        navigationItem.rightBarButtonItem = doneBtn

        setupLayout()
        reloadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        reloadData()
    }

    private func setupLayout() {
        // 顶部组名 + 重命名图标
        groupNameLbl.font = .systemFont(ofSize: 20, weight: .bold)
        groupNameLbl.textColor = .label
        renameBtn.setImage(
            UIImage(systemName: "square.and.pencil", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)),
            for: .normal
        )
        renameBtn.tintColor = .tertiaryLabel
        renameBtn.addTarget(self, action: #selector(renameGroupTapped), for: .touchUpInside)

        let titleRow = UIStackView(arrangedSubviews: [groupNameLbl, renameBtn, UIView()])
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 8
        titleRow.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(titleRow)

        // + 添加其他股票（与下方名称列表使用同一柔和深灰色）
        let softTextColor = UIColor { $0.userInterfaceStyle == .dark ? .label : UIColor(white: 0.22, alpha: 1) }
        let addStockBtn = UIButton(type: .system)
        addStockBtn.setTitle("+ 添加其他股票", for: .normal)
        addStockBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .regular)
        addStockBtn.setTitleColor(softTextColor, for: .normal)
        addStockBtn.backgroundColor = MarketTheme.cardBackground
        addStockBtn.layer.cornerRadius = 12
        addStockBtn.addTarget(self, action: #selector(addOtherStockTapped), for: .touchUpInside)
        addStockBtn.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(addStockBtn)

        // 白色圆角列表卡片
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        // 表头：名称代码 / 提醒 / 置顶 / 排序
        let head = UIView()
        head.translatesAutoresizingMaskIntoConstraints = false
        let hName = makeHeadLbl("名称代码")
        let hAlert = makeHeadLbl("提醒")
        let hPin = makeHeadLbl("置顶")
        let hSort = makeHeadLbl("排序")
        for l in [hName, hAlert, hPin, hSort] {
            l.translatesAutoresizingMaskIntoConstraints = false
            head.addSubview(l)
        }
        card.addSubview(head)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.separatorStyle = .none
        tableView.backgroundColor = MarketTheme.cardBackground
        tableView.rowHeight = 56
        tableView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(tableView)

        // 底部操作栏：全选 / 删除(n) / 添加到(n)
        let bottomBar = UIView()
        bottomBar.backgroundColor = MarketTheme.cardBackground
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let selectAllCtrl = UIControl()
        selectAllCtrl.addTarget(self, action: #selector(toggleSelectAll), for: .touchUpInside)
        selectAllCircle.contentMode = .scaleAspectFit
        selectAllCircle.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            selectAllCircle.widthAnchor.constraint(equalToConstant: 20),
            selectAllCircle.heightAnchor.constraint(equalToConstant: 20),
        ])
        let allLbl = UILabel()
        allLbl.text = "全选"
        allLbl.font = .systemFont(ofSize: 15, weight: .regular)
        allLbl.textColor = .label
        let allStack = UIStackView(arrangedSubviews: [selectAllCircle, allLbl])
        allStack.axis = .horizontal
        allStack.alignment = .center
        allStack.spacing = 8
        allStack.isUserInteractionEnabled = false
        allStack.translatesAutoresizingMaskIntoConstraints = false
        selectAllCtrl.addSubview(allStack)
        NSLayoutConstraint.activate([
            allStack.topAnchor.constraint(equalTo: selectAllCtrl.topAnchor),
            allStack.bottomAnchor.constraint(equalTo: selectAllCtrl.bottomAnchor),
            allStack.leadingAnchor.constraint(equalTo: selectAllCtrl.leadingAnchor),
            allStack.trailingAnchor.constraint(equalTo: selectAllCtrl.trailingAnchor),
        ])

        deleteBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        deleteBtn.addTarget(self, action: #selector(batchDeleteTapped), for: .touchUpInside)

        addToBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        addToBtn.addTarget(self, action: #selector(batchAddToTapped), for: .touchUpInside)

        let bottomStack = UIStackView(arrangedSubviews: [selectAllCtrl, deleteBtn, addToBtn])
        bottomStack.axis = .horizontal
        bottomStack.distribution = .equalSpacing
        bottomStack.alignment = .center
        bottomStack.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(bottomStack)

        NSLayoutConstraint.activate([
            titleRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            titleRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            titleRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            addStockBtn.topAnchor.constraint(equalTo: titleRow.bottomAnchor, constant: 12),
            addStockBtn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            addStockBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            addStockBtn.heightAnchor.constraint(equalToConstant: 44),

            card.topAnchor.constraint(equalTo: addStockBtn.bottomAnchor, constant: 10),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            card.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -10),

            head.topAnchor.constraint(equalTo: card.topAnchor),
            head.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            head.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            head.heightAnchor.constraint(equalToConstant: 36),

            hName.leadingAnchor.constraint(equalTo: head.leadingAnchor, constant: 46),
            hName.centerYAnchor.constraint(equalTo: head.centerYAnchor),
            hSort.trailingAnchor.constraint(equalTo: head.trailingAnchor, constant: -16),
            hSort.centerYAnchor.constraint(equalTo: head.centerYAnchor),
            hPin.trailingAnchor.constraint(equalTo: hSort.leadingAnchor, constant: -24),
            hPin.centerYAnchor.constraint(equalTo: head.centerYAnchor),
            hAlert.trailingAnchor.constraint(equalTo: hPin.leadingAnchor, constant: -26),
            hAlert.centerYAnchor.constraint(equalTo: head.centerYAnchor),

            tableView.topAnchor.constraint(equalTo: head.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            bottomStack.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 12),
            bottomStack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 20),
            bottomStack.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -20),
            bottomStack.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -10),
        ])
    }

    private func makeHeadLbl(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 12)
        l.textColor = .tertiaryLabel
        return l
    }

    private func reloadData() {
        let allStocks = MarketStore.shared.watchlist.filter { $0.kind != .fund }
        if let g = group, let fresh = MarketStore.shared.stockGroups.first(where: { $0.id == g.id }) {
            group = fresh
            stocks = MarketStore.shared.stocks(inGroup: fresh)
            groupNameLbl.text = fresh.name
            renameBtn.isHidden = fresh.isSystem
        } else {
            stocks = allStocks
            groupNameLbl.text = "全部"
            renameBtn.isHidden = true
        }
        let validIds = Set(stocks.map(\.id))
        selectedIds = selectedIds.intersection(validIds)
        updateBottomBar()
        tableView.reloadData()
    }

    private func updateBottomBar() {
        let allSelected = !stocks.isEmpty && selectedIds.count == stocks.count
        selectAllCircle.image = UIImage(
            systemName: allSelected ? "checkmark.circle.fill" : "circle",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .regular)
        )
        selectAllCircle.tintColor = allSelected ? MarketTheme.primaryColor : .systemGray3

        let cnt = selectedIds.count
        let suffix = cnt > 0 ? " (\(cnt))" : ""
        deleteBtn.setTitle("删除\(suffix)", for: .normal)
        deleteBtn.setTitleColor(cnt > 0 ? MarketTheme.primaryColor : .tertiaryLabel, for: .normal)
        deleteBtn.isEnabled = cnt > 0

        addToBtn.setTitle("添加到\(suffix)", for: .normal)
        addToBtn.setTitleColor(cnt > 0 ? MarketTheme.primaryColor : .tertiaryLabel, for: .normal)
        addToBtn.isEnabled = cnt > 0
    }

    @objc private func doneTapped() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func renameGroupTapped() {
        guard let g = group, !g.isSystem else { return }
        let alert = UIAlertController(title: "修改分组名称", message: nil, preferredStyle: .alert)
        alert.addTextField { tf in
            tf.text = g.name
            tf.placeholder = "最多6个字符"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "确定", style: .default) { [weak self] _ in
            let name = (alert.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return }
            MarketStore.shared.renameStockGroup(id: g.id, name: name)
            self?.reloadData()
        })
        present(alert, animated: true)
    }

    @objc private func addOtherStockTapped() {
        navigationController?.pushViewController(MarketSearchViewController(), animated: true)
    }

    @objc private func toggleSelectAll() {
        if !stocks.isEmpty, selectedIds.count == stocks.count {
            selectedIds.removeAll()
        } else {
            selectedIds = Set(stocks.map(\.id))
        }
        updateBottomBar()
        tableView.reloadData()
    }

    @objc private func batchDeleteTapped() {
        guard !selectedIds.isEmpty else { return }
        for id in selectedIds {
            if let g = group, !g.isSystem {
                MarketStore.shared.removeStock(id: id, fromGroupId: g.id)
            } else {
                MarketStore.shared.removeStockFromAllGroups(id: id)
            }
        }
        selectedIds.removeAll()
        reloadData()
    }

    @objc private func batchAddToTapped() {
        let chosen = stocks.filter { selectedIds.contains($0.id) }
        guard !chosen.isEmpty else { return }
        let sheet = MarketAddToGroupSheetViewController(quotes: chosen)
        sheet.modalPresentationStyle = .overFullScreen
        present(sheet, animated: false)
    }
}

extension MarketWatchlistStockEditViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        stocks.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        cell.backgroundColor = MarketTheme.cardBackground
        let q = stocks[indexPath.row]
        let isSelected = selectedIds.contains(q.id)
        let hasAlert = MarketStore.shared.stockPriceAlert(for: q.id)?.hasAnyRule == true

        let checkBtn = UIButton(type: .system)
        checkBtn.setImage(
            UIImage(systemName: isSelected ? "checkmark.circle.fill" : "circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .regular)),
            for: .normal
        )
        checkBtn.tintColor = isSelected ? MarketTheme.primaryColor : .systemGray3
        checkBtn.translatesAutoresizingMaskIntoConstraints = false
        checkBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.selectedIds.contains(q.id) {
                self.selectedIds.remove(q.id)
            } else {
                self.selectedIds.insert(q.id)
            }
            self.updateBottomBar()
            self.tableView.reloadRows(at: [indexPath], with: .none)
        }, for: .touchUpInside)

        let nameLbl = UILabel()
        nameLbl.text = q.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .regular)
        nameLbl.textColor = UIColor { $0.userInterfaceStyle == .dark ? .label : UIColor(white: 0.22, alpha: 1) }
        nameLbl.lineBreakMode = .byTruncatingTail

        let codeLbl = UILabel()
        codeLbl.text = q.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let codeRow = MarketTheme.makeCodeRow(for: q, codeLabel: codeLbl)
        let infoStack = UIStackView(arrangedSubviews: [nameLbl, codeRow])
        infoStack.axis = .vertical
        infoStack.spacing = 2
        infoStack.translatesAutoresizingMaskIntoConstraints = false

        let bellBtn = UIButton(type: .system)
        bellBtn.setImage(
            UIImage(systemName: hasAlert ? "bell.fill" : "bell", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)),
            for: .normal
        )
        bellBtn.tintColor = hasAlert ? MarketTheme.primaryColor : .tertiaryLabel
        bellBtn.translatesAutoresizingMaskIntoConstraints = false
        bellBtn.addAction(UIAction { [weak self] _ in
            let vc = MarketStockAlertSheetViewController(quote: q)
            vc.onSaved = { [weak self] in self?.tableView.reloadData() }
            self?.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)

        let pinBtn = UIButton(type: .system)
        pinBtn.setImage(
            UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)),
            for: .normal
        )
        pinBtn.tintColor = .tertiaryLabel
        pinBtn.translatesAutoresizingMaskIntoConstraints = false
        pinBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            var ids = self.stocks.map(\.id)
            ids.removeAll { $0 == q.id }
            ids.insert(q.id, at: 0)
            if let g = self.group, !g.isSystem {
                MarketStore.shared.setStockIds(ids, forGroupId: g.id)
            } else {
                MarketStore.shared.reorderStockWatchlist(orderedStockIds: ids)
            }
            self.reloadData()
        }, for: .touchUpInside)

        for v in [checkBtn, infoStack, bellBtn, pinBtn] {
            cell.contentView.addSubview(v)
        }
        NSLayoutConstraint.activate([
            checkBtn.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 12),
            checkBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            checkBtn.widthAnchor.constraint(equalToConstant: 28),
            checkBtn.heightAnchor.constraint(equalToConstant: 28),

            infoStack.leadingAnchor.constraint(equalTo: checkBtn.trailingAnchor, constant: 8),
            infoStack.trailingAnchor.constraint(lessThanOrEqualTo: bellBtn.leadingAnchor, constant: -8),
            infoStack.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),

            pinBtn.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -14),
            pinBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            pinBtn.widthAnchor.constraint(equalToConstant: 30),
            pinBtn.heightAnchor.constraint(equalToConstant: 30),

            bellBtn.trailingAnchor.constraint(equalTo: pinBtn.leadingAnchor, constant: -18),
            bellBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            bellBtn.widthAnchor.constraint(equalToConstant: 30),
            bellBtn.heightAnchor.constraint(equalToConstant: 30),
        ])
        return cell
    }

    func tableView(_: UITableView, editingStyleForRowAt _: IndexPath) -> UITableViewCell.EditingStyle {
        .none
    }

    func tableView(_: UITableView, shouldIndentWhileEditingRowAt _: IndexPath) -> Bool {
        false
    }

    func tableView(_: UITableView, canMoveRowAt _: IndexPath) -> Bool {
        true
    }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        var ids = stocks.map(\.id)
        let moved = ids.remove(at: sourceIndexPath.row)
        ids.insert(moved, at: destinationIndexPath.row)
        if let g = group, !g.isSystem {
            MarketStore.shared.setStockIds(ids, forGroupId: g.id)
        } else {
            MarketStore.shared.reorderStockWatchlist(orderedStockIds: ids)
        }
        reloadData()
    }
}

// MARK: - 4b. 底部「添加到...」分组选择弹框（对齐图10：默认全部灰勾不可取消 + 自定义分组可勾选 + 添加分组 + 确定）

final class MarketAddToGroupSheetViewController: UIViewController {
    private let quotes: [MarketQuote]
    private var selectedCustomGroupIds = Set<String>()

    private let dimView = UIControl()
    private let sheetView = UIView()
    private let listStack = UIStackView()
    private var sheetBottomConstraint: NSLayoutConstraint?

    init(quotes: [MarketQuote]) {
        self.quotes = quotes
        let ids = Set(quotes.map(\.id))
        for g in MarketStore.shared.stockGroups where g.id != "all" {
            let groupIds = Set(MarketStore.shared.stocks(inGroup: g).map(\.id))
            if !ids.isEmpty, ids.isSubset(of: groupIds) {
                selectedCustomGroupIds.insert(g.id)
            }
        }
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupUI()
        rebuildGroupRows()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        sheetBottomConstraint?.constant = 0
        UIView.animate(withDuration: 0.25, delay: 0, options: .curveEaseOut) {
            self.dimView.alpha = 1
            self.view.layoutIfNeeded()
        }
    }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        dimView.alpha = 0
        dimView.addTarget(self, action: #selector(dismissSheet), for: .touchUpInside)
        dimView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(dimView)

        sheetView.backgroundColor = MarketTheme.cardBackground
        sheetView.layer.cornerRadius = 20
        sheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetView.clipsToBounds = true
        sheetView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheetView)

        let titleLbl = UILabel()
        titleLbl.text = "添加到..."
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(titleLbl)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)),
            for: .normal
        )
        closeBtn.tintColor = .secondaryLabel
        closeBtn.backgroundColor = UIColor.systemGray6
        closeBtn.layer.cornerRadius = 14
        closeBtn.addTarget(self, action: #selector(dismissSheet), for: .touchUpInside)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(closeBtn)

        let addGrpBtn = UIButton(type: .system)
        addGrpBtn.setImage(
            UIImage(systemName: "text.badge.plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)),
            for: .normal
        )
        addGrpBtn.setTitle("  添加分组", for: .normal)
        addGrpBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .regular)
        addGrpBtn.tintColor = .secondaryLabel
        addGrpBtn.contentHorizontalAlignment = .leading
        addGrpBtn.addTarget(self, action: #selector(addGroupTapped), for: .touchUpInside)
        addGrpBtn.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(addGrpBtn)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(scroll)

        listStack.axis = .vertical
        listStack.spacing = 0
        listStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(listStack)

        let confirmBtn = UIButton(type: .system)
        confirmBtn.setTitle("确定", for: .normal)
        confirmBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        confirmBtn.setTitleColor(.white, for: .normal)
        confirmBtn.backgroundColor = MarketTheme.primaryColor
        confirmBtn.layer.cornerRadius = 24
        confirmBtn.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        confirmBtn.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(confirmBtn)

        let bottomC = sheetView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: 460)
        sheetBottomConstraint = bottomC

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheetView.heightAnchor.constraint(equalToConstant: 420),
            bottomC,

            titleLbl.topAnchor.constraint(equalTo: sheetView.topAnchor, constant: 18),
            titleLbl.centerXAnchor.constraint(equalTo: sheetView.centerXAnchor),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -16),
            closeBtn.widthAnchor.constraint(equalToConstant: 28),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            addGrpBtn.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 18),
            addGrpBtn.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 18),
            addGrpBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -18),
            addGrpBtn.heightAnchor.constraint(equalToConstant: 36),

            scroll.topAnchor.constraint(equalTo: addGrpBtn.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: confirmBtn.topAnchor, constant: -14),

            listStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),

            confirmBtn.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 16),
            confirmBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -16),
            confirmBtn.bottomAnchor.constraint(equalTo: sheetView.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            confirmBtn.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    private func rebuildGroupRows() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let groups = MarketStore.shared.stockGroups
        let allCnt = MarketStore.shared.watchlist.filter { $0.kind != .fund }.count

        // 全部（默认选中且置灰不可取消）
        listStack.addArrangedSubview(makeGroupRow(title: "全部 (\(allCnt))", isChecked: true, isDisabled: true, onTap: nil))

        // 展示「港股 / 沪深京 / 美股」默认市场分组及全部自定义分组
        for g in groups where g.id != "all" {
            let cnt = MarketStore.shared.stocks(inGroup: g).count
            let checked = selectedCustomGroupIds.contains(g.id)
            listStack.addArrangedSubview(makeGroupRow(title: "\(g.name) (\(cnt))", isChecked: checked, isDisabled: false) { [weak self] in
                guard let self else { return }
                if self.selectedCustomGroupIds.contains(g.id) {
                    self.selectedCustomGroupIds.remove(g.id)
                } else {
                    self.selectedCustomGroupIds.insert(g.id)
                }
                self.rebuildGroupRows()
            })
        }
    }

    private func makeGroupRow(title: String, isChecked: Bool, isDisabled: Bool, onTap: (() -> Void)?) -> UIView {
        let row = UIControl()
        let lbl = UILabel()
        lbl.text = title
        lbl.font = .systemFont(ofSize: 13.5, weight: .regular)
        lbl.textColor = .label
        lbl.isUserInteractionEnabled = false
        lbl.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView()
        icon.image = UIImage(
            systemName: isChecked ? "checkmark.circle.fill" : "circle",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)
        )
        icon.tintColor = isDisabled ? .systemGray4 : (isChecked ? MarketTheme.primaryColor : .systemGray3)
        icon.isUserInteractionEnabled = false
        icon.translatesAutoresizingMaskIntoConstraints = false

        let sep = UIView()
        sep.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
        sep.isUserInteractionEnabled = false
        sep.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(lbl)
        row.addSubview(icon)
        row.addSubview(sep)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 50),
            lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 22),
            icon.heightAnchor.constraint(equalToConstant: 22),
            sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5),
        ])
        if let onTap, !isDisabled {
            row.addAction(UIAction { _ in onTap() }, for: .touchUpInside)
        }
        return row
    }

    @objc private func addGroupTapped() {
        MarketStockWatchlistViewController.presentAddGroupAlert(on: self) { [weak self] newGrp in
            self?.selectedCustomGroupIds.insert(newGrp.id)
            self?.rebuildGroupRows()
        }
    }

    @objc private func confirmTapped() {
        MarketStore.shared.updateStockGroupsMembership(quotes: quotes, selectedGroupIds: selectedCustomGroupIds)
        dismissSheet()
    }

    @objc private func dismissSheet() {
        sheetBottomConstraint?.constant = 460
        UIView.animate(withDuration: 0.22, animations: {
            self.dimView.alpha = 0
            self.view.layoutIfNeeded()
        }) { _ in
            self.dismiss(animated: false)
        }
    }
}

// MARK: - 4c. 图9「设置提醒」全屏页（顶部行情+MA5/10/20 + 4行输入框与开关 + 集成系统通知栏跳转详情）

final class MarketStockAlertSheetViewController: UIViewController {
    var onSaved: (() -> Void)?

    private let quote: MarketQuote
    private let ma5Lbl = UILabel()
    private let ma10Lbl = UILabel()
    private let ma20Lbl = UILabel()

    private let priceUpField = UITextField()
    private let priceDownField = UITextField()
    private let pctUpField = UITextField()
    private let pctDownField = UITextField()

    private let priceUpSwitch = UISwitch()
    private let priceDownSwitch = UISwitch()
    private let pctUpSwitch = UISwitch()
    private let pctDownSwitch = UISwitch()

    private var doneBarItem: UIBarButtonItem?

    init(quote: MarketQuote) {
        self.quote = quote
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "设置提醒"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self, mood: MarketSkyMood.mood(forChangePercent: quote.changePercent))

        let done = UIBarButtonItem(title: "完成", style: .plain, target: self, action: #selector(saveTapped))
        done.tintColor = .secondaryLabel
        navigationItem.rightBarButtonItem = done
        doneBarItem = done

        setupUI()
        prefillExisting()
        loadRealMAs()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        let tapBg = UITapGestureRecognizer(target: self, action: #selector(endEditingTap))
        tapBg.cancelsTouchesInView = false
        view.addGestureRecognizer(tapBg)

        // 1. 顶部行情概览通透卡片（股票名 / 当前价 / 涨跌幅 + MA5 / MA10 / MA20）
        let headerCard = UIView()
        headerCard.backgroundColor = StockDetailUI.translucentCardBg
        headerCard.layer.cornerRadius = 16
        headerCard.layer.cornerCurve = .continuous
        headerCard.layer.borderWidth = 0.5
        headerCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        headerCard.clipsToBounds = true
        headerCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerCard)

        let col = MarketTheme.changeColor(for: quote.changePercent)
        let nameLbl = UILabel()
        nameLbl.text = quote.name
        nameLbl.font = .systemFont(ofSize: 16, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        let priceLbl = UILabel()
        priceLbl.text = quote.formattedPrice
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
        priceLbl.textColor = col
        priceLbl.textAlignment = .center

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(quote.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .semibold)
        pctLbl.textColor = col
        pctLbl.textAlignment = .right

        let row1 = UIStackView(arrangedSubviews: [nameLbl, priceLbl, pctLbl])
        row1.axis = .horizontal
        row1.distribution = .fillEqually
        row1.alignment = .center
        row1.translatesAutoresizingMaskIntoConstraints = false

        for l in [ma5Lbl, ma10Lbl, ma20Lbl] {
            l.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            l.textColor = .secondaryLabel
        }
        ma5Lbl.text = "MA5: --"
        ma5Lbl.textAlignment = .left
        ma10Lbl.text = "MA10: --"
        ma10Lbl.textAlignment = .center
        ma20Lbl.text = "MA20: --"
        ma20Lbl.textAlignment = .right

        let row2 = UIStackView(arrangedSubviews: [ma5Lbl, ma10Lbl, ma20Lbl])
        row2.axis = .horizontal
        row2.distribution = .fillEqually
        row2.alignment = .center
        row2.translatesAutoresizingMaskIntoConstraints = false

        headerCard.addSubview(row1)
        headerCard.addSubview(row2)

        // 2. 4行规则表单通透卡片
        let formCard = UIView()
        formCard.backgroundColor = StockDetailUI.translucentCardBg
        formCard.layer.cornerRadius = 16
        formCard.layer.cornerCurve = .continuous
        formCard.layer.borderWidth = 0.5
        formCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        formCard.clipsToBounds = true
        formCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(formCard)

        let formStack = UIStackView(arrangedSubviews: [
            makeAlertRow(title: "价格涨到", field: priceUpField, unitText: nil, unitColor: nil, toggle: priceUpSwitch, showDivider: true),
            makeAlertRow(title: "价格跌到", field: priceDownField, unitText: nil, unitColor: nil, toggle: priceDownSwitch, showDivider: true),
            makeAlertRow(title: "日涨幅超", field: pctUpField, unitText: "%", unitColor: MarketTheme.upColor, toggle: pctUpSwitch, showDivider: true),
            makeAlertRow(title: "日跌幅超", field: pctDownField, unitText: "%", unitColor: MarketTheme.downColor, toggle: pctDownSwitch, showDivider: false),
        ])
        formStack.axis = .vertical
        formStack.spacing = 0
        formStack.translatesAutoresizingMaskIntoConstraints = false
        formCard.addSubview(formStack)

        // 3. 底部说明文字（对齐图9）
        let noteLbl = UILabel()
        noteLbl.text = "股价提醒为您提供实时股价提醒服务，该服务依赖于苹果推送系统，个别情况下会延迟"
        noteLbl.font = .systemFont(ofSize: 12)
        noteLbl.textColor = .tertiaryLabel
        noteLbl.numberOfLines = 0
        noteLbl.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(noteLbl)

        NSLayoutConstraint.activate([
            headerCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            headerCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            headerCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            row1.topAnchor.constraint(equalTo: headerCard.topAnchor, constant: 12),
            row1.leadingAnchor.constraint(equalTo: headerCard.leadingAnchor, constant: 16),
            row1.trailingAnchor.constraint(equalTo: headerCard.trailingAnchor, constant: -16),

            row2.topAnchor.constraint(equalTo: row1.bottomAnchor, constant: 6),
            row2.leadingAnchor.constraint(equalTo: headerCard.leadingAnchor, constant: 16),
            row2.trailingAnchor.constraint(equalTo: headerCard.trailingAnchor, constant: -16),
            row2.bottomAnchor.constraint(equalTo: headerCard.bottomAnchor, constant: -12),

            formCard.topAnchor.constraint(equalTo: headerCard.bottomAnchor, constant: 10),
            formCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            formCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            formStack.topAnchor.constraint(equalTo: formCard.topAnchor),
            formStack.leadingAnchor.constraint(equalTo: formCard.leadingAnchor),
            formStack.trailingAnchor.constraint(equalTo: formCard.trailingAnchor),
            formStack.bottomAnchor.constraint(equalTo: formCard.bottomAnchor),

            noteLbl.topAnchor.constraint(equalTo: formCard.bottomAnchor, constant: 14),
            noteLbl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            noteLbl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
        ])
    }

    private func makeAlertRow(
        title: String,
        field: UITextField,
        unitText: String?,
        unitColor: UIColor?,
        toggle: UISwitch,
        showDivider: Bool
    ) -> UIView {
        let row = UIView()
        row.heightAnchor.constraint(equalToConstant: 56).isActive = true

        let lbl = UILabel()
        lbl.text = title
        lbl.font = .systemFont(ofSize: 15.5, weight: .regular)
        lbl.textColor = .label
        lbl.translatesAutoresizingMaskIntoConstraints = false

        field.keyboardType = .decimalPad
        field.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .regular)
        field.textColor = .label
        field.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.06)
                : UIColor.white.withAlphaComponent(0.42)
        }
        field.layer.borderWidth = 0.5
        field.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        field.layer.cornerRadius = 8
        field.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 8, height: 1))
        field.leftViewMode = .always
        field.translatesAutoresizingMaskIntoConstraints = false
        field.addTarget(self, action: #selector(formDidChange), for: .editingChanged)

        toggle.onTintColor = MarketTheme.primaryColor
        toggle.translatesAutoresizingMaskIntoConstraints = false
        toggle.addTarget(self, action: #selector(formDidChange), for: .valueChanged)

        row.addSubview(lbl)
        row.addSubview(field)
        row.addSubview(toggle)

        NSLayoutConstraint.activate([
            lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            field.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 146),
            field.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            field.widthAnchor.constraint(equalToConstant: 88),
            field.heightAnchor.constraint(equalToConstant: 32),

            toggle.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            toggle.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])

        if let unitText {
            let u = UILabel()
            u.text = unitText
            u.font = .systemFont(ofSize: 14.5, weight: .medium)
            u.textColor = unitColor ?? .secondaryLabel
            u.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(u)
            NSLayoutConstraint.activate([
                u.leadingAnchor.constraint(equalTo: field.trailingAnchor, constant: 6),
                u.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])
        }

        if showDivider {
            let sep = UIView()
            sep.backgroundColor = UIColor { trait in
                trait.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.06)
            }
            sep.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            ])
        }
        return row
    }

    private func prefillExisting() {
        let p = max(0.01, quote.price)
        priceUpField.text = String(format: "%.2f", p * 1.05)
        priceDownField.text = String(format: "%.2f", p * 0.95)
        pctUpField.text = "5"
        pctDownField.text = "5"

        guard let existing = MarketStore.shared.stockPriceAlert(for: quote.id) else { return }
        if let v = existing.priceUp {
            priceUpField.text = String(format: "%.2f", v)
            priceUpSwitch.isOn = true
        }
        if let v = existing.priceDown {
            priceDownField.text = String(format: "%.2f", v)
            priceDownSwitch.isOn = true
        }
        if let v = existing.pctUp {
            pctUpField.text = v.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", v) : String(format: "%.2f", v)
            pctUpSwitch.isOn = true
        }
        if let v = existing.pctDown {
            pctDownField.text = v.truncatingRemainder(dividingBy: 1) == 0 ? String(format: "%.0f", v) : String(format: "%.2f", v)
            pctDownSwitch.isOn = true
        }
    }

    private func loadRealMAs() {
        MarketService.shared.fetchCandles(for: quote, period: "day") { [weak self] candles in
            guard let self, !candles.isEmpty else { return }
            let closes = candles.map(\.close)
            func ma(_ n: Int) -> String {
                guard closes.count >= n else { return "--" }
                let avg = closes.suffix(n).reduce(0, +) / Double(n)
                return String(format: "%.2f", avg)
            }
            self.ma5Lbl.text = "MA5: \(ma(5))"
            self.ma10Lbl.text = "MA10: \(ma(10))"
            self.ma20Lbl.text = "MA20: \(ma(20))"
        }
    }

    @objc private func formDidChange() {
        doneBarItem?.tintColor = MarketTheme.primaryColor
    }

    @objc private func endEditingTap() {
        view.endEditing(true)
    }

    @objc private func saveTapped() {
        view.endEditing(true)
        let alert = StockPriceAlert(
            priceUp: priceUpSwitch.isOn ? Double((priceUpField.text ?? "").trimmingCharacters(in: .whitespaces)) : nil,
            priceDown: priceDownSwitch.isOn ? Double((priceDownField.text ?? "").trimmingCharacters(in: .whitespaces)) : nil,
            pctUp: pctUpSwitch.isOn ? Double((pctUpField.text ?? "").trimmingCharacters(in: .whitespaces)) : nil,
            pctDown: pctDownSwitch.isOn ? Double((pctDownField.text ?? "").trimmingCharacters(in: .whitespaces)) : nil,
            isEnabled: true
        )
        MarketStore.shared.saveStockPriceAlert(alert, quote: quote)
        onSaved?()
        navigationController?.popViewController(animated: true)
    }
}

// MARK: - 5. 编辑列表字段（锁定最新价/涨跌幅 + 12项指标隐藏/置顶/拖动排序）

final class MarketWatchlistColumnEditViewController: UIViewController {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var initialSnapshot: [StockWatchColumnConfig] = []
    private var activeCols: [StockWatchColumnConfig] = []
    private var hiddenCols: [StockWatchColumnConfig] = []

    private var hasUnsavedChanges: Bool {
        (activeCols + hiddenCols) != initialSnapshot
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "编辑列表"
        view.backgroundColor = MarketTheme.cardBackground

        let backBtn = UIBarButtonItem(
            image: UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)),
            style: .plain,
            target: self,
            action: #selector(backTapped)
        )
        backBtn.tintColor = .label
        navigationItem.leftBarButtonItem = backBtn

        let doneBtn = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(doneTapped))
        doneBtn.tintColor = MarketTheme.primaryColor
        navigationItem.rightBarButtonItem = doneBtn

        let head = UIView()
        head.backgroundColor = MarketTheme.cardBackground
        head.translatesAutoresizingMaskIntoConstraints = false
        let l1 = UILabel(); l1.text = "名称代码"; l1.font = .systemFont(ofSize: 12.5); l1.textColor = .tertiaryLabel
        let l2 = UILabel(); l2.text = "置顶"; l2.font = .systemFont(ofSize: 12.5); l2.textColor = .tertiaryLabel
        let l3 = UILabel(); l3.text = "拖动排序"; l3.font = .systemFont(ofSize: 12.5); l3.textColor = .tertiaryLabel
        for l in [l1, l2, l3] {
            l.translatesAutoresizingMaskIntoConstraints = false
            head.addSubview(l)
        }
        view.addSubview(head)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.backgroundColor = MarketTheme.cardBackground
        tableView.separatorColor = UIColor.separator.withAlphaComponent(0.18)
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            head.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            head.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            head.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            head.heightAnchor.constraint(equalToConstant: 36),

            l1.leadingAnchor.constraint(equalTo: head.leadingAnchor, constant: 52),
            l1.centerYAnchor.constraint(equalTo: head.centerYAnchor),
            l3.trailingAnchor.constraint(equalTo: head.trailingAnchor, constant: -18),
            l3.centerYAnchor.constraint(equalTo: head.centerYAnchor),
            l2.trailingAnchor.constraint(equalTo: l3.leadingAnchor, constant: -34),
            l2.centerYAnchor.constraint(equalTo: head.centerYAnchor),

            tableView.topAnchor.constraint(equalTo: head.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        reloadCols()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func reloadCols() {
        let all = MarketStore.shared.stockWatchColumns
        initialSnapshot = all
        activeCols = all.filter(\.isEnabled)
        hiddenCols = all.filter { !$0.isEnabled }
        tableView.reloadData()
    }

    private func persistCols() {
        let combined = activeCols + hiddenCols
        MarketStore.shared.stockWatchColumns = combined
        initialSnapshot = combined
    }

    @objc private func doneTapped() {
        persistCols()
        navigationController?.popViewController(animated: true)
    }

    @objc private func backTapped() {
        guard hasUnsavedChanges else {
            navigationController?.popViewController(animated: true)
            return
        }
        showUnsavedConfirmModal()
    }

    /// 图5：返回未保存确认弹框（「温馨提示 / 需要保存已修改的设置吗」+ 主题色 取消/确认 双胶囊按钮）
    private func showUnsavedConfirmModal() {
        view.viewWithTag(98401)?.removeFromSuperview()

        let overlay = UIControl(frame: view.bounds)
        overlay.tag = 98401
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        view.addSubview(overlay)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 18
        card.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(card)

        let titleLbl = UILabel()
        titleLbl.text = "温馨提示"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.textAlignment = .center

        let msgLbl = UILabel()
        msgLbl.text = "需要保存已修改的设置吗"
        msgLbl.font = .systemFont(ofSize: 14.5)
        msgLbl.textColor = .secondaryLabel
        msgLbl.textAlignment = .center

        let cancelBtn = UIButton(type: .system)
        cancelBtn.setTitle("取消", for: .normal)
        cancelBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .medium)
        cancelBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        cancelBtn.backgroundColor = .clear
        cancelBtn.layer.cornerRadius = 22
        cancelBtn.layer.borderWidth = 1.1
        cancelBtn.layer.borderColor = MarketTheme.primaryColor.cgColor
        cancelBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        cancelBtn.addAction(UIAction { [weak self, weak overlay] _ in
            overlay?.removeFromSuperview()
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)

        let confirmBtn = UIButton(type: .system)
        confirmBtn.setTitle("确认", for: .normal)
        confirmBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .semibold)
        confirmBtn.setTitleColor(.white, for: .normal)
        confirmBtn.backgroundColor = MarketTheme.primaryColor
        confirmBtn.layer.cornerRadius = 22
        confirmBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        confirmBtn.addAction(UIAction { [weak self, weak overlay] _ in
            overlay?.removeFromSuperview()
            self?.persistCols()
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)

        let btnRow = UIStackView(arrangedSubviews: [cancelBtn, confirmBtn])
        btnRow.axis = .horizontal
        btnRow.distribution = .fillEqually
        btnRow.spacing = 12

        let vStack = UIStackView(arrangedSubviews: [titleLbl, msgLbl, btnRow])
        vStack.axis = .vertical
        vStack.spacing = 14
        vStack.setCustomSpacing(24, after: msgLbl)
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            card.widthAnchor.constraint(equalToConstant: min(306, view.bounds.width - 52)),

            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            vStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])

        overlay.alpha = 0
        UIView.animate(withDuration: 0.18) { overlay.alpha = 1 }
    }
}

extension MarketWatchlistColumnEditViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int { hiddenCols.isEmpty ? 1 : 2 }

    func tableView(_: UITableView, titleForHeaderInSection _: Int) -> String? {
        nil
    }

    func tableView(_: UITableView, heightForHeaderInSection _: Int) -> CGFloat {
        0.01
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? activeCols.count : hiddenCols.count
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat { 56 }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.selectionStyle = .none
        cell.backgroundColor = MarketTheme.cardBackground
        let isHiddenSec = (indexPath.section == 1)
        let col = isHiddenSec ? hiddenCols[indexPath.row] : activeCols[indexPath.row]

        let actionBtn = UIButton(type: .system)
        let iconName = isHiddenSec ? "plus.circle.fill" : "minus.circle.fill"
        actionBtn.setImage(
            UIImage(systemName: iconName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .regular)),
            for: .normal
        )
        actionBtn.tintColor = (!isHiddenSec && col.isLocked) ? .systemGray3 : MarketTheme.primaryColor
        actionBtn.isEnabled = isHiddenSec || !col.isLocked
        actionBtn.translatesAutoresizingMaskIntoConstraints = false
        actionBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if isHiddenSec {
                guard let idx = self.hiddenCols.firstIndex(where: { $0.key == col.key }) else { return }
                var item = self.hiddenCols.remove(at: idx)
                item.isEnabled = true
                self.activeCols.append(item)
            } else {
                guard !col.isLocked, let idx = self.activeCols.firstIndex(where: { $0.key == col.key }) else { return }
                var item = self.activeCols.remove(at: idx)
                item.isEnabled = false
                self.hiddenCols.append(item)
            }
            self.tableView.reloadData()
        }, for: .touchUpInside)

        let titleLbl = UILabel()
        titleLbl.text = col.title
        titleLbl.font = .systemFont(ofSize: 15.5, weight: .medium)
        titleLbl.textColor = isHiddenSec ? .secondaryLabel : .label
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        cell.contentView.addSubview(actionBtn)
        cell.contentView.addSubview(titleLbl)

        var constraints: [NSLayoutConstraint] = [
            actionBtn.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 18),
            actionBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
            actionBtn.widthAnchor.constraint(equalToConstant: 26),
            actionBtn.heightAnchor.constraint(equalToConstant: 26),

            titleLbl.leadingAnchor.constraint(equalTo: actionBtn.trailingAnchor, constant: 12),
            titleLbl.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
        ]

        if !isHiddenSec, !col.isLocked {
            let pinBtn = UIButton(type: .system)
            pinBtn.setImage(
                UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)),
                for: .normal
            )
            pinBtn.tintColor = .tertiaryLabel
            pinBtn.translatesAutoresizingMaskIntoConstraints = false
            pinBtn.addAction(UIAction { [weak self] _ in
                guard let self, let idx = self.activeCols.firstIndex(where: { $0.key == col.key }), idx > 2 else { return }
                let item = self.activeCols.remove(at: idx)
                self.activeCols.insert(item, at: 2)
                self.tableView.reloadData()
            }, for: .touchUpInside)
            cell.contentView.addSubview(pinBtn)
            constraints.append(contentsOf: [
                pinBtn.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -38),
                pinBtn.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
                pinBtn.widthAnchor.constraint(equalToConstant: 32),
                pinBtn.heightAnchor.constraint(equalToConstant: 32),
            ])
        }

        NSLayoutConstraint.activate(constraints)
        return cell
    }

    func tableView(_: UITableView, editingStyleForRowAt _: IndexPath) -> UITableViewCell.EditingStyle {
        .none
    }

    func tableView(_: UITableView, shouldIndentWhileEditingRowAt _: IndexPath) -> Bool {
        false
    }

    func tableView(_: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == 0 && !activeCols[indexPath.row].isLocked
    }

    func tableView(_: UITableView, targetIndexPathForMoveFromRowAt _: IndexPath, toProposedIndexPath proposed: IndexPath) -> IndexPath {
        if proposed.section != 0 { return IndexPath(row: max(2, activeCols.count - 1), section: 0) }
        return IndexPath(row: max(2, proposed.row), section: 0)
    }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        let item = activeCols.remove(at: sourceIndexPath.row)
        activeCols.insert(item, at: max(2, destinationIndexPath.row))
    }
}

// MARK: - 6. 渐变筛选标签胶囊（图4未选中浅渐变白底 / 图6选中蓝粉渐变边框）

private final class WatchlistGradientFilterPill: UIControl {
    private let bgGradLayer = CAGradientLayer()
    private let borderGradLayer = CAGradientLayer()
    private let borderMaskLayer = CAShapeLayer()
    private let label = UILabel()
    private let selectedState: Bool

    init(title: String, count: Int, isSelected: Bool) {
        selectedState = isSelected
        super.init(frame: .zero)

        bgGradLayer.startPoint = CGPoint(x: 0, y: 0.5)
        bgGradLayer.endPoint = CGPoint(x: 1, y: 0.5)
        layer.addSublayer(bgGradLayer)

        if isSelected {
            borderGradLayer.startPoint = CGPoint(x: 0, y: 0.5)
            borderGradLayer.endPoint = CGPoint(x: 1, y: 0.5)
            borderGradLayer.colors = [
                UIColor(red: 0.42, green: 0.78, blue: 0.99, alpha: 1).cgColor,
                UIColor(red: 0.76, green: 0.70, blue: 0.94, alpha: 1).cgColor,
                UIColor(red: 0.93, green: 0.25, blue: 0.42, alpha: 1).cgColor,
            ]
            borderMaskLayer.fillColor = UIColor.clear.cgColor
            borderMaskLayer.strokeColor = UIColor.black.cgColor
            borderMaskLayer.lineWidth = 1.25
            borderGradLayer.mask = borderMaskLayer
            layer.addSublayer(borderGradLayer)
        } else {
            layer.borderWidth = 0.8
        }
        applyThemeColors()

        let attr = NSMutableAttributedString(
            string: "\(title) ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
            ]
        )
        attr.append(NSAttributedString(
            string: "\(count)只",
            attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold),
                .foregroundColor: UIColor.label,
            ]
        ))
        label.attributedText = attr
        label.isUserInteractionEnabled = false
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 34),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 13),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -13),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func applyThemeColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        if isDark {
            if selectedState {
                bgGradLayer.colors = [
                    UIColor(red: 0.14, green: 0.21, blue: 0.30, alpha: 1).cgColor,
                    UIColor(red: 0.19, green: 0.17, blue: 0.24, alpha: 1).cgColor,
                    UIColor(red: 0.28, green: 0.14, blue: 0.20, alpha: 1).cgColor,
                ]
            } else {
                bgGradLayer.colors = [
                    UIColor(red: 0.14, green: 0.17, blue: 0.22, alpha: 1).cgColor,
                    UIColor(red: 0.17, green: 0.17, blue: 0.19, alpha: 1).cgColor,
                    UIColor(red: 0.21, green: 0.15, blue: 0.18, alpha: 1).cgColor,
                ]
                layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
            }
        } else if selectedState {
            bgGradLayer.colors = [
                UIColor(red: 0.92, green: 0.97, blue: 1.0, alpha: 1).cgColor,
                UIColor.white.cgColor,
                UIColor(red: 1.0, green: 0.94, blue: 0.96, alpha: 1).cgColor,
            ]
        } else {
            bgGradLayer.colors = [
                UIColor(red: 0.965, green: 0.985, blue: 1.0, alpha: 1).cgColor,
                UIColor.white.cgColor,
                UIColor(red: 1.0, green: 0.975, blue: 0.98, alpha: 1).cgColor,
            ]
            layer.borderColor = UIColor.white.withAlphaComponent(0.95).cgColor
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyThemeColors()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let r = bounds.height / 2
        layer.cornerRadius = r
        bgGradLayer.frame = bounds
        bgGradLayer.cornerRadius = r
        if selectedState {
            borderGradLayer.frame = bounds
            borderMaskLayer.path = UIBezierPath(
                roundedRect: bounds.insetBy(dx: 0.7, dy: 0.7),
                cornerRadius: max(0, r - 0.7)
            ).cgPath
        }
    }
}

// MARK: - 7. 图7 空状态插画视图（淡蓝圆底 + 白色文档 + 带三红点放大镜）

private final class WatchlistEmptyIllustrationView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let w = rect.width
        let h = rect.height

        // 1. 淡蓝圆形底色
        UIColor(red: 0.945, green: 0.972, blue: 0.996, alpha: 1).setFill()
        UIBezierPath(ovalIn: rect).fill()

        // 2. 白色折角文档卡片
        let docRect = CGRect(x: w * 0.28, y: h * 0.22, width: w * 0.44, height: h * 0.56)
        let docPath = UIBezierPath(roundedRect: docRect, cornerRadius: 5)
        UIColor.white.setFill()
        docPath.fill()

        // 文档右上淡灰折角
        let fold = UIBezierPath()
        let fSize = w * 0.10
        fold.move(to: CGPoint(x: docRect.maxX - fSize, y: docRect.minY))
        fold.addLine(to: CGPoint(x: docRect.maxX, y: docRect.minY + fSize))
        fold.addLine(to: CGPoint(x: docRect.maxX - fSize, y: docRect.minY + fSize))
        fold.close()
        UIColor(white: 0.92, alpha: 1).setFill()
        fold.fill()

        // 文档内两条淡灰横线
        UIColor(white: 0.91, alpha: 1).setFill()
        UIBezierPath(roundedRect: CGRect(x: docRect.minX + 6, y: docRect.minY + 10, width: docRect.width * 0.46, height: 3), cornerRadius: 1.5).fill()
        UIBezierPath(roundedRect: CGRect(x: docRect.minX + 6, y: docRect.minY + 17, width: docRect.width * 0.34, height: 3), cornerRadius: 1.5).fill()

        // 3. 放大镜（白底深黑圆框 + 斜手柄 + 镜内三颗粉红点）
        let lensR = w * 0.14
        let lensCenter = CGPoint(x: w * 0.62, y: h * 0.54)
        let lensRect = CGRect(x: lensCenter.x - lensR, y: lensCenter.y - lensR, width: lensR * 2, height: lensR * 2)

        // 手柄
        let handle = UIBezierPath()
        handle.move(to: CGPoint(x: lensCenter.x + lensR * 0.68, y: lensCenter.y + lensR * 0.68))
        handle.addLine(to: CGPoint(x: lensCenter.x + lensR * 1.48, y: lensCenter.y + lensR * 1.52))
        handle.lineWidth = 3.2
        handle.lineCapStyle = .round
        UIColor(white: 0.18, alpha: 1).setStroke()
        handle.stroke()

        // 镜片白底 + 黑框
        UIColor.white.setFill()
        let lensCircle = UIBezierPath(ovalIn: lensRect)
        lensCircle.fill()
        UIColor(white: 0.18, alpha: 1).setStroke()
        lensCircle.lineWidth = 2.4
        lensCircle.stroke()

        // 镜内三颗粉红点
        let dotR: CGFloat = 2.0
        let dotColor = UIColor(red: 0.94, green: 0.25, blue: 0.40, alpha: 1)
        dotColor.setFill()
        for dx in [-6.0, 0.0, 6.0] as [CGFloat] {
            UIBezierPath(ovalIn: CGRect(x: lensCenter.x + dx - dotR, y: lensCenter.y - dotR, width: dotR * 2, height: dotR * 2)).fill()
        }
    }
}

// MARK: - 8. 图5「自选股筛选设置」页面（顶部黑色胶囊可拖动排序 + 走势表现/资金统计开关卡片）

private final class LeftAlignedChipFlowLayout: UICollectionViewFlowLayout {
    override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        guard let attrs = super.layoutAttributesForElements(in: rect) else { return nil }
        var leftMargin = sectionInset.left
        var maxY: CGFloat = -1
        return attrs.map { attr in
            let copy = attr.copy() as! UICollectionViewLayoutAttributes
            if copy.representedElementCategory == .cell {
                if copy.frame.origin.y >= maxY {
                    leftMargin = sectionInset.left
                }
                copy.frame.origin.x = leftMargin
                leftMargin += copy.frame.width + minimumInteritemSpacing
                maxY = max(copy.frame.maxY, maxY)
            }
            return copy
        }
    }
}

final class MarketWatchlistFilterSettingsViewController: UIViewController {
    private var rules: [StockWatchFilterRule] = MarketStore.shared.stockWatchFilterRules

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private var chipsCollectionView: UICollectionView!
    private var chipsHeightConstraint: NSLayoutConstraint?
    private let sectionsStack = UIStackView()

    private var enabledRules: [StockWatchFilterRule] {
        rules.filter(\.isEnabled)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "自选股筛选设置"
        view.backgroundColor = MarketTheme.pageBackground
        setupUI()
        reloadAll()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        // 顶部标题行：「已启用的筛选  拖动排序」
        let topTitleLbl = UILabel()
        let attr = NSMutableAttributedString(
            string: "已启用的筛选  ",
            attributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .semibold), .foregroundColor: UIColor.label]
        )
        attr.append(NSAttributedString(
            string: "拖动排序",
            attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.tertiaryLabel]
        ))
        topTitleLbl.attributedText = attr
        contentStack.addArrangedSubview(topTitleLbl)

        // 可拖动排序的黑色胶囊集合视图
        let layout = LeftAlignedChipFlowLayout()
        layout.minimumInteritemSpacing = 10
        layout.minimumLineSpacing = 10
        layout.sectionInset = .zero
        chipsCollectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        chipsCollectionView.backgroundColor = .clear
        chipsCollectionView.isScrollEnabled = false
        chipsCollectionView.dataSource = self
        chipsCollectionView.delegate = self
        chipsCollectionView.dragDelegate = self
        chipsCollectionView.dropDelegate = self
        chipsCollectionView.dragInteractionEnabled = true
        chipsCollectionView.register(FilterEnabledChipCell.self, forCellWithReuseIdentifier: "FilterEnabledChipCell")
        chipsCollectionView.translatesAutoresizingMaskIntoConstraints = false
        let hC = chipsCollectionView.heightAnchor.constraint(equalToConstant: 44)
        chipsHeightConstraint = hC
        hC.isActive = true
        contentStack.addArrangedSubview(chipsCollectionView)

        sectionsStack.axis = .vertical
        sectionsStack.spacing = 14
        contentStack.addArrangedSubview(sectionsStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
        ])
    }

    private func persist() {
        MarketStore.shared.stockWatchFilterRules = rules
    }

    private func reloadAll() {
        chipsCollectionView.reloadData()
        chipsCollectionView.layoutIfNeeded()
        let contentH = chipsCollectionView.collectionViewLayout.collectionViewContentSize.height
        chipsHeightConstraint?.constant = max(36, contentH)

        sectionsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let groups: [(Int, String)] = [(0, "走势表现"), (1, "资金统计")]
        for (sec, heading) in groups {
            let secRules = rules.filter { $0.section == sec }
            guard !secRules.isEmpty else { continue }

            let headerLbl = UILabel()
            headerLbl.text = heading
            headerLbl.font = .systemFont(ofSize: 13)
            headerLbl.textColor = .tertiaryLabel
            sectionsStack.addArrangedSubview(headerLbl)

            let card = UIView()
            card.backgroundColor = MarketTheme.cardBackground
            card.layer.cornerRadius = 14
            card.clipsToBounds = true

            let stack = UIStackView()
            stack.axis = .vertical
            stack.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: card.topAnchor),
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            ])

            for (i, rule) in secRules.enumerated() {
                stack.addArrangedSubview(makeRuleRow(rule, showDivider: i < secRules.count - 1))
            }
            sectionsStack.addArrangedSubview(card)
        }
    }

    private func makeRuleRow(_ rule: StockWatchFilterRule, showDivider: Bool) -> UIView {
        let row = UIView()
        row.heightAnchor.constraint(equalToConstant: 56).isActive = true

        let leftStack = UIStackView()
        leftStack.axis = .horizontal
        leftStack.alignment = .center
        leftStack.spacing = 6
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        let prefixLbl = UILabel()
        prefixLbl.text = rule.prefix
        prefixLbl.font = .systemFont(ofSize: 15, weight: .medium)
        prefixLbl.textColor = .label
        leftStack.addArrangedSubview(prefixLbl)

        if let p = rule.paramText {
            let paramBtn = UIButton(type: .system)
            paramBtn.setTitle("\(p) ›", for: .normal)
            paramBtn.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)
            paramBtn.setTitleColor(.label, for: .normal)
            paramBtn.backgroundColor = MarketTheme.softFill
            paramBtn.layer.cornerRadius = 12
            paramBtn.applyContentInsets(UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 8))
            paramBtn.addAction(UIAction { [weak self] _ in
                self?.presentParamPicker(for: rule)
            }, for: .touchUpInside)
            leftStack.addArrangedSubview(paramBtn)
        }

        if !rule.suffix.isEmpty {
            let suffixLbl = UILabel()
            suffixLbl.text = rule.suffix
            suffixLbl.font = .systemFont(ofSize: 15, weight: .medium)
            suffixLbl.textColor = .label
            leftStack.addArrangedSubview(suffixLbl)
        }

        let toggle = UISwitch()
        toggle.isOn = rule.isEnabled
        toggle.onTintColor = MarketTheme.primaryColor
        toggle.translatesAutoresizingMaskIntoConstraints = false
        toggle.addAction(UIAction { [weak self, weak toggle] _ in
            guard let self, let isOn = toggle?.isOn,
                  let idx = self.rules.firstIndex(where: { $0.id == rule.id }) else { return }
            self.rules[idx].isEnabled = isOn
            self.persist()
            self.reloadAll()
        }, for: .valueChanged)

        row.addSubview(leftStack)
        row.addSubview(toggle)
        NSLayoutConstraint.activate([
            leftStack.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            leftStack.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: toggle.leadingAnchor, constant: -10),

            toggle.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            toggle.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])

        if showDivider {
            let sep = UIView()
            sep.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
            sep.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 0.5),
            ])
        }
        return row
    }

    private func presentParamPicker(for rule: StockWatchFilterRule) {
        let opts = rule.paramOptions
        guard !opts.isEmpty else { return }
        let ac = UIAlertController(title: rule.prefix, message: nil, preferredStyle: .actionSheet)
        for opt in opts {
            ac.addAction(UIAlertAction(title: opt, style: .default) { [weak self] _ in
                guard let self, let idx = self.rules.firstIndex(where: { $0.id == rule.id }) else { return }
                self.rules[idx].paramText = opt
                self.persist()
                self.reloadAll()
            })
        }
        ac.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(ac, animated: true)
    }
}

extension MarketWatchlistFilterSettingsViewController: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UICollectionViewDragDelegate, UICollectionViewDropDelegate {
    func collectionView(_: UICollectionView, numberOfItemsInSection _: Int) -> Int {
        enabledRules.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "FilterEnabledChipCell", for: indexPath) as! FilterEnabledChipCell
        cell.configure(title: enabledRules[indexPath.item].displayTitle)
        return cell
    }

    func collectionView(_: UICollectionView, layout _: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let title = enabledRules[indexPath.item].displayTitle as NSString
        let w = title.size(withAttributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .semibold)]).width
        return CGSize(width: ceil(w) + 46, height: 34)
    }

    func collectionView(_: UICollectionView, itemsForBeginning _: UIDragSession, at indexPath: IndexPath) -> [UIDragItem] {
        let id = enabledRules[indexPath.item].id as NSString
        let item = UIDragItem(itemProvider: NSItemProvider(object: id))
        item.localObject = enabledRules[indexPath.item]
        return [item]
    }

    func collectionView(_ collectionView: UICollectionView, dragPreviewParametersForItemAt indexPath: IndexPath) -> UIDragPreviewParameters? {
        let params = UIDragPreviewParameters()
        params.backgroundColor = .clear
        if let cell = collectionView.cellForItem(at: indexPath) {
            params.visiblePath = UIBezierPath(roundedRect: cell.bounds, cornerRadius: cell.bounds.height / 2)
        }
        return params
    }

    func collectionView(_: UICollectionView, dropSessionDidUpdate _: UIDropSession, withDestinationIndexPath _: IndexPath?) -> UICollectionViewDropProposal {
        UICollectionViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
    }

    func collectionView(_ collectionView: UICollectionView, performDropWith coordinator: UICollectionViewDropCoordinator) {
        guard let item = coordinator.items.first,
              let src = item.sourceIndexPath,
              let dst = coordinator.destinationIndexPath else { return }
        var enabled = enabledRules
        let disabled = rules.filter { !$0.isEnabled }
        let moved = enabled.remove(at: src.item)
        enabled.insert(moved, at: min(dst.item, enabled.count))
        rules = enabled + disabled
        persist()
        collectionView.performBatchUpdates({
            collectionView.moveItem(at: src, to: dst)
        }) { _ in
            self.reloadAll()
        }
        coordinator.drop(item.dragItem, toItemAt: dst)
    }
}

private final class FilterEnabledChipCell: UICollectionViewCell {
    private let titleLbl = UILabel()
    private let dragIcon = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = 17
        contentView.clipsToBounds = true

        titleLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        dragIcon.image = UIImage(systemName: "line.3.horizontal", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular))
        dragIcon.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(titleLbl)
        contentView.addSubview(dragIcon)
        NSLayoutConstraint.activate([
            titleLbl.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            titleLbl.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            dragIcon.leadingAnchor.constraint(equalTo: titleLbl.trailingAnchor, constant: 8),
            dragIcon.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            dragIcon.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
        applyThemeColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func applyThemeColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        if isDark {
            contentView.backgroundColor = UIColor(white: 0.22, alpha: 1)
            contentView.layer.borderWidth = 0.8
            contentView.layer.borderColor = UIColor.white.withAlphaComponent(0.14).cgColor
            titleLbl.textColor = .label
            dragIcon.tintColor = UIColor.label.withAlphaComponent(0.55)
        } else {
            contentView.backgroundColor = UIColor(white: 0.12, alpha: 1)
            contentView.layer.borderWidth = 0
            contentView.layer.borderColor = UIColor.clear.cgColor
            titleLbl.textColor = .white
            dragIcon.tintColor = UIColor.white.withAlphaComponent(0.55)
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyThemeColors()
        }
    }

    func configure(title: String) {
        titleLbl.text = title
    }
}
