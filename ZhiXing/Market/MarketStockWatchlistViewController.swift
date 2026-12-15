//
//  MarketStockWatchlistViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 1. 顶部指数分时曲线 + 红绿成交量柱视图

private final class WatchlistIndexCurveView: UIView {
    var candles: [MarketCandle] = [] { didSet { setNeedsDisplay() } }
    var prevClose: Double = 0 { didSet { setNeedsDisplay() } }
    var isPreMarketEmpty: Bool = false { didSet { setNeedsDisplay() } }
    var midTimeText: String = "11:30/13:00"
    var endTimeText: String = "15:00"

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 20, rect.height > 40 else { return }
        let w = rect.width
        let priceH = rect.height * 0.62
        let axisY = priceH + 4
        let volTop = priceH + 20
        let volH = max(12, rect.height - volTop - 2)

        // 网格线
        let gridPath = UIBezierPath()
        gridPath.move(to: CGPoint(x: 0, y: 12))
        gridPath.addLine(to: CGPoint(x: w, y: 12))
        gridPath.move(to: CGPoint(x: 0, y: priceH))
        gridPath.addLine(to: CGPoint(x: w, y: priceH))
        UIColor.separator.withAlphaComponent(0.35).setStroke()
        gridPath.lineWidth = 0.6
        gridPath.stroke()

        // 昨收虚线
        let midY = 12 + (priceH - 12) * 0.5
        let dash = UIBezierPath()
        dash.move(to: CGPoint(x: 0, y: midY))
        dash.addLine(to: CGPoint(x: w, y: midY))
        dash.setLineDash([3, 3], count: 2, phase: 0)
        UIColor.secondaryLabel.withAlphaComponent(0.4).setStroke()
        dash.lineWidth = 0.8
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

        let pts = candles.count >= 2 ? candles : (0 ..< 24).map { i in
            let p = max(1, prevClose) * (1 + sin(Double(i) * 0.35) * 0.004)
            return MarketCandle(date: "", open: p, close: p, high: p, low: p, volume: Double(100 + (i * 37) % 80))
        }

        let closes = pts.map(\.close)
        let ref = prevClose > 0 ? prevClose : (closes.first ?? 1)
        let maxDelta = max(ref * 0.005, closes.map { abs($0 - ref) }.max() ?? ref * 0.01)
        let highVal = ref + maxDelta
        let lowVal = ref - maxDelta
        let pctRange = ref > 0 ? maxDelta / ref * 100 : 1.0

        // 分时蓝线
        let linePath = UIBezierPath()
        for (i, c) in pts.enumerated() {
            let x = CGFloat(i) / CGFloat(max(1, pts.count - 1)) * w
            let ratio = CGFloat((c.close - lowVal) / max(0.0001, highVal - lowVal))
            let y = priceH - 4 - ratio * (priceH - 20)
            if i == 0 {
                linePath.move(to: CGPoint(x: x, y: y))
            } else {
                linePath.addLine(to: CGPoint(x: x, y: y))
            }
        }
        UIColor.systemBlue.setStroke()
        linePath.lineWidth = 1.5
        linePath.lineJoinStyle = .round
        linePath.stroke()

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

        // 底部成交量柱
        let maxVol = max(1.0, pts.map(\.volume).max() ?? 1.0)
        let barW = max(1.5, w / CGFloat(max(1, pts.count)) * 0.62)
        for (i, c) in pts.enumerated() {
            let x = CGFloat(i) / CGFloat(max(1, pts.count)) * w
            let h = max(2, CGFloat(c.volume / maxVol) * volH)
            let isUp = i == 0 ? c.close >= ref : c.close >= pts[i - 1].close
            (isUp ? MarketTheme.upColor : MarketTheme.downColor).withAlphaComponent(0.62).setFill()
            UIRectFill(CGRect(x: x, y: volTop + volH - h, width: barW, height: h))
        }
    }
}

// MARK: - 2. 股票自选主页面

final class MarketStockWatchlistViewController: UIViewController {
    private enum SortKey { case price, pct }
    private enum FilterKey { case all, up, down, up5 }

    // 顶部指数快览数据（上证 / 恒生 / 道琼斯）
    private var topIndexQuotes: [MarketQuote] = []
    private var topIndexCandles: [String: [MarketCandle]] = [:]
    private var selectedTopIndex = 0
    private var liveOverview: MarketOverviewSnapshot = MarketService.shared.marketOverviewSnapshot()

    /// 自选分时线缓存
    private var stockSparklines: [String: [Double]] = [:]

    // 状态
    private var activeGroupId: String = "all"
    private var sortKey: SortKey?
    private var sortDir: Int = 0 // -1 降序, 1 升序
    private var filterKey: FilterKey = .all
    private var filterBarVisible = false

    private var liveTimer: Timer?
    private var isRefreshing = false

    // 顶部指数条
    private let idxBar = UIView()
    private let idxLeftBtn = UIControl()
    private let idxNameLbl = UILabel()
    private let idxPriceLbl = UILabel()
    private let idxPctLbl = UILabel()
    private let idxArrowLbl = UILabel()

    // 主卡片
    private let mainCard = UIView()
    private let groupScrollView = UIScrollView()
    private let groupTabsStack = UIStackView()
    private let filterBtn = UIButton(type: .system)
    private let sortPriceBtn = UIButton(type: .system)
    private let sortPctBtn = UIButton(type: .system)
    private let filterBarScroll = UIScrollView()
    private let filterBarStack = UIStackView()
    private var filterBarHeightConstraint: NSLayoutConstraint?

    private let listScrollView = UIScrollView()
    private let refreshControl = UIRefreshControl()
    private let listStack = UIStackView()

    // 遮罩与下拉弹层
    private let dimOverlay = UIControl()
    private let idxDropdown = UIView()
    private let idxStatsStack = UIStackView()
    private let idxCurveView = WatchlistIndexCurveView()
    private let idxSegStack = UIStackView()

    private let groupDropdown = UIView()
    private let groupGridStack = UIStackView()

    private let viewPopover = UIView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "股票自选"
        view.backgroundColor = MarketTheme.pageBackground

        seedTopIndices()
        if let first = MarketStore.shared.stockGroups.first {
            activeGroupId = first.id
        }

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

    private func seedTopIndices() {
        let catalog = Dictionary(uniqueKeysWithValues: MarketService.shared.allIndicesCatalog.map { ($0.id, $0) })
        topIndexQuotes = ["sh000001", "hkHSI", "usDJI"].compactMap { catalog[$0] }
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
            let trading = watched.contains { $0.region.isTradingNow() } || self.topIndexQuotes.contains { $0.region.isTradingNow() }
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
        // 1. 顶部指数快览条
        idxBar.backgroundColor = MarketTheme.pageBackground
        idxBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(idxBar)

        idxNameLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
        idxPriceLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        idxPctLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        idxArrowLbl.text = "⌄"
        idxArrowLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        idxArrowLbl.textColor = .secondaryLabel

        let idxLeftStack = UIStackView(arrangedSubviews: [idxNameLbl, idxPriceLbl, idxPctLbl, idxArrowLbl])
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
        mainCard.backgroundColor = MarketTheme.cardBackground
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
        groupScrollView.translatesAutoresizingMaskIntoConstraints = false
        groupBar.addSubview(groupScrollView)

        groupTabsStack.axis = .horizontal
        groupTabsStack.spacing = 18
        groupTabsStack.alignment = .fill
        groupTabsStack.translatesAutoresizingMaskIntoConstraints = false
        groupScrollView.addSubview(groupTabsStack)

        let groupMoreBtn = UIButton(type: .system)
        groupMoreBtn.setImage(
            UIImage(systemName: "text.badge.plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)),
            for: .normal
        )
        groupMoreBtn.tintColor = .secondaryLabel
        groupMoreBtn.backgroundColor = MarketTheme.cardBackground
        groupMoreBtn.addTarget(self, action: #selector(openGroupDropdown), for: .touchUpInside)
        groupMoreBtn.translatesAutoresizingMaskIntoConstraints = false
        groupBar.addSubview(groupMoreBtn)

        let groupSep = UIView()
        groupSep.backgroundColor = .separator.withAlphaComponent(0.35)
        groupSep.translatesAutoresizingMaskIntoConstraints = false
        groupBar.addSubview(groupSep)

        // 2b. 4个工具图标 + 排序列头
        let subHeader = UIView()
        subHeader.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(subHeader)

        let editBtn = makeToolIconButton(systemName: "pencil.line", action: #selector(openCurrentGroupStockEdit))
        let viewBtn = makeToolIconButton(systemName: "chart.xyaxis.line", action: #selector(openViewPopover))
        filterBtn.setImage(UIImage(systemName: "line.3.horizontal.decrease.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
        filterBtn.tintColor = .secondaryLabel
        filterBtn.addTarget(self, action: #selector(toggleFilterBar), for: .touchUpInside)
        let infoBtn = makeToolIconButton(systemName: "info.circle", action: #selector(openColumnEdit))

        let toolsStack = UIStackView(arrangedSubviews: [editBtn, viewBtn, filterBtn, infoBtn])
        toolsStack.axis = .horizontal
        toolsStack.spacing = 14
        toolsStack.alignment = .center
        toolsStack.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(toolsStack)

        sortPriceBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        sortPriceBtn.addAction(UIAction { [weak self] _ in self?.toggleSort(.price) }, for: .touchUpInside)
        sortPctBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        sortPctBtn.addAction(UIAction { [weak self] _ in self?.toggleSort(.pct) }, for: .touchUpInside)

        let sortStack = UIStackView(arrangedSubviews: [sortPriceBtn, sortPctBtn])
        sortStack.axis = .horizontal
        sortStack.spacing = 24
        sortStack.alignment = .center
        sortStack.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(sortStack)

        let subSep = UIView()
        subSep.backgroundColor = .separator.withAlphaComponent(0.35)
        subSep.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(subSep)

        // 2c. 快捷筛选条（可展开收起）
        filterBarScroll.showsHorizontalScrollIndicator = false
        filterBarScroll.clipsToBounds = true
        filterBarScroll.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(filterBarScroll)
        let fbH = filterBarScroll.heightAnchor.constraint(equalToConstant: 0)
        filterBarHeightConstraint = fbH

        filterBarStack.axis = .horizontal
        filterBarStack.spacing = 8
        filterBarStack.alignment = .center
        filterBarStack.translatesAutoresizingMaskIntoConstraints = false
        filterBarScroll.addSubview(filterBarStack)

        // 2d. 列表滚动区
        listScrollView.alwaysBounceVertical = true
        listScrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        listScrollView.refreshControl = refreshControl
        mainCard.addSubview(listScrollView)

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

            groupMoreBtn.trailingAnchor.constraint(equalTo: groupBar.trailingAnchor, constant: -6),
            groupMoreBtn.centerYAnchor.constraint(equalTo: groupBar.centerYAnchor),
            groupMoreBtn.widthAnchor.constraint(equalToConstant: 38),
            groupMoreBtn.heightAnchor.constraint(equalToConstant: 36),

            groupScrollView.topAnchor.constraint(equalTo: groupBar.topAnchor),
            groupScrollView.leadingAnchor.constraint(equalTo: groupBar.leadingAnchor),
            groupScrollView.trailingAnchor.constraint(equalTo: groupMoreBtn.leadingAnchor, constant: -2),
            groupScrollView.bottomAnchor.constraint(equalTo: groupBar.bottomAnchor),

            groupTabsStack.topAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.topAnchor),
            groupTabsStack.leadingAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.leadingAnchor, constant: 14),
            groupTabsStack.trailingAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.trailingAnchor, constant: -14),
            groupTabsStack.bottomAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.bottomAnchor),
            groupTabsStack.heightAnchor.constraint(equalTo: groupScrollView.frameLayoutGuide.heightAnchor),

            groupSep.leadingAnchor.constraint(equalTo: groupBar.leadingAnchor),
            groupSep.trailingAnchor.constraint(equalTo: groupBar.trailingAnchor),
            groupSep.bottomAnchor.constraint(equalTo: groupBar.bottomAnchor),
            groupSep.heightAnchor.constraint(equalToConstant: 0.5),

            subHeader.topAnchor.constraint(equalTo: groupBar.bottomAnchor),
            subHeader.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            subHeader.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            subHeader.heightAnchor.constraint(equalToConstant: 38),

            toolsStack.leadingAnchor.constraint(equalTo: subHeader.leadingAnchor, constant: 14),
            toolsStack.centerYAnchor.constraint(equalTo: subHeader.centerYAnchor),

            sortStack.trailingAnchor.constraint(equalTo: subHeader.trailingAnchor, constant: -16),
            sortStack.centerYAnchor.constraint(equalTo: subHeader.centerYAnchor),

            subSep.leadingAnchor.constraint(equalTo: subHeader.leadingAnchor),
            subSep.trailingAnchor.constraint(equalTo: subHeader.trailingAnchor),
            subSep.bottomAnchor.constraint(equalTo: subHeader.bottomAnchor),
            subSep.heightAnchor.constraint(equalToConstant: 0.5),

            filterBarScroll.topAnchor.constraint(equalTo: subHeader.bottomAnchor),
            filterBarScroll.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            filterBarScroll.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            fbH,

            filterBarStack.topAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.topAnchor),
            filterBarStack.leadingAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.leadingAnchor, constant: 14),
            filterBarStack.trailingAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.trailingAnchor, constant: -14),
            filterBarStack.bottomAnchor.constraint(equalTo: filterBarScroll.contentLayoutGuide.bottomAnchor),
            filterBarStack.heightAnchor.constraint(equalTo: filterBarScroll.frameLayoutGuide.heightAnchor),

            listScrollView.topAnchor.constraint(equalTo: filterBarScroll.bottomAnchor),
            listScrollView.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            listScrollView.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            listScrollView.bottomAnchor.constraint(equalTo: mainCard.bottomAnchor),

            listStack.topAnchor.constraint(equalTo: listScrollView.contentLayoutGuide.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listScrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])
    }

    private func makeToolIconButton(systemName: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: systemName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14.5, weight: .regular)), for: .normal)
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

        // 1. 顶部指数分时曲线下拉面板
        idxDropdown.backgroundColor = MarketTheme.cardBackground
        idxDropdown.layer.cornerRadius = 20
        idxDropdown.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        idxDropdown.isHidden = true
        idxDropdown.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(idxDropdown)

        idxStatsStack.axis = .horizontal
        idxStatsStack.spacing = 6
        idxStatsStack.alignment = .center

        idxCurveView.translatesAutoresizingMaskIntoConstraints = false
        idxCurveView.heightAnchor.constraint(equalToConstant: 158).isActive = true

        let segWrap = UIView()
        segWrap.backgroundColor = MarketTheme.softFill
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

        // 2. 分组下拉面板
        groupDropdown.backgroundColor = MarketTheme.cardBackground
        groupDropdown.layer.cornerRadius = 20
        groupDropdown.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        groupDropdown.isHidden = true
        groupDropdown.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(groupDropdown)

        groupGridStack.axis = .vertical
        groupGridStack.spacing = 10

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

        // 3. 视图模式气泡菜单
        viewPopover.backgroundColor = MarketTheme.cardBackground
        viewPopover.layer.cornerRadius = 12
        viewPopover.layer.shadowColor = UIColor.black.cgColor
        viewPopover.layer.shadowOpacity = 0.16
        viewPopover.layer.shadowRadius = 14
        viewPopover.layer.shadowOffset = CGSize(width: 0, height: 6)
        viewPopover.isHidden = true
        viewPopover.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(viewPopover)

        let modes: [(Int, String, String)] = [
            (0, "line.3.horizontal", "简洁列表"),
            (1, "chart.xyaxis.line", "走势图表"),
            (2, "list.bullet.rectangle", "横滑列表"),
        ]
        let vpStack = UIStackView()
        vpStack.axis = .vertical
        vpStack.translatesAutoresizingMaskIntoConstraints = false
        for (idx, icon, title) in modes {
            let b = UIButton(type: .system)
            b.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)), for: .normal)
            b.setTitle("  \(title)", for: .normal)
            b.contentHorizontalAlignment = .leading
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
            b.tintColor = .label
            b.applyContentInsets(UIEdgeInsets(top: 11, left: 14, bottom: 11, right: 14))
            b.tag = 4400 + idx
            b.addAction(UIAction { [weak self] _ in
                MarketStore.shared.stockWatchViewMode = idx
                self?.closeAllOverlays()
                self?.renderAll()
            }, for: .touchUpInside)
            vpStack.addArrangedSubview(b)
        }
        viewPopover.addSubview(vpStack)

        NSLayoutConstraint.activate([
            dimOverlay.topAnchor.constraint(equalTo: idxBar.bottomAnchor),
            dimOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            idxDropdown.topAnchor.constraint(equalTo: idxBar.bottomAnchor),
            idxDropdown.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            idxDropdown.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            idxDropStack.topAnchor.constraint(equalTo: idxDropdown.topAnchor, constant: 6),
            idxDropStack.leadingAnchor.constraint(equalTo: idxDropdown.leadingAnchor, constant: 14),
            idxDropStack.trailingAnchor.constraint(equalTo: idxDropdown.trailingAnchor, constant: -14),
            idxDropStack.bottomAnchor.constraint(equalTo: idxDropdown.bottomAnchor, constant: -14),

            groupDropdown.topAnchor.constraint(equalTo: idxBar.bottomAnchor),
            groupDropdown.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            groupDropdown.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            gDropStack.topAnchor.constraint(equalTo: groupDropdown.topAnchor, constant: 14),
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
        b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        b.setTitleColor(.label, for: .normal)
        b.backgroundColor = MarketTheme.softFill
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 40).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    // MARK: - 实时数据拉取

    @objc private func handlePullRefresh() {
        refreshLiveData()
    }

    @objc private func handleStoreChanged() {
        ensureValidActiveGroup()
        renderAll()
    }

    private func refreshLiveData() {
        guard !isRefreshing else {
            refreshControl.endRefreshing()
            return
        }
        isRefreshing = true

        let watchedStocks = MarketStore.shared.watchlist.filter { $0.kind != .fund }
        let combined = topIndexQuotes + watchedStocks

        MarketService.shared.fetchLiveQuotes(for: combined) { [weak self] updated in
            guard let self else { return }
            self.isRefreshing = false
            self.refreshControl.endRefreshing()

            let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
            self.topIndexQuotes = self.topIndexQuotes.map { map[$0.id] ?? $0 }

            let updatedStocks = watchedStocks.compactMap { map[$0.id] }
            if !updatedStocks.isEmpty {
                MarketStore.shared.updateWatchlistQuotes(updatedStocks)
            }
            self.renderAll()
        }

        // 拉取顶部 3 指数真实分时线
        for idxQ in topIndexQuotes {
            MarketService.shared.fetchMinutePoints(for: idxQ) { [weak self] candles in
                guard let self, candles.count >= 4 else { return }
                self.topIndexCandles[idxQ.id] = candles
                self.renderTopIndexArea()
            }
        }

        // 拉取全市场统计（供上证指数下拉统计标签）
        MarketService.shared.fetchLiveMarketOverview { [weak self] snap in
            self?.liveOverview = snap
            self?.renderTopIndexArea()
        }

        // 拉取自选股真实迷你分时线（供走势图表视图）
        for stock in watchedStocks.prefix(15) {
            MarketService.shared.fetchMinutePoints(for: stock) { [weak self] candles in
                guard let self, candles.count >= 4 else { return }
                self.stockSparklines[stock.id] = candles.map(\.close)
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
        guard !topIndexQuotes.isEmpty else { return }
        let safeIdx = max(0, min(topIndexQuotes.count - 1, selectedTopIndex))
        let q = topIndexQuotes[safeIdx]
        let col = MarketTheme.changeColor(for: q.changePercent)

        idxNameLbl.text = q.name
        idxPriceLbl.text = q.formattedPrice
        idxPriceLbl.textColor = col
        idxPctLbl.text = MarketTheme.formatPercent(q.changePercent)
        idxPctLbl.textColor = col

        let isBeforeOpen = q.region.isBeforeContinuousOpen()

        // 下拉面板统计胶囊
        idxStatsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let pills: [(String, String, UIColor)]
        if q.id == "sh000001" {
            if isBeforeOpen {
                pills = [
                    ("状态", q.statusText, .label),
                    ("成交额", "--", .label),
                    ("上涨", "-", MarketTheme.upColor),
                    ("下跌", "-", MarketTheme.downColor),
                ]
            } else {
                pills = [
                    ("成交额", "\(Int(liveOverview.totalVolumeYi))亿", .label),
                    ("上涨", "\(liveOverview.upTotal)", MarketTheme.upColor),
                    ("平盘", "\(liveOverview.flatTotal)", .label),
                    ("下跌", "\(liveOverview.downTotal)", MarketTheme.downColor),
                ]
            }
        } else {
            pills = [
                ("状态", q.statusText, .label),
                ("最高", isBeforeOpen ? "--" : String(format: "%.2f", q.high), MarketTheme.upColor),
                ("最低", isBeforeOpen ? "--" : String(format: "%.2f", q.low), MarketTheme.downColor),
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

        // 分时曲线
        idxCurveView.prevClose = q.prevClose
        idxCurveView.isPreMarketEmpty = isBeforeOpen
        idxCurveView.candles = isBeforeOpen ? [] : (topIndexCandles[q.id] ?? [])
        if q.region == .hk {
            idxCurveView.midTimeText = "12:00/13:00"
            idxCurveView.endTimeText = "16:00"
        } else if q.region == .us {
            idxCurveView.midTimeText = "12:30"
            idxCurveView.endTimeText = "16:00"
        } else {
            idxCurveView.midTimeText = "11:30/13:00"
            idxCurveView.endTimeText = "15:00"
        }

        // 底部 3 指数分段切换
        idxSegStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, item) in topIndexQuotes.enumerated() {
            let on = i == safeIdx
            let b = UIButton(type: .system)
            b.setTitle(item.name, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: on ? .bold : .medium)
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

        for g in groups {
            let isSelected = g.id == activeGroupId
            let container = UIView()
            let btn = UIButton(type: .system)
            btn.setTitle(g.name, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: isSelected ? .bold : .medium)
            btn.setTitleColor(isSelected ? .label : .secondaryLabel, for: .normal)
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.addAction(UIAction { [weak self] _ in
                self?.activeGroupId = g.id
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
            }
            groupTabsStack.addArrangedSubview(container)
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
        let pArrow = sortKey == .price ? (sortDir == -1 ? "↓" : "↑") : "⇅"
        let pctArrow = sortKey == .pct ? (sortDir == -1 ? "↓" : "↑") : "⇅"
        sortPriceBtn.setTitle("最新价 \(pArrow)", for: .normal)
        sortPriceBtn.setTitleColor(sortKey == .price ? .label : .secondaryLabel, for: .normal)
        sortPctBtn.setTitle("涨跌幅 \(pctArrow)", for: .normal)
        sortPctBtn.setTitleColor(sortKey == .pct ? .label : .secondaryLabel, for: .normal)
    }

    private func currentGroupStocks() -> [MarketQuote] {
        guard let group = MarketStore.shared.stockGroups.first(where: { $0.id == activeGroupId }) else { return [] }
        return MarketStore.shared.stocks(inGroup: group)
    }

    private func renderFilterBar() {
        filterBtn.tintColor = filterBarVisible ? MarketTheme.upColor : .secondaryLabel
        let base = currentGroupStocks()
        let upCnt = base.filter { $0.changePercent > 0 }.count
        let downCnt = base.filter { $0.changePercent < 0 }.count
        let up5Cnt = base.filter { $0.changePercent >= 5 }.count

        filterBarStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let items: [(FilterKey, String)] = [
            (.all, "全部 \(base.count)只"),
            (.up, "上涨 \(upCnt)只"),
            (.down, "下跌 \(downCnt)只"),
            (.up5, "涨幅≥5% \(up5Cnt)只"),
        ]
        for (key, title) in items {
            let on = key == filterKey
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 11.5, weight: on ? .semibold : .regular)
            b.backgroundColor = on ? .label : MarketTheme.softFill
            b.setTitleColor(on ? .systemBackground : .secondaryLabel, for: .normal)
            b.layer.cornerRadius = 12
            b.applyContentInsets(UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10))
            b.addAction(UIAction { [weak self] _ in
                self?.filterKey = key
                self?.renderFilterBar()
                self?.renderStockList()
            }, for: .touchUpInside)
            filterBarStack.addArrangedSubview(b)
        }
    }

    private func updateViewPopoverSelection() {
        let mode = MarketStore.shared.stockWatchViewMode
        for i in 0 ..< 3 {
            if let b = viewPopover.viewWithTag(4400 + i) as? UIButton {
                b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: i == mode ? .bold : .regular)
                b.tintColor = i == mode ? .label : .secondaryLabel
            }
        }
    }

    private func renderStockList() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        var items = currentGroupStocks()
        switch filterKey {
        case .all: break
        case .up: items = items.filter { $0.changePercent > 0 }
        case .down: items = items.filter { $0.changePercent < 0 }
        case .up5: items = items.filter { $0.changePercent >= 5 }
        }
        if let sortKey, sortDir != 0 {
            items.sort { a, b in
                let lhs = sortKey == .price ? a.price : a.changePercent
                let rhs = sortKey == .price ? b.price : b.changePercent
                return sortDir == -1 ? lhs > rhs : lhs < rhs
            }
        }

        if items.isEmpty {
            listStack.addArrangedSubview(makeEmptyView())
            return
        }

        let mode = MarketStore.shared.stockWatchViewMode
        if mode == 2 {
            listStack.addArrangedSubview(makeHorizontalTable(items: items))
        } else {
            let showSpark = (mode == 1)
            for q in items {
                listStack.addArrangedSubview(makeStockRow(q, showSparkline: showSpark))
            }
        }

        // 底部双操作按钮 + 免责声明
        let actionsWrap = UIView()
        let b1 = makeSoftActionButton(title: "＋ 热门找股", action: #selector(openSearch))
        let b2 = makeSoftActionButton(title: "＋ 添加股票", action: #selector(openSearch))
        let row = UIStackView(arrangedSubviews: [b1, b2])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        actionsWrap.addSubview(row)

        let note = UILabel()
        note.text = mode == 2 ? "左右滑动右侧数据列可查看更多指标 · 点击 ⓘ 编辑列" : "行情由第三方提供"
        note.font = .systemFont(ofSize: 11)
        note.textColor = .tertiaryLabel
        note.textAlignment = .center
        note.translatesAutoresizingMaskIntoConstraints = false
        actionsWrap.addSubview(note)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: actionsWrap.topAnchor, constant: 14),
            row.leadingAnchor.constraint(equalTo: actionsWrap.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: actionsWrap.trailingAnchor, constant: -14),

            note.topAnchor.constraint(equalTo: row.bottomAnchor, constant: 12),
            note.leadingAnchor.constraint(equalTo: actionsWrap.leadingAnchor, constant: 16),
            note.trailingAnchor.constraint(equalTo: actionsWrap.trailingAnchor, constant: -16),
            note.bottomAnchor.constraint(equalTo: actionsWrap.bottomAnchor, constant: -16),
        ])
        listStack.addArrangedSubview(actionsWrap)
    }

    private func makeStockRow(_ q: MarketQuote, showSparkline: Bool) -> UIView {
        let ctrl = UIControl()

        let nameLbl = UILabel()
        nameLbl.text = q.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .semibold)
        nameLbl.lineBreakMode = .byTruncatingTail

        let codeLbl = UILabel()
        codeLbl.text = q.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        codeLbl.textColor = .secondaryLabel

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, codeLbl])
        leftStack.axis = .vertical
        leftStack.spacing = 2
        leftStack.isUserInteractionEnabled = false

        let priceLbl = UILabel()
        priceLbl.text = q.formattedPrice
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        priceLbl.textColor = MarketTheme.changeColor(for: q.changePercent)
        priceLbl.textAlignment = .right
        priceLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(q.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
        pctLbl.textColor = .white
        pctLbl.textAlignment = .center
        pctLbl.backgroundColor = MarketTheme.changeColor(for: q.changePercent)
        pctLbl.layer.cornerRadius = 6
        pctLbl.clipsToBounds = true
        pctLbl.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            pctLbl.widthAnchor.constraint(equalToConstant: 72),
            pctLbl.heightAnchor.constraint(equalToConstant: 28),
        ])

        var arranged: [UIView] = [leftStack]
        if showSparkline {
            let isCallAuction = q.region.isPreMarketCallAuction()
            let spark = MarketMiniSparklineView()
            spark.isUp = q.changePercent >= 0
            spark.isDashedPlaceholder = isCallAuction
            spark.values = isCallAuction ? [] : (stockSparklines[q.id] ?? [])
            spark.isUserInteractionEnabled = false
            spark.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                spark.widthAnchor.constraint(equalToConstant: 62),
                spark.heightAnchor.constraint(equalToConstant: 26),
            ])
            arranged.append(spark)
        }
        arranged.append(priceLbl)
        arranged.append(pctLbl)

        let hStack = UIStackView(arrangedSubviews: arranged)
        hStack.axis = .horizontal
        hStack.alignment = .center
        hStack.spacing = 10
        hStack.isUserInteractionEnabled = false
        hStack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(hStack)

        let sep = UIView()
        sep.backgroundColor = .separator.withAlphaComponent(0.3)
        sep.isUserInteractionEnabled = false
        sep.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(sep)

        NSLayoutConstraint.activate([
            hStack.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 11),
            hStack.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14),
            hStack.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14),
            hStack.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -11),

            sep.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14),
            sep.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14),
            sep.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5),
        ])

        ctrl.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
        }, for: .touchUpInside)
        return ctrl
    }

    private func makeHorizontalTable(items: [MarketQuote]) -> UIView {
        let enabledCols = MarketStore.shared.stockWatchColumns.filter(\.isEnabled)
        let container = UIView()

        let leftStack = UIStackView()
        leftStack.axis = .vertical
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        let rightScroll = UIScrollView()
        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        let rightStack = UIStackView()
        rightStack.axis = .vertical
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightStack)

        let colWidth: CGFloat = 82
        let rowHeight: CGFloat = 52

        // 表头行
        let headL = UILabel()
        headL.text = "  名称代码"
        headL.font = .systemFont(ofSize: 11.5)
        headL.textColor = .secondaryLabel
        headL.backgroundColor = MarketTheme.softFill
        headL.heightAnchor.constraint(equalToConstant: 30).isActive = true
        leftStack.addArrangedSubview(headL)

        let headR = UIStackView()
        headR.axis = .horizontal
        headR.backgroundColor = MarketTheme.softFill
        headR.heightAnchor.constraint(equalToConstant: 30).isActive = true
        for col in enabledCols {
            let l = UILabel()
            l.text = col.title
            l.font = .systemFont(ofSize: 11.5)
            l.textColor = .secondaryLabel
            l.textAlignment = .right
            l.widthAnchor.constraint(equalToConstant: colWidth).isActive = true
            headR.addArrangedSubview(l)
        }
        rightStack.addArrangedSubview(headR)

        // 数据行
        for q in items {
            let lCtrl = UIControl()
            lCtrl.heightAnchor.constraint(equalToConstant: rowHeight).isActive = true
            let n = UILabel(); n.text = q.name; n.font = .systemFont(ofSize: 14, weight: .semibold); n.lineBreakMode = .byTruncatingTail
            let c = UILabel(); c.text = q.code; c.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular); c.textColor = .secondaryLabel
            let ls = UIStackView(arrangedSubviews: [n, c]); ls.axis = .vertical; ls.spacing = 2; ls.isUserInteractionEnabled = false; ls.translatesAutoresizingMaskIntoConstraints = false
            lCtrl.addSubview(ls)
            NSLayoutConstraint.activate([
                ls.leadingAnchor.constraint(equalTo: lCtrl.leadingAnchor, constant: 12),
                ls.trailingAnchor.constraint(equalTo: lCtrl.trailingAnchor, constant: -6),
                ls.centerYAnchor.constraint(equalTo: lCtrl.centerYAnchor),
            ])
            lCtrl.addAction(UIAction { [weak self] _ in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
            }, for: .touchUpInside)
            leftStack.addArrangedSubview(lCtrl)

            let rRow = UIStackView()
            rRow.axis = .horizontal
            rRow.heightAnchor.constraint(equalToConstant: rowHeight).isActive = true
            for col in enabledCols {
                let l = UILabel()
                l.text = columnValue(col.key, for: q)
                l.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
                l.textAlignment = .right
                if col.key == "price" || col.key == "pct" || col.key == "chg" {
                    l.textColor = MarketTheme.changeColor(for: q.changePercent)
                } else {
                    l.textColor = .label
                }
                l.widthAnchor.constraint(equalToConstant: colWidth).isActive = true
                rRow.addArrangedSubview(l)
            }
            rightStack.addArrangedSubview(rRow)
        }

        container.addSubview(leftStack)
        container.addSubview(rightScroll)
        NSLayoutConstraint.activate([
            leftStack.topAnchor.constraint(equalTo: container.topAnchor),
            leftStack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            leftStack.widthAnchor.constraint(equalToConstant: 120),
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
        return container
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

    private func makeEmptyView() -> UIView {
        let box = UIView()
        let icon = UIImageView(image: UIImage(systemName: "star.circle"))
        icon.tintColor = .tertiaryLabel
        icon.contentMode = .scaleAspectFit
        icon.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let t = UILabel()
        t.text = "当前分组暂无自选股票"
        t.font = .systemFont(ofSize: 15, weight: .bold)
        t.textAlignment = .center

        let sub = UILabel()
        sub.text = "点击下方按钮搜索添加股票，或进入自选管理从已有自选中勾选。"
        sub.font = .systemFont(ofSize: 12.5)
        sub.textColor = .secondaryLabel
        sub.numberOfLines = 0
        sub.textAlignment = .center

        let btn = UIButton(type: .system)
        btn.setTitle("＋ 添加股票", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = MarketTheme.primaryColor
        btn.layer.cornerRadius = 20
        btn.applyContentInsets(UIEdgeInsets(top: 10, left: 24, bottom: 10, right: 24))
        btn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [icon, t, sub, btn])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 48),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -28),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -48),
        ])
        return box
    }

    // MARK: - 交互事件

    @objc private func toggleIndexDropdown() {
        let willOpen = idxDropdown.isHidden
        closeAllOverlays()
        if willOpen {
            dimOverlay.isHidden = false
            idxDropdown.isHidden = false
            idxBar.backgroundColor = MarketTheme.cardBackground
            idxArrowLbl.text = "⌃"
            renderTopIndexArea()
        }
    }

    @objc private func openGroupDropdown() {
        let willOpen = groupDropdown.isHidden
        closeAllOverlays()
        if willOpen {
            dimOverlay.isHidden = false
            groupDropdown.isHidden = false
            renderGroupTabs()
        }
    }

    @objc private func openViewPopover() {
        let willOpen = viewPopover.isHidden
        closeAllOverlays()
        if willOpen {
            dimOverlay.isHidden = false
            viewPopover.isHidden = false
            updateViewPopoverSelection()
        }
    }

    @objc private func closeAllOverlays() {
        dimOverlay.isHidden = true
        idxDropdown.isHidden = true
        groupDropdown.isHidden = true
        viewPopover.isHidden = true
        idxBar.backgroundColor = MarketTheme.pageBackground
        idxArrowLbl.text = "⌄"
    }

    @objc private func toggleFilterBar() {
        filterBarVisible.toggle()
        filterBarHeightConstraint?.constant = filterBarVisible ? 40 : 0
        renderFilterBar()
        UIView.animate(withDuration: 0.2) { self.view.layoutIfNeeded() }
    }

    private func toggleSort(_ key: SortKey) {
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
        closeAllOverlays()
        let grp = MarketStore.shared.stockGroups.first(where: { $0.id == activeGroupId })
        navigationController?.pushViewController(MarketWatchlistStockEditViewController(group: grp), animated: true)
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

// MARK: - 3. 自选管理（管理分组：添加/删除自定义分组、编辑组内股票、置顶、拖动排序）

final class MarketWatchlistGroupManageViewController: UIViewController {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var groups: [StockWatchGroup] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "自选管理"
        view.backgroundColor = MarketTheme.pageBackground

        let doneBtn = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(doneTapped))
        doneBtn.tintColor = .systemBlue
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
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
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
        cell.textLabel?.text = "\(g.name)(\(cnt))"
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.selectionStyle = .none

        let editBtn = UIButton(type: .system)
        editBtn.setImage(UIImage(systemName: "square.and.pencil", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)), for: .normal)
        editBtn.tintColor = .secondaryLabel
        editBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketWatchlistStockEditViewController(group: g), animated: true)
        }, for: .touchUpInside)

        let pinBtn = UIButton(type: .system)
        pinBtn.setImage(UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)), for: .normal)
        pinBtn.tintColor = .secondaryLabel
        pinBtn.addAction(UIAction { [weak self] _ in
            MarketStore.shared.pinStockGroup(id: g.id)
            self?.reloadGroups()
        }, for: .touchUpInside)

        let acc = UIStackView(arrangedSubviews: [editBtn, pinBtn])
        acc.axis = .horizontal
        acc.spacing = 22
        acc.frame = CGRect(x: 0, y: 0, width: 72, height: 32)
        cell.editingAccessoryView = acc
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

// MARK: - 4. 编辑组内股票 / 管理全部股票

final class MarketWatchlistStockEditViewController: UIViewController {
    private let group: StockWatchGroup?
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var stocks: [MarketQuote] = []
    private var availableToAdd: [MarketQuote] = []

    init(group: StockWatchGroup?) {
        self.group = group
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = group.map { "编辑「\($0.name)」" } ?? "管理全部股票"
        view.backgroundColor = MarketTheme.pageBackground

        let doneBtn = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(doneTapped))
        doneBtn.tintColor = .systemBlue
        navigationItem.rightBarButtonItem = doneBtn

        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        reloadData()
    }

    private func reloadData() {
        let allStocks = MarketStore.shared.watchlist.filter { $0.kind != .fund }
        if let g = group, let fresh = MarketStore.shared.stockGroups.first(where: { $0.id == g.id }) {
            stocks = MarketStore.shared.stocks(inGroup: fresh)
            if !fresh.isSystem {
                let inSet = Set(stocks.map(\.id))
                availableToAdd = allStocks.filter { !inSet.contains($0.id) }
            } else {
                availableToAdd = []
            }
        } else {
            stocks = allStocks
            availableToAdd = []
        }
        tableView.reloadData()
    }

    @objc private func doneTapped() {
        navigationController?.popViewController(animated: true)
    }
}

extension MarketWatchlistStockEditViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int {
        availableToAdd.isEmpty ? 1 : 2
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        if section == 0 {
            return stocks.isEmpty ? "暂无股票" : "组内股票（拖动右侧 ≡ 排序，点 ⤒ 置顶，点红 ⊖ 移除）"
        }
        return "从自选股加入当前分组（点击添加）"
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? stocks.count : availableToAdd.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let q = indexPath.section == 0 ? stocks[indexPath.row] : availableToAdd[indexPath.row]
        cell.textLabel?.text = q.name
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cell.detailTextLabel?.text = q.code
        cell.detailTextLabel?.textColor = .secondaryLabel
        if indexPath.section == 0 {
            let pinBtn = UIButton(type: .system)
            pinBtn.setImage(UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)), for: .normal)
            pinBtn.tintColor = .secondaryLabel
            pinBtn.sizeToFit()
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
            cell.editingAccessoryView = pinBtn
        }
        return cell
    }

    func tableView(_: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        indexPath.section == 0 ? .delete : .insert
    }

    func tableView(_: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == 0
    }

    func tableView(_: UITableView, targetIndexPathForMoveFromRowAt _: IndexPath, toProposedIndexPath proposed: IndexPath) -> IndexPath {
        proposed.section == 0 ? proposed : IndexPath(row: max(0, stocks.count - 1), section: 0)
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

    func tableView(_: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete, indexPath.section == 0 {
            let q = stocks[indexPath.row]
            if let g = group, !g.isSystem {
                var ids = stocks.map(\.id)
                ids.removeAll { $0 == q.id }
                MarketStore.shared.setStockIds(ids, forGroupId: g.id)
            } else {
                MarketStore.shared.removeWatch(id: q.id)
            }
            reloadData()
        } else if editingStyle == .insert, indexPath.section == 1, let g = group {
            MarketStore.shared.addStock(availableToAdd[indexPath.row], toGroupId: g.id)
            reloadData()
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1, let g = group {
            MarketStore.shared.addStock(availableToAdd[indexPath.row], toGroupId: g.id)
            reloadData()
        }
    }
}

// MARK: - 5. 编辑列表字段（锁定最新价/涨跌幅 + 12项指标隐藏/置顶/拖动排序）

final class MarketWatchlistColumnEditViewController: UIViewController {
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var activeCols: [StockWatchColumnConfig] = []
    private var hiddenCols: [StockWatchColumnConfig] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "编辑列表"
        view.backgroundColor = MarketTheme.pageBackground

        let doneBtn = UIBarButtonItem(title: "完成", style: .done, target: self, action: #selector(doneTapped))
        doneBtn.tintColor = .systemBlue
        navigationItem.rightBarButtonItem = doneBtn

        let head = UIView()
        head.backgroundColor = MarketTheme.cardBackground
        head.translatesAutoresizingMaskIntoConstraints = false
        let l1 = UILabel(); l1.text = "名称代码"; l1.font = .systemFont(ofSize: 12); l1.textColor = .secondaryLabel
        let l2 = UILabel(); l2.text = "置顶"; l2.font = .systemFont(ofSize: 12); l2.textColor = .secondaryLabel
        let l3 = UILabel(); l3.text = "拖动排序"; l3.font = .systemFont(ofSize: 12); l3.textColor = .secondaryLabel
        let rStack = UIStackView(arrangedSubviews: [l2, l3]); rStack.axis = .horizontal; rStack.spacing = 24
        let hRow = UIStackView(arrangedSubviews: [l1, UIView(), rStack]); hRow.axis = .horizontal; hRow.alignment = .center; hRow.translatesAutoresizingMaskIntoConstraints = false
        head.addSubview(hRow)
        view.addSubview(head)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            head.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            head.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            head.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            head.heightAnchor.constraint(equalToConstant: 36),

            hRow.leadingAnchor.constraint(equalTo: head.leadingAnchor, constant: 18),
            hRow.trailingAnchor.constraint(equalTo: head.trailingAnchor, constant: -16),
            hRow.centerYAnchor.constraint(equalTo: head.centerYAnchor),

            tableView.topAnchor.constraint(equalTo: head.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        reloadCols()
    }

    private func reloadCols() {
        let all = MarketStore.shared.stockWatchColumns
        activeCols = all.filter(\.isEnabled)
        hiddenCols = all.filter { !$0.isEnabled }
        tableView.reloadData()
    }

    private func persistCols() {
        MarketStore.shared.stockWatchColumns = activeCols + hiddenCols
    }

    @objc private func doneTapped() {
        navigationController?.popViewController(animated: true)
    }
}

extension MarketWatchlistColumnEditViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int { hiddenCols.isEmpty ? 1 : 2 }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 1 ? "已隐藏字段（点击 ＋ 重新展示）" : nil
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? activeCols.count : hiddenCols.count
    }

    func tableView(_: UITableView, heightForRowAt _: IndexPath) -> CGFloat { 48 }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        let col = indexPath.section == 0 ? activeCols[indexPath.row] : hiddenCols[indexPath.row]
        cell.textLabel?.text = col.title
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.textLabel?.textColor = indexPath.section == 0 ? .label : .secondaryLabel
        cell.selectionStyle = .none

        if indexPath.section == 0, !col.isLocked {
            let pinBtn = UIButton(type: .system)
            pinBtn.setImage(UIImage(systemName: "arrow.up.to.line", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)), for: .normal)
            pinBtn.tintColor = .secondaryLabel
            pinBtn.sizeToFit()
            pinBtn.addAction(UIAction { [weak self] _ in
                guard let self, let idx = self.activeCols.firstIndex(where: { $0.key == col.key }), idx > 2 else { return }
                let item = self.activeCols.remove(at: idx)
                self.activeCols.insert(item, at: 2)
                self.persistCols()
                self.tableView.reloadData()
            }, for: .touchUpInside)
            cell.editingAccessoryView = pinBtn
        }
        return cell
    }

    func tableView(_: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        if indexPath.section == 0 {
            return activeCols[indexPath.row].isLocked ? .none : .delete
        }
        return .insert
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
        persistCols()
    }

    func tableView(_: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete, indexPath.section == 0, !activeCols[indexPath.row].isLocked {
            var item = activeCols.remove(at: indexPath.row)
            item.isEnabled = false
            hiddenCols.append(item)
            persistCols()
            tableView.reloadData()
        } else if editingStyle == .insert, indexPath.section == 1 {
            var item = hiddenCols.remove(at: indexPath.row)
            item.isEnabled = true
            activeCols.append(item)
            persistCols()
            tableView.reloadData()
        }
    }
}
