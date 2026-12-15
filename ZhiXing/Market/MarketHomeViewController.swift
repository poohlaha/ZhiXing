//
//  MarketHomeViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 「股票」Tab 主页面：顶栏「股票 · 商品」双频道切换；股票内含沪深京/港股/美股、带迷你分时线的左滑大盘指数、市场总览4底窗、板块表现、板块异动图与全市场实时排行
final class MarketHomeViewController: UIViewController {
    private enum TopMode { case stock, commodity }
    private enum StockRegionTab: String, CaseIterable {
        case cn = "沪深京"
        case hk = "港股"
        case us = "美股"

        var key: String {
            switch self {
            case .cn: return "cn"
            case .hk: return "hk"
            case .us: return "us"
            }
        }
    }

    private var topMode: TopMode = .stock
    private var selectedRegion: StockRegionTab = .cn
    private var cnIndicesExpanded = false
    private var sectorByFlow = false
    private var sectorMoveExpanded = false
    private var cnRankTab = 0
    private var cnMainBoardOnly = false
    private var etfRankTab = 0
    private var etfDedupIndex = false
    private var hkRankTab = 0
    private var usRankTab = 0

    // 实时数据缓存
    private var indicesByRegion: [String: [MarketQuote]] = [:]
    private var sparklinesById: [String: [Double]] = [:]
    private var liveOverview: MarketOverviewSnapshot = MarketService.shared.marketOverviewSnapshot()
    private var liveSectorsByChange: [MarketSector] = MarketService.shared.sectors(for: .stock)
    private var liveSectorsByFlow: [MarketSector] = MarketService.shared.sectors(for: .stock)
    private var liveCNStocks: [MarketQuote] = MarketService.shared.cnStockRanking(tabIndex: 0, mainBoardOnly: false)
    private var liveCNETFs: [MarketQuote] = MarketService.shared.cnETFRanking(tabIndex: 0, dedupIndex: false)
    private var liveHKStocks: [(quote: MarketQuote, etfText: String)] = MarketService.shared.hkStockRanking(tabIndex: 0)
    private var liveUSStocks: [(quote: MarketQuote, volumeText: String, etfText: String)] = MarketService.shared.usStockRanking(tabIndex: 0)
    private var liveCapQuotes: [MarketQuote] = []
    private var commodityQuotes: [MarketQuote] = MarketService.shared.hotCommoditiesCatalog

    private var liveRefreshTimer: Timer?
    private var isFetchingLive = false
    private var lastFetchDate: Date?

    // 顶栏控件
    private let topTabsContainer = UIView()
    private let stockTopBtn = UIButton(type: .system)
    private let commodityTopBtn = UIButton(type: .system)
    private let topUnderline = UIView()
    private var underlineCenterConstraint: NSLayoutConstraint?
    private let colorToggleButton = UIButton(type: .system)

    // 顶部天蓝渐变氛围背景 + 吸顶市场胶囊栏
    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let regionPillsBar = UIView()
    private var regionPillsBarHeightConstraint: NSLayoutConstraint?

    // 滚动主体
    private let scrollView = UIScrollView()
    private let refreshControl = UIRefreshControl()
    private let contentStack = UIStackView()

    // 股票区控件
    private let regionPillsStack = UIStackView()
    private var regionButtons: [UIButton] = []
    private let sessionStatusLabel = UILabel()
    private let indexExpandBtn = UIButton(type: .system)
    private let indexScrollView = UIScrollView()
    private let indexStripStack = UIStackView()
    private let indexGridStack = UIStackView()
    private let regionBodyStack = UIStackView()

    /// 商品区容器
    private let commodityBodyStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? .systemGroupedBackground
                : UIColor(red: 0.965, green: 0.969, blue: 0.976, alpha: 1)
        }

        setupNavigationBar()
        setupLayout()
        seedInitialIndices()
        renderAll()
        fetchAllLiveData()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChanged), name: MarketStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleWillEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
    }

    deinit {
        stopLiveTimer()
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        seedInitialIndices()
        renderAll()
        if lastFetchDate == nil || Date().timeIntervalSince(lastFetchDate ?? .distantPast) > 15 {
            fetchAllLiveData()
        }
        startLiveTimer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopLiveTimer()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateColorToggleIcon()
            renderAll()
        }
    }

    // MARK: - 导航栏（左侧「阅读窗口 + 股票 · 商品」大频道切换 + 右侧「★ 自选 + 🔍 + 红绿双色 ↑↓」）

    private func setupNavigationBar() {
        let transparentAppearance = UINavigationBarAppearance()
        transparentAppearance.configureWithTransparentBackground()
        navigationItem.scrollEdgeAppearance = transparentAppearance
        navigationItem.standardAppearance = transparentAppearance

        topTabsContainer.translatesAutoresizingMaskIntoConstraints = false

        stockTopBtn.setTitle("股票", for: .normal)
        stockTopBtn.addAction(UIAction { [weak self] _ in self?.switchTopMode(.stock) }, for: .touchUpInside)

        commodityTopBtn.setTitle("商品", for: .normal)
        commodityTopBtn.addAction(UIAction { [weak self] _ in self?.switchTopMode(.commodity) }, for: .touchUpInside)

        let tabStack = UIStackView(arrangedSubviews: [stockTopBtn, commodityTopBtn])
        tabStack.axis = .horizontal
        tabStack.spacing = 16
        tabStack.alignment = .center
        tabStack.translatesAutoresizingMaskIntoConstraints = false
        topTabsContainer.addSubview(tabStack)

        topUnderline.backgroundColor = MarketTheme.primaryColor
        topUnderline.layer.cornerRadius = 1.5
        topUnderline.translatesAutoresizingMaskIntoConstraints = false
        topTabsContainer.addSubview(topUnderline)

        let centerC = topUnderline.centerXAnchor.constraint(equalTo: stockTopBtn.centerXAnchor)
        underlineCenterConstraint = centerC

        NSLayoutConstraint.activate([
            tabStack.topAnchor.constraint(equalTo: topTabsContainer.topAnchor),
            tabStack.leadingAnchor.constraint(equalTo: topTabsContainer.leadingAnchor, constant: 4),
            tabStack.trailingAnchor.constraint(equalTo: topTabsContainer.trailingAnchor),
            tabStack.bottomAnchor.constraint(equalTo: topTabsContainer.bottomAnchor, constant: -4),

            topUnderline.bottomAnchor.constraint(equalTo: topTabsContainer.bottomAnchor),
            topUnderline.widthAnchor.constraint(equalToConstant: 20),
            topUnderline.heightAnchor.constraint(equalToConstant: 3),
            centerC,
        ])
        navigationItem.titleView = nil
        var leftItems = navigationItem.leftBarButtonItems ?? []
        leftItems.append(UIBarButtonItem(customView: topTabsContainer))
        navigationItem.leftBarButtonItems = leftItems
        updateTopTabsVisual()

        let iconConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        let watchBtn = UIButton(type: .system)
        watchBtn.setTitle("★ 自选", for: .normal)
        watchBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        watchBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        watchBtn.backgroundColor = MarketTheme.primarySoftBackground
        watchBtn.layer.cornerRadius = 13
        watchBtn.applyContentInsets(UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9))
        watchBtn.addTarget(self, action: #selector(openWatchlist), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: iconConfig), for: .normal)
        searchBtn.tintColor = .label
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        searchBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        colorToggleButton.translatesAutoresizingMaskIntoConstraints = false
        colorToggleButton.widthAnchor.constraint(equalToConstant: 28).isActive = true
        colorToggleButton.heightAnchor.constraint(equalToConstant: 28).isActive = true
        colorToggleButton.addTarget(self, action: #selector(toggleColorScheme), for: .touchUpInside)
        updateColorToggleIcon()

        let rightStack = UIStackView(arrangedSubviews: [watchBtn, searchBtn, colorToggleButton])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 4
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)
    }

    private func updateTopTabsVisual() {
        let isStock = topMode == .stock
        stockTopBtn.titleLabel?.font = .systemFont(ofSize: isStock ? 18 : 15.5, weight: isStock ? .heavy : .medium)
        stockTopBtn.setTitleColor(isStock ? .label : .secondaryLabel, for: .normal)
        commodityTopBtn.titleLabel?.font = .systemFont(ofSize: isStock ? 15.5 : 18, weight: isStock ? .medium : .heavy)
        commodityTopBtn.setTitleColor(isStock ? .secondaryLabel : .label, for: .normal)

        underlineCenterConstraint?.isActive = false
        let targetBtn = isStock ? stockTopBtn : commodityTopBtn
        underlineCenterConstraint = topUnderline.centerXAnchor.constraint(equalTo: targetBtn.centerXAnchor)
        underlineCenterConstraint?.isActive = true
    }

    private func switchTopMode(_ mode: TopMode) {
        guard topMode != mode else { return }
        topMode = mode
        UIView.animate(withDuration: 0.2) {
            self.updateTopTabsVisual()
            self.topTabsContainer.layoutIfNeeded()
        }
        renderAll()
    }

    private func updateColorToggleIcon() {
        let upCol = MarketTheme.upColor.resolvedColor(with: traitCollection)
        let downCol = MarketTheme.downColor.resolvedColor(with: traitCollection)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 18, height: 18))
        let img = renderer.image { _ in
            let upPath = UIBezierPath()
            upPath.move(to: CGPoint(x: 5.5, y: 14.5))
            upPath.addLine(to: CGPoint(x: 5.5, y: 3.5))
            upPath.move(to: CGPoint(x: 2.5, y: 6.5))
            upPath.addLine(to: CGPoint(x: 5.5, y: 3.5))
            upPath.addLine(to: CGPoint(x: 8.5, y: 6.5))
            upPath.lineWidth = 1.65; upPath.lineCapStyle = .round; upPath.lineJoinStyle = .round
            upCol.setStroke(); upPath.stroke()

            let downPath = UIBezierPath()
            downPath.move(to: CGPoint(x: 12.5, y: 3.5))
            downPath.addLine(to: CGPoint(x: 12.5, y: 14.5))
            downPath.move(to: CGPoint(x: 9.5, y: 11.5))
            downPath.addLine(to: CGPoint(x: 12.5, y: 14.5))
            downPath.addLine(to: CGPoint(x: 15.5, y: 11.5))
            downPath.lineWidth = 1.65; downPath.lineCapStyle = .round; downPath.lineJoinStyle = .round
            downCol.setStroke(); downPath.stroke()
        }
        colorToggleButton.setImage(img.withRenderingMode(.alwaysOriginal), for: .normal)
    }

    // MARK: - 页面布局

    private func setupLayout() {
        // 顶部柔和天蓝渐隐氛围背景（贴合屏幕顶端，透过透明导航栏延伸至状态栏）
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)

        // 吸顶市场切换胶囊栏（沪深京 / 港股 / 美股，下滑时固定在顶部）
        regionPillsBar.backgroundColor = .clear
        regionPillsBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(regionPillsBar)

        regionPillsStack.axis = .horizontal
        regionPillsStack.spacing = 8
        regionPillsStack.alignment = .center
        regionPillsStack.translatesAutoresizingMaskIntoConstraints = false
        regionPillsBar.addSubview(regionPillsStack)

        for region in StockRegionTab.allCases {
            let b = UIButton(type: .system)
            b.setTitle(region.rawValue, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            b.layer.cornerRadius = 16
            b.applyContentInsets(UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16))
            b.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.selectedRegion = region
                self.indexScrollView.setContentOffset(.zero, animated: false)
                self.renderAll()
                self.fetchRegionSparklines()
                self.fetchRegionRankings()
            }, for: .touchUpInside)
            regionButtons.append(b)
            regionPillsStack.addArrangedSubview(b)
        }
        regionPillsStack.addArrangedSubview(UIView())

        scrollView.delegate = self
        scrollView.backgroundColor = .clear
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        scrollView.refreshControl = refreshControl

        contentStack.axis = .vertical
        contentStack.spacing = 10
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        let pillsH = regionPillsBar.heightAnchor.constraint(equalToConstant: 44)
        regionPillsBarHeightConstraint = pillsH

        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.heightAnchor.constraint(equalToConstant: 440),

            regionPillsBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            regionPillsBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            regionPillsBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pillsH,

            regionPillsStack.centerYAnchor.constraint(equalTo: regionPillsBar.centerYAnchor),
            regionPillsStack.leadingAnchor.constraint(equalTo: regionPillsBar.leadingAnchor, constant: 12),
            regionPillsStack.trailingAnchor.constraint(equalTo: regionPillsBar.trailingAnchor, constant: -12),

            scrollView.topAnchor.constraint(equalTo: regionPillsBar.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 2. 休市状态 + 沪深京「展开/收起」按钮（港股/美股不显示）
        let statusRow = UIStackView()
        statusRow.axis = .horizontal
        statusRow.alignment = .center
        sessionStatusLabel.font = .systemFont(ofSize: 12)
        sessionStatusLabel.textColor = .secondaryLabel
        indexExpandBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        indexExpandBtn.setTitleColor(.secondaryLabel, for: .normal)
        indexExpandBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.cnIndicesExpanded.toggle()
            UIView.animate(withDuration: 0.22) {
                self.renderIndexStrip()
                self.view.layoutIfNeeded()
            }
        }, for: .touchUpInside)
        statusRow.addArrangedSubview(sessionStatusLabel)
        statusRow.addArrangedSubview(UIView())
        statusRow.addArrangedSubview(indexExpandBtn)
        statusRow.tag = 7701
        contentStack.addArrangedSubview(statusRow)

        // 3. 大盘指数横滑区（左滑至企债指数，带柔和渐变 + 迷你分时线）
        indexScrollView.showsHorizontalScrollIndicator = false
        indexScrollView.clipsToBounds = false
        indexScrollView.translatesAutoresizingMaskIntoConstraints = false
        indexScrollView.heightAnchor.constraint(equalToConstant: 112).isActive = true

        indexStripStack.axis = .horizontal
        indexStripStack.spacing = 9
        indexStripStack.translatesAutoresizingMaskIntoConstraints = false
        indexScrollView.addSubview(indexStripStack)
        NSLayoutConstraint.activate([
            indexStripStack.topAnchor.constraint(equalTo: indexScrollView.contentLayoutGuide.topAnchor),
            indexStripStack.leadingAnchor.constraint(equalTo: indexScrollView.contentLayoutGuide.leadingAnchor),
            indexStripStack.trailingAnchor.constraint(equalTo: indexScrollView.contentLayoutGuide.trailingAnchor),
            indexStripStack.bottomAnchor.constraint(equalTo: indexScrollView.contentLayoutGuide.bottomAnchor),
            indexStripStack.heightAnchor.constraint(equalTo: indexScrollView.frameLayoutGuide.heightAnchor),
        ])
        contentStack.addArrangedSubview(indexScrollView)

        // 3b. 沪深京大盘指数 3×4 展开网格区
        indexGridStack.axis = .vertical
        indexGridStack.spacing = 9
        indexGridStack.isHidden = true
        contentStack.addArrangedSubview(indexGridStack)

        // 4. 股票区主体
        regionBodyStack.axis = .vertical
        regionBodyStack.spacing = 12
        contentStack.addArrangedSubview(regionBodyStack)

        // 5. 商品区主体
        commodityBodyStack.axis = .vertical
        commodityBodyStack.spacing = 12
        contentStack.addArrangedSubview(commodityBodyStack)
    }

    // MARK: - 实时数据拉取 & 交易时段自动轮询

    private func seedInitialIndices() {
        for r in StockRegionTab.allCases {
            let defaults = MarketService.shared.regionIndices(for: r.key)
            let liveMap = Dictionary(uniqueKeysWithValues: (indicesByRegion[r.key] ?? []).map { ($0.id, $0) })
            indicesByRegion[r.key] = defaults.map { liveMap[$0.id] ?? $0 }
        }
    }

    private func startLiveTimer() {
        stopLiveTimer()
        let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self, self.view.window != nil else { return }
            if self.topMode == .stock {
                self.renderRegionPills()
            }
            let cur = self.indicesByRegion[self.selectedRegion.key] ?? []
            let trading = cur.contains { $0.region.isTradingNow() } || (self.topMode == .commodity && MarketRegion.commodity.isTradingNow())
            guard trading else { return }
            self.fetchAllLiveData()
        }
        RunLoop.main.add(timer, forMode: .common)
        liveRefreshTimer = timer
    }

    private func stopLiveTimer() {
        liveRefreshTimer?.invalidate()
        liveRefreshTimer = nil
    }

    @objc private func handleWillEnterForeground() {
        guard view.window != nil else { return }
        fetchAllLiveData()
        startLiveTimer()
    }

    @objc private func handleDidEnterBackground() {
        stopLiveTimer()
    }

    @objc private func handleStoreChanged() {
        updateColorToggleIcon()
        seedInitialIndices()
        renderAll()
    }

    @objc private func handlePullRefresh() {
        fetchAllLiveData()
    }

    private func fetchAllLiveData() {
        guard !isFetchingLive else { return }
        isFetchingLive = true
        lastFetchDate = Date()

        // 1. 腾讯批量拉取当前选中市场的所有大盘指数实时报价
        let allIndices = StockRegionTab.allCases.flatMap { indicesByRegion[$0.key] ?? [] }
        MarketService.shared.fetchLiveQuotes(for: allIndices) { [weak self] updated in
            guard let self else { return }
            self.isFetchingLive = false
            let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
            for r in StockRegionTab.allCases {
                self.indicesByRegion[r.key] = (self.indicesByRegion[r.key] ?? []).map { map[$0.id] ?? $0 }
            }
            self.refreshControl.endRefreshing()
            let savedOffset = self.indexScrollView.contentOffset
            self.renderRegionPills()
            self.renderIndexStrip()
            self.indexScrollView.setContentOffset(savedOffset, animated: false)
        }

        // 2. 并发拉取当前市场所有大盘指数的真实分时线（用于卡片迷你走势图）
        fetchRegionSparklines()

        // 3. 拉取当前市场的东方财富实时排行榜 + 行业板块 + 全市场总览 + 大小盘对比
        fetchRegionRankings()
        if selectedRegion == .cn {
            MarketService.shared.fetchLiveMarketOverview { [weak self] snap in
                self?.liveOverview = snap
                if self?.selectedRegion == .cn, self?.topMode == .stock {
                    self?.renderRegionBody()
                }
            }
            MarketService.shared.fetchLiveCapSizeQuotes { [weak self] quotes in
                self?.liveCapQuotes = quotes
                if self?.selectedRegion == .cn, self?.topMode == .stock {
                    self?.renderRegionBody()
                }
            }
        }
    }

    private func fetchRegionSparklines() {
        for idxQuote in indicesByRegion[selectedRegion.key] ?? [] {
            MarketService.shared.fetchMinutePoints(for: idxQuote) { [weak self] candles in
                guard let self, candles.count >= 4 else { return }
                self.sparklinesById[idxQuote.id] = candles.map(\.close)
                let savedOffset = self.indexScrollView.contentOffset
                self.renderIndexStrip()
                self.indexScrollView.setContentOffset(savedOffset, animated: false)
            }
        }
    }

    private func fetchRegionRankings() {
        switch selectedRegion {
        case .cn:
            MarketService.shared.fetchLiveSectorPerformance(byFlow: false) { [weak self] secs in
                self?.liveSectorsByChange = secs
                if self?.selectedRegion == .cn, self?.topMode == .stock, self?.sectorByFlow == false {
                    self?.renderRegionBody()
                }
            }
            MarketService.shared.fetchLiveSectorPerformance(byFlow: true) { [weak self] secs in
                self?.liveSectorsByFlow = secs
                if self?.selectedRegion == .cn, self?.topMode == .stock, self?.sectorByFlow == true {
                    self?.renderRegionBody()
                }
            }
            MarketService.shared.fetchLiveCNStockRanking(tabIndex: cnRankTab, mainBoardOnly: cnMainBoardOnly) { [weak self] list in
                self?.liveCNStocks = list
                self?.renderRegionBody()
            }
            MarketService.shared.fetchLiveCNETFRanking(tabIndex: etfRankTab, dedupIndex: etfDedupIndex) { [weak self] list in
                self?.liveCNETFs = list
                self?.renderRegionBody()
            }
        case .hk:
            MarketService.shared.fetchLiveHKStockRanking(tabIndex: hkRankTab) { [weak self] list in
                self?.liveHKStocks = list
                self?.renderRegionBody()
            }
        case .us:
            MarketService.shared.fetchLiveUSStockRanking(tabIndex: usRankTab) { [weak self] list in
                self?.liveUSStocks = list
                self?.renderRegionBody()
            }
        }
    }

    // MARK: - 渲染

    private func renderAll() {
        let isStock = topMode == .stock
        regionPillsBar.isHidden = !isStock
        regionPillsBarHeightConstraint?.constant = isStock ? 44 : 0
        contentStack.viewWithTag(7701)?.isHidden = !isStock
        if !isStock {
            indexScrollView.isHidden = true
            indexGridStack.isHidden = true
        }
        regionBodyStack.isHidden = !isStock
        commodityBodyStack.isHidden = isStock

        if isStock {
            renderRegionPills()
            renderIndexStrip()
            renderRegionBody()
        } else {
            renderCommodityBody()
        }
    }

    private func renderRegionPills() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let activeBg: UIColor = isDark ? MarketTheme.primaryColor : .label
        let activeFg: UIColor = isDark ? .white : .systemBackground
        let inactiveBg: UIColor = isDark ? MarketTheme.softFill : UIColor.white.withAlphaComponent(0.62)
        for (i, r) in StockRegionTab.allCases.enumerated() {
            let on = r == selectedRegion
            let b = regionButtons[i]
            b.backgroundColor = on ? activeBg : inactiveBg
            b.applyForegroundColor(on ? activeFg : .secondaryLabel)
        }
        let firstIdx = (indicesByRegion[selectedRegion.key] ?? []).first
        let rawStatus = firstIdx?.statusText ?? "已收盘"
        if rawStatus == "待开盘" || rawStatus == "未开盘" {
            sessionStatusLabel.text = "待开盘   下方为上一个交易日数据"
        } else {
            sessionStatusLabel.text = rawStatus
        }
    }

    private func renderIndexStrip() {
        let items = indicesByRegion[selectedRegion.key] ?? []
        let showGrid = (selectedRegion == .cn && cnIndicesExpanded)

        indexExpandBtn.isHidden = (selectedRegion != .cn)
        updateIndexExpandButton()

        indexScrollView.isHidden = showGrid
        indexGridStack.isHidden = !showGrid

        if showGrid {
            indexGridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            let cols = 3
            let rows = (items.count + cols - 1) / cols
            for r in 0 ..< rows {
                let rowStack = UIStackView()
                rowStack.axis = .horizontal
                rowStack.distribution = .fillEqually
                rowStack.spacing = 8
                for c in 0 ..< cols {
                    let idx = r * cols + c
                    if idx < items.count {
                        rowStack.addArrangedSubview(makeSparkIndexCard(items[idx], isGrid: true))
                    } else {
                        rowStack.addArrangedSubview(UIView())
                    }
                }
                indexGridStack.addArrangedSubview(rowStack)
            }
        } else {
            indexStripStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            for q in items {
                indexStripStack.addArrangedSubview(makeSparkIndexCard(q, isGrid: false))
            }
        }
    }

    private func updateIndexExpandButton() {
        var cfg = UIButton.Configuration.plain()
        cfg.title = cnIndicesExpanded ? "收起" : "展开"
        cfg.image = UIImage(
            systemName: cnIndicesExpanded ? "chevron.up" : "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)
        )
        cfg.imagePlacement = .trailing
        cfg.imagePadding = 3
        cfg.baseForegroundColor = .secondaryLabel
        cfg.contentInsets = .zero
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 12.5, weight: .medium)
            return out
        }
        indexExpandBtn.configuration = cfg
    }

    private func indexBadgeText(for id: String) -> String? {
        switch id {
        case "bj899050": return "北交所"
        case "sh000688": return "科创板"
        case "sh000016": return "龙头股"
        case "sh000300": return "大盘股"
        case "sh000905": return "中小盘"
        case "sh000852": return "小盘股"
        default: return nil
        }
    }

    private func makeSparkIndexCard(_ q: MarketQuote, isGrid: Bool) -> UIView {
        let card = UIControl()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        if isGrid {
            card.heightAnchor.constraint(equalToConstant: 112).isActive = true
        } else {
            card.widthAnchor.constraint(equalToConstant: 114).isActive = true
        }

        let colorMetric = abs(q.changePercent) > 0.0001 ? q.changePercent : q.change
        let isCallAuction = q.region.isPreMarketCallAuction()

        // 整卡由上至下柔和渐隐背景（顶部浅色平滑融入卡片纯白底色，无发灰断层）
        let tintBg = IndexCardGradientView()
        let baseTint = MarketTheme.changeColor(for: colorMetric)
        tintBg.topColor = abs(colorMetric) > 0.0001
            ? baseTint.withAlphaComponent(traitCollection.userInterfaceStyle == .dark ? 0.16 : 0.09)
            : UIColor.systemGray.withAlphaComponent(traitCollection.userInterfaceStyle == .dark ? 0.14 : 0.06)
        tintBg.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(tintBg)

        let titleRow = UIStackView()
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 3

        let nameLbl = UILabel()
        nameLbl.text = q.name
        nameLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        nameLbl.lineBreakMode = .byTruncatingTail
        titleRow.addArrangedSubview(nameLbl)

        if let badge = indexBadgeText(for: q.id) {
            let bLbl = UILabel()
            bLbl.text = badge
            bLbl.font = .systemFont(ofSize: 8.5, weight: .medium)
            bLbl.textColor = .secondaryLabel
            bLbl.layer.borderWidth = 0.5
            bLbl.layer.borderColor = UIColor.tertiaryLabel.cgColor
            bLbl.layer.cornerRadius = 2.5
            bLbl.textAlignment = .center
            bLbl.translatesAutoresizingMaskIntoConstraints = false
            bLbl.widthAnchor.constraint(greaterThanOrEqualToConstant: 28).isActive = true
            titleRow.addArrangedSubview(bLbl)
        }

        let leftSpacer = UIView()
        let rightSpacer = UIView()
        let titleWrap = UIStackView(arrangedSubviews: [leftSpacer, titleRow, rightSpacer])
        titleWrap.axis = .horizontal
        titleWrap.alignment = .center
        leftSpacer.widthAnchor.constraint(equalTo: rightSpacer.widthAnchor).isActive = true

        let priceLbl = UILabel()
        priceLbl.text = q.formattedPrice
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
        priceLbl.textColor = MarketTheme.changeColor(for: colorMetric)
        priceLbl.textAlignment = .center
        priceLbl.adjustsFontSizeToFitWidth = true

        let chgLbl = UILabel()
        chgLbl.text = "\(MarketTheme.formatSigned(q.change)) \(MarketTheme.formatPercent(q.changePercent))"
        chgLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        chgLbl.textColor = MarketTheme.changeColor(for: colorMetric)
        chgLbl.textAlignment = .center
        chgLbl.adjustsFontSizeToFitWidth = true

        let spark = MarketMiniSparklineView()
        spark.isUp = colorMetric >= 0
        spark.isDashedPlaceholder = isCallAuction
        spark.progressRatio = intradayProgress(for: q.region)
        spark.showAreaFill = false
        spark.values = isCallAuction ? [] : (sparklinesById[q.id] ?? [])
        spark.translatesAutoresizingMaskIntoConstraints = false
        spark.heightAnchor.constraint(equalToConstant: 22).isActive = true

        let s = UIStackView(arrangedSubviews: [titleWrap, priceLbl, chgLbl, spark])
        s.axis = .vertical
        s.spacing = 3
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)

        NSLayoutConstraint.activate([
            tintBg.topAnchor.constraint(equalTo: card.topAnchor),
            tintBg.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            tintBg.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            tintBg.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            s.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            s.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 6),
            s.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -6),
            s.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
        ])
        card.addAction(UIAction { [weak self] _ in self?.openStockDetail(q) }, for: .touchUpInside)
        return card
    }

    // MARK: - 股票三大市场内容渲染

    private func renderRegionBody() {
        regionBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch selectedRegion {
        case .cn:
            regionBodyStack.addArrangedSubview(buildCNMarketOverviewCard())
            regionBodyStack.addArrangedSubview(buildCNSectorPerformanceCard())
            regionBodyStack.addArrangedSubview(buildCNSectorMovementCard())
            regionBodyStack.addArrangedSubview(buildCNStockRankingCard())
            regionBodyStack.addArrangedSubview(buildCNETFRankingCard())
        case .hk:
            regionBodyStack.addArrangedSubview(buildHKRankingCard())
        case .us:
            regionBodyStack.addArrangedSubview(buildUSRankingCard())
        }
    }

    /// 1. 沪深京「市场总览」（温度计 + 2×2 独立白卡，贴合通透卡片风格）
    private func buildCNMarketOverviewCard() -> UIView {
        if MarketRegion.cnSH.isPreMarketCallAuction() {
            return buildCNCallAuctionOverviewCard()
        }

        let container = UIView()
        container.backgroundColor = .clear

        let ov = liveOverview
        let total = max(1, ov.upTotal + ov.downTotal + ov.flatTotal)
        let upPct = Int(round(Double(ov.upTotal) / Double(total) * 100))

        // 标题行：市场总览 + 简短市场状态描述 ›
        let headCtrl = UIControl()
        let t = UILabel(); t.text = "市场总览"; t.font = .systemFont(ofSize: 16, weight: .bold)
        let summaryHint = upPct >= 55 ? "多数股票上涨，市场情绪偏暖 ›" : (upPct <= 40 ? "指数震荡偏弱，多数股票在跌 ›" : "涨跌互现，上涨占比\(upPct)% ›")
        let sub = UILabel(); sub.text = summaryHint; sub.font = .systemFont(ofSize: 12.5); sub.textColor = .secondaryLabel
        let hRow = UIStackView(arrangedSubviews: [t, sub, UIView()])
        hRow.axis = .horizontal; hRow.alignment = .lastBaseline; hRow.spacing = 8
        hRow.isUserInteractionEnabled = false; hRow.translatesAutoresizingMaskIntoConstraints = false
        headCtrl.addSubview(hRow); pin(hRow, in: headCtrl, inset: 0)
        headCtrl.addAction(UIAction { [weak self] _ in self?.presentOverviewSheet(.breadth) }, for: .touchUpInside)

        // 温度计 + 分时温度走势图（点击弹出「市场温度计」底窗）
        let tempCtrl = UIControl()
        let gauge = MarketThermometerGaugeView()
        gauge.score = ov.sentimentScore
        gauge.translatesAutoresizingMaskIntoConstraints = false
        gauge.widthAnchor.constraint(equalToConstant: 32).isActive = true
        gauge.heightAnchor.constraint(equalToConstant: 62).isActive = true

        let tempColor: UIColor = ov.sentimentScore >= 70 ? MarketTheme.upColor : (ov.sentimentScore >= 40 ? .systemOrange : .systemBlue)
        let tempAttr = NSMutableAttributedString(string: "\(ov.sentimentScore)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .medium), .foregroundColor: UIColor.label])
        tempAttr.append(NSAttributedString(string: "℃", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .regular), .foregroundColor: UIColor.label]))
        let tempLbl = UILabel(); tempLbl.attributedText = tempAttr
        let tempTag = UILabel(); tempTag.text = ov.sentimentLabel; tempTag.font = .systemFont(ofSize: 12.5, weight: .medium); tempTag.textColor = tempColor
        let tempCol = UIStackView(arrangedSubviews: [tempLbl, tempTag]); tempCol.axis = .vertical; tempCol.spacing = 2

        let tempCurve = MarketIntradayTempCurveView()
        tempCurve.score = ov.sentimentScore
        tempCurve.accentColor = ov.sentimentScore >= 50 ? MarketTheme.upColor : MarketTheme.upColor
        tempCurve.translatesAutoresizingMaskIntoConstraints = false
        tempCurve.heightAnchor.constraint(equalToConstant: 56).isActive = true

        let tempRow = UIStackView(arrangedSubviews: [gauge, tempCol, tempCurve])
        tempRow.axis = .horizontal; tempRow.alignment = .center; tempRow.spacing = 10
        tempRow.isUserInteractionEnabled = false; tempRow.translatesAutoresizingMaskIntoConstraints = false
        tempCtrl.addSubview(tempRow); pin(tempRow, in: tempCtrl, inset: 2)
        tempCtrl.addAction(UIAction { [weak self] _ in self?.presentThermometerSheet() }, for: .touchUpInside)

        // 2×2 独立悬浮白卡
        let box1 = makeLiveBreadthCard(ov: ov, upPct: upPct) { [weak self] in
            self?.presentOverviewSheet(.breadth)
        }
        let box2 = makeLiveVolumeCard(ov: ov) { [weak self] in
            self?.presentOverviewSheet(.volume)
        }
        let box3 = makeLiveCapitalCard(ov: ov) { [weak self] in
            self?.presentOverviewSheet(.capital)
        }
        let box4 = makeLiveCapSizeCard { [weak self] in
            self?.presentOverviewSheet(.capSize)
        }

        let r1 = UIStackView(arrangedSubviews: [box1, box2]); r1.axis = .horizontal; r1.distribution = .fillEqually; r1.spacing = 10
        let r2 = UIStackView(arrangedSubviews: [box3, box4]); r2.axis = .horizontal; r2.distribution = .fillEqually; r2.spacing = 10

        let stack = UIStackView(arrangedSubviews: [headCtrl, tempCtrl, r1, r2])
        stack.axis = .vertical; stack.spacing = 10; stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack); pin(stack, in: container, inset: 2)
        return container
    }

    private func intradayProgress(for region: MarketRegion) -> CGFloat {
        let cal = Calendar(identifier: .gregorian)
        switch region {
        case .cnSH, .cnSZ:
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let c = cal.dateComponents(in: tz, from: Date())
            guard let wd = c.weekday, wd >= 2, wd <= 6 else { return 1.0 }
            let mins = (c.hour ?? 15) * 60 + (c.minute ?? 0)
            if mins >= 570 && mins <= 690 { return max(0.08, CGFloat(mins - 570) / 240.0) }
            if mins > 690 && mins < 780 { return 0.5 }
            if mins >= 780 && mins <= 900 { return min(1.0, 0.5 + CGFloat(mins - 780) / 240.0) }
            return 1.0
        case .hk:
            let tz = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let c = cal.dateComponents(in: tz, from: Date())
            guard let wd = c.weekday, wd >= 2, wd <= 6 else { return 1.0 }
            let mins = (c.hour ?? 16) * 60 + (c.minute ?? 0)
            if mins >= 570 && mins <= 720 { return max(0.08, CGFloat(mins - 570) / 330.0) }
            if mins > 720 && mins < 780 { return 150.0 / 330.0 }
            if mins >= 780 && mins <= 960 { return min(1.0, (150.0 + CGFloat(mins - 780)) / 330.0) }
            return 1.0
        default:
            return 1.0
        }
    }

    private func makeFloatingOverviewCard() -> UIControl {
        let ctrl = UIControl()
        ctrl.backgroundColor = MarketTheme.cardBackground
        ctrl.layer.cornerRadius = 14
        return ctrl
    }

    private func makeLiveBreadthCard(ov: MarketOverviewSnapshot, upPct: Int, action: @escaping () -> Void) -> UIView {
        let ctrl = makeFloatingOverviewCard()
        let title = UILabel(); title.text = "涨跌分布 ›"; title.font = .systemFont(ofSize: 12.5); title.textColor = .secondaryLabel
        let big = UILabel(); big.text = "\(upPct)%家上涨"; big.font = .monospacedDigitSystemFont(ofSize: 18, weight: .medium); big.adjustsFontSizeToFitWidth = true

        let upAttr = NSMutableAttributedString(string: "涨 ", attributes: [.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.secondaryLabel])
        upAttr.append(NSAttributedString(string: "\(ov.upTotal)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold), .foregroundColor: MarketTheme.upColor]))
        let upLbl = UILabel(); upLbl.attributedText = upAttr

        let downAttr = NSMutableAttributedString(string: "\(ov.downTotal) ", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold), .foregroundColor: MarketTheme.downColor])
        downAttr.append(NSAttributedString(string: "跌", attributes: [.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.secondaryLabel]))
        let downLbl = UILabel(); downLbl.attributedText = downAttr; downLbl.textAlignment = .right

        let midRow = UIStackView(arrangedSubviews: [upLbl, UIView(), downLbl])
        midRow.axis = .horizontal; midRow.alignment = .center

        let total = CGFloat(max(1, ov.upTotal + ov.downTotal + ov.flatTotal))
        let upRatio = max(0.08, min(0.88, CGFloat(ov.upTotal) / total))
        let flatRatio = max(0.03, min(0.10, CGFloat(ov.flatTotal) / total))

        let barContainer = UIView()
        barContainer.layer.cornerRadius = 4
        barContainer.clipsToBounds = true
        barContainer.backgroundColor = MarketTheme.downColor.withAlphaComponent(0.22)
        barContainer.translatesAutoresizingMaskIntoConstraints = false
        barContainer.heightAnchor.constraint(equalToConstant: 8).isActive = true

        let upBar = UIView()
        upBar.backgroundColor = MarketTheme.upColor
        upBar.layer.cornerRadius = 4
        upBar.translatesAutoresizingMaskIntoConstraints = false
        barContainer.addSubview(upBar)

        let flatBar = UIView()
        flatBar.backgroundColor = UIColor.systemGray4
        flatBar.translatesAutoresizingMaskIntoConstraints = false
        barContainer.addSubview(flatBar)

        NSLayoutConstraint.activate([
            upBar.leadingAnchor.constraint(equalTo: barContainer.leadingAnchor),
            upBar.topAnchor.constraint(equalTo: barContainer.topAnchor),
            upBar.bottomAnchor.constraint(equalTo: barContainer.bottomAnchor),
            upBar.widthAnchor.constraint(equalTo: barContainer.widthAnchor, multiplier: upRatio),

            flatBar.leadingAnchor.constraint(equalTo: upBar.trailingAnchor, constant: 2),
            flatBar.topAnchor.constraint(equalTo: barContainer.topAnchor),
            flatBar.bottomAnchor.constraint(equalTo: barContainer.bottomAnchor),
            flatBar.widthAnchor.constraint(equalTo: barContainer.widthAnchor, multiplier: flatRatio),
        ])

        let limUpAttr = NSMutableAttributedString(string: "涨停 ", attributes: [.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.secondaryLabel])
        limUpAttr.append(NSAttributedString(string: "\(ov.limitUpCount)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold), .foregroundColor: MarketTheme.upColor]))
        let limUpLbl = UILabel(); limUpLbl.attributedText = limUpAttr

        let limDownAttr = NSMutableAttributedString(string: "\(ov.limitDownCount) ", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold), .foregroundColor: MarketTheme.downColor])
        limDownAttr.append(NSAttributedString(string: "跌停", attributes: [.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.secondaryLabel]))
        let limDownLbl = UILabel(); limDownLbl.attributedText = limDownAttr; limDownLbl.textAlignment = .right

        let botRow = UIStackView(arrangedSubviews: [limUpLbl, UIView(), limDownLbl])
        botRow.axis = .horizontal; botRow.alignment = .center

        let stack = UIStackView(arrangedSubviews: [title, big, UIView(), midRow, barContainer, botRow])
        stack.axis = .vertical; stack.spacing = 6
        stack.isUserInteractionEnabled = false; stack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(stack); pin(stack, in: ctrl, inset: 12)
        ctrl.heightAnchor.constraint(greaterThanOrEqualToConstant: 126).isActive = true
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeLiveVolumeCard(ov: MarketOverviewSnapshot, action: @escaping () -> Void) -> UIView {
        let ctrl = makeFloatingOverviewCard()
        let title = UILabel(); title.text = "成交额 ›"; title.font = .systemFont(ofSize: 12.5); title.textColor = .secondaryLabel
        let big = UILabel(); big.text = "三市共\(Int(ov.totalVolumeYi))亿"; big.font = .monospacedDigitSystemFont(ofSize: 18, weight: .medium); big.adjustsFontSizeToFitWidth = true

        let isUp = ov.volumeDeltaYi >= 0
        let deltaStr = isUp ? "增量+\(Int(ov.volumeDeltaYi))亿" : "缩量\(Int(ov.volumeDeltaYi))亿"
        let yestVol = max(1, ov.totalVolumeYi - ov.volumeDeltaYi)
        let deltaPct = Int(round(ov.volumeDeltaYi / yestVol * 100))
        let pctStr = String(format: "较上日%@%d%%", deltaPct >= 0 ? "+" : "", deltaPct)

        let l1 = UILabel(); l1.text = deltaStr; l1.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium); l1.textColor = isUp ? MarketTheme.upColor : MarketTheme.downColor; l1.adjustsFontSizeToFitWidth = true
        let l2 = UILabel(); l2.text = pctStr; l2.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular); l2.textColor = .secondaryLabel
        let leftCol = UIStackView(arrangedSubviews: [l1, l2]); leftCol.axis = .vertical; leftCol.spacing = 4

        let bars = MarketVolumeCompareBarView()
        bars.isIncrease = isUp
        bars.todayRatio = CGFloat(max(0.32, min(1.0, ov.totalVolumeYi / max(1, max(ov.totalVolumeYi, yestVol)))))
        bars.yesterdayRatio = CGFloat(max(0.32, min(1.0, yestVol / max(1, max(ov.totalVolumeYi, yestVol)))))
        bars.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            bars.widthAnchor.constraint(equalToConstant: 62),
            bars.heightAnchor.constraint(equalToConstant: 44),
        ])

        let botRow = UIStackView(arrangedSubviews: [leftCol, UIView(), bars])
        botRow.axis = .horizontal; botRow.alignment = .bottom; botRow.spacing = 4

        let stack = UIStackView(arrangedSubviews: [title, big, UIView(), botRow])
        stack.axis = .vertical; stack.spacing = 6
        stack.isUserInteractionEnabled = false; stack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(stack); pin(stack, in: ctrl, inset: 12)
        ctrl.heightAnchor.constraint(greaterThanOrEqualToConstant: 126).isActive = true
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeLiveCapitalCard(ov: MarketOverviewSnapshot, action: @escaping () -> Void) -> UIView {
        let ctrl = makeFloatingOverviewCard()
        let title = UILabel(); title.text = "主力资金 ›"; title.font = .systemFont(ofSize: 12.5); title.textColor = .secondaryLabel
        let isInflow = ov.mainNetInflowYi >= 0
        let big = UILabel(); big.text = isInflow ? "净流入" : "净流出"; big.font = .systemFont(ofSize: 18, weight: .medium)

        let valLbl = UILabel()
        valLbl.text = String(format: "%@%.2f亿", isInflow ? "+" : "", ov.mainNetInflowYi)
        valLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)
        valLbl.textColor = MarketTheme.changeColor(for: ov.mainNetInflowYi)
        valLbl.adjustsFontSizeToFitWidth = true
        let subLbl = UILabel(); subLbl.text = "净流入"; subLbl.font = .systemFont(ofSize: 11); subLbl.textColor = .tertiaryLabel
        let leftCol = UIStackView(arrangedSubviews: [valLbl, subLbl]); leftCol.axis = .vertical; leftCol.spacing = 3

        let arc = MarketCapitalSemiArcView()
        let ratio = max(0.18, min(0.82, 0.5 + ov.mainNetInflowYi / 500.0))
        arc.inflowRatio = CGFloat(ratio)
        arc.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            arc.widthAnchor.constraint(equalToConstant: 76),
            arc.heightAnchor.constraint(equalToConstant: 44),
        ])

        let botRow = UIStackView(arrangedSubviews: [leftCol, UIView(), arc])
        botRow.axis = .horizontal; botRow.alignment = .bottom; botRow.spacing = 4

        let stack = UIStackView(arrangedSubviews: [title, big, UIView(), botRow])
        stack.axis = .vertical; stack.spacing = 6
        stack.isUserInteractionEnabled = false; stack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(stack); pin(stack, in: ctrl, inset: 12)
        ctrl.heightAnchor.constraint(greaterThanOrEqualToConstant: 122).isActive = true
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeLiveCapSizeCard(action: @escaping () -> Void) -> UIView {
        let ctrl = makeFloatingOverviewCard()
        let title = UILabel(); title.text = "大小盘对比 ›"; title.font = .systemFont(ofSize: 12.5); title.textColor = .secondaryLabel

        let defaults: [(String, Double)] = [
            ("大盘股", liveCapQuotes.indices.contains(0) ? liveCapQuotes[0].changePercent : -0.28),
            ("中盘股", liveCapQuotes.indices.contains(1) ? liveCapQuotes[1].changePercent : -0.30),
            ("小盘股", liveCapQuotes.indices.contains(2) ? liveCapQuotes[2].changePercent : -0.70),
        ]

        let headline: String = {
            if defaults.allSatisfy({ $0.1 < 0 }), let worst = defaults.min(by: { $0.1 < $1.1 }) {
                return "\(worst.0)领跌"
            }
            if defaults.allSatisfy({ $0.1 > 0 }), let best = defaults.max(by: { $0.1 < $1.1 }) {
                return "\(best.0)领涨"
            }
            return "大小盘分化"
        }()
        let big = UILabel(); big.text = headline; big.font = .systemFont(ofSize: 18, weight: .medium); big.adjustsFontSizeToFitWidth = true

        let maxAbs = max(0.3, defaults.map { abs($0.1) }.max() ?? 1.0)
        let colsRow = UIStackView()
        colsRow.axis = .horizontal; colsRow.distribution = .fillEqually; colsRow.alignment = .bottom; colsRow.spacing = 6

        for (name, pct) in defaults {
            let pLbl = UILabel()
            pLbl.text = MarketTheme.formatPercent(pct)
            pLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
            pLbl.textColor = MarketTheme.changeColor(for: pct)
            pLbl.textAlignment = .center
            pLbl.adjustsFontSizeToFitWidth = true

            let barH = max(8, CGFloat(abs(pct) / maxAbs) * 22)
            let bar = UIView()
            bar.backgroundColor = (pct >= 0 ? MarketTheme.upColor : MarketTheme.downColor).withAlphaComponent(0.24)
            bar.layer.cornerRadius = 3
            bar.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                bar.widthAnchor.constraint(equalToConstant: 26),
                bar.heightAnchor.constraint(equalToConstant: barH),
            ])

            let nLbl = UILabel()
            nLbl.text = name
            nLbl.font = .systemFont(ofSize: 10.5)
            nLbl.textColor = .secondaryLabel
            nLbl.textAlignment = .center

            let col = UIStackView(arrangedSubviews: [pLbl, bar, nLbl])
            col.axis = .vertical; col.alignment = .center; col.spacing = 4
            colsRow.addArrangedSubview(col)
        }

        let stack = UIStackView(arrangedSubviews: [title, big, UIView(), colsRow])
        stack.axis = .vertical; stack.spacing = 6
        stack.isUserInteractionEnabled = false; stack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(stack); pin(stack, in: ctrl, inset: 12)
        ctrl.heightAnchor.constraint(greaterThanOrEqualToConstant: 122).isActive = true
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    /// 盘前集合竞价状态下的沪深京「市场总览」占位卡片
    private func buildCNCallAuctionOverviewCard() -> UIView {
        let container = UIView()
        container.backgroundColor = .clear

        // 标题行：市场总览 ›
        let headCtrl = UIControl()
        let t = UILabel(); t.text = "市场总览"; t.font = .systemFont(ofSize: 16, weight: .bold)
        let arrow = UILabel(); arrow.text = "›"; arrow.font = .systemFont(ofSize: 17, weight: .medium); arrow.textColor = .secondaryLabel
        let hRow = UIStackView(arrangedSubviews: [t, arrow, UIView()])
        hRow.axis = .horizontal; hRow.alignment = .center; hRow.spacing = 6
        hRow.isUserInteractionEnabled = false; hRow.translatesAutoresizingMaskIntoConstraints = false
        headCtrl.addSubview(hRow); pin(hRow, in: headCtrl, inset: 0)
        headCtrl.addAction(UIAction { [weak self] _ in self?.presentOverviewSheet(.breadth) }, for: .touchUpInside)

        // 温度计空态 + 时间轴（09:30 / 11:30/13:00 / 15:00）
        let tempCtrl = UIControl()
        let gauge = MarketThermometerGaugeView()
        gauge.score = nil
        gauge.translatesAutoresizingMaskIntoConstraints = false
        gauge.widthAnchor.constraint(equalToConstant: 32).isActive = true
        gauge.heightAnchor.constraint(equalToConstant: 62).isActive = true

        let tempLbl = UILabel(); tempLbl.text = "-℃"; tempLbl.font = .monospacedDigitSystemFont(ofSize: 24, weight: .bold)
        let tempTag = UILabel(); tempTag.text = "-"; tempTag.font = .systemFont(ofSize: 12, weight: .bold); tempTag.textColor = MarketTheme.upColor.withAlphaComponent(0.75)
        let tempValCol = UIStackView(arrangedSubviews: [tempLbl, tempTag]); tempValCol.axis = .vertical; tempValCol.spacing = 4

        let timeLabels = ["09:30", "11:30/13:00", "15:00"].map { text -> UILabel in
            let l = UILabel()
            l.text = text
            l.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            l.textColor = .tertiaryLabel
            return l
        }
        timeLabels[0].textAlignment = .left
        timeLabels[1].textAlignment = .center
        timeLabels[2].textAlignment = .right
        let axisRow = UIStackView(arrangedSubviews: timeLabels)
        axisRow.axis = .horizontal; axisRow.distribution = .equalSpacing; axisRow.alignment = .bottom

        let axisWrap = UIStackView(arrangedSubviews: [UIView(), axisRow])
        axisWrap.axis = .vertical
        axisWrap.translatesAutoresizingMaskIntoConstraints = false
        axisWrap.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let tempRow = UIStackView(arrangedSubviews: [gauge, tempValCol, axisWrap])
        tempRow.axis = .horizontal; tempRow.alignment = .bottom; tempRow.spacing = 10
        tempRow.isUserInteractionEnabled = false; tempRow.translatesAutoresizingMaskIntoConstraints = false
        tempCtrl.addSubview(tempRow); pin(tempRow, in: tempCtrl, inset: 2)
        tempCtrl.addAction(UIAction { [weak self] _ in self?.presentThermometerSheet() }, for: .touchUpInside)

        // 子卡 1：涨跌分布（-- + 红绿占位条 + 涨/跌/涨停/跌停 -）
        let box1 = makeCallAuctionBreadthBox { [weak self] in
            self?.presentOverviewSheet(.breadth)
        }

        // 子卡 2：成交额（-- + 双柱占位方块）
        let box2 = makeCallAuctionVolumeBox { [weak self] in
            self?.presentOverviewSheet(.volume)
        }

        // 子卡 3：主力资金（--）
        let box3 = makeOverviewSubBox(title: "主力资金 ›", big: "--", detail: " ", accent: .secondaryLabel) { [weak self] in
            self?.presentOverviewSheet(.capital)
        }

        // 子卡 4：大小盘对比（--）
        let box4 = makeOverviewSubBox(title: "大小盘对比 ›", big: "--", detail: " ", accent: .secondaryLabel) { [weak self] in
            self?.presentOverviewSheet(.capSize)
        }

        let r1 = UIStackView(arrangedSubviews: [box1, box2]); r1.axis = .horizontal; r1.distribution = .fillEqually; r1.spacing = 10
        let r2 = UIStackView(arrangedSubviews: [box3, box4]); r2.axis = .horizontal; r2.distribution = .fillEqually; r2.spacing = 10

        let stack = UIStackView(arrangedSubviews: [headCtrl, tempCtrl, r1, r2])
        stack.axis = .vertical; stack.spacing = 10; stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack); pin(stack, in: container, inset: 2)
        return container
    }

    private func makeCallAuctionBreadthBox(action: @escaping () -> Void) -> UIView {
        let ctrl = makeFloatingOverviewCard()

        let title = UILabel(); title.text = "涨跌分布 ›"; title.font = .systemFont(ofSize: 11.5); title.textColor = .secondaryLabel
        let big = UILabel(); big.text = "--"; big.font = .monospacedDigitSystemFont(ofSize: 16, weight: .heavy)

        let upAttr = NSMutableAttributedString(string: "涨 ", attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.secondaryLabel])
        upAttr.append(NSAttributedString(string: "-", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: MarketTheme.upColor]))
        let upLbl = UILabel(); upLbl.attributedText = upAttr

        let downAttr = NSMutableAttributedString(string: "- ", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: MarketTheme.downColor])
        downAttr.append(NSAttributedString(string: "跌", attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.secondaryLabel]))
        let downLbl = UILabel(); downLbl.attributedText = downAttr; downLbl.textAlignment = .right

        let midRow = UIStackView(arrangedSubviews: [upLbl, UIView(), downLbl])
        midRow.axis = .horizontal; midRow.alignment = .center

        let barContainer = UIView()
        barContainer.layer.cornerRadius = 3.5
        barContainer.clipsToBounds = true
        barContainer.backgroundColor = MarketTheme.downColor.withAlphaComponent(0.22)
        barContainer.translatesAutoresizingMaskIntoConstraints = false
        barContainer.heightAnchor.constraint(equalToConstant: 7).isActive = true

        let leftBar = UIView()
        leftBar.backgroundColor = MarketTheme.upColor
        leftBar.layer.cornerRadius = 3.5
        leftBar.translatesAutoresizingMaskIntoConstraints = false
        barContainer.addSubview(leftBar)
        NSLayoutConstraint.activate([
            leftBar.leadingAnchor.constraint(equalTo: barContainer.leadingAnchor),
            leftBar.topAnchor.constraint(equalTo: barContainer.topAnchor),
            leftBar.bottomAnchor.constraint(equalTo: barContainer.bottomAnchor),
            leftBar.widthAnchor.constraint(equalTo: barContainer.widthAnchor, multiplier: 0.5),
        ])

        let limUpAttr = NSMutableAttributedString(string: "涨停 ", attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.secondaryLabel])
        limUpAttr.append(NSAttributedString(string: "-", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: MarketTheme.upColor]))
        let limUpLbl = UILabel(); limUpLbl.attributedText = limUpAttr

        let limDownAttr = NSMutableAttributedString(string: "- ", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: MarketTheme.downColor])
        limDownAttr.append(NSAttributedString(string: "跌停", attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.secondaryLabel]))
        let limDownLbl = UILabel(); limDownLbl.attributedText = limDownAttr; limDownLbl.textAlignment = .right

        let botRow = UIStackView(arrangedSubviews: [limUpLbl, UIView(), limDownLbl])
        botRow.axis = .horizontal; botRow.alignment = .center

        let stack = UIStackView(arrangedSubviews: [title, big, midRow, barContainer, botRow])
        stack.axis = .vertical; stack.spacing = 6
        stack.isUserInteractionEnabled = false; stack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(stack); pin(stack, in: ctrl, inset: 10)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeCallAuctionVolumeBox(action: @escaping () -> Void) -> UIView {
        let ctrl = makeFloatingOverviewCard()

        let title = UILabel(); title.text = "成交额 ›"; title.font = .systemFont(ofSize: 11.5); title.textColor = .secondaryLabel
        let big = UILabel(); big.text = "--"; big.font = .monospacedDigitSystemFont(ofSize: 16, weight: .heavy)

        let dashTop = UILabel(); dashTop.text = "-"; dashTop.font = .systemFont(ofSize: 11); dashTop.textColor = .secondaryLabel
        let dashBot = UILabel(); dashBot.text = "--"; dashBot.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold); dashBot.textColor = .label
        let leftCol = UIStackView(arrangedSubviews: [dashTop, dashBot])
        leftCol.axis = .vertical; leftCol.spacing = 2

        let makePlaceholderBlock: () -> UIView = {
            let v = UIView()
            v.backgroundColor = UIColor.tertiaryLabel.withAlphaComponent(0.24)
            v.layer.cornerRadius = 4
            v.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                v.widthAnchor.constraint(equalToConstant: 24),
                v.heightAnchor.constraint(equalToConstant: 24),
            ])
            return v
        }
        let blocksRow = UIStackView(arrangedSubviews: [makePlaceholderBlock(), makePlaceholderBlock()])
        blocksRow.axis = .horizontal; blocksRow.spacing = 8; blocksRow.alignment = .bottom

        let botRow = UIStackView(arrangedSubviews: [leftCol, UIView(), blocksRow])
        botRow.axis = .horizontal; botRow.alignment = .bottom

        let stack = UIStackView(arrangedSubviews: [title, big, UIView(), botRow])
        stack.axis = .vertical; stack.spacing = 6
        stack.isUserInteractionEnabled = false; stack.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(stack); pin(stack, in: ctrl, inset: 10)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeOverviewSubBox(title: String, big: String, detail: String, accent: UIColor, action: @escaping () -> Void) -> UIView {
        let ctrl = makeFloatingOverviewCard()
        let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 12); t.textColor = .secondaryLabel
        let b = UILabel(); b.text = big; b.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold); b.adjustsFontSizeToFitWidth = true
        let d = UILabel(); d.text = detail; d.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold); d.textColor = accent; d.numberOfLines = 2
        let s = UIStackView(arrangedSubviews: [t, b, d]); s.axis = .vertical; s.spacing = 4; s.isUserInteractionEnabled = false; s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s); pin(s, in: ctrl, inset: 12)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    /// 2. 板块表现（涨跌幅 3×2 色块 ↔ 主力净流入 6 根柱图）
    private func buildCNSectorPerformanceCard() -> UIView {
        let card = makeCard()
        let head = makeCardHeader("板块表现", trailing: "更多 ›") { [weak self] in
            self?.pushVC(MarketCapitalFlowViewController())
        }

        let pills = makePillBar(["涨跌幅", "主力净流入"], selectedIndex: sectorByFlow ? 1 : 0) { [weak self] idx in
            guard let self else { return }
            self.sectorByFlow = idx == 1
            self.renderRegionBody()
            self.fetchRegionRankings()
        }

        let body: UIView
        if !sectorByFlow {
            let mosaicWrap = UIView()
            mosaicWrap.layer.cornerRadius = 12
            mosaicWrap.clipsToBounds = true
            mosaicWrap.backgroundColor = MarketTheme.cardBackground

            let grid = UIStackView(); grid.axis = .vertical; grid.spacing = 2
            grid.translatesAutoresizingMaskIntoConstraints = false
            mosaicWrap.addSubview(grid)
            pin(grid, in: mosaicWrap, inset: 0)

            let list = Array(liveSectorsByChange.prefix(6))
            for start in stride(from: 0, to: list.count, by: 3) {
                let row = UIStackView(); row.axis = .horizontal; row.distribution = .fillEqually; row.spacing = 2
                for sec in list[start ..< min(start + 3, list.count)] {
                    let tile = UIControl()
                    tile.backgroundColor = MarketTheme.changeSoftBackground(for: sec.changePercent)
                    let n = UILabel(); n.text = sec.name; n.font = .systemFont(ofSize: 13, weight: .regular); n.lineBreakMode = .byTruncatingTail
                    let p = UILabel(); p.text = MarketTheme.formatPercent(sec.changePercent); p.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold); p.textColor = MarketTheme.changeColor(for: sec.changePercent)
                    let s = UIStackView(arrangedSubviews: [n, p]); s.axis = .vertical; s.spacing = 4; s.isUserInteractionEnabled = false; s.translatesAutoresizingMaskIntoConstraints = false
                    tile.addSubview(s); pin(s, in: tile, inset: 11)
                    tile.addAction(UIAction { [weak self] _ in self?.pushVC(MarketSectorDetailViewController(sector: sec)) }, for: .touchUpInside)
                    row.addArrangedSubview(tile)
                }
                grid.addArrangedSubview(row)
            }
            body = mosaicWrap
        } else {
            let barsRow = UIStackView(); barsRow.axis = .horizontal; barsRow.distribution = .fillEqually; barsRow.alignment = .bottom; barsRow.spacing = 6
            barsRow.heightAnchor.constraint(equalToConstant: 126).isActive = true
            let list = Array(liveSectorsByFlow.prefix(6))
            let maxAbs = max(1, list.map { abs($0.mainNetInflowYi) }.max() ?? 1)
            for sec in list {
                let colCtrl = UIControl()
                let isUp = sec.mainNetInflowYi >= 0
                let v = UILabel(); v.text = String(format: "%@%.1f亿", isUp ? "+" : "", sec.mainNetInflowYi); v.font = .monospacedDigitSystemFont(ofSize: 10, weight: .bold); v.textColor = isUp ? MarketTheme.upColor : MarketTheme.downColor; v.textAlignment = .center; v.adjustsFontSizeToFitWidth = true
                let bar = UIView(); bar.backgroundColor = isUp ? MarketTheme.upColor : MarketTheme.downSoftBackground; bar.layer.cornerRadius = 5; bar.translatesAutoresizingMaskIntoConstraints = false
                bar.widthAnchor.constraint(equalToConstant: 32).isActive = true
                bar.heightAnchor.constraint(equalToConstant: max(14, CGFloat(abs(sec.mainNetInflowYi) / maxAbs) * 76)).isActive = true
                let n = UILabel(); n.text = String(sec.name.prefix(4)); n.font = .systemFont(ofSize: 10.5); n.textColor = .secondaryLabel; n.textAlignment = .center
                let col = UIStackView(arrangedSubviews: [v, bar, n]); col.axis = .vertical; col.alignment = .center; col.spacing = 5; col.isUserInteractionEnabled = false; col.translatesAutoresizingMaskIntoConstraints = false
                colCtrl.addSubview(col); pin(col, in: colCtrl, inset: 0)
                colCtrl.addAction(UIAction { [weak self] _ in
                    self?.pushVC(MarketSectorCapitalViewController(tile: MarketHeatTile(name: sec.name, netYi: sec.mainNetInflowYi, changePct: sec.changePercent)))
                }, for: .touchUpInside)
                barsRow.addArrangedSubview(colCtrl)
            }
            body = barsRow
        }

        let s = UIStackView(arrangedSubviews: [head, pills, body])
        s.axis = .vertical; s.spacing = 10; s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s); pin(s, in: card, inset: 12)
        return card
    }

    /// 3. 板块异动（可展开分时异动标注图）
    private func buildCNSectorMovementCard() -> UIView {
        let card = makeCard()
        let head = makeCardHeader(
            "板块异动",
            trailing: sectorMoveExpanded ? "收起" : "展开",
            trailingSystemImage: sectorMoveExpanded ? "chevron.up" : "chevron.down"
        ) { [weak self] in
            guard let self else { return }
            self.sectorMoveExpanded.toggle()
            self.renderRegionBody()
        }

        let stack = UIStackView(arrangedSubviews: [head])
        stack.axis = .vertical; stack.spacing = 8; stack.translatesAutoresizingMaskIntoConstraints = false

        if sectorMoveExpanded {
            let isCallAuction = MarketRegion.cnSH.isPreMarketCallAuction()
            let spark = MarketMiniSparklineView()
            spark.isUp = true
            spark.isDashedPlaceholder = isCallAuction
            spark.values = isCallAuction ? [] : (sparklinesById["sh000001"] ?? [3610, 3622, 3618, 3628, 3625, 3635, 3642, 3638])
            spark.translatesAutoresizingMaskIntoConstraints = false
            spark.heightAnchor.constraint(equalToConstant: 72).isActive = true
            stack.addArrangedSubview(spark)

            let chipsRow = UIStackView(); chipsRow.axis = .horizontal; chipsRow.distribution = .fillEqually; chipsRow.spacing = 6
            for sec in liveSectorsByChange.prefix(3) {
                let chip = UIButton(type: .system)
                chip.setTitle("\(sec.name) \(MarketTheme.formatPercent(sec.changePercent))", for: .normal)
                chip.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
                chip.titleLabel?.adjustsFontSizeToFitWidth = true
                chip.setTitleColor(MarketTheme.changeColor(for: sec.changePercent), for: .normal)
                chip.layer.borderWidth = 1
                chip.layer.borderColor = MarketTheme.changeColor(for: sec.changePercent).withAlphaComponent(0.5).cgColor
                chip.layer.cornerRadius = 6
                chip.applyContentInsets(UIEdgeInsets(top: 4, left: 4, bottom: 4, right: 4))
                chip.addAction(UIAction { [weak self] _ in self?.pushVC(MarketSectorDetailViewController(sector: sec)) }, for: .touchUpInside)
                chipsRow.addArrangedSubview(chip)
            }
            stack.addArrangedSubview(chipsRow)
        }

        if let lead = liveSectorsByChange.first {
            let rowCtrl = UIControl()
            let txt = UILabel()
            txt.text = "• 盘中异动  \(lead.name)板块走势活跃"
            txt.font = .systemFont(ofSize: 12.5)
            let tag = UILabel()
            tag.text = " \(lead.name) \(MarketTheme.formatPercent(lead.changePercent)) "
            tag.font = .monospacedDigitSystemFont(ofSize: 11, weight: .bold)
            tag.textColor = MarketTheme.changeColor(for: lead.changePercent)
            tag.backgroundColor = MarketTheme.softFill
            tag.layer.cornerRadius = 6; tag.clipsToBounds = true
            let r = UIStackView(arrangedSubviews: [txt, UIView(), tag]); r.axis = .horizontal; r.alignment = .center; r.isUserInteractionEnabled = false; r.translatesAutoresizingMaskIntoConstraints = false
            rowCtrl.addSubview(r); pin(r, in: rowCtrl, inset: 2)
            rowCtrl.addAction(UIAction { [weak self] _ in self?.pushVC(MarketSectorDetailViewController(sector: lead)) }, for: .touchUpInside)
            stack.addArrangedSubview(rowCtrl)
        }

        card.addSubview(stack); pin(stack, in: card, inset: 12)
        return card
    }

    /// 4. 沪深京股票排行（5榜 + 仅展示沪深主板可勾选 + 每行可点）
    private func buildCNStockRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel(); title.text = "股票排行"; title.font = .systemFont(ofSize: 15.5, weight: .bold)
        let pills = makePillBar(["涨幅榜", "跌幅榜", "人气榜", "涨速榜", "换手率"], selectedIndex: cnRankTab) { [weak self] idx in
            guard let self else { return }
            self.cnRankTab = idx
            self.fetchRegionRankings()
        }
        let filterBtn = UIButton(type: .system)
        filterBtn.setTitle(cnMainBoardOnly ? "● 仅展示沪深主板股票" : "○ 仅展示沪深主板股票", for: .normal)
        filterBtn.titleLabel?.font = .systemFont(ofSize: 12)
        filterBtn.setTitleColor(cnMainBoardOnly ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        filterBtn.contentHorizontalAlignment = .leading
        filterBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.cnMainBoardOnly.toggle()
            self.fetchRegionRankings()
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, pills, filterBtn, makeRankHeader(["名称", "涨跌幅", "最新价"])])
        stack.axis = .vertical; stack.spacing = 8; stack.translatesAutoresizingMaskIntoConstraints = false

        for q in liveCNStocks.prefix(6) {
            stack.addArrangedSubview(makeSimpleRankRow(name: q.name, sub: q.code, col2: MarketTheme.formatPercent(q.changePercent), col3: q.formattedPrice, color: MarketTheme.changeColor(for: q.changePercent)) { [weak self] in
                self?.openStockDetail(q)
            })
        }

        let moreBtn = UIButton(type: .system)
        moreBtn.setTitle("查看更多排行 ›", for: .normal)
        moreBtn.titleLabel?.font = .systemFont(ofSize: 12.5)
        moreBtn.setTitleColor(.secondaryLabel, for: .normal)
        moreBtn.addAction(UIAction { [weak self] _ in self?.pushVC(MarketLimitRankViewController(initialIsUp: true)) }, for: .touchUpInside)
        stack.addArrangedSubview(moreBtn)

        card.addSubview(stack); pin(stack, in: card, inset: 12)
        return card
    }

    /// 5. ETF 排行（5榜 + 相同指数过滤 + 每行可点）
    private func buildCNETFRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel(); title.text = "ETF排行"; title.font = .systemFont(ofSize: 15.5, weight: .bold)
        let pills = makePillBar(["涨幅榜", "跌幅榜", "人气榜", "涨速榜", "溢价率"], selectedIndex: etfRankTab) { [weak self] idx in
            guard let self else { return }
            self.etfRankTab = idx
            self.fetchRegionRankings()
        }
        let filterBtn = UIButton(type: .system)
        filterBtn.setTitle(etfDedupIndex ? "● 相同指数过滤" : "○ 相同指数过滤", for: .normal)
        filterBtn.titleLabel?.font = .systemFont(ofSize: 12)
        filterBtn.setTitleColor(etfDedupIndex ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        filterBtn.contentHorizontalAlignment = .leading
        filterBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.etfDedupIndex.toggle()
            self.fetchRegionRankings()
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, pills, filterBtn, makeRankHeader(["名称", "涨跌幅", "最新价"])])
        stack.axis = .vertical; stack.spacing = 8; stack.translatesAutoresizingMaskIntoConstraints = false
        for q in liveCNETFs.prefix(6) {
            stack.addArrangedSubview(makeSimpleRankRow(name: q.name, sub: q.code, col2: MarketTheme.formatPercent(q.changePercent), col3: String(format: "%.3f", q.price), color: MarketTheme.changeColor(for: q.changePercent)) { [weak self] in
                self?.openStockDetail(q)
            })
        }
        card.addSubview(stack); pin(stack, in: card, inset: 12)
        return card
    }

    /// 6. 港股排行
    private func buildHKRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel(); title.text = "港股股票排行"; title.font = .systemFont(ofSize: 15.5, weight: .bold)
        let pills = makePillBar(["涨幅榜", "跌幅榜", "AH股", "港股通"], selectedIndex: hkRankTab) { [weak self] idx in
            guard let self else { return }
            self.hkRankTab = idx
            self.fetchRegionRankings()
        }
        let stack = UIStackView(arrangedSubviews: [title, pills, makeRankHeader(["名称", "最新价", "涨跌幅", "相关ETF"])])
        stack.axis = .vertical; stack.spacing = 8; stack.translatesAutoresizingMaskIntoConstraints = false
        for item in liveHKStocks {
            let q = item.quote
            stack.addArrangedSubview(make4ColRankRow(name: q.name, badge: "HK", badgeColor: .systemOrange, code: q.code, c2: q.formattedPrice, c3: MarketTheme.formatPercent(q.changePercent), c4: item.etfText, color: MarketTheme.changeColor(for: q.changePercent)) { [weak self] in
                self?.openStockDetail(q)
            })
        }
        card.addSubview(stack); pin(stack, in: card, inset: 12)
        return card
    }

    /// 7. 美股排行
    private func buildUSRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel(); title.text = "美股股票排行"; title.font = .systemFont(ofSize: 15.5, weight: .bold)
        let pills = makePillBar(["热门成交榜", "市值榜", "中概股"], selectedIndex: usRankTab) { [weak self] idx in
            guard let self else { return }
            self.usRankTab = idx
            self.fetchRegionRankings()
        }
        let stack = UIStackView(arrangedSubviews: [title, pills, makeRankHeader(["名称", "成交额", "涨跌幅", "相关ETF"])])
        stack.axis = .vertical; stack.spacing = 8; stack.translatesAutoresizingMaskIntoConstraints = false
        for item in liveUSStocks {
            let q = item.quote
            stack.addArrangedSubview(make4ColRankRow(name: q.name, badge: "US", badgeColor: .systemRed, code: q.code, c2: item.volumeText, c3: MarketTheme.formatPercent(q.changePercent), c4: item.etfText, color: MarketTheme.changeColor(for: q.changePercent)) { [weak self] in
                self?.openStockDetail(q)
            })
        }
        card.addSubview(stack); pin(stack, in: card, inset: 12)
        return card
    }

    // MARK: - 商品子页（对齐截图：3张干净白卡 + 商品板块 3×2 + 黄金·期货·外汇列表）

    private func renderCommodityBody() {
        commodityBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        // 顶部 3 张宏观核心白卡
        let top3 = UIStackView(); top3.axis = .horizontal; top3.distribution = .fillEqually; top3.spacing = 8
        for q in [commodityQuotes[0], commodityQuotes[2], commodityQuotes[3]] {
            let c = UIControl(); c.backgroundColor = MarketTheme.cardBackground; c.layer.cornerRadius = 14
            let n = UILabel(); n.text = q.shortName; n.font = .systemFont(ofSize: 11.5); n.textColor = .secondaryLabel
            let p = UILabel(); p.text = q.formattedPrice; p.font = .monospacedDigitSystemFont(ofSize: 16, weight: .heavy); p.textColor = MarketTheme.changeColor(for: q.changePercent)
            let pct = UILabel(); pct.text = MarketTheme.formatPercent(q.changePercent); pct.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold); pct.textColor = MarketTheme.changeColor(for: q.changePercent)
            let s = UIStackView(arrangedSubviews: [n, p, pct]); s.axis = .vertical; s.spacing = 3; s.isUserInteractionEnabled = false; s.translatesAutoresizingMaskIntoConstraints = false
            c.addSubview(s); pin(s, in: c, inset: 10)
            c.addAction(UIAction { [weak self] _ in self?.openStockDetail(q) }, for: .touchUpInside)
            top3.addArrangedSubview(c)
        }
        commodityBodyStack.addArrangedSubview(top3)

        let secHead = makeSectionTitleRow("商品与外汇板块", "全球实时")
        commodityBodyStack.addArrangedSubview(secHead)

        let commSecs = MarketService.shared.sectors(for: .commodity)
        let grid = UIStackView(); grid.axis = .vertical; grid.spacing = 8
        for start in stride(from: 0, to: commSecs.count, by: 3) {
            let row = UIStackView(); row.axis = .horizontal; row.distribution = .fillEqually; row.spacing = 8
            for sec in commSecs[start ..< min(start + 3, commSecs.count)] {
                let tile = UIControl()
                tile.backgroundColor = MarketTheme.changeSoftBackground(for: sec.changePercent)
                tile.layer.cornerRadius = 12
                let n = UILabel(); n.text = sec.name; n.font = .systemFont(ofSize: 12.5, weight: .bold); n.textAlignment = .center
                let p = UILabel(); p.text = MarketTheme.formatPercent(sec.changePercent); p.font = .monospacedDigitSystemFont(ofSize: 14, weight: .heavy); p.textColor = MarketTheme.changeColor(for: sec.changePercent); p.textAlignment = .center
                let lead = UILabel(); lead.text = sec.leadStockName; lead.font = .systemFont(ofSize: 10.5); lead.textColor = .secondaryLabel; lead.textAlignment = .center
                let s = UIStackView(arrangedSubviews: [n, p, lead]); s.axis = .vertical; s.spacing = 3; s.isUserInteractionEnabled = false; s.translatesAutoresizingMaskIntoConstraints = false
                tile.addSubview(s); pin(s, in: tile, inset: 10)
                tile.addAction(UIAction { [weak self] _ in self?.pushVC(MarketSectorDetailViewController(sector: sec)) }, for: .touchUpInside)
                row.addArrangedSubview(tile)
            }
            grid.addArrangedSubview(row)
        }
        commodityBodyStack.addArrangedSubview(grid)

        commodityBodyStack.addArrangedSubview(makeSectionTitleRow("黄金 · 期货 · 外汇", "最新价 / 涨跌"))

        let listCard = makeCard(); listCard.clipsToBounds = true
        let listStack = UIStackView(); listStack.axis = .vertical; listStack.translatesAutoresizingMaskIntoConstraints = false
        for (i, q) in commodityQuotes.enumerated() {
            let r = MarketQuoteRowView(quote: q, subtitleOverride: "\(q.code) · \(q.statusText)", showDivider: i < commodityQuotes.count - 1)
            r.onTap = { [weak self] in self?.openStockDetail(q) }
            listStack.addArrangedSubview(r)
        }
        listCard.addSubview(listStack); pin(listStack, in: listCard, inset: 0)
        commodityBodyStack.addArrangedSubview(listCard)
    }

    // MARK: - 通用 UI 构造与跳转

    private func makePillBar(_ titles: [String], selectedIndex: Int, onSelect: @escaping (Int) -> Void) -> UIView {
        let scroll = UIScrollView(); scroll.showsHorizontalScrollIndicator = false
        scroll.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let stack = UIStackView(); stack.axis = .horizontal; stack.spacing = 7; stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
        ])
        let isDark = traitCollection.userInterfaceStyle == .dark
        let activeBg: UIColor = isDark ? MarketTheme.primaryColor : .label
        let activeFg: UIColor = isDark ? .white : .systemBackground
        for (i, t) in titles.enumerated() {
            let on = i == selectedIndex
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            b.backgroundColor = on ? activeBg : MarketTheme.softFill
            b.applyForegroundColor(on ? activeFg : .secondaryLabel)
            b.layer.cornerRadius = 14
            b.applyContentInsets(UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12))
            b.addAction(UIAction { _ in onSelect(i) }, for: .touchUpInside)
            stack.addArrangedSubview(b)
        }
        return scroll
    }

    private func makeRankHeader(_ cols: [String]) -> UIView {
        let row = UIStackView(); row.axis = .horizontal; row.spacing = 6
        for (i, c) in cols.enumerated() {
            let l = UILabel(); l.text = c; l.font = .systemFont(ofSize: 11); l.textColor = .secondaryLabel
            l.textAlignment = i == 0 ? .left : .right
            row.addArrangedSubview(l)
        }
        if cols.count == 3 {
            row.arrangedSubviews[0].widthAnchor.constraint(equalTo: row.arrangedSubviews[1].widthAnchor, multiplier: 1.5).isActive = true
            row.arrangedSubviews[1].widthAnchor.constraint(equalTo: row.arrangedSubviews[2].widthAnchor, multiplier: 1.1).isActive = true
        } else if cols.count == 4 {
            row.arrangedSubviews[0].widthAnchor.constraint(equalTo: row.arrangedSubviews[1].widthAnchor, multiplier: 1.5).isActive = true
            row.arrangedSubviews[1].widthAnchor.constraint(equalTo: row.arrangedSubviews[2].widthAnchor).isActive = true
            row.arrangedSubviews[2].widthAnchor.constraint(equalTo: row.arrangedSubviews[3].widthAnchor).isActive = true
        }
        return row
    }

    private func makeSimpleRankRow(name: String, sub: String, col2: String, col3: String, color: UIColor, tap: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let n = UILabel(); n.text = name; n.font = .systemFont(ofSize: 14, weight: .semibold); n.lineBreakMode = .byTruncatingTail
        let s = UILabel(); s.text = sub; s.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular); s.textColor = .secondaryLabel
        let left = UIStackView(arrangedSubviews: [n, s]); left.axis = .vertical; left.spacing = 2
        let l2 = UILabel(); l2.text = col2; l2.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold); l2.textColor = color; l2.textAlignment = .right
        let l3 = UILabel(); l3.text = col3; l3.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold); l3.textColor = color; l3.textAlignment = .right
        let row = UIStackView(arrangedSubviews: [left, l2, l3]); row.axis = .horizontal; row.alignment = .center; row.spacing = 6; row.isUserInteractionEnabled = false; row.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(row); pin(row, in: ctrl, inset: 4)
        left.widthAnchor.constraint(equalTo: l2.widthAnchor, multiplier: 1.5).isActive = true
        l2.widthAnchor.constraint(equalTo: l3.widthAnchor, multiplier: 1.1).isActive = true
        ctrl.addAction(UIAction { _ in tap() }, for: .touchUpInside)
        return ctrl
    }

    private func make4ColRankRow(name: String, badge: String, badgeColor: UIColor, code: String, c2: String, c3: String, c4: String, color: UIColor, tap: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let n = UILabel(); n.text = name; n.font = .systemFont(ofSize: 13.5, weight: .semibold); n.lineBreakMode = .byTruncatingTail
        let b = UILabel(); b.text = " \(badge) "; b.font = .systemFont(ofSize: 9.5, weight: .bold); b.textColor = badgeColor; b.backgroundColor = badgeColor.withAlphaComponent(0.15); b.layer.cornerRadius = 4; b.clipsToBounds = true
        let c = UILabel(); c.text = code; c.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular); c.textColor = .secondaryLabel
        let subRow = UIStackView(arrangedSubviews: [b, c, UIView()]); subRow.axis = .horizontal; subRow.spacing = 4; subRow.alignment = .center
        let left = UIStackView(arrangedSubviews: [n, subRow]); left.axis = .vertical; left.spacing = 2
        let l2 = UILabel(); l2.text = c2; l2.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold); l2.textColor = color; l2.textAlignment = .right; l2.adjustsFontSizeToFitWidth = true
        let l3 = UILabel(); l3.text = c3; l3.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold); l3.textColor = color; l3.textAlignment = .right; l3.adjustsFontSizeToFitWidth = true
        let l4 = UILabel(); l4.text = c4; l4.font = .systemFont(ofSize: 11); l4.textColor = .secondaryLabel; l4.textAlignment = .right; l4.adjustsFontSizeToFitWidth = true
        let row = UIStackView(arrangedSubviews: [left, l2, l3, l4]); row.axis = .horizontal; row.alignment = .center; row.spacing = 4; row.isUserInteractionEnabled = false; row.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(row); pin(row, in: ctrl, inset: 4)
        left.widthAnchor.constraint(equalTo: l2.widthAnchor, multiplier: 1.5).isActive = true
        l2.widthAnchor.constraint(equalTo: l3.widthAnchor).isActive = true
        l3.widthAnchor.constraint(equalTo: l4.widthAnchor).isActive = true
        ctrl.addAction(UIAction { _ in tap() }, for: .touchUpInside)
        return ctrl
    }

    private func makeCardHeader(_ title: String, trailing: String, trailingSystemImage: String? = nil, action: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let l = UILabel(); l.text = title; l.font = .systemFont(ofSize: 15.5, weight: .bold)
        let r = UILabel(); r.text = trailing; r.font = .systemFont(ofSize: 12); r.textColor = .secondaryLabel
        var arranged: [UIView] = [l, UIView(), r]
        if let iconName = trailingSystemImage {
            let iv = UIImageView(image: UIImage(
                systemName: iconName,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)
            ))
            iv.tintColor = .secondaryLabel
            iv.contentMode = .scaleAspectFit
            arranged.append(iv)
        }
        let s = UIStackView(arrangedSubviews: arranged)
        s.axis = .horizontal; s.alignment = .center; s.spacing = 3
        s.isUserInteractionEnabled = false; s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s); pin(s, in: ctrl, inset: 0)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeSectionTitleRow(_ left: String, _ right: String) -> UIView {
        let l = UILabel(); l.text = left; l.font = .systemFont(ofSize: 15, weight: .bold)
        let r = UILabel(); r.text = right; r.font = .systemFont(ofSize: 11.5); r.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [l, UIView(), r]); s.axis = .horizontal; s.alignment = .center
        return s
    }

    private func makeCard() -> UIView {
        let v = UIView()
        v.backgroundColor = MarketTheme.cardBackground
        v.layer.cornerRadius = 14
        return v
    }

    private func pin(_ sub: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            sub.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            sub.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            sub.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }

    private func presentThermometerSheet() {
        let sheet = MarketThermometerSheetViewController(overview: liveOverview)
        sheet.modalPresentationStyle = .overFullScreen
        sheet.modalTransitionStyle = .crossDissolve
        present(sheet, animated: true)
    }

    private func presentOverviewSheet(_ kind: MarketOverviewSheetKind) {
        let sheet = MarketOverviewSheetViewController(
            kind: kind,
            overview: liveOverview,
            capQuotes: liveCapQuotes
        ) { [weak self] isUp in
            self?.pushVC(MarketLimitRankViewController(initialIsUp: isUp))
        }
        sheet.modalPresentationStyle = .overFullScreen
        sheet.modalTransitionStyle = .crossDissolve
        present(sheet, animated: true)
    }

    @objc private func toggleColorScheme() {
        MarketStore.shared.toggleColorScheme()
        let toast = MarketStore.shared.isGreenUp ? "已切换为绿涨红跌（国际）" : "已切换为红涨绿跌（中国）"
        let alert = UIAlertController(title: nil, message: toast, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { alert.dismiss(animated: true) }
    }

    @objc private func openWatchlist() { pushVC(MarketStockWatchlistViewController()) }
    @objc private func openSearch() { pushVC(MarketSearchViewController()) }
    @objc private func openIndexManager() { pushVC(MarketIndexManagerViewController()) }
    private func openStockDetail(_ q: MarketQuote) { pushVC(MarketStockDetailViewController(quote: q)) }
    private func pushVC(_ vc: UIViewController) { vc.hidesBottomBarWhenPushed = true; navigationController?.pushViewController(vc, animated: true) }
}

extension MarketHomeViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard topMode == .stock else { return }
        let offsetY = scrollView.contentOffset.y

        // 下滑时顶部胶囊栏渐显柔和白底，保持通透清爽（不吸顶三大指数）
        let scrolled = offsetY > 10
        let targetBarBg: UIColor = scrolled
            ? UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor.systemGroupedBackground.withAlphaComponent(0.96)
                    : UIColor(red: 0.965, green: 0.975, blue: 0.992, alpha: 0.96)
            }
            : .clear
        if regionPillsBar.backgroundColor != targetBarBg {
            UIView.animate(withDuration: 0.16) {
                self.regionPillsBar.backgroundColor = targetBarBg
            }
        }
    }
}

// MARK: - 顶部柔和天蓝氛围背景

private final class MarketSkyHeaderBackdropView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        if let grad = layer as? CAGradientLayer {
            grad.startPoint = CGPoint(x: 0.5, y: 0.0)
            grad.endPoint = CGPoint(x: 0.5, y: 1.0)
            grad.locations = [0.0, 0.24, 0.42, 0.80, 1.0]
        }
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateColors()
    }

    private func updateColors() {
        guard let grad = layer as? CAGradientLayer else { return }
        if traitCollection.userInterfaceStyle == .dark {
            let navy = UIColor(red: 0.14, green: 0.24, blue: 0.42, alpha: 1.0)
            grad.colors = [
                navy.withAlphaComponent(0.40).cgColor,
                navy.withAlphaComponent(0.16).cgColor,
                navy.withAlphaComponent(0.0).cgColor,
                navy.withAlphaComponent(0.0).cgColor,
                navy.withAlphaComponent(0.0).cgColor,
            ]
        } else {
            grad.colors = [
                UIColor(red: 0.77, green: 0.90, blue: 0.99, alpha: 1.0).cgColor,
                UIColor(red: 0.91, green: 0.96, blue: 1.00, alpha: 1.0).cgColor,
                UIColor.white.cgColor,
                UIColor.white.cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor,
            ]
        }
    }
}

// MARK: - 市场总览可视化组件（温度计 / 分时温度曲线 / 成交额柱对比 / 主力资金半圆弧）

private final class MarketThermometerGaugeView: UIView {
    var score: Int? { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let lbl = "100℃" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        let sz = lbl.size(withAttributes: attrs)
        lbl.draw(at: CGPoint(x: (rect.width - sz.width) / 2, y: 0), withAttributes: attrs)

        let cx = rect.midX
        let tubeTop: CGFloat = sz.height + 4
        let bulbR: CGFloat = 7.5
        let bulbCenterY = rect.height - bulbR - 2
        let tubeW: CGFloat = 7.5
        let tubeBottom = bulbCenterY - bulbR * 0.55

        let outlineColor = UIColor.tertiaryLabel.withAlphaComponent(0.45)

        // 外轮廓（细管 + 底部圆球）
        let tubeRect = CGRect(x: cx - tubeW / 2, y: tubeTop, width: tubeW, height: max(12, tubeBottom - tubeTop + 4))
        let tubePath = UIBezierPath(roundedRect: tubeRect, cornerRadius: tubeW / 2)
        let bulbPath = UIBezierPath(ovalIn: CGRect(x: cx - bulbR, y: bulbCenterY - bulbR, width: bulbR * 2, height: bulbR * 2))

        UIColor.systemBackground.withAlphaComponent(0.8).setFill()
        tubePath.fill()
        bulbPath.fill()

        outlineColor.setStroke()
        tubePath.lineWidth = 1.3
        bulbPath.lineWidth = 1.3
        tubePath.stroke()
        bulbPath.stroke()

        // 填充液柱
        guard let score else { return }
        let clamped = CGFloat(max(0, min(100, score))) / 100.0
        let fillColor: UIColor = score >= 70 ? MarketTheme.upColor : (score >= 40 ? .systemOrange : .systemBlue)

        let innerBulbR = bulbR - 2.6
        let innerBulb = UIBezierPath(ovalIn: CGRect(x: cx - innerBulbR, y: bulbCenterY - innerBulbR, width: innerBulbR * 2, height: innerBulbR * 2))
        fillColor.setFill()
        innerBulb.fill()

        let usableH = max(8, tubeBottom - tubeTop - 4)
        let fillH = usableH * clamped
        if fillH > 1 {
            let innerW: CGFloat = 3.2
            let fillRect = CGRect(x: cx - innerW / 2, y: tubeBottom - fillH, width: innerW, height: fillH + 3)
            UIBezierPath(roundedRect: fillRect, cornerRadius: innerW / 2).fill()
        }
    }
}

private final class MarketIntradayTempCurveView: UIView {
    var score: Int = 50 { didSet { setNeedsDisplay() } }
    var accentColor: UIColor = MarketTheme.upColor { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 40, rect.height > 28 else { return }
        let plotH = rect.height - 16
        let midY = plotH * 0.45

        // 水平参考虚线
        let dash = UIBezierPath()
        dash.move(to: CGPoint(x: 0, y: midY))
        dash.addLine(to: CGPoint(x: rect.width, y: midY))
        dash.setLineDash([3, 3], count: 2, phase: 0)
        UIColor.separator.withAlphaComponent(0.55).setStroke()
        dash.lineWidth = 0.8
        dash.stroke()

        // 根据当前交易进度确定曲线长度
        let progress: CGFloat = {
            let cal = Calendar(identifier: .gregorian)
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let comps = cal.dateComponents(in: tz, from: Date())
            let mins = (comps.hour ?? 15) * 60 + (comps.minute ?? 0)
            if mins >= 570, mins <= 690 {
                return max(0.08, CGFloat(mins - 570) / 240.0)
            }
            if mins > 690, mins < 780 { return 0.5 }
            if mins >= 780, mins <= 900 {
                return max(0.5, min(1.0, 0.5 + CGFloat(mins - 780) / 240.0))
            }
            return 0.92
        }()

        let endX = max(18, rect.width * progress)
        let normScore = CGFloat(max(8, min(92, score))) / 100.0
        let endY = plotH * (1 - normScore * 0.85 - 0.08)

        let steps = 8
        let path = UIBezierPath()
        var lastPt = CGPoint(x: endX, y: endY)
        for i in 0 ... steps {
            let t = CGFloat(i) / CGFloat(steps)
            let x = endX * t
            let wave = sin(t * .pi * 2.2) * (1 - t) * 5.0
            let y = max(4, min(plotH - 4, endY + (1 - t) * (midY - endY) * 0.5 + wave))
            let pt = CGPoint(x: x, y: y)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            lastPt = pt
        }
        accentColor.setStroke()
        path.lineWidth = 1.6
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        path.stroke()

        // 末端发光圆点
        let halo = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 6, y: lastPt.y - 6, width: 12, height: 12))
        accentColor.withAlphaComponent(0.22).setFill()
        halo.fill()

        let dot = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 3, y: lastPt.y - 3, width: 6, height: 6))
        accentColor.setFill()
        dot.fill()

        // 底部时间轴
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        ("09:30" as NSString).draw(at: CGPoint(x: 0, y: rect.height - 13), withAttributes: attrs)
        let midStr = "11:30/13:00" as NSString
        midStr.draw(at: CGPoint(x: (rect.width - midStr.size(withAttributes: attrs).width) / 2, y: rect.height - 13), withAttributes: attrs)
        let endStr = "15:00" as NSString
        endStr.draw(at: CGPoint(x: rect.width - endStr.size(withAttributes: attrs).width, y: rect.height - 13), withAttributes: attrs)
    }
}

private final class MarketVolumeCompareBarView: UIView {
    var isIncrease: Bool = true { didSet { setNeedsDisplay() } }
    var yesterdayRatio: CGFloat = 0.85 { didSet { setNeedsDisplay() } }
    var todayRatio: CGFloat = 0.55 { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let barW: CGFloat = 22
        let maxBarH: CGFloat = rect.height - 16
        let leftH = max(10, maxBarH * yesterdayRatio)
        let rightH = max(10, maxBarH * todayRatio)

        let leftRect = CGRect(x: 2, y: rect.height - leftH, width: barW, height: leftH)
        let rightRect = CGRect(x: rect.width - barW - 2, y: rect.height - rightH, width: barW, height: rightH)

        UIColor.tertiaryLabel.withAlphaComponent(0.22).setFill()
        UIBezierPath(roundedRect: leftRect, cornerRadius: 4).fill()

        let accent = isIncrease ? MarketTheme.upColor : MarketTheme.downColor
        accent.withAlphaComponent(0.26).setFill()
        UIBezierPath(roundedRect: rightRect, cornerRadius: 4).fill()

        // 顶部趋势弧形箭头（带小箭尖）
        let startPt = CGPoint(x: leftRect.midX + 4, y: isIncrease ? leftRect.minY - 3 : min(leftRect.minY - 7, 7))
        let endPt = CGPoint(x: rightRect.maxX - 1, y: isIncrease ? max(5, rightRect.minY - 7) : rightRect.minY - 5)
        let ctrlPt = CGPoint(x: (startPt.x + endPt.x) / 2, y: isIncrease ? startPt.y : endPt.y)

        let arrow = UIBezierPath()
        arrow.move(to: startPt)
        arrow.addQuadCurve(to: endPt, controlPoint: ctrlPt)
        accent.setStroke()
        arrow.lineWidth = 1.6
        arrow.lineCapStyle = .round
        arrow.stroke()

        let head = UIBezierPath()
        head.move(to: CGPoint(x: endPt.x - 5.5, y: isIncrease ? endPt.y - 1.5 : endPt.y - 3.5))
        head.addLine(to: endPt)
        head.addLine(to: CGPoint(x: endPt.x - 4.5, y: isIncrease ? endPt.y + 3.5 : endPt.y + 1.5))
        head.lineWidth = 1.5
        head.lineCapStyle = .round
        head.lineJoinStyle = .round
        accent.setStroke()
        head.stroke()
    }
}

private final class MarketCapitalSemiArcView: UIView {
    var inflowRatio: CGFloat = 0.45 { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let lineW: CGFloat = 20
        let radius = min(rect.width / 2 - lineW / 2 - 1, rect.height - lineW / 2 - 1)
        guard radius > 4 else { return }
        let center = CGPoint(x: rect.midX, y: rect.height - 1)

        let splitAngle = CGFloat.pi + CGFloat.pi * max(0.20, min(0.80, inflowRatio))
        let gap: CGFloat = 0.05

        let leftArc = UIBezierPath(arcCenter: center, radius: radius, startAngle: .pi, endAngle: splitAngle - gap / 2, clockwise: true)
        MarketTheme.upColor.setStroke()
        leftArc.lineWidth = lineW
        leftArc.lineCapStyle = .butt
        leftArc.stroke()

        let rightArc = UIBezierPath(arcCenter: center, radius: radius, startAngle: splitAngle + gap / 2, endAngle: CGFloat.pi * 2, clockwise: true)
        MarketTheme.downColor.withAlphaComponent(0.20).setStroke()
        rightArc.lineWidth = lineW
        rightArc.lineCapStyle = .butt
        rightArc.stroke()
    }
}

// MARK: - 指数卡片柔和渐变背景

private final class IndexCardGradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    var topColor: UIColor = .clear {
        didSet { updateColors() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        if let grad = layer as? CAGradientLayer {
            grad.startPoint = CGPoint(x: 0.5, y: 0.0)
            grad.endPoint = CGPoint(x: 0.5, y: 1.0)
            grad.locations = [0.0, 0.72, 1.0]
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateColors()
    }

    private func updateColors() {
        guard let grad = layer as? CAGradientLayer else { return }
        let resolved = topColor.resolvedColor(with: traitCollection)
        grad.colors = [
            resolved.cgColor,
            resolved.withAlphaComponent(resolved.cgColor.alpha * 0.35).cgColor,
            resolved.withAlphaComponent(0.0).cgColor,
        ]
    }
}

// MARK: - 通用标的列表行

final class MarketQuoteRowView: UIControl {
    var onTap: (() -> Void)?

    init(quote: MarketQuote, subtitleOverride: String? = nil, showDivider: Bool = true) {
        super.init(frame: .zero)
        backgroundColor = .clear

        let nameLbl = UILabel()
        nameLbl.text = quote.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .semibold)
        nameLbl.textColor = .label

        let badgeLbl = UILabel()
        badgeLbl.text = quote.region.badgeText
        badgeLbl.font = .systemFont(ofSize: 9.5, weight: .bold)
        badgeLbl.textColor = quote.region.badgeTint
        badgeLbl.backgroundColor = quote.region.badgeTint.withAlphaComponent(0.15)
        badgeLbl.layer.cornerRadius = 4
        badgeLbl.clipsToBounds = true
        badgeLbl.textAlignment = .center
        badgeLbl.translatesAutoresizingMaskIntoConstraints = false
        badgeLbl.widthAnchor.constraint(greaterThanOrEqualToConstant: 18).isActive = true

        let codeLbl = UILabel()
        codeLbl.text = subtitleOverride ?? quote.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .secondaryLabel

        let codeRow = UIStackView(arrangedSubviews: [badgeLbl, codeLbl, UIView()])
        codeRow.axis = .horizontal
        codeRow.spacing = 5
        codeRow.alignment = .center

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, codeRow])
        leftStack.axis = .vertical
        leftStack.spacing = 3

        let priceLbl = UILabel()
        priceLbl.text = quote.price > 0 ? quote.formattedPrice : "--"
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        priceLbl.textAlignment = .right
        priceLbl.setContentHuggingPriority(.required, for: .horizontal)

        let pillLbl = UILabel()
        pillLbl.text = MarketTheme.formatPercent(quote.changePercent)
        pillLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        pillLbl.textColor = MarketTheme.changeColor(for: quote.changePercent)
        pillLbl.backgroundColor = MarketTheme.changeSoftBackground(for: quote.changePercent)
        pillLbl.layer.cornerRadius = 8
        pillLbl.clipsToBounds = true
        pillLbl.textAlignment = .center
        pillLbl.translatesAutoresizingMaskIntoConstraints = false
        pillLbl.widthAnchor.constraint(equalToConstant: 72).isActive = true
        pillLbl.heightAnchor.constraint(equalToConstant: 28).isActive = true

        let hStack = UIStackView(arrangedSubviews: [leftStack, priceLbl, pillLbl])
        hStack.axis = .horizontal
        hStack.alignment = .center
        hStack.spacing = 10
        hStack.isUserInteractionEnabled = false
        hStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hStack)

        NSLayoutConstraint.activate([
            hStack.topAnchor.constraint(equalTo: topAnchor, constant: 11),
            hStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            hStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            hStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -11),
        ])

        if showDivider {
            let line = UIView()
            line.backgroundColor = .separator
            line.translatesAutoresizingMaskIntoConstraints = false
            addSubview(line)
            NSLayoutConstraint.activate([
                line.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
                line.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
                line.bottomAnchor.constraint(equalTo: bottomAnchor),
                line.heightAnchor.constraint(equalToConstant: 0.5),
            ])
        }

        addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
