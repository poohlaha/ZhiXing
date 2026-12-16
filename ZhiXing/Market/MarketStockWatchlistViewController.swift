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
    var showVolumeBars: Bool = true { didSet { setNeedsDisplay() } }
    var totalTradingSlots: Int = 242 { didSet { setNeedsDisplay() } }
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
        let priceH = showVolumeBars ? (rect.height * 0.62) : (rect.height - 20)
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

        if isPreMarketEmpty || candles.isEmpty {
            let emptyText = (isPreMarketEmpty ? "暂未开盘" : "正在加载分时…") as NSString
            let emptyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12),
                .foregroundColor: UIColor.tertiaryLabel,
            ]
            let sz = emptyText.size(withAttributes: emptyAttrs)
            emptyText.draw(at: CGPoint(x: (w - sz.width) / 2, y: midY - sz.height / 2), withAttributes: emptyAttrs)
            return
        }

        let pts = candles
        let slotCount = max(totalTradingSlots, pts.count)
        let denom = CGFloat(max(1, slotCount - 1))

        let closes = pts.map(\.close)
        let ref = prevClose > 0 ? prevClose : (closes.first ?? 1)
        let maxDelta = max(ref * 0.005, closes.map { abs($0 - ref) }.max() ?? ref * 0.01)
        let highVal = ref + maxDelta
        let lowVal = ref - maxDelta
        let pctRange = ref > 0 ? maxDelta / ref * 100 : 1.0

        // 分时蓝线（严格按全天交易分钟数比例绘制，开盘初期从左侧 09:30 实时向右延伸）
        if pts.count == 1 {
            let ratio = CGFloat((pts[0].close - lowVal) / max(0.0001, highVal - lowVal))
            let y = priceH - 4 - ratio * (priceH - 20)
            UIColor.systemBlue.setFill()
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
            UIColor.systemBlue.setStroke()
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
    private var filterBarVisible = true

    private var liveTimer: Timer?
    private var isRefreshing = false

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
    private let filterBtn = UIButton(type: .system)
    private let sortPriceCtrl = SectorSortHeaderControl(title: "最新价")
    private let sortPctCtrl = SectorSortHeaderControl(title: "涨跌幅")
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
            let trading = watched.contains { $0.region.isTradingNow() }
                || self.topIndexQuotes.contains { $0.region.isTradingNow() }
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
        // 0. 顶部天蓝渐变氛围背景（与首页一致）
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.heightAnchor.constraint(equalToConstant: 240),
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

        // 2b. 4个工具图标 + 排序列头（上下三角箭头，去除横线）
        let subHeader = UIView()
        subHeader.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(subHeader)

        let editBtn = makeToolIconButton(systemName: "pencil.line", action: #selector(openCurrentGroupStockEdit))
        let viewBtn = makeToolIconButton(systemName: "chart.xyaxis.line", action: #selector(openViewPopover))
        filterBtn.setImage(UIImage(systemName: "line.3.horizontal.decrease.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .regular)), for: .normal)
        filterBtn.tintColor = .secondaryLabel
        filterBtn.addTarget(self, action: #selector(toggleFilterBar), for: .touchUpInside)
        let infoBtn = makeToolIconButton(systemName: "info.circle", action: #selector(openColumnEdit))

        let toolsStack = UIStackView(arrangedSubviews: [editBtn, viewBtn, filterBtn, infoBtn])
        toolsStack.axis = .horizontal
        toolsStack.spacing = 12
        toolsStack.alignment = .center
        toolsStack.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(toolsStack)

        sortPriceCtrl.addAction(UIAction { [weak self] _ in self?.toggleSort(.price) }, for: .touchUpInside)
        sortPctCtrl.addAction(UIAction { [weak self] _ in self?.toggleSort(.pct) }, for: .touchUpInside)

        let sortStack = UIStackView(arrangedSubviews: [sortPriceCtrl, sortPctCtrl])
        sortStack.axis = .horizontal
        sortStack.spacing = 22
        sortStack.alignment = .center
        sortStack.translatesAutoresizingMaskIntoConstraints = false
        subHeader.addSubview(sortStack)

        // 2c. 快捷筛选条（默认展开）
        filterBarScroll.showsHorizontalScrollIndicator = false
        filterBarScroll.clipsToBounds = true
        filterBarScroll.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(filterBarScroll)
        let fbH = filterBarScroll.heightAnchor.constraint(equalToConstant: filterBarVisible ? 40 : 0)
        filterBarHeightConstraint = fbH

        filterBarStack.axis = .horizontal
        filterBarStack.spacing = 8
        filterBarStack.alignment = .center
        filterBarStack.translatesAutoresizingMaskIntoConstraints = false
        filterBarScroll.addSubview(filterBarStack)

        // 2d. 列表滚动区（支持左右轻扫切换分组 Tab）
        listScrollView.alwaysBounceVertical = true
        listScrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        listScrollView.refreshControl = refreshControl
        let swipeLeft = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeTab(_:)))
        swipeLeft.direction = .left
        let swipeRight = UISwipeGestureRecognizer(target: self, action: #selector(handleSwipeTab(_:)))
        swipeRight.direction = .right
        listScrollView.addGestureRecognizer(swipeLeft)
        listScrollView.addGestureRecognizer(swipeRight)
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

            subHeader.topAnchor.constraint(equalTo: groupBar.bottomAnchor),
            subHeader.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            subHeader.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            subHeader.heightAnchor.constraint(equalToConstant: 38),

            toolsStack.leadingAnchor.constraint(equalTo: subHeader.leadingAnchor, constant: 14),
            toolsStack.centerYAnchor.constraint(equalTo: subHeader.centerYAnchor),

            sortStack.trailingAnchor.constraint(equalTo: subHeader.trailingAnchor, constant: -16),
            sortStack.centerYAnchor.constraint(equalTo: subHeader.centerYAnchor),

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
                MarketStore.shared.checkAndTriggerStockAlerts(for: updatedStocks)
            }
            self.renderAll()
        }

        // 拉取顶部 3 指数真实分时线（开盘前几分钟允许 >= 1 条，绝不退回假正弦波）
        for idxQ in topIndexQuotes {
            MarketService.shared.fetchMinutePoints(for: idxQ) { [weak self] candles in
                guard let self, !candles.isEmpty else { return }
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
            let cs = topIndexCandles[q.id] ?? []
            let effHigh = q.high > 0 ? q.high : (cs.map(\.high).max() ?? 0)
            let effLow = q.low > 0 ? q.low : (cs.map(\.low).filter { $0 > 0 }.min() ?? 0)
            pills = [
                ("状态", q.statusText, .label),
                ("最高", (isBeforeOpen || effHigh <= 0) ? "--" : String(format: "%.2f", effHigh), MarketTheme.upColor),
                ("最低", (isBeforeOpen || effLow <= 0) ? "--" : String(format: "%.2f", effLow), MarketTheme.downColor),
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

        // 分时曲线（道琼斯等美股指数不展示底部成交量柱）
        idxCurveView.prevClose = q.prevClose
        idxCurveView.isPreMarketEmpty = isBeforeOpen
        idxCurveView.showVolumeBars = (q.region != .us)
        idxCurveView.candles = isBeforeOpen ? [] : (topIndexCandles[q.id] ?? [])
        if q.region == .hk {
            idxCurveView.totalTradingSlots = 331
            idxCurveView.midTimeText = "12:00/13:00"
            idxCurveView.endTimeText = "16:00"
        } else if q.region == .us {
            idxCurveView.totalTradingSlots = 391
            idxCurveView.midTimeText = "12:30"
            idxCurveView.endTimeText = "16:00"
        } else {
            idxCurveView.totalTradingSlots = 242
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
        if sortKey == .price, sortDir != 0 {
            sortPriceCtrl.sortState = (sortDir == 1) ? .ascending : .descending
        } else {
            sortPriceCtrl.sortState = .none
        }
        if sortKey == .pct, sortDir != 0 {
            sortPctCtrl.sortState = (sortDir == 1) ? .ascending : .descending
        } else {
            sortPctCtrl.sortState = .none
        }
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

        NSLayoutConstraint.activate([
            hStack.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 11),
            hStack.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14),
            hStack.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14),
            hStack.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -11),
        ])

        ctrl.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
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
        idxBar.backgroundColor = .clear
        idxArrowIcon.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
        )
    }

    @objc private func handleSwipeTab(_ gr: UISwipeGestureRecognizer) {
        guard MarketStore.shared.stockWatchViewMode != 2 else { return }
        let groups = MarketStore.shared.stockGroups
        guard let curIdx = groups.firstIndex(where: { $0.id == activeGroupId }) else { return }
        let nextIdx = (gr.direction == .left) ? (curIdx + 1) : (curIdx - 1)
        guard nextIdx >= 0, nextIdx < groups.count else { return }
        activeGroupId = groups[nextIdx].id
        renderAll()
        scrollActiveGroupTabVisible(index: nextIdx)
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
            ("编辑", { [weak self] in self?.openCurrentGroupStockEdit() }),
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
            btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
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
        let sheet = MarketStockAlertSheetViewController(quote: quote)
        sheet.modalPresentationStyle = .overFullScreen
        present(sheet, animated: false)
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

    init(group: StockWatchGroup?) {
        self.group = group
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

        // + 添加其他股票
        let addStockBtn = UIButton(type: .system)
        addStockBtn.setTitle("＋ 添加其他股票", for: .normal)
        addStockBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        addStockBtn.setTitleColor(.label, for: .normal)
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
        nameLbl.font = .systemFont(ofSize: 15, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        let codeLbl = UILabel()
        codeLbl.text = q.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let infoStack = UIStackView(arrangedSubviews: [nameLbl, codeLbl])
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
            let sheet = MarketStockAlertSheetViewController(quote: q)
            sheet.onSaved = { [weak self] in self?.tableView.reloadData() }
            sheet.modalPresentationStyle = .overFullScreen
            self?.present(sheet, animated: false)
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
        for g in MarketStore.shared.stockGroups where !g.isSystem {
            if !ids.isEmpty, ids.isSubset(of: Set(g.stockIds)) {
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
        confirmBtn.setTitleColor(.systemBackground, for: .normal)
        confirmBtn.backgroundColor = .label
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

        for g in groups where !g.isSystem {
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
        lbl.font = .systemFont(ofSize: 15.5, weight: .regular)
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

        row.addSubview(lbl)
        row.addSubview(icon)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 54),
            lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 18),
            lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -18),
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 22),
            icon.heightAnchor.constraint(equalToConstant: 22),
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
        let customGroups = MarketStore.shared.stockGroups.filter { !$0.isSystem }
        for g in customGroups {
            if selectedCustomGroupIds.contains(g.id) {
                for q in quotes {
                    MarketStore.shared.addStock(q, toGroupId: g.id)
                }
            } else {
                for q in quotes {
                    MarketStore.shared.removeStock(id: q.id, fromGroupId: g.id)
                }
            }
        }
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

// MARK: - 4c. 股票行情提醒底窗（设置价位/涨跌幅预警，并写入系统通知与消息中心）

final class MarketStockAlertSheetViewController: UIViewController {
    var onSaved: (() -> Void)?

    private let quote: MarketQuote
    private let dimView = UIControl()
    private let sheetView = UIView()
    private var sheetBottomConstraint: NSLayoutConstraint?

    private let priceUpField = UITextField()
    private let priceDownField = UITextField()
    private let pctUpField = UITextField()
    private let pctDownField = UITextField()

    init(quote: MarketQuote) {
        self.quote = quote
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupUI()
        prefillExisting()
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
        titleLbl.text = "行情提醒 · \(quote.name)"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(titleLbl)

        let subLbl = UILabel()
        subLbl.text = "当前价 \(quote.formattedPrice)（\(MarketTheme.formatPercent(quote.changePercent))）· 触发时自动推送系统通知"
        subLbl.font = .systemFont(ofSize: 12)
        subLbl.textColor = .secondaryLabel
        subLbl.textAlignment = .center
        subLbl.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(subLbl)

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

        let formStack = UIStackView(arrangedSubviews: [
            makeInputRow(title: "股价涨到", placeholder: String(format: "如 %.2f", quote.price * 1.05), unit: "元", field: priceUpField),
            makeInputRow(title: "股价跌到", placeholder: String(format: "如 %.2f", quote.price * 0.95), unit: "元", field: priceDownField),
            makeInputRow(title: "日涨幅超", placeholder: "如 5.0", unit: "%", field: pctUpField),
            makeInputRow(title: "日跌幅超", placeholder: "如 5.0", unit: "%", field: pctDownField),
        ])
        formStack.axis = .vertical
        formStack.spacing = 12
        formStack.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(formStack)

        let saveBtn = UIButton(type: .system)
        saveBtn.setTitle("保存并开启通知", for: .normal)
        saveBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        saveBtn.setTitleColor(.white, for: .normal)
        saveBtn.backgroundColor = MarketTheme.primaryColor
        saveBtn.layer.cornerRadius = 24
        saveBtn.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        saveBtn.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(saveBtn)

        let bottomC = sheetView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: 460)
        sheetBottomConstraint = bottomC

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomC,

            titleLbl.topAnchor.constraint(equalTo: sheetView.topAnchor, constant: 18),
            titleLbl.centerXAnchor.constraint(equalTo: sheetView.centerXAnchor),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -16),
            closeBtn.widthAnchor.constraint(equalToConstant: 28),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            subLbl.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 6),
            subLbl.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 18),
            subLbl.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -18),

            formStack.topAnchor.constraint(equalTo: subLbl.bottomAnchor, constant: 18),
            formStack.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 18),
            formStack.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -18),

            saveBtn.topAnchor.constraint(equalTo: formStack.bottomAnchor, constant: 22),
            saveBtn.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 18),
            saveBtn.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -18),
            saveBtn.bottomAnchor.constraint(equalTo: sheetView.safeAreaLayoutGuide.bottomAnchor, constant: -14),
            saveBtn.heightAnchor.constraint(equalToConstant: 48),
        ])
    }

    private func makeInputRow(title: String, placeholder: String, unit: String, field: UITextField) -> UIView {
        let box = UIView()
        box.backgroundColor = MarketTheme.softFill
        box.layer.cornerRadius = 10

        let lbl = UILabel()
        lbl.text = title
        lbl.font = .systemFont(ofSize: 14.5, weight: .medium)
        lbl.textColor = .label
        lbl.translatesAutoresizingMaskIntoConstraints = false

        field.placeholder = placeholder
        field.keyboardType = .decimalPad
        field.textAlignment = .right
        field.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        field.translatesAutoresizingMaskIntoConstraints = false

        let unitLbl = UILabel()
        unitLbl.text = unit
        unitLbl.font = .systemFont(ofSize: 13.5)
        unitLbl.textColor = .secondaryLabel
        unitLbl.translatesAutoresizingMaskIntoConstraints = false

        box.addSubview(lbl)
        box.addSubview(field)
        box.addSubview(unitLbl)
        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(equalToConstant: 46),
            lbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            lbl.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            unitLbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            unitLbl.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            field.leadingAnchor.constraint(equalTo: lbl.trailingAnchor, constant: 12),
            field.trailingAnchor.constraint(equalTo: unitLbl.leadingAnchor, constant: -6),
            field.centerYAnchor.constraint(equalTo: box.centerYAnchor),
        ])
        return box
    }

    private func prefillExisting() {
        guard let existing = MarketStore.shared.stockPriceAlert(for: quote.id) else { return }
        if let v = existing.priceUp { priceUpField.text = String(format: "%.2f", v) }
        if let v = existing.priceDown { priceDownField.text = String(format: "%.2f", v) }
        if let v = existing.pctUp { pctUpField.text = String(format: "%.2f", v) }
        if let v = existing.pctDown { pctDownField.text = String(format: "%.2f", v) }
    }

    @objc private func saveTapped() {
        let alert = StockPriceAlert(
            priceUp: Double((priceUpField.text ?? "").trimmingCharacters(in: .whitespaces)),
            priceDown: Double((priceDownField.text ?? "").trimmingCharacters(in: .whitespaces)),
            pctUp: Double((pctUpField.text ?? "").trimmingCharacters(in: .whitespaces)),
            pctDown: Double((pctDownField.text ?? "").trimmingCharacters(in: .whitespaces)),
            isEnabled: true
        )
        MarketStore.shared.saveStockPriceAlert(alert, quote: quote)
        onSaved?()
        dismissSheet()
    }

    @objc private func dismissSheet() {
        view.endEditing(true)
        sheetBottomConstraint?.constant = 460
        UIView.animate(withDuration: 0.22, animations: {
            self.dimView.alpha = 0
            self.view.layoutIfNeeded()
        }) { _ in
            self.dismiss(animated: false)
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
