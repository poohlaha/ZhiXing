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
        case global = "全球"

        var key: String {
            switch self {
            case .cn: return "cn"
            case .hk: return "hk"
            case .us: return "us"
            case .global: return "global"
            }
        }
    }

    private var topMode: TopMode = .stock
    private var selectedRegion: StockRegionTab = .cn
    private var cnIndicesExpanded = false
    private var globalIndicesExpanded = false
    private var isRenderingSharePoster = false
    private let screenshotObserver = MarketScreenshotShareObserver()
    private var sectorByFlow = false
    private var sectorMoveExpanded = false
    private var cnRankTab = 0
    private var cnMainBoardOnly = false
    private var etfRankTab = 0
    private var etfDedupIndex = false
    private var hkRankTab = 0
    private var usRankTab = 0
    private var isCNRankLoading = false
    private var isETFRankLoading = false
    private var isHKRankLoading = false
    private var isUSRankLoading = false
    private var cnRankReqID = 0
    private var etfRankReqID = 0
    private var hkRankReqID = 0
    private var usRankReqID = 0

    // 实时数据缓存
    private var indicesByRegion: [String: [MarketQuote]] = [:]
    private var sparklinesById: [String: [Double]] = [:]
    private var liveOverview: MarketOverviewSnapshot = MarketService.shared.marketOverviewSnapshot()
    private var liveSectorsByChange: [MarketSector] = MarketService.shared.sectors(for: .stock)
    private var liveSectorsByFlow: [MarketSector] = MarketService.shared.sectors(for: .stock)
    private var liveMovements: [MarketMovementEvent] = []
    private var liveCNStocks: [MarketQuote] = MarketService.shared.cnStockRanking(tabIndex: 0, mainBoardOnly: false)
    private var liveCNETFs: [MarketQuote] = MarketService.shared.cnETFRanking(tabIndex: 0, dedupIndex: false)
    private var liveHKStocks: [(quote: MarketQuote, etfText: String)] = MarketService.shared.hkStockRanking(tabIndex: 0)
    private var liveUSStocks: [(quote: MarketQuote, volumeText: String, etfText: String)] = MarketService.shared.usStockRanking(tabIndex: 0)
    private var liveCapQuotes: [MarketQuote] = []
    private var commodityQuotes: [MarketQuote] = MarketService.shared.hotCommoditiesCatalog
    private var commodityLiveMap: [String: CommodityLiveQuote] = [:]
    private var goldDomesticPoints: [CommodityIntradayPoint] = []
    private var goldIntlPoints: [CommodityIntradayPoint] = []
    private let goldHeroCard = GoldHeroCardView()
    private var isFetchingCommodity = false

    private var liveRefreshTimer: Timer?
    private var liveTimerTickCount = 0
    private var lastWasTrading = false
    private var isFetchingLive = false
    private var lastFetchDate: Date?
    private let centerLoadingHUD = SkeletonPresets.marketHomePage()
    private let centerLoadingSpinner = UIActivityIndicatorView(style: .medium)

    // 顶栏控件
    private let topTabsContainer = UIView()
    private let stockTopBtn = UIButton(type: .system)
    private let commodityTopBtn = UIButton(type: .system)
    private let topUnderline = UIView()
    private var underlineCenterConstraint: NSLayoutConstraint?
    private let colorToggleButton = UIButton(type: .system)

    // 顶部天蓝渐变氛围背景 + 吸顶一体渐变底板 + 吸顶市场胶囊栏
    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let pinnedHeaderCoverView = MarketScrolledHeaderCoverView()
    private let regionPillsBar = UIView()
    private var regionPillsBarHeightConstraint: NSLayoutConstraint?

    // 滚动主体
    private let scrollView = UIScrollView()
    private let pullRefreshHeader = MarketDotsRefreshHeaderView()
    private var pullRefreshStartDate: Date?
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
        setupCenterLoadingHUD()
        screenshotObserver.start(in: self) { [weak self] in
            guard let self else { return nil }
            return (self.buildHomeSharePayload(), self.renderMarketHomeFullPoster())
        }
        seedInitialIndices()
        restoreCachedHomeData()
        renderAll()
        fetchAllLiveData(showCenterHUD: true)

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChanged), name: MarketStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleUSCustomChanged), name: MarketUSCustomStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleGlobalCustomChanged), name: MarketGlobalCustomStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleGlassThemeChanged), name: AppGlassTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleWillEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
    }

    @objc private func handleGlassThemeChanged() {
        view.backgroundColor = AppGlassTheme.isEnabled
            ? AppGlassTheme.pageBackgroundColor
            : UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? .systemGroupedBackground
                    : UIColor(red: 0.965, green: 0.969, blue: 0.976, alpha: 1)
            }
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        pinnedHeaderCoverView.refreshAppearance()
        renderAll()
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

        let monitorBtn = UIButton(type: .system)
        monitorBtn.setImage(UIImage(systemName: "waveform.path.ecg", withConfiguration: iconConfig), for: .normal)
        monitorBtn.tintColor = MarketTheme.primaryColor
        monitorBtn.accessibilityLabel = "盯盘管理"
        monitorBtn.translatesAutoresizingMaskIntoConstraints = false
        monitorBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        monitorBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        monitorBtn.addTarget(self, action: #selector(openFloatingMonitorManage), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: iconConfig), for: .normal)
        searchBtn.tintColor = .label
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        searchBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let shareBtn = UIButton(type: .system)
        shareBtn.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: iconConfig), for: .normal)
        shareBtn.tintColor = .label
        shareBtn.accessibilityLabel = "分享行情"
        shareBtn.translatesAutoresizingMaskIntoConstraints = false
        shareBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        shareBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        shareBtn.transform = CGAffineTransform(translationX: 0, y: -1.5)
        shareBtn.addTarget(self, action: #selector(openShareHome), for: .touchUpInside)

        colorToggleButton.translatesAutoresizingMaskIntoConstraints = false
        colorToggleButton.widthAnchor.constraint(equalToConstant: 28).isActive = true
        colorToggleButton.heightAnchor.constraint(equalToConstant: 28).isActive = true
        colorToggleButton.addTarget(self, action: #selector(toggleColorScheme), for: .touchUpInside)
        updateColorToggleIcon()

        let rightStack = UIStackView(arrangedSubviews: [watchBtn, monitorBtn, shareBtn, searchBtn, colorToggleButton])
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
        let fromFrame = topUnderline.frame
        topMode = mode
        updateTopTabsVisual()
        topTabsContainer.layoutIfNeeded()
        let toFrame = topUnderline.frame
        if fromFrame.width > 0, toFrame.width > 0, abs(fromFrame.midX - toFrame.midX) > 1 {
            TopNavMotion.animateElasticUnderline(topUnderline, from: fromFrame, to: toFrame, duration: 0.36)
        }
        renderAll()
        if mode == .commodity {
            fetchCommodityLiveData()
        }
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
        AppGlassTheme.ensureBackdrop(in: view)

        // 顶部柔和天蓝渐隐氛围背景（贴合屏幕顶端，透过透明导航栏延伸至状态栏；液态玻璃开启时自动隐藏让位给 L0 弥散背景）
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)

        // 上滑时从状态栏贯穿到胶囊栏底部的一体柔和白底（消除导航栏与胶囊栏之间的割裂线）
        pinnedHeaderCoverView.alpha = 0
        pinnedHeaderCoverView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pinnedHeaderCoverView)

        // 吸顶市场切换胶囊栏（沪深京 / 港股 / 美股，独立浅透圆角胶囊，下滑时固定在顶部）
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
                if region == .cn {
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

        pullRefreshHeader.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(pullRefreshHeader)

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
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            pinnedHeaderCoverView.topAnchor.constraint(equalTo: view.topAnchor),
            pinnedHeaderCoverView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pinnedHeaderCoverView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pinnedHeaderCoverView.bottomAnchor.constraint(equalTo: regionPillsBar.bottomAnchor),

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

            pullRefreshHeader.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            pullRefreshHeader.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            pullRefreshHeader.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            pullRefreshHeader.heightAnchor.constraint(equalToConstant: MarketDotsRefreshHeaderView.headerHeight),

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
            if self.selectedRegion == .global {
                self.globalIndicesExpanded.toggle()
            } else {
                self.cnIndicesExpanded.toggle()
            }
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

    private func setupCenterLoadingHUD() {
        centerLoadingHUD.alpha = 0
        centerLoadingHUD.isUserInteractionEnabled = false
        centerLoadingHUD.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(centerLoadingHUD)

        NSLayoutConstraint.activate([
            centerLoadingHUD.topAnchor.constraint(equalTo: regionPillsBar.bottomAnchor, constant: 4),
            centerLoadingHUD.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            centerLoadingHUD.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            centerLoadingHUD.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
    }

    private func setCenterHUDVisible(_ visible: Bool) {
        if visible {
            centerLoadingHUD.isHidden = false
            view.bringSubviewToFront(centerLoadingHUD)
            UIView.animate(withDuration: 0.15) {
                self.centerLoadingHUD.alpha = 1
                self.scrollView.alpha = 0
            }
        } else {
            UIView.animate(withDuration: 0.22) {
                self.centerLoadingHUD.alpha = 0
                self.scrollView.alpha = 1
            } completion: { _ in
                self.centerLoadingHUD.isHidden = true
            }
        }
    }

    private func restoreCachedHomeData() {
        guard let cache = MarketService.shared.loadHomeCache() else { return }
        for (k, v) in cache.indicesByRegion where !v.isEmpty {
            indicesByRegion[k] = v
        }
        if !cache.sparklinesById.isEmpty {
            sparklinesById = cache.sparklinesById
        }
        liveOverview = cache.overview
        if !cache.capQuotes.isEmpty {
            liveCapQuotes = cache.capQuotes
        }
        if !cache.sectorsByChange.isEmpty {
            liveSectorsByChange = cache.sectorsByChange
        }
        if !cache.sectorsByFlow.isEmpty {
            liveSectorsByFlow = cache.sectorsByFlow
        }
        if !cache.movements.isEmpty {
            liveMovements = cache.movements
        }
        if let cachedCN = cache.cnStocks, !cachedCN.isEmpty {
            liveCNStocks = cachedCN
        }
        if let cachedETF = cache.cnETFs, !cachedETF.isEmpty {
            liveCNETFs = cachedETF
        }
        if let cachedHK = cache.hkStocks, !cachedHK.isEmpty {
            liveHKStocks = cachedHK.map { ($0, "") }
        }
    }

    private func persistHomeCache() {
        let payload = MarketHomeCachePayload(
            indicesByRegion: indicesByRegion,
            sparklinesById: sparklinesById,
            overview: liveOverview,
            capQuotes: liveCapQuotes,
            sectorsByChange: liveSectorsByChange,
            sectorsByFlow: liveSectorsByFlow,
            movements: liveMovements,
            cnStocks: liveCNStocks,
            cnETFs: liveCNETFs,
            hkStocks: liveHKStocks.map(\.quote),
            savedAt: Date()
        )
        MarketService.shared.saveHomeCache(payload)
    }

    private func seedInitialIndices() {
        for r in StockRegionTab.allCases {
            let defaults = MarketService.shared.regionIndices(for: r.key)
            let liveMap = Dictionary(uniqueKeysWithValues: (indicesByRegion[r.key] ?? []).map { ($0.id, $0) })
            indicesByRegion[r.key] = defaults.map { liveMap[$0.id] ?? $0 }
        }
    }

    private func startLiveTimer() {
        stopLiveTimer()
        liveTimerTickCount = 0
        lastWasTrading = MarketRegion.cnSH.isTradingNow()
        // 每 1 秒刷新状态文案（确保 14:57 收盘竞价、15:00:00 准时切换「已收盘」且立即隐藏红点），每 5 秒拉取一次实时行情
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self, self.view.window != nil else { return }
            self.liveTimerTickCount += 1
            if self.topMode == .stock {
                self.renderRegionPills()
            }
            let cnTrading = MarketRegion.cnSH.isTradingNow()
            if self.lastWasTrading != cnTrading {
                self.lastWasTrading = cnTrading
                if self.selectedRegion == .cn, self.topMode == .stock {
                    self.renderRegionBody()
                }
            }
            guard self.liveTimerTickCount % 5 == 0 else { return }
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

    @objc private func handleUSCustomChanged() {
        seedInitialIndices()
        renderIndexStrip()
        if let usList = indicesByRegion[StockRegionTab.us.key], !usList.isEmpty {
            MarketService.shared.fetchLiveQuotes(for: usList) { [weak self] updated in
                guard let self else { return }
                let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
                self.indicesByRegion[StockRegionTab.us.key] = (self.indicesByRegion[StockRegionTab.us.key] ?? []).map { map[$0.id] ?? $0 }
                if self.selectedRegion == .us {
                    let saved = self.indexScrollView.contentOffset
                    self.renderIndexStrip()
                    self.indexScrollView.setContentOffset(saved, animated: false)
                }
            }
            if selectedRegion == .us {
                fetchRegionSparklines()
            }
        }
    }

    @objc private func handleGlobalCustomChanged() {
        seedInitialIndices()
        if selectedRegion == .global {
            renderIndexStrip()
            renderRegionBody()
        }
        if let globalList = indicesByRegion[StockRegionTab.global.key], !globalList.isEmpty {
            MarketService.shared.fetchLiveQuotes(for: globalList) { [weak self] updated in
                guard let self else { return }
                let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
                self.indicesByRegion[StockRegionTab.global.key] = (self.indicesByRegion[StockRegionTab.global.key] ?? []).map { map[$0.id] ?? $0 }
                if self.selectedRegion == .global {
                    let saved = self.indexScrollView.contentOffset
                    self.renderIndexStrip()
                    self.indexScrollView.setContentOffset(saved, animated: false)
                    self.renderRegionBody()
                }
            }
            if selectedRegion == .global {
                fetchRegionSparklines()
            }
        }
    }

    private func beginPullRefresh() {
        guard pullRefreshHeader.state != .refreshing else { return }
        pullRefreshStartDate = Date()
        pullRefreshHeader.state = .refreshing
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            self.scrollView.contentInset.top = MarketDotsRefreshHeaderView.headerHeight
        }
        if isFetchingLive {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.endPullRefreshIfNeeded()
            }
        } else {
            fetchAllLiveData()
        }
    }

    private func endPullRefreshIfNeeded() {
        guard pullRefreshHeader.state == .refreshing else { return }
        let elapsed = Date().timeIntervalSince(pullRefreshStartDate ?? .distantPast)
        let remain = max(0, 0.55 - elapsed)
        DispatchQueue.main.asyncAfter(deadline: .now() + remain) { [weak self] in
            guard let self, self.pullRefreshHeader.state == .refreshing else { return }
            UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseInOut, .beginFromCurrentState]) {
                self.scrollView.contentInset.top = 0
            } completion: { _ in
                self.pullRefreshHeader.state = .idle
                self.pullRefreshHeader.updatePullProgress(0)
            }
        }
    }

    private func fetchAllLiveData(showCenterHUD: Bool = false) {
        guard !isFetchingLive else { return }
        isFetchingLive = true
        lastFetchDate = Date()

        if showCenterHUD {
            setCenterHUDVisible(true)
        }

        let batchGroup = DispatchGroup()

        // 0. 同步拉取新浪商品/黄金/原油/外汇实时行情
        fetchCommodityLiveData()

        // 1. 腾讯批量拉取当前选中市场的所有大盘指数实时报价
        let allIndices = StockRegionTab.allCases.flatMap { indicesByRegion[$0.key] ?? [] }
        batchGroup.enter()
        MarketService.shared.fetchLiveQuotes(for: allIndices) { [weak self] updated in
            defer { batchGroup.leave() }
            guard let self else { return }
            let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
            for r in StockRegionTab.allCases {
                self.indicesByRegion[r.key] = (self.indicesByRegion[r.key] ?? []).map { map[$0.id] ?? $0 }
            }
            if !showCenterHUD, self.topMode == .stock {
                let savedOffset = self.indexScrollView.contentOffset
                self.renderRegionPills()
                self.renderIndexStrip()
                self.indexScrollView.setContentOffset(savedOffset, animated: false)
                if self.selectedRegion == .cn {
                    self.renderRegionBody()
                }
            }
        }

        // 2. 并发拉取当前市场所有大盘指数的真实分时线（用于卡片迷你走势图与温度曲线）
        fetchRegionSparklines()

        // 3. 拉取当前市场的实时排行榜 + 行业板块 + 全市场总览 + 大小盘对比 + 板块异动
        fetchRegionRankings()
        if selectedRegion == .cn {
            batchGroup.enter()
            MarketService.shared.fetchLiveMarketOverview { [weak self] snap in
                defer { batchGroup.leave() }
                self?.liveOverview = snap
                if !showCenterHUD, self?.selectedRegion == .cn, self?.topMode == .stock {
                    self?.renderRegionBody()
                }
            }
            batchGroup.enter()
            MarketService.shared.fetchLiveCapSizeQuotes { [weak self] quotes in
                defer { batchGroup.leave() }
                self?.liveCapQuotes = quotes
                if !showCenterHUD, self?.selectedRegion == .cn, self?.topMode == .stock {
                    self?.renderRegionBody()
                }
            }
            batchGroup.enter()
            MarketService.shared.fetchLiveSectorPerformance(byFlow: false) { [weak self] secs in
                defer { batchGroup.leave() }
                self?.liveSectorsByChange = secs
            }
            batchGroup.enter()
            MarketService.shared.fetchLiveSectorMovements { [weak self] events in
                defer { batchGroup.leave() }
                self?.liveMovements = events
            }
        }

        var didFinishBatch = false
        let finishBatch: () -> Void = { [weak self] in
            guard let self, !didFinishBatch else { return }
            didFinishBatch = true
            self.isFetchingLive = false
            self.endPullRefreshIfNeeded()
            if showCenterHUD {
                self.setCenterHUDVisible(false)
            }
            let savedOffset = self.indexScrollView.contentOffset
            self.renderAll()
            self.indexScrollView.setContentOffset(savedOffset, animated: false)
            self.persistHomeCache()
            if self.selectedRegion == .cn {
                MarketService.shared.prefetchSheetHistories(todayTotalVolumeYi: self.liveOverview.totalVolumeYi)
                self.prefetchHKRegionInBackground()
            }
        }

        batchGroup.notify(queue: .main) {
            finishBatch()
        }
        if showCenterHUD {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                finishBatch()
            }
        }
    }

    private var didPrefetchHK = false

    /// 沪深京首页加载完成后后台静默预热港股指数分时与港股排行，首次切到「港股」秒开无等待
    private func prefetchHKRegionInBackground() {
        guard !didPrefetchHK else { return }
        didPrefetchHK = true
        for idxQuote in indicesByRegion[StockRegionTab.hk.key] ?? [] {
            MarketService.shared.fetchMinutePoints(for: idxQuote) { [weak self] candles in
                guard let self, candles.count >= 4 else { return }
                self.sparklinesById[idxQuote.id] = candles.map(\.close)
                if self.selectedRegion == .hk, self.topMode == .stock {
                    let savedOffset = self.indexScrollView.contentOffset
                    self.renderIndexStrip()
                    self.indexScrollView.setContentOffset(savedOffset, animated: false)
                }
            }
        }
        MarketService.shared.fetchLiveHKStockRanking(tabIndex: hkRankTab) { [weak self] list in
            guard let self, !list.isEmpty else { return }
            self.liveHKStocks = list
            if self.selectedRegion == .hk, self.topMode == .stock {
                self.renderRegionBody()
            }
            self.persistHomeCache()
        }
    }

    private func fetchRegionSparklines() {
        for idxQuote in indicesByRegion[selectedRegion.key] ?? [] {
            MarketService.shared.fetchMinutePoints(for: idxQuote) { [weak self] candles in
                guard let self else { return }
                let isLive = idxQuote.region.isTradingNow()
                if candles.count >= (isLive ? 2 : 4) {
                    let existingCount = self.sparklinesById[idxQuote.id]?.count ?? 0
                    // 非交易时段避免轮询时被异常短序列回退覆盖；开盘时段允许从昨日全天曲线切换到今日刚开盘的实时短曲线
                    if !isLive, existingCount >= 20, candles.count < existingCount / 2 {
                        return
                    }
                    self.sparklinesById[idxQuote.id] = candles.map(\.close)
                    let savedOffset = self.indexScrollView.contentOffset
                    self.renderIndexStrip()
                    self.indexScrollView.setContentOffset(savedOffset, animated: false)
                    if idxQuote.id == "sh000001", self.selectedRegion == .cn, self.topMode == .stock {
                        self.renderRegionBody()
                    }
                } else if self.selectedRegion == .global {
                    StockDetailService.shared.fetchChartCandles(for: idxQuote, period: .min) { [weak self] detailCandles in
                        guard let self else { return }
                        let vals = detailCandles.map(\.close).filter { $0 > 0 }
                        guard vals.count >= 2 else { return }
                        self.sparklinesById[idxQuote.id] = vals
                        let savedOffset = self.indexScrollView.contentOffset
                        self.renderIndexStrip()
                        self.indexScrollView.setContentOffset(savedOffset, animated: false)
                    }
                }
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
            MarketService.shared.fetchLiveSectorMovements { [weak self] events in
                self?.liveMovements = events
                if self?.selectedRegion == .cn, self?.topMode == .stock {
                    self?.renderRegionBody()
                }
            }
            MarketService.shared.fetchLiveCNStockRanking(tabIndex: cnRankTab, mainBoardOnly: cnMainBoardOnly) { [weak self] list in
                guard let self else { return }
                self.liveCNStocks = list
                self.isCNRankLoading = false
                self.renderRegionBody()
            }
            MarketService.shared.fetchLiveCNETFRanking(tabIndex: etfRankTab, dedupIndex: etfDedupIndex) { [weak self] list in
                guard let self else { return }
                self.liveCNETFs = list
                self.isETFRankLoading = false
                self.renderRegionBody()
            }
        case .hk:
            MarketService.shared.fetchLiveHKStockRanking(tabIndex: hkRankTab) { [weak self] list in
                guard let self else { return }
                self.liveHKStocks = list
                self.isHKRankLoading = false
                self.renderRegionBody()
                self.persistHomeCache()
            }
        case .us:
            MarketService.shared.fetchLiveUSStockRanking(tabIndex: usRankTab) { [weak self] list in
                guard let self else { return }
                self.liveUSStocks = list
                self.isUSRankLoading = false
                self.renderRegionBody()
            }
        case .global:
            break
        }
    }

    // MARK: - 渲染

    private func renderAll() {
        let isStock = topMode == .stock
        skyBackdropView.isHidden = false
        skyBackdropView.isFullPageMode = true
        skyBackdropView.showsWeatherEffects = isStock
        pinnedHeaderCoverView.syncSky(mood: skyBackdropView.mood, isFullPage: true, showsWeatherEffects: isStock)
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
        let inactiveBg: UIColor = isDark
            ? MarketTheme.softFill.withAlphaComponent(0.72)
            : UIColor.white.withAlphaComponent(0.68)
        for (i, r) in StockRegionTab.allCases.enumerated() {
            let on = r == selectedRegion
            let b = regionButtons[i]
            b.backgroundColor = on ? .label : inactiveBg
            b.applyForegroundColor(on ? .systemBackground : .secondaryLabel)
        }
        let firstIdx = (indicesByRegion[selectedRegion.key] ?? []).first
        let mood = resolveCurrentSkyMood()
        MarketSkyHeaderBackdropView.currentStockMood = mood
        skyBackdropView.setMood(mood)
        pinnedHeaderCoverView.syncSky(mood: mood, isFullPage: true, showsWeatherEffects: true)

        let rawStatus = firstIdx?.statusText ?? "已收盘"
        if selectedRegion == .global {
            sessionStatusLabel.text = "\(mood.shortBadge)  欧洲 · 亚太核心指数实时联动"
        } else if selectedRegion == .us, !MarketRegion.us.isTradingNow() {
            sessionStatusLabel.text = "\(mood.shortBadge)  未开盘 · 下方为上一个交易日数据"
        } else if rawStatus == "待开盘" || rawStatus == "未开盘" {
            sessionStatusLabel.text = "\(mood.shortBadge)  未开盘 · 下方为上一个交易日数据"
        } else {
            sessionStatusLabel.text = "\(mood.shortBadge)  \(rawStatus)"
        }
    }

    @objc private func openShareHome() {
        MarketShareCardSheetViewController.present(
            from: self,
            payload: buildHomeSharePayload(),
            customPosterImage: renderMarketHomeFullPoster()
        )
    }

    private func buildHomeSharePayload() -> MarketSharePayload {
        if topMode == .commodity {
            let lead = commodityQuotes.first.map { "\($0.name) \($0.formattedPrice)（\(MarketTheme.formatPercent($0.changePercent))）" } ?? "黄金与大宗商品实时行情"
            return .marketHome(
                title: "商品行情",
                subtitle: "知行 · 商品首页",
                summary: "【知行商品行情】\(lead)"
            )
        } else {
            let regionName = selectedRegion.rawValue
            let lead = (indicesByRegion[selectedRegion.key]?.first).map {
                "\($0.name) \($0.formattedPrice)（\(MarketTheme.formatPercent($0.changePercent))）"
            } ?? "\(regionName)大盘实时行情"
            return .marketHome(
                title: "股票行情 · \(regionName)",
                subtitle: "知行 · 股票首页",
                summary: "【知行股票行情 · \(regionName)】\(lead)"
            )
        }
    }

    /// 合成与股票首页 / 商品首页视觉完全一致的整页高清长图（原样天空/行情背景 + 当前选中内容 + 指数与自定义卡片全展开）
    private func renderMarketHomeFullPoster() -> UIImage? {
        if topMode == .stock {
            isRenderingSharePoster = true
            renderIndexStrip()
        }
        view.layoutIfNeeded()

        defer {
            if topMode == .stock {
                isRenderingSharePoster = false
                renderIndexStrip()
                view.layoutIfNeeded()
            }
        }

        let pageW = max(scrollView.bounds.width, view.bounds.width)
        guard pageW > 40 else { return nil }

        let headerH: CGFloat = 50
        let pillsH: CGFloat = (topMode == .stock && !regionPillsBar.isHidden) ? regionPillsBar.bounds.height : 0
        let contentH = contentStack.bounds.height
        let footerH: CGFloat = 44
        let totalH = headerH + pillsH + 8 + contentH + footerH

        let scale: CGFloat = totalH > 3200 ? 2.0 : 3.0
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let isDark = traitCollection.userInterfaceStyle == .dark

        return UIGraphicsImageRenderer(size: CGSize(width: pageW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext

            // 1. 按 1:1 比例绘制页面背景（绝不纵向拉伸太阳/云层），下方自然衔接底色
            let fallbackBg = view.backgroundColor?.resolvedColor(with: traitCollection) ?? .systemGroupedBackground
            skyBackdropView.renderForLongPoster(in: cg, width: pageW, totalHeight: totalH, fallbackBottomColor: fallbackBg)

            // 2. 顶部标题
            let titleText = topMode == .commodity ? "商品行情" : "股票行情 · \(selectedRegion.rawValue)"
            let titleAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18, weight: .heavy),
                .foregroundColor: UIColor.label.resolvedColor(with: traitCollection),
            ]
            let tSize = (titleText as NSString).size(withAttributes: titleAttr)
            (titleText as NSString).draw(at: CGPoint(x: (pageW - tSize.width) * 0.5, y: 15), withAttributes: titleAttr)

            var curY = headerH
            // 3. 股票市场胶囊栏
            if pillsH > 0 {
                cg.saveGState()
                cg.translateBy(x: 0, y: curY)
                regionPillsBar.layer.render(in: cg)
                cg.restoreGState()
                curY += pillsH
            }

            curY += 8
            // 4. 页面主体（严格保留当前选中板块/榜单，且所有大盘指数与自定义卡片完整网格展开）
            let insetX = max(0, (pageW - contentStack.bounds.width) * 0.5)
            cg.saveGState()
            cg.translateBy(x: insetX, y: curY)
            contentStack.layer.render(in: cg)
            cg.restoreGState()

            // 5. 底部品牌水印
            let footY = totalH - 30
            let footCol: UIColor = isDark ? UIColor.white.withAlphaComponent(0.45) : UIColor.black.withAlphaComponent(0.40)
            let leftText = topMode == .commodity ? "知行 · 商品行情" : "知行 · 股票行情（\(selectedRegion.rawValue)）"
            (leftText as NSString).draw(
                in: CGRect(x: 16, y: footY, width: pageW - 140, height: 18),
                withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: footCol]
            )
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            let nowStr = df.string(from: Date())
            let rAttr: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular), .foregroundColor: footCol]
            let rSize = (nowStr as NSString).size(withAttributes: rAttr)
            (nowStr as NSString).draw(at: CGPoint(x: pageW - 16 - rSize.width, y: footY), withAttributes: rAttr)
        }
    }

    private func renderIndexStrip() {
        guard topMode == .stock else { return }
        let items = indicesByRegion[selectedRegion.key] ?? []
        let canExpand = (selectedRegion == .cn) || (selectedRegion == .global && items.count > 3)
        let isExpanded = (selectedRegion == .cn && cnIndicesExpanded) || (selectedRegion == .global && globalIndicesExpanded)
        let showGrid = isRenderingSharePoster || (canExpand && isExpanded)

        indexExpandBtn.isHidden = isRenderingSharePoster || !canExpand
        updateIndexExpandButton()

        indexScrollView.isHidden = showGrid
        indexGridStack.isHidden = !showGrid

        if showGrid {
            indexGridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            let cols = 3
            var gridCards: [UIView] = items.map { makeSparkIndexCard($0, isGrid: true) }
            if !isRenderingSharePoster && selectedRegion == .global {
                gridCards.append(makeCustomAddCard(for: .global, isGrid: true))
            }
            let rows = (gridCards.count + cols - 1) / cols
            for r in 0 ..< rows {
                let rowStack = UIStackView()
                rowStack.axis = .horizontal
                rowStack.distribution = .fillEqually
                rowStack.spacing = 8
                for c in 0 ..< cols {
                    let idx = r * cols + c
                    if idx < gridCards.count {
                        rowStack.addArrangedSubview(gridCards[idx])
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
            if selectedRegion == .us {
                indexStripStack.addArrangedSubview(makeCustomAddCard(for: .us, isGrid: false))
            } else if selectedRegion == .global {
                indexStripStack.addArrangedSubview(makeCustomAddCard(for: .global, isGrid: false))
            }
        }
    }

    /// 美股 / 全球指数条末尾「自定义」卡片（点击进入自定义添加、删除与排序管理）
    private func makeCustomAddCard(for region: StockRegionTab, isGrid: Bool = false) -> UIView {
        let card = UIControl()
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 12
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        if isGrid {
            card.heightAnchor.constraint(equalToConstant: 112).isActive = true
        } else {
            NSLayoutConstraint.activate([
                card.widthAnchor.constraint(equalToConstant: 88),
                card.heightAnchor.constraint(equalToConstant: 112),
            ])
        }

        let iconBg = UIView()
        iconBg.backgroundColor = .clear
        iconBg.isUserInteractionEnabled = false
        iconBg.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconBg.widthAnchor.constraint(equalToConstant: 32),
            iconBg.heightAnchor.constraint(equalToConstant: 32),
        ])

        let plus = UIImageView(image: UIImage(
            systemName: "plus",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        ))
        plus.tintColor = .secondaryLabel
        plus.translatesAutoresizingMaskIntoConstraints = false
        iconBg.addSubview(plus)
        NSLayoutConstraint.activate([
            plus.centerXAnchor.constraint(equalTo: iconBg.centerXAnchor),
            plus.centerYAnchor.constraint(equalTo: iconBg.centerYAnchor),
        ])

        let lbl = UILabel()
        lbl.text = "自定义"
        lbl.font = .systemFont(ofSize: 13, weight: .medium)
        lbl.textColor = .secondaryLabel
        lbl.textAlignment = .center

        let vStack = UIStackView(arrangedSubviews: [iconBg, lbl])
        vStack.axis = .vertical
        vStack.alignment = .center
        vStack.spacing = 8
        vStack.isUserInteractionEnabled = false
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)
        NSLayoutConstraint.activate([
            vStack.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            vStack.centerYAnchor.constraint(equalTo: card.centerYAnchor),
        ])

        card.addAction(UIAction { [weak self] _ in
            switch region {
            case .global:
                self?.pushVC(MarketGlobalCustomManageViewController())
            default:
                self?.pushVC(MarketUSCustomManageViewController())
            }
        }, for: .touchUpInside)
        return card
    }

    private func updateIndexExpandButton() {
        let isExpanded = (selectedRegion == .global) ? globalIndicesExpanded : cnIndicesExpanded
        var cfg = UIButton.Configuration.plain()
        cfg.title = isExpanded ? "收起" : "展开"
        cfg.image = UIImage(
            systemName: isExpanded ? "chevron.up" : "chevron.down",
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
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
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

    private func resolveCurrentSkyMood() -> MarketSkyMood {
        if topMode == .commodity {
            let goldPct = commodityLiveMap["gds_AU9999"]?.quote.changePercent
                ?? commodityQuotes.first?.changePercent ?? 0
            return MarketSkyMood.mood(forChangePercent: goldPct)
        }
        let list = indicesByRegion[selectedRegion.key] ?? []
        if selectedRegion == .cn {
            let total = liveOverview.upTotal + liveOverview.downTotal + liveOverview.flatTotal
            let shPct = list.first(where: { $0.id == "sh000001" })?.changePercent ?? 0
            if total > 100 {
                let upRatio = Double(liveOverview.upTotal) / Double(total)
                if shPct >= 1.0 || upRatio >= 0.68 { return .sunny }
                if shPct <= -1.0 || upRatio <= 0.30 { return .stormRain }
            }
            return MarketSkyMood.mood(forChangePercent: shPct)
        }
        let valid = list.filter { $0.price > 0 }
        guard !valid.isEmpty else { return .partlySunny }
        let avgPct = valid.prefix(4).map(\.changePercent).reduce(0, +) / Double(min(4, valid.count))
        return MarketSkyMood.mood(forChangePercent: avgPct)
    }

    // MARK: - 股票四大市场内容渲染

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
        case .global:
            regionBodyStack.addArrangedSubview(buildGlobalIndicesCard(
                title: "欧洲核心指数",
                subtitle: "伦敦 · 法兰克福 · 巴黎",
                ids: ["em_100_FTSE", "em_100_GDAXI", "em_100_FCHI"]
            ))
            regionBodyStack.addArrangedSubview(buildGlobalIndicesCard(
                title: "亚太核心指数",
                subtitle: "东京 · 首尔",
                ids: ["jpN225", "krKS11", "em_100_TPX"]
            ))
            let customGlobalIDs = MarketGlobalCustomStore.shared.loadCustomQuotes().map(\.id)
            if !customGlobalIDs.isEmpty {
                regionBodyStack.addArrangedSubview(buildGlobalIndicesCard(
                    title: "自定义全球关注",
                    subtitle: "已添加 \(customGlobalIDs.count) 项",
                    ids: customGlobalIDs
                ))
            }
        }
    }

    private func buildGlobalIndicesCard(title: String, subtitle: String, ids: [String]) -> UIView {
        let card = makeCard()
        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        tLbl.textColor = .label

        let sLbl = UILabel()
        sLbl.text = subtitle
        sLbl.font = .systemFont(ofSize: 12)
        sLbl.textColor = .tertiaryLabel

        let head = UIStackView(arrangedSubviews: [tLbl, UIView(), sLbl])
        head.axis = .horizontal
        head.alignment = .center

        let stack = UIStackView(arrangedSubviews: [head])
        stack.axis = .vertical
        stack.spacing = 0
        stack.setCustomSpacing(8, after: head)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let allGlobal = indicesByRegion[StockRegionTab.global.key] ?? []
        let byId = Dictionary(uniqueKeysWithValues: allGlobal.map { ($0.id, $0) })
        let items = ids.compactMap { byId[$0] }

        for (idx, q) in items.enumerated() {
            if idx > 0 {
                let sep = UIView()
                sep.backgroundColor = .separator
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                stack.addArrangedSubview(sep)
            }
            let row = UIControl()
            row.addAction(UIAction { [weak self] _ in self?.openStockDetail(q) }, for: .touchUpInside)

            let nameL = UILabel()
            nameL.text = q.name
            nameL.font = .systemFont(ofSize: 14.5, weight: .semibold)
            nameL.textColor = .label

            let statusL = UILabel()
            statusL.text = q.statusText
            statusL.font = .systemFont(ofSize: 11.5)
            statusL.textColor = .secondaryLabel

            let left = UIStackView(arrangedSubviews: [nameL, statusL])
            left.axis = .vertical
            left.spacing = 3
            left.isUserInteractionEnabled = false

            let priceL = UILabel()
            priceL.text = q.formattedPrice
            priceL.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
            priceL.textColor = MarketTheme.changeColor(for: q.changePercent)
            priceL.textAlignment = .right

            let pctL = UILabel()
            pctL.text = MarketTheme.formatPercent(q.changePercent)
            pctL.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            pctL.textColor = MarketTheme.changeColor(for: q.changePercent)
            pctL.textAlignment = .right

            let right = UIStackView(arrangedSubviews: [priceL, pctL])
            right.axis = .vertical
            right.spacing = 2
            right.isUserInteractionEnabled = false

            let inner = UIStackView(arrangedSubviews: [left, UIView(), right])
            inner.axis = .horizontal
            inner.alignment = .center
            inner.isUserInteractionEnabled = false
            inner.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(inner)
            NSLayoutConstraint.activate([
                inner.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
                inner.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
                inner.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                inner.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            ])
            stack.addArrangedSubview(row)
        }

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
        ])
        return card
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
        let liveScore = effectiveLiveTemperature(ov: ov)
        let liveTempLabel = MarketService.temperatureLabel(for: liveScore)
        let intradaySeries = buildIntradayTemperatureSeries(currentScore: liveScore)

        // 标题行：市场总览 + 实时动态市场短评 ›
        let headCtrl = UIControl()
        let t = UILabel(); t.text = "市场总览"; t.font = .systemFont(ofSize: 16, weight: .bold)
        let summaryHint = buildDynamicOverviewSummary(ov: ov, upPct: upPct)
        let sub = UILabel(); sub.text = summaryHint; sub.font = .systemFont(ofSize: 12.5); sub.textColor = .secondaryLabel
        let hRow = UIStackView(arrangedSubviews: [t, sub, UIView()])
        hRow.axis = .horizontal; hRow.alignment = .lastBaseline; hRow.spacing = 8
        hRow.isUserInteractionEnabled = false; hRow.translatesAutoresizingMaskIntoConstraints = false
        headCtrl.addSubview(hRow); pin(hRow, in: headCtrl, inset: 0)
        headCtrl.addAction(UIAction { [weak self] _ in self?.presentThermometerSheet() }, for: .touchUpInside)

        // 温度计 + 真实分时温度曲线（点击弹出「市场温度计」底窗）
        let tempCtrl = UIControl()
        let gauge = MarketThermometerGaugeView()
        gauge.score = liveScore
        gauge.translatesAutoresizingMaskIntoConstraints = false
        gauge.widthAnchor.constraint(equalToConstant: 32).isActive = true
        gauge.heightAnchor.constraint(equalToConstant: 62).isActive = true

        let tempColor = Self.temperatureColor(for: liveScore)
        let tempAttr = NSMutableAttributedString(string: "\(liveScore)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .medium), .foregroundColor: UIColor.label])
        tempAttr.append(NSAttributedString(string: "℃", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .regular), .foregroundColor: UIColor.label]))
        let tempLbl = UILabel(); tempLbl.attributedText = tempAttr
        let tempTag = UILabel(); tempTag.text = liveTempLabel; tempTag.font = .systemFont(ofSize: 12.5, weight: .medium); tempTag.textColor = tempColor
        let tempCol = UIStackView(arrangedSubviews: [tempLbl, tempTag]); tempCol.axis = .vertical; tempCol.spacing = 2

        let tempCurve = MarketIntradayTempCurveView()
        tempCurve.series = intradaySeries
        tempCurve.baselineScore = yesterdayCloseTemperature()
        tempCurve.score = liveScore
        tempCurve.accentColor = MarketTheme.upColor
        tempCurve.showLiveDot = MarketRegion.cnSH.isTradingNow()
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

    private static func temperatureColor(for score: Int) -> UIColor {
        switch score {
        case 80...: return MarketTheme.upColor
        case 60 ..< 80: return UIColor(red: 0.96, green: 0.45, blue: 0.20, alpha: 1)
        case 40 ..< 60: return UIColor(red: 0.93, green: 0.62, blue: 0.16, alpha: 1)
        case 20 ..< 40: return UIColor(red: 0.25, green: 0.64, blue: 0.96, alpha: 1)
        default: return UIColor(red: 0.16, green: 0.52, blue: 0.95, alpha: 1)
        }
    }

    /// 实时市场温度（直接使用财联社实时情绪温度，随 5 秒轮询动态更新）
    private func effectiveLiveTemperature(ov: MarketOverviewSnapshot) -> Int {
        max(1, min(99, ov.sentimentScore))
    }

    /// 根据实时大盘走势与全市场涨跌分布动态生成「市场总览」副标题
    private func buildDynamicOverviewSummary(ov _: MarketOverviewSnapshot, upPct: Int) -> String {
        let cnIndices = (indicesByRegion["cn"] ?? []).prefix(3)
        let avgIdxPct: Double = cnIndices.isEmpty
            ? 0
            : cnIndices.map(\.changePercent).reduce(0, +) / Double(cnIndices.count)

        if upPct >= 75, avgIdxPct >= 0.4 {
            return "全市场普涨走强，多数股票都在涨 ›"
        }
        if upPct >= 58, avgIdxPct >= 0 {
            return "中证全指走高，多数股票上涨 ›"
        }
        if upPct >= 54, avgIdxPct < -0.15 {
            return "指数小幅回调，个股涨多跌少 ›"
        }
        if upPct <= 25, avgIdxPct <= -0.4 {
            return "中证全指普跌，多数股票都在跌 ›"
        }
        if upPct <= 44, avgIdxPct < 0 {
            return "中证全指下跌，多数股票都在跌 ›"
        }
        if upPct <= 44, avgIdxPct >= 0.15 {
            return "权重翻红护盘，个股跌多涨少 ›"
        }
        if abs(avgIdxPct) < 0.25 {
            return "指数窄幅震荡，个股涨跌互现 ›"
        }
        return avgIdxPct > 0 ? "指数震荡偏强，上涨占比\(upPct)% ›" : "指数震荡偏弱，上涨占比\(upPct)% ›"
    }

    /// 估算昨日收盘参考温度（用于在走势图中绘制昨日收盘虚线基准）
    private func yesterdayCloseTemperature() -> Int {
        let ov = liveOverview
        let total = max(1, ov.upTotal + ov.downTotal + ov.flatTotal)
        let baseUp = Double(ov.upTotal) / Double(total) * 100.0
        let cnIndices = (indicesByRegion["cn"] ?? []).prefix(3)
        let avgIdxPct: Double = cnIndices.isEmpty
            ? 0
            : cnIndices.map(\.changePercent).reduce(0, +) / Double(cnIndices.count)
        let est = baseUp - avgIdxPct * 6.0 + 4.0
        return max(20, min(80, Int(round(est))))
    }

    /// 基于上证指数真实分钟分时线，经平滑滤波后构建 09:30 到当前分钟的实时温度曲线（0~100℃）
    private func buildIntradayTemperatureSeries(currentScore: Int) -> [Double] {
        guard let minuteCloses = sparklinesById["sh000001"], minuteCloses.count >= 2 else {
            return [Double(currentScore)]
        }
        let shQuote = (indicesByRegion["cn"] ?? []).first(where: { $0.id == "sh000001" })
        let prevClose = (shQuote?.prevClose ?? 0) > 0 ? shQuote!.prevClose : minuteCloses[0]
        let lastClose = minuteCloses.last ?? prevClose
        let lastPct = prevClose > 0 ? (lastClose - prevClose) / prevClose * 100.0 : 0
        let sensitivity = 26.0
        let anchorOffset = Double(currentScore) - (50.0 + lastPct * sensitivity)
        let raw: [Double] = minuteCloses.map { price in
            let pct = prevClose > 0 ? (price - prevClose) / prevClose * 100.0 : 0
            return max(2.0, min(98.0, 50.0 + pct * sensitivity + anchorOffset))
        }
        // 3 点移动平均去除分钟级毛刺，保留真实日内起伏趋势，同时保持首尾端点准确
        guard raw.count >= 5 else { return raw }
        var smoothed = raw
        for i in 1 ..< (raw.count - 1) {
            smoothed[i] = (raw[i - 1] + raw[i] * 2.0 + raw[i + 1]) / 4.0
        }
        smoothed[smoothed.count - 1] = Double(currentScore)
        return smoothed
    }

    private func intradayProgress(for region: MarketRegion) -> CGFloat {
        if region.isMarketHoliday() { return 1.0 }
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
        ctrl.backgroundColor = StockDetailUI.translucentCardBg
        ctrl.layer.cornerRadius = 14
        ctrl.layer.borderWidth = 0.5
        ctrl.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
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
        let upRatio = max(0.08, min(0.84, CGFloat(ov.upTotal) / total))
        let downRatio = max(0.08, min(0.84, CGFloat(ov.downTotal) / total))

        let barContainer = UIView()
        barContainer.translatesAutoresizingMaskIntoConstraints = false
        barContainer.heightAnchor.constraint(equalToConstant: 9).isActive = true

        let upBar = UIView()
        upBar.backgroundColor = MarketTheme.upColor
        upBar.layer.cornerRadius = 4.5
        upBar.translatesAutoresizingMaskIntoConstraints = false

        let flatBar = UIView()
        flatBar.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.systemGray3
                : UIColor(red: 0.89, green: 0.90, blue: 0.92, alpha: 1)
        }
        flatBar.layer.cornerRadius = 4.5
        flatBar.translatesAutoresizingMaskIntoConstraints = false

        let downBar = UIView()
        downBar.backgroundColor = MarketTheme.downColor.withAlphaComponent(0.22)
        downBar.layer.cornerRadius = 4.5
        downBar.translatesAutoresizingMaskIntoConstraints = false

        barContainer.addSubview(upBar)
        barContainer.addSubview(flatBar)
        barContainer.addSubview(downBar)

        let upShare = upRatio / max(0.01, upRatio + downRatio)
        NSLayoutConstraint.activate([
            upBar.leadingAnchor.constraint(equalTo: barContainer.leadingAnchor),
            upBar.topAnchor.constraint(equalTo: barContainer.topAnchor),
            upBar.bottomAnchor.constraint(equalTo: barContainer.bottomAnchor),

            flatBar.leadingAnchor.constraint(equalTo: upBar.trailingAnchor, constant: 3),
            flatBar.topAnchor.constraint(equalTo: barContainer.topAnchor),
            flatBar.bottomAnchor.constraint(equalTo: barContainer.bottomAnchor),
            flatBar.widthAnchor.constraint(equalToConstant: 11),

            downBar.leadingAnchor.constraint(equalTo: flatBar.trailingAnchor, constant: 3),
            downBar.trailingAnchor.constraint(equalTo: barContainer.trailingAnchor),
            downBar.topAnchor.constraint(equalTo: barContainer.topAnchor),
            downBar.bottomAnchor.constraint(equalTo: barContainer.bottomAnchor),

            upBar.widthAnchor.constraint(equalTo: barContainer.widthAnchor, multiplier: upShare, constant: -17 * upShare),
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
        let deltaStr = isUp ? "放量+\(Int(ov.volumeDeltaYi))亿" : "缩量\(Int(ov.volumeDeltaYi))亿"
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
        arc.inflowRatio = 0.5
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
            if let best = defaults.max(by: { $0.1 < $1.1 }), best.1 > 0 {
                return "\(best.0)领涨"
            }
            return "大小盘平稳"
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

            let barH = max(8, CGFloat(abs(pct) / maxAbs) * 24)
            let bar = UIView()
            bar.backgroundColor = pct >= 0 ? MarketTheme.upColor : MarketTheme.downColor.withAlphaComponent(0.24)
            bar.layer.cornerRadius = 4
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
        headCtrl.addAction(UIAction { [weak self] _ in self?.presentThermometerSheet() }, for: .touchUpInside)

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
            self?.pushVC(MarketSectorRankingViewController())
        }

        let pills = makePillBar(["涨跌幅", "主力净流入"], selectedIndex: sectorByFlow ? 1 : 0) { [weak self] idx in
            guard let self else { return }
            self.sectorByFlow = idx == 1
            self.renderRegionBody()
            self.fetchRegionRankings()
        }

        let isPreOpen = MarketRegion.cnSH.isBeforeContinuousOpen()
        let body: UIView
        if isPreOpen {
            let emptyBox = UIView()
            emptyBox.translatesAutoresizingMaskIntoConstraints = false
            emptyBox.heightAnchor.constraint(equalToConstant: 126).isActive = true
            let emptyLbl = UILabel()
            emptyLbl.text = "暂未开盘，请稍等哟"
            emptyLbl.font = .systemFont(ofSize: 13.5, weight: .regular)
            emptyLbl.textColor = .secondaryLabel
            emptyLbl.textAlignment = .center
            emptyLbl.translatesAutoresizingMaskIntoConstraints = false
            emptyBox.addSubview(emptyLbl)
            NSLayoutConstraint.activate([
                emptyLbl.centerXAnchor.constraint(equalTo: emptyBox.centerXAnchor),
                emptyLbl.centerYAnchor.constraint(equalTo: emptyBox.centerYAnchor),
            ])
            body = emptyBox
        } else if !sectorByFlow {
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
                    tile.addAction(UIAction { [weak self] _ in self?.pushVC(CNSectorDetailViewController(sector: sec)) }, for: .touchUpInside)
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

    /// 3. 板块异动（默认收起展示最新一条真实异动，展开展示真实分时异动标注图，点击图或底部快讯行均进入「大盘异动」详情页）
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

        let openDetail: () -> Void = { [weak self] in
            guard let self else { return }
            let shQuote = (self.indicesByRegion["cn"] ?? []).first(where: { $0.id == "sh000001" })
            let shCloses = self.sparklinesById["sh000001"] ?? []
            self.pushVC(MarketMovementDetailViewController(
                events: self.liveMovements,
                shQuote: shQuote,
                shCloses: shCloses
            ))
        }

        let isPreOpen = MarketRegion.cnSH.isBeforeContinuousOpen()

        let stack = UIStackView(arrangedSubviews: [head])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        if sectorMoveExpanded {
            if isPreOpen {
                let emptyBox = UIView()
                emptyBox.translatesAutoresizingMaskIntoConstraints = false
                emptyBox.heightAnchor.constraint(equalToConstant: 148).isActive = true
                let emptyLbl = UILabel()
                emptyLbl.text = "9:30开盘，请稍等哟"
                emptyLbl.font = .systemFont(ofSize: 14, weight: .regular)
                emptyLbl.textColor = .secondaryLabel
                emptyLbl.textAlignment = .center
                emptyLbl.translatesAutoresizingMaskIntoConstraints = false
                emptyBox.addSubview(emptyLbl)
                NSLayoutConstraint.activate([
                    emptyLbl.centerXAnchor.constraint(equalTo: emptyBox.centerXAnchor),
                    emptyLbl.centerYAnchor.constraint(equalTo: emptyBox.centerYAnchor),
                ])
                stack.addArrangedSubview(emptyBox)
            } else {
                let chartCtrl = UIControl()
                let shQuote = (indicesByRegion["cn"] ?? []).first(where: { $0.id == "sh000001" })
                let shCloses = sparklinesById["sh000001"] ?? []
                let chart = MarketMovementChartView()
                chart.shCloses = shCloses
                chart.shPrevClose = shQuote?.prevClose ?? (shCloses.first ?? 0)
                chart.events = liveMovements
                chart.showPercentInPill = true
                chart.translatesAutoresizingMaskIntoConstraints = false
                chartCtrl.addSubview(chart)
                NSLayoutConstraint.activate([
                    chart.topAnchor.constraint(equalTo: chartCtrl.topAnchor),
                    chart.leadingAnchor.constraint(equalTo: chartCtrl.leadingAnchor),
                    chart.trailingAnchor.constraint(equalTo: chartCtrl.trailingAnchor),
                    chart.bottomAnchor.constraint(equalTo: chartCtrl.bottomAnchor),
                    chart.heightAnchor.constraint(equalToConstant: 176),
                ])
                chartCtrl.addAction(UIAction { _ in openDetail() }, for: .touchUpInside)
                stack.addArrangedSubview(chartCtrl)
            }
        }

        // 底部最新一条真实异动行（蓝点 + 时间 + 快讯正文省略 + 右侧浅灰板块涨跌胶囊），点击打开「大盘异动」
        let rowCtrl = UIControl()
        let dot = UIView()
        dot.backgroundColor = UIColor(red: 0.09, green: 0.47, blue: 1.0, alpha: 1)
        dot.layer.cornerRadius = 2.5
        dot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 5),
            dot.heightAnchor.constraint(equalToConstant: 5),
        ])

        let txt = UILabel()
        txt.font = .systemFont(ofSize: 13.5)
        txt.textColor = .label
        txt.lineBreakMode = .byTruncatingTail
        txt.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let tagBox = UIView()
        tagBox.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? MarketTheme.softFill
                : UIColor(red: 0.96, green: 0.965, blue: 0.973, alpha: 1)
        }
        tagBox.layer.cornerRadius = 4
        tagBox.isUserInteractionEnabled = false

        let tagNameLbl = UILabel()
        tagNameLbl.font = .systemFont(ofSize: 12)
        tagNameLbl.textColor = .secondaryLabel
        tagNameLbl.setContentHuggingPriority(.required, for: .horizontal)
        tagNameLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let tagPctLbl = UILabel()
        tagPctLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        tagPctLbl.setContentHuggingPriority(.required, for: .horizontal)
        tagPctLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        if isPreOpen {
            dot.backgroundColor = .tertiaryLabel
            txt.text = "暂无异动"
            txt.textColor = .secondaryLabel
            tagBox.isHidden = true
        } else if let latest = liveMovements.first {
            txt.text = "\(latest.timeText) \(latest.content)"
            tagNameLbl.text = latest.sectorName
            tagPctLbl.text = MarketTheme.formatPercent(latest.sectorChangePercent)
            tagPctLbl.textColor = MarketTheme.changeColor(for: latest.sectorChangePercent)
        } else {
            txt.text = "正在加载盘中板块异动…"
            txt.textColor = .tertiaryLabel
            tagBox.isHidden = true
        }

        let tagStack = UIStackView(arrangedSubviews: [tagNameLbl, tagPctLbl])
        tagStack.axis = .horizontal
        tagStack.alignment = .center
        tagStack.spacing = 6
        tagStack.translatesAutoresizingMaskIntoConstraints = false
        tagBox.addSubview(tagStack)
        NSLayoutConstraint.activate([
            tagStack.topAnchor.constraint(equalTo: tagBox.topAnchor, constant: 4),
            tagStack.leadingAnchor.constraint(equalTo: tagBox.leadingAnchor, constant: 7),
            tagStack.trailingAnchor.constraint(equalTo: tagBox.trailingAnchor, constant: -7),
            tagStack.bottomAnchor.constraint(equalTo: tagBox.bottomAnchor, constant: -4),
        ])

        let rowStack = UIStackView(arrangedSubviews: [dot, txt, tagBox])
        rowStack.axis = .horizontal
        rowStack.alignment = .center
        rowStack.spacing = 6
        rowStack.isUserInteractionEnabled = false
        rowStack.translatesAutoresizingMaskIntoConstraints = false
        rowCtrl.addSubview(rowStack)
        pin(rowStack, in: rowCtrl, inset: 2)
        rowCtrl.addAction(UIAction { _ in openDetail() }, for: .touchUpInside)
        stack.addArrangedSubview(rowCtrl)

        card.addSubview(stack)
        pin(stack, in: card, inset: 12)
        return card
    }

    /// 4. 沪深京股票排行（5榜 + 仅展示沪深主板圆形勾选框与 ⓘ 深色气泡提示 + 3列6条 + 查看更多排行 ›）
    private func buildCNStockRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel()
        title.text = "股票排行"
        title.font = .systemFont(ofSize: 16, weight: .bold)

        let pills = makePillBar(["涨幅榜", "跌幅榜", "人气榜", "涨速榜", "换手率"], selectedIndex: cnRankTab) { [weak self] idx in
            guard let self, self.cnRankTab != idx else { return }
            self.cnRankTab = idx
            self.fetchCNStockRankingOnly()
        }

        // 圆形勾选框 + 「仅展示沪深主板股票」 + ⓘ 气泡提示按钮（严格对齐图 5 & 图 6）
        let checkCtrl = UIControl()
        let circleView = UIImageView()
        let symCfg = UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        circleView.image = UIImage(
            systemName: cnMainBoardOnly ? "checkmark.circle.fill" : "circle",
            withConfiguration: symCfg
        )
        circleView.tintColor = cnMainBoardOnly ? MarketTheme.primaryColor : .tertiaryLabel
        circleView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            circleView.widthAnchor.constraint(equalToConstant: 16),
            circleView.heightAnchor.constraint(equalToConstant: 16),
        ])

        let checkLbl = UILabel()
        checkLbl.text = "仅展示沪深主板股票"
        checkLbl.font = .systemFont(ofSize: 13)
        checkLbl.textColor = .secondaryLabel

        let checkInner = UIStackView(arrangedSubviews: [circleView, checkLbl])
        checkInner.axis = .horizontal
        checkInner.alignment = .center
        checkInner.spacing = 6
        checkInner.isUserInteractionEnabled = false
        checkInner.translatesAutoresizingMaskIntoConstraints = false
        checkCtrl.addSubview(checkInner)
        pin(checkInner, in: checkCtrl, inset: 0)
        checkCtrl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.cnMainBoardOnly.toggle()
            self.fetchCNStockRankingOnly()
        }, for: .touchUpInside)

        let infoBtn = UIButton(type: .system)
        infoBtn.setImage(
            UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .light)),
            for: .normal
        )
        infoBtn.tintColor = .tertiaryLabel
        infoBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            infoBtn.widthAnchor.constraint(equalToConstant: 20),
            infoBtn.heightAnchor.constraint(equalToConstant: 20),
        ])
        infoBtn.addAction(UIAction { [weak self, weak infoBtn] _ in
            guard let self, let anchor = infoBtn else { return }
            self.showFilterTooltip(
                text: "普通账户通常仅可交易沪深主板股票，其他板块的权限需要单独开通",
                from: anchor
            )
        }, for: .touchUpInside)

        let filterRow = UIStackView(arrangedSubviews: [checkCtrl, infoBtn, UIView()])
        filterRow.axis = .horizontal
        filterRow.alignment = .center
        filterRow.spacing = 2

        // 3 列表头：名称（左）/ 涨跌幅（中右）/ 最新价（右）
        let headerRow = UIView()
        let hName = UILabel(); hName.text = "名称"; hName.font = .systemFont(ofSize: 12); hName.textColor = .tertiaryLabel
        let hPct = UILabel(); hPct.text = "涨跌幅"; hPct.font = .systemFont(ofSize: 12); hPct.textColor = .tertiaryLabel; hPct.textAlignment = .right
        let hPrice = UILabel(); hPrice.text = "最新价"; hPrice.font = .systemFont(ofSize: 12); hPrice.textColor = .tertiaryLabel; hPrice.textAlignment = .right
        for v in [hName, hPct, hPrice] {
            v.translatesAutoresizingMaskIntoConstraints = false
            headerRow.addSubview(v)
        }
        NSLayoutConstraint.activate([
            headerRow.heightAnchor.constraint(equalToConstant: 20),
            hName.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor),
            hName.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPrice.trailingAnchor.constraint(equalTo: headerRow.trailingAnchor),
            hPrice.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPrice.widthAnchor.constraint(equalToConstant: 78),
            hPct.trailingAnchor.constraint(equalTo: hPrice.leadingAnchor, constant: -10),
            hPct.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPct.widthAnchor.constraint(equalToConstant: 88),
        ])

        let stack = UIStackView(arrangedSubviews: [title, pills, filterRow, headerRow])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        if isCNRankLoading {
            stack.addArrangedSubview(makeRankingLoadingPlaceholder())
        } else {
            for q in liveCNStocks.prefix(6) {
                let row = UIControl()
                let nameLbl = UILabel()
                nameLbl.text = q.name
                nameLbl.font = .systemFont(ofSize: 15, weight: .medium)
                nameLbl.textColor = .label
                nameLbl.lineBreakMode = .byTruncatingTail

                let codeLbl = UILabel()
                codeLbl.text = q.code
                codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                codeLbl.textColor = .tertiaryLabel

                let codeRow = MarketTheme.makeCodeRow(for: q, codeLabel: codeLbl)
                let leftCol = UIStackView(arrangedSubviews: [nameLbl, codeRow])
                leftCol.axis = .vertical
                leftCol.spacing = 3
                leftCol.isUserInteractionEnabled = false
                leftCol.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(leftCol)

                let col = MarketTheme.changeColor(for: q.changePercent)
                let pctLbl = UILabel()
                pctLbl.text = MarketTheme.formatPercent(q.changePercent)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
                pctLbl.textColor = col
                pctLbl.textAlignment = .right
                pctLbl.isUserInteractionEnabled = false
                pctLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(pctLbl)

                let priceLbl = UILabel()
                priceLbl.text = String(format: "%.2f", q.price)
                priceLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
                priceLbl.textColor = col
                priceLbl.textAlignment = .right
                priceLbl.isUserInteractionEnabled = false
                priceLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(priceLbl)

                NSLayoutConstraint.activate([
                    row.heightAnchor.constraint(equalToConstant: 46),
                    priceLbl.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                    priceLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    priceLbl.widthAnchor.constraint(equalToConstant: 78),
                    pctLbl.trailingAnchor.constraint(equalTo: priceLbl.leadingAnchor, constant: -10),
                    pctLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    pctLbl.widthAnchor.constraint(equalToConstant: 88),
                    leftCol.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                    leftCol.trailingAnchor.constraint(lessThanOrEqualTo: pctLbl.leadingAnchor, constant: -8),
                    leftCol.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                ])
                row.addAction(UIAction { [weak self] _ in self?.openStockDetail(q) }, for: .touchUpInside)
                stack.addArrangedSubview(row)
            }
        }

        let moreBtn = UIButton(type: .system)
        moreBtn.setTitle("查看更多排行 ›", for: .normal)
        moreBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .regular)
        moreBtn.setTitleColor(.secondaryLabel, for: .normal)
        moreBtn.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let curTab = cnRankTab
        let curMainOnly = cnMainBoardOnly
        moreBtn.addAction(UIAction { [weak self] _ in
            self?.pushVC(MarketCNRankingViewController(tabIndex: curTab, mainBoardOnly: curMainOnly))
        }, for: .touchUpInside)
        stack.addArrangedSubview(moreBtn)

        card.addSubview(stack)
        pin(stack, in: card, inset: 14)
        return card
    }

    /// 深色气泡提示（上方小三角指向 ⓘ 图标 + 白色说明文字 + 右侧 ✕ 关闭）
    private func showFilterTooltip(text: String, from anchor: UIView) {
        view.viewWithTag(99210)?.removeFromSuperview()

        let overlay = UIControl(frame: view.bounds)
        overlay.tag = 99210
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        overlay.addAction(UIAction { [weak overlay] _ in
            UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }, for: .touchUpInside)
        view.addSubview(overlay)

        let anchorRect = anchor.convert(anchor.bounds, to: view)
        let bubbleW: CGFloat = min(264, view.bounds.width - 32)
        let bubbleX = max(16, min(view.bounds.width - bubbleW - 16, anchorRect.midX - bubbleW * 0.45))
        let bubbleTop = anchorRect.maxY + 4

        let bubble = MainBoardTooltipBubbleView(
            text: text,
            arrowCenterX: max(22, min(bubbleW - 22, anchorRect.midX - bubbleX))
        )
        bubble.onClose = { [weak overlay] in
            UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }
        bubble.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(bubble)
        NSLayoutConstraint.activate([
            bubble.topAnchor.constraint(equalTo: overlay.topAnchor, constant: bubbleTop),
            bubble.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: bubbleX),
            bubble.widthAnchor.constraint(equalToConstant: bubbleW),
        ])

        overlay.alpha = 0
        UIView.animate(withDuration: 0.18) { overlay.alpha = 1 }
    }

    /// 5. ETF 排行（5榜 + 相同指数过滤圆形勾选框与 ⓘ 深色气泡提示 + 3列6条 + 查看更多排行 ›）
    private func buildCNETFRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel()
        title.text = "ETF排行"
        title.font = .systemFont(ofSize: 16, weight: .bold)

        let pills = makePillBar(["涨幅榜", "跌幅榜", "人气榜", "涨速榜", "溢价率"], selectedIndex: etfRankTab) { [weak self] idx in
            guard let self, self.etfRankTab != idx else { return }
            self.etfRankTab = idx
            self.fetchETFRankingOnly()
        }

        // 相同指数过滤（圆形勾选框 + 文字 + 小号 ⓘ 提示图标）
        let checkCtrl = UIControl()
        let circleView = UIView()
        circleView.layer.cornerRadius = 8
        circleView.layer.borderWidth = etfDedupIndex ? 0 : 1.2
        circleView.layer.borderColor = UIColor.systemGray3.cgColor
        circleView.backgroundColor = etfDedupIndex ? MarketTheme.primaryColor : .clear
        circleView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            circleView.widthAnchor.constraint(equalToConstant: 16),
            circleView.heightAnchor.constraint(equalToConstant: 16),
        ])
        if etfDedupIndex {
            let checkIcon = UIImageView(image: UIImage(
                systemName: "checkmark",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .bold)
            ))
            checkIcon.tintColor = .white
            checkIcon.translatesAutoresizingMaskIntoConstraints = false
            circleView.addSubview(checkIcon)
            NSLayoutConstraint.activate([
                checkIcon.centerXAnchor.constraint(equalTo: circleView.centerXAnchor),
                checkIcon.centerYAnchor.constraint(equalTo: circleView.centerYAnchor),
            ])
        }

        let checkLbl = UILabel()
        checkLbl.text = "相同指数过滤"
        checkLbl.font = .systemFont(ofSize: 13)
        checkLbl.textColor = .secondaryLabel

        let checkInner = UIStackView(arrangedSubviews: [circleView, checkLbl])
        checkInner.axis = .horizontal
        checkInner.alignment = .center
        checkInner.spacing = 6
        checkInner.isUserInteractionEnabled = false
        checkInner.translatesAutoresizingMaskIntoConstraints = false
        checkCtrl.addSubview(checkInner)
        pin(checkInner, in: checkCtrl, inset: 0)
        checkCtrl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.etfDedupIndex.toggle()
            self.fetchETFRankingOnly()
        }, for: .touchUpInside)

        let infoBtn = UIButton(type: .system)
        infoBtn.setImage(
            UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .light)),
            for: .normal
        )
        infoBtn.tintColor = .tertiaryLabel
        infoBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            infoBtn.widthAnchor.constraint(equalToConstant: 20),
            infoBtn.heightAnchor.constraint(equalToConstant: 20),
        ])
        infoBtn.addAction(UIAction { [weak self, weak infoBtn] _ in
            guard let self, let anchor = infoBtn else { return }
            self.showFilterTooltip(
                text: "勾选后跟踪同一指数的 ETF 仅展示规模最大的一只",
                from: anchor
            )
        }, for: .touchUpInside)

        let filterRow = UIStackView(arrangedSubviews: [checkCtrl, infoBtn, UIView()])
        filterRow.axis = .horizontal
        filterRow.alignment = .center
        filterRow.spacing = 2

        // 3 列表头：名称（左）/ 涨跌幅（中右）/ 最新价（右）
        let headerRow = UIView()
        let hName = UILabel(); hName.text = "名称"; hName.font = .systemFont(ofSize: 12); hName.textColor = .tertiaryLabel
        let hPct = UILabel(); hPct.text = "涨跌幅"; hPct.font = .systemFont(ofSize: 12); hPct.textColor = .tertiaryLabel; hPct.textAlignment = .right
        let hPrice = UILabel(); hPrice.text = "最新价"; hPrice.font = .systemFont(ofSize: 12); hPrice.textColor = .tertiaryLabel; hPrice.textAlignment = .right
        for v in [hName, hPct, hPrice] {
            v.translatesAutoresizingMaskIntoConstraints = false
            headerRow.addSubview(v)
        }
        NSLayoutConstraint.activate([
            headerRow.heightAnchor.constraint(equalToConstant: 20),
            hName.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor),
            hName.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPrice.trailingAnchor.constraint(equalTo: headerRow.trailingAnchor),
            hPrice.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPrice.widthAnchor.constraint(equalToConstant: 78),
            hPct.trailingAnchor.constraint(equalTo: hPrice.leadingAnchor, constant: -10),
            hPct.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPct.widthAnchor.constraint(equalToConstant: 88),
        ])

        let stack = UIStackView(arrangedSubviews: [title, pills, filterRow, headerRow])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        if isETFRankLoading {
            stack.addArrangedSubview(makeRankingLoadingPlaceholder())
        } else {
            for q in liveCNETFs.prefix(6) {
                let row = UIControl()
                let nameLbl = UILabel()
                nameLbl.text = q.name
                nameLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
                nameLbl.textColor = .label
                nameLbl.numberOfLines = 0
                nameLbl.lineBreakMode = .byWordWrapping

                let codeLbl = UILabel()
                codeLbl.text = q.code
                codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                codeLbl.textColor = .tertiaryLabel

                let codeRow = MarketTheme.makeCodeRow(for: q, codeLabel: codeLbl)
                let leftCol = UIStackView(arrangedSubviews: [nameLbl, codeRow])
                leftCol.axis = .vertical
                leftCol.spacing = 3
                leftCol.isUserInteractionEnabled = false
                leftCol.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(leftCol)

                let col = MarketTheme.changeColor(for: q.changePercent)
                let pctLbl = UILabel()
                pctLbl.text = MarketTheme.formatPercent(q.changePercent)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
                pctLbl.textColor = col
                pctLbl.textAlignment = .right
                pctLbl.isUserInteractionEnabled = false
                pctLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(pctLbl)

                let priceLbl = UILabel()
                priceLbl.text = String(format: "%.3f", q.price)
                priceLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
                priceLbl.textColor = col
                priceLbl.textAlignment = .right
                priceLbl.isUserInteractionEnabled = false
                priceLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(priceLbl)

                NSLayoutConstraint.activate([
                    row.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
                    priceLbl.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                    priceLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    priceLbl.widthAnchor.constraint(equalToConstant: 72),
                    pctLbl.trailingAnchor.constraint(equalTo: priceLbl.leadingAnchor, constant: -8),
                    pctLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    pctLbl.widthAnchor.constraint(equalToConstant: 82),
                    leftCol.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                    leftCol.trailingAnchor.constraint(lessThanOrEqualTo: pctLbl.leadingAnchor, constant: -8),
                    leftCol.topAnchor.constraint(equalTo: row.topAnchor, constant: 6),
                    leftCol.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -6),
                ])
                row.addAction(UIAction { [weak self] _ in self?.openStockDetail(q) }, for: .touchUpInside)
                stack.addArrangedSubview(row)
            }
        }

        let moreBtn = UIButton(type: .system)
        moreBtn.setTitle("查看更多排行 ›", for: .normal)
        moreBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .regular)
        moreBtn.setTitleColor(.secondaryLabel, for: .normal)
        moreBtn.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let curTab = etfRankTab
        let curDedup = etfDedupIndex
        moreBtn.addAction(UIAction { [weak self] _ in
            self?.pushVC(MarketETFRankingViewController(initialTab: curTab, dedupIndex: curDedup))
        }, for: .touchUpInside)
        stack.addArrangedSubview(moreBtn)

        card.addSubview(stack)
        pin(stack, in: card, inset: 14)
        return card
    }

    private func fetchCNStockRankingOnly() {
        cnRankReqID += 1
        let reqID = cnRankReqID
        isCNRankLoading = true
        renderRegionBody()
        MarketService.shared.fetchLiveCNStockRanking(tabIndex: cnRankTab, mainBoardOnly: cnMainBoardOnly) { [weak self] list in
            guard let self, self.cnRankReqID == reqID else { return }
            self.liveCNStocks = list
            self.isCNRankLoading = false
            self.renderRegionBody()
        }
    }

    private func fetchETFRankingOnly() {
        etfRankReqID += 1
        let reqID = etfRankReqID
        isETFRankLoading = true
        renderRegionBody()
        MarketService.shared.fetchLiveCNETFRanking(tabIndex: etfRankTab, dedupIndex: etfDedupIndex) { [weak self] list in
            guard let self, self.etfRankReqID == reqID else { return }
            self.liveCNETFs = list
            self.isETFRankLoading = false
            self.renderRegionBody()
        }
    }

    private func fetchHKRankingOnly() {
        hkRankReqID += 1
        let reqID = hkRankReqID
        isHKRankLoading = true
        renderRegionBody()
        MarketService.shared.fetchLiveHKStockRanking(tabIndex: hkRankTab) { [weak self] list in
            guard let self, self.hkRankReqID == reqID else { return }
            self.liveHKStocks = list
            self.isHKRankLoading = false
            self.renderRegionBody()
            self.persistHomeCache()
        }
    }

    private func makeRankingLoadingPlaceholder() -> UIView {
        let box = UIView()
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.startAnimating()
        let lbl = UILabel()
        lbl.text = "加载中…"
        lbl.font = .systemFont(ofSize: 12.5)
        lbl.textColor = .tertiaryLabel
        let hStack = UIStackView(arrangedSubviews: [spinner, lbl])
        hStack.axis = .horizontal
        hStack.alignment = .center
        hStack.spacing = 8
        hStack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(hStack)
        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(equalToConstant: 140),
            hStack.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            hStack.centerYAnchor.constraint(equalTo: box.centerYAnchor),
        ])
        return box
    }

    /// 6. 港股排行（4 Tab 同列：名称 / 最新价 / 涨跌幅，每页展示 8 条 + 底部「查看更多排行 ›」）
    private func buildHKRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel()
        title.text = "港股股票排行"
        title.font = .systemFont(ofSize: 16, weight: .bold)

        let pills = makePillBar(["涨幅榜", "跌幅榜", "AH股", "港股通"], selectedIndex: hkRankTab) { [weak self] idx in
            guard let self, self.hkRankTab != idx else { return }
            self.hkRankTab = idx
            self.fetchHKRankingOnly()
        }

        // 3 列表头：名称（左）/ 最新价（中右）/ 涨跌幅（右）
        let headerRow = UIView()
        let hName = UILabel(); hName.text = "名称"; hName.font = .systemFont(ofSize: 12); hName.textColor = .tertiaryLabel
        let hPrice = UILabel(); hPrice.text = "最新价"; hPrice.font = .systemFont(ofSize: 12); hPrice.textColor = .tertiaryLabel; hPrice.textAlignment = .right
        let hPct = UILabel(); hPct.text = "涨跌幅"; hPct.font = .systemFont(ofSize: 12); hPct.textColor = .tertiaryLabel; hPct.textAlignment = .right
        for v in [hName, hPrice, hPct] {
            v.translatesAutoresizingMaskIntoConstraints = false
            headerRow.addSubview(v)
        }
        NSLayoutConstraint.activate([
            headerRow.heightAnchor.constraint(equalToConstant: 20),
            hName.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor),
            hName.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPct.trailingAnchor.constraint(equalTo: headerRow.trailingAnchor),
            hPct.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPct.widthAnchor.constraint(equalToConstant: 88),
            hPrice.trailingAnchor.constraint(equalTo: hPct.leadingAnchor, constant: -10),
            hPrice.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPrice.widthAnchor.constraint(equalToConstant: 82),
        ])

        let stack = UIStackView(arrangedSubviews: [title, pills, headerRow])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        if isHKRankLoading {
            stack.addArrangedSubview(makeRankingLoadingPlaceholder())
        } else {
            for item in liveHKStocks.prefix(8) {
                let q = item.quote
                let row = UIControl()
                let nameLbl = UILabel()
                nameLbl.text = q.name
                nameLbl.font = .systemFont(ofSize: 15, weight: .medium)
                nameLbl.textColor = .label
                nameLbl.lineBreakMode = .byTruncatingTail

                let badgeLbl = UILabel()
                badgeLbl.text = "HK"
                badgeLbl.font = .systemFont(ofSize: 9.5, weight: .semibold)
                badgeLbl.textColor = UIColor(red: 0.94, green: 0.49, blue: 0.14, alpha: 1)
                badgeLbl.backgroundColor = UIColor(red: 0.94, green: 0.49, blue: 0.14, alpha: 0.12)
                badgeLbl.layer.cornerRadius = 3
                badgeLbl.clipsToBounds = true
                badgeLbl.textAlignment = .center
                badgeLbl.translatesAutoresizingMaskIntoConstraints = false
                badgeLbl.widthAnchor.constraint(equalToConstant: 20).isActive = true
                badgeLbl.heightAnchor.constraint(equalToConstant: 14).isActive = true

                let codeLbl = UILabel()
                codeLbl.text = q.code
                codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                codeLbl.textColor = .tertiaryLabel

                let subRow = UIStackView(arrangedSubviews: [badgeLbl, codeLbl, UIView()])
                subRow.axis = .horizontal
                subRow.alignment = .center
                subRow.spacing = 4

                let leftCol = UIStackView(arrangedSubviews: [nameLbl, subRow])
                leftCol.axis = .vertical
                leftCol.spacing = 3
                leftCol.isUserInteractionEnabled = false
                leftCol.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(leftCol)

                let col = MarketTheme.changeColor(for: q.changePercent)
                let priceLbl = UILabel()
                priceLbl.text = String(format: "%.3f", q.price)
                priceLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
                priceLbl.textColor = col
                priceLbl.textAlignment = .right
                priceLbl.isUserInteractionEnabled = false
                priceLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(priceLbl)

                let pctLbl = UILabel()
                pctLbl.text = MarketTheme.formatPercent(q.changePercent)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
                pctLbl.textColor = col
                pctLbl.textAlignment = .right
                pctLbl.isUserInteractionEnabled = false
                pctLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(pctLbl)

                NSLayoutConstraint.activate([
                    row.heightAnchor.constraint(equalToConstant: 46),
                    pctLbl.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                    pctLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    pctLbl.widthAnchor.constraint(equalToConstant: 88),
                    priceLbl.trailingAnchor.constraint(equalTo: pctLbl.leadingAnchor, constant: -10),
                    priceLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    priceLbl.widthAnchor.constraint(equalToConstant: 82),
                    leftCol.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                    leftCol.trailingAnchor.constraint(lessThanOrEqualTo: priceLbl.leadingAnchor, constant: -8),
                    leftCol.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                ])
                row.addAction(UIAction { [weak self] _ in self?.openStockDetail(q) }, for: .touchUpInside)
                stack.addArrangedSubview(row)
            }
        }

        // 底部居中「查看更多排行 ›」（对齐图 6）
        let moreBtn = UIButton(type: .system)
        moreBtn.setTitle("查看更多排行 ›", for: .normal)
        moreBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .regular)
        moreBtn.setTitleColor(.secondaryLabel, for: .normal)
        moreBtn.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let currentTab = hkRankTab
        moreBtn.addAction(UIAction { [weak self] _ in
            self?.pushVC(MarketHKRankingViewController(tabIndex: currentTab))
        }, for: .touchUpInside)
        stack.addArrangedSubview(moreBtn)

        card.addSubview(stack)
        pin(stack, in: card, inset: 14)
        return card
    }

    private func fetchUSRankingOnly() {
        usRankReqID += 1
        let reqID = usRankReqID
        isUSRankLoading = true
        renderRegionBody()
        MarketService.shared.fetchLiveUSStockRanking(tabIndex: usRankTab) { [weak self] list in
            guard let self, self.usRankReqID == reqID else { return }
            self.liveUSStocks = list
            self.isUSRankLoading = false
            self.renderRegionBody()
        }
    }

    /// 7. 美股排行（3榜 + 相关ETF ⓘ 深色气泡提示 + 4列8条 + 查看更多排行 ›）
    private func buildUSRankingCard() -> UIView {
        let card = makeCard()
        let title = UILabel()
        title.text = "美股股票排行"
        title.font = .systemFont(ofSize: 16, weight: .bold)

        let pills = makePillBar(["热门成交榜", "市值榜", "中概股"], selectedIndex: usRankTab) { [weak self] idx in
            guard let self, self.usRankTab != idx else { return }
            self.usRankTab = idx
            self.fetchUSRankingOnly()
        }

        // 4 列表头：名称 / 成交额(或市值) / 涨跌幅 / 相关ETF ⓘ
        let headerRow = UIView()
        let hName = UILabel(); hName.text = "名称"; hName.font = .systemFont(ofSize: 12); hName.textColor = .tertiaryLabel
        let hCol2 = UILabel(); hCol2.text = (usRankTab == 1) ? "市值" : "成交额"; hCol2.font = .systemFont(ofSize: 12); hCol2.textColor = .tertiaryLabel; hCol2.textAlignment = .right
        let hPct = UILabel(); hPct.text = "涨跌幅"; hPct.font = .systemFont(ofSize: 12); hPct.textColor = .tertiaryLabel; hPct.textAlignment = .right

        let hEtfLbl = UILabel(); hEtfLbl.text = "相关ETF"; hEtfLbl.font = .systemFont(ofSize: 12); hEtfLbl.textColor = .tertiaryLabel
        let etfInfoBtn = UIButton(type: .system)
        etfInfoBtn.setImage(
            UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .light)),
            for: .normal
        )
        etfInfoBtn.tintColor = .tertiaryLabel
        etfInfoBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            etfInfoBtn.widthAnchor.constraint(equalToConstant: 18),
            etfInfoBtn.heightAnchor.constraint(equalToConstant: 18),
        ])
        etfInfoBtn.addAction(UIAction { [weak self, weak etfInfoBtn] _ in
            guard let self, let anchor = etfInfoBtn else { return }
            self.showFilterTooltip(text: "选择持有该股票占比最高的ETF作为关联ETF", from: anchor)
        }, for: .touchUpInside)

        let hEtfStack = UIStackView(arrangedSubviews: [hEtfLbl, etfInfoBtn])
        hEtfStack.axis = .horizontal
        hEtfStack.alignment = .center
        hEtfStack.spacing = 2

        for v in [hName, hCol2, hPct, hEtfStack] {
            v.translatesAutoresizingMaskIntoConstraints = false
            headerRow.addSubview(v)
        }
        NSLayoutConstraint.activate([
            headerRow.heightAnchor.constraint(equalToConstant: 20),
            hName.leadingAnchor.constraint(equalTo: headerRow.leadingAnchor),
            hName.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hEtfStack.trailingAnchor.constraint(equalTo: headerRow.trailingAnchor),
            hEtfStack.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPct.trailingAnchor.constraint(equalTo: headerRow.trailingAnchor, constant: -90),
            hPct.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hPct.widthAnchor.constraint(equalToConstant: 66),
            hCol2.trailingAnchor.constraint(equalTo: hPct.leadingAnchor, constant: -6),
            hCol2.centerYAnchor.constraint(equalTo: headerRow.centerYAnchor),
            hCol2.widthAnchor.constraint(equalToConstant: 76),
        ])

        let stack = UIStackView(arrangedSubviews: [title, pills, headerRow])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        if isUSRankLoading {
            stack.addArrangedSubview(makeRankingLoadingPlaceholder())
        } else {
            for item in liveUSStocks.prefix(8) {
                let q = item.quote
                let row = UIControl()
                let nameLbl = UILabel()
                nameLbl.text = q.name
                nameLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
                nameLbl.textColor = .label
                nameLbl.numberOfLines = 2
                nameLbl.lineBreakMode = .byTruncatingTail

                let badgeLbl = UILabel()
                badgeLbl.text = "US"
                badgeLbl.font = .systemFont(ofSize: 9.5, weight: .semibold)
                badgeLbl.textColor = .systemRed
                badgeLbl.backgroundColor = UIColor.systemRed.withAlphaComponent(0.12)
                badgeLbl.layer.cornerRadius = 3
                badgeLbl.clipsToBounds = true
                badgeLbl.textAlignment = .center
                badgeLbl.translatesAutoresizingMaskIntoConstraints = false
                badgeLbl.widthAnchor.constraint(equalToConstant: 20).isActive = true
                badgeLbl.heightAnchor.constraint(equalToConstant: 14).isActive = true

                let codeLbl = UILabel()
                codeLbl.text = q.code
                codeLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
                codeLbl.textColor = .tertiaryLabel

                let subRow = UIStackView(arrangedSubviews: [badgeLbl, codeLbl, UIView()])
                subRow.axis = .horizontal
                subRow.alignment = .center
                subRow.spacing = 4

                let leftCol = UIStackView(arrangedSubviews: [nameLbl, subRow])
                leftCol.axis = .vertical
                leftCol.spacing = 3
                leftCol.isUserInteractionEnabled = false
                leftCol.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(leftCol)

                let col2Lbl = UILabel()
                col2Lbl.text = item.volumeText
                col2Lbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
                col2Lbl.textColor = MarketTheme.upColor
                col2Lbl.textAlignment = .right
                col2Lbl.adjustsFontSizeToFitWidth = true
                col2Lbl.isUserInteractionEnabled = false
                col2Lbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(col2Lbl)

                let pctLbl = UILabel()
                pctLbl.text = MarketTheme.formatPercent(q.changePercent)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
                pctLbl.textColor = MarketTheme.changeColor(for: q.changePercent)
                pctLbl.textAlignment = .right
                pctLbl.adjustsFontSizeToFitWidth = true
                pctLbl.isUserInteractionEnabled = false
                pctLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(pctLbl)

                let etfLbl = UILabel()
                let hasETF = item.etfText != "-" && !item.etfText.isEmpty
                etfLbl.text = hasETF ? "\(item.etfText) ›" : "-"
                etfLbl.font = .systemFont(ofSize: 12, weight: .regular)
                etfLbl.textColor = .secondaryLabel
                etfLbl.textAlignment = .right
                etfLbl.numberOfLines = 2
                etfLbl.isUserInteractionEnabled = false
                etfLbl.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(etfLbl)

                NSLayoutConstraint.activate([
                    row.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
                    etfLbl.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                    etfLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    etfLbl.widthAnchor.constraint(equalToConstant: 84),
                    pctLbl.trailingAnchor.constraint(equalTo: etfLbl.leadingAnchor, constant: -6),
                    pctLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    pctLbl.widthAnchor.constraint(equalToConstant: 66),
                    col2Lbl.trailingAnchor.constraint(equalTo: pctLbl.leadingAnchor, constant: -6),
                    col2Lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                    col2Lbl.widthAnchor.constraint(equalToConstant: 76),
                    leftCol.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                    leftCol.trailingAnchor.constraint(lessThanOrEqualTo: col2Lbl.leadingAnchor, constant: -6),
                    leftCol.topAnchor.constraint(equalTo: row.topAnchor, constant: 6),
                    leftCol.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -6),
                ])
                row.addAction(UIAction { [weak self] _ in self?.openStockDetail(q) }, for: .touchUpInside)
                stack.addArrangedSubview(row)
            }
        }

        let moreBtn = UIButton(type: .system)
        moreBtn.setTitle("查看更多排行 ›", for: .normal)
        moreBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .regular)
        moreBtn.setTitleColor(.secondaryLabel, for: .normal)
        moreBtn.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let curTab = usRankTab
        moreBtn.addAction(UIAction { [weak self] _ in
            self?.pushVC(MarketUSRankingViewController(tabIndex: curTab))
        }, for: .touchUpInside)
        stack.addArrangedSubview(moreBtn)

        card.addSubview(stack)
        pin(stack, in: card, inset: 14)
        return card
    }

    // MARK: - 商品子页（对齐图2/图3 黄金实时卡片 + 贵金属 / 能源原油 / 全球外汇）

    private func fetchCommodityLiveData() {
        guard !isFetchingCommodity else { return }
        isFetchingCommodity = true

        let g = DispatchGroup()
        var latestMap: [String: CommodityLiveQuote] = [:]
        var latestPts: [CommodityIntradayPoint] = []

        g.enter()
        CommodityLiveService.shared.fetchAllQuotes { map in
            latestMap = map
            g.leave()
        }

        g.enter()
        CommodityLiveService.shared.fetchIntraday(sinaSymbol: "XAU") { pts in
            latestPts = pts
            g.leave()
        }

        g.notify(queue: .main) { [weak self] in
            guard let self else { return }
            self.isFetchingCommodity = false
            if !latestMap.isEmpty {
                self.commodityLiveMap = latestMap
                self.commodityQuotes = [
                    "gds_AU9999", "hf_XAU", "gds_AUTD", "nf_AU0", "hf_XAG", "nf_AG0",
                    "hf_CL", "hf_OIL", "nf_SC0",
                    "fx_susdcny", "fx_susdcnh", "DINIW", "fx_seurusd", "fx_sjpycny", "fx_shkdcny", "fx_sgbpcny",
                ].compactMap { latestMap[$0]?.quote }
            }
            if !latestPts.isEmpty {
                self.goldIntlPoints = latestPts
                self.goldDomesticPoints = latestPts
            }
            self.goldHeroCard.update(
                quotes: self.commodityLiveMap,
                domesticPoints: self.goldDomesticPoints,
                intlPoints: self.goldIntlPoints
            )
            if self.topMode == .commodity {
                self.renderCommodityBody()
            }
        }
    }

    private func renderCommodityBody() {
        commodityBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        // 首次加载且无实时数据时展示扫光骨架屏
        if commodityLiveMap.isEmpty {
            commodityBodyStack.addArrangedSubview(SkeletonPresets.commodityPage())
            fetchCommodityLiveData()
            return
        }

        // 1. 黄金实时卡片（收起态 3 奶油金小卡 / 展开态 国内金价·国际金价·门店金价 + 金色走势图）
        goldHeroCard.onOpenDetail = { [weak self] q in
            self?.openStockDetail(q)
        }
        goldHeroCard.onRefreshRequested = { [weak self] in
            self?.fetchCommodityLiveData()
        }
        goldHeroCard.update(
            quotes: commodityLiveMap,
            domesticPoints: goldDomesticPoints,
            intlPoints: goldIntlPoints
        )
        commodityBodyStack.addArrangedSubview(goldHeroCard)

        let sections: [(id: String, title: String, sub: String, keys: [String])] = [
            ("metals", "贵金属", "黄金 · 白银", ["gds_AU9999", "hf_XAU", "gds_AUTD", "nf_AU0", "hf_XAG", "nf_AG0"]),
            ("energy", "能源原油", "国际 · 国内", ["hf_CL", "hf_OIL", "nf_SC0"]),
            ("fx", "全球外汇", "实时汇率", ["fx_susdcny", "fx_susdcnh", "DINIW", "fx_seurusd", "fx_sjpycny", "fx_shkdcny", "fx_sgbpcny"]),
        ]

        for sec in sections {
            let orderedKeys = CommodityOrderStore.shared.orderedKeys(section: sec.id, defaults: sec.keys)
            let items = orderedKeys.compactMap { commodityLiveMap[$0] }
            guard !items.isEmpty else { continue }

            // 图6：标题字大一点、不用加粗、上方多空点，右侧「＋ 添加」入口
            let headWrap = UIView()
            let tLbl = UILabel()
            tLbl.text = sec.title
            tLbl.font = .systemFont(ofSize: 16.5, weight: .regular)
            tLbl.textColor = .label

            let addBtn = UIButton(type: .system)
            var aCfg = UIButton.Configuration.plain()
            aCfg.image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium))
            aCfg.imagePadding = 3
            aCfg.attributedTitle = AttributedString("添加", attributes: AttributeContainer([
                .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: MarketTheme.primaryColor,
            ]))
            aCfg.baseForegroundColor = MarketTheme.primaryColor
            aCfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 6, bottom: 4, trailing: 2)
            addBtn.configuration = aCfg
            addBtn.addAction(UIAction { [weak self] _ in
                self?.presentCommodityAddPicker(sectionId: sec.id)
            }, for: .touchUpInside)

            let hRow = UIStackView(arrangedSubviews: [tLbl, UIView(), addBtn])
            hRow.axis = .horizontal
            hRow.alignment = .center
            hRow.translatesAutoresizingMaskIntoConstraints = false
            headWrap.addSubview(hRow)
            NSLayoutConstraint.activate([
                hRow.topAnchor.constraint(equalTo: headWrap.topAnchor, constant: 12),
                hRow.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor, constant: -2),
                hRow.leadingAnchor.constraint(equalTo: headWrap.leadingAnchor, constant: 4),
                hRow.trailingAnchor.constraint(equalTo: headWrap.trailingAnchor, constant: -4),
            ])
            commodityBodyStack.addArrangedSubview(headWrap)

            let card = CommodityReorderableSectionCard(items: items)
            card.onTapItem = { [weak self] item in self?.openStockDetail(item.quote) }
            card.onOrderChanged = { newKeys in
                CommodityOrderStore.shared.saveOrder(section: sec.id, keys: newKeys)
            }
            card.onDeleteItem = { key in
                CommodityOrderStore.shared.deleteKey(section: sec.id, key: key)
            }
            commodityBodyStack.addArrangedSubview(card)
        }

        // 底部数据来源说明
        if let sample = commodityLiveMap["gds_AU9999"] ?? commodityLiveMap["hf_XAU"] {
            let foot = UILabel()
            foot.text = "行情来源：新浪财经实时数据 · 更新于 \(sample.updateTimeText)"
            foot.font = .systemFont(ofSize: 11)
            foot.textColor = .tertiaryLabel
            foot.textAlignment = .center
            commodityBodyStack.addArrangedSubview(foot)
        }
    }

    private func presentCommodityAddPicker(sectionId: String) {
        guard let meta = CommodityLiveService.sectionCatalog[sectionId] else { return }
        let picker = CommodityAddPickerViewController(
            sectionId: sectionId,
            titleText: "添加\(meta.title)",
            allKeys: meta.defaults + meta.extras,
            quotesMap: commodityLiveMap
        )
        picker.onChanged = { [weak self] in
            self?.renderCommodityBody()
        }
        let nav = UINavigationController(rootViewController: picker)
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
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
        v.backgroundColor = StockDetailUI.translucentCardBg
        v.layer.cornerRadius = 16
        v.layer.borderWidth = 0.5
        v.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        v.clipsToBounds = true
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
        let ov = liveOverview
        let total = max(1, ov.upTotal + ov.downTotal + ov.flatTotal)
        let upPct = Int(round(Double(ov.upTotal) / Double(total) * 100))
        let liveScore = effectiveLiveTemperature(ov: ov)
        let intraday = buildIntradayTemperatureSeries(currentScore: liveScore)
        let summary = buildDynamicOverviewSummary(ov: ov, upPct: upPct)
            .replacingOccurrences(of: " ›", with: "")
        let sheet = MarketThermometerSheetViewController(
            overview: ov,
            liveScore: liveScore,
            yesterdayScore: yesterdayCloseTemperature(),
            summaryText: summary,
            intradayScores: intraday
        )
        sheet.modalPresentationStyle = .overFullScreen
        present(sheet, animated: false)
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
        present(sheet, animated: false)
    }

    @objc private func toggleColorScheme() {
        MarketStore.shared.toggleColorScheme()
        let toast = MarketStore.shared.isGreenUp ? "已切换为绿涨红跌（国际）" : "已切换为红涨绿跌（中国）"
        let alert = UIAlertController(title: nil, message: toast, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { alert.dismiss(animated: true) }
    }

    @objc private func openWatchlist() { pushVC(MarketStockWatchlistViewController()) }
    @objc private func openFloatingMonitorManage() { pushVC(FloatingMonitorManageViewController()) }
    @objc private func openSearch() { pushVC(MarketSearchViewController()) }
    @objc private func openIndexManager() { pushVC(MarketIndexManagerViewController()) }
    private func openStockDetail(_ q: MarketQuote) {
        if q.isCNIndex {
            pushVC(CNIndexDetailViewController(quote: q))
        } else {
            pushVC(MarketStockDetailViewController(quote: q))
        }
    }
    private func pushVC(_ vc: UIViewController) { vc.hidesBottomBarWhenPushed = true; navigationController?.pushViewController(vc, animated: true) }
}

extension MarketHomeViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let offsetY = scrollView.contentOffset.y

        // 自定义三点跳动下拉刷新进度跟踪
        if pullRefreshHeader.state != .refreshing {
            let pullDistance = max(0, -offsetY)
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

        guard topMode == .stock else { return }

        // 下滑时让状态栏+导航栏+胶囊栏作为一体平滑过渡为清透浅白渐变，避免分层断痕
        let progress = max(0, min(1, offsetY / 44.0))
        pinnedHeaderCoverView.alpha = progress
    }

    func scrollViewDidEndDragging(_: UIScrollView, willDecelerate _: Bool) {
        if pullRefreshHeader.state == .ready {
            beginPullRefresh()
        }
    }
}

// MARK: - 自定义三点跳动下拉刷新头

final class MarketDotsRefreshHeaderView: UIView {
    static let headerHeight: CGFloat = 64
    static let triggerHeight: CGFloat = 58

    enum State {
        case idle
        case ready
        case refreshing
    }

    var state: State = .idle {
        didSet {
            guard oldValue != state else { return }
            updateForState()
        }
    }

    private var dots: [UIView] = []
    private let dotsStack = UIStackView()
    private let titleLabel = UILabel()
    private let vStack = UIStackView()
    private let dropView = WaterDropShapeView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false

        dotsStack.axis = .horizontal
        dotsStack.alignment = .center
        dotsStack.spacing = 6

        for _ in 0 ..< 3 {
            let dot = UIView()
            dot.backgroundColor = UIColor.secondaryLabel.withAlphaComponent(0.65)
            dot.layer.cornerRadius = 2.25
            dot.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 4.5),
                dot.heightAnchor.constraint(equalToConstant: 4.5),
            ])
            dots.append(dot)
            dotsStack.addArrangedSubview(dot)
        }

        titleLabel.text = "下拉刷新"
        titleLabel.font = .systemFont(ofSize: 12.5, weight: .regular)
        titleLabel.textColor = .secondaryLabel
        titleLabel.textAlignment = .center

        vStack.addArrangedSubview(dotsStack)
        vStack.addArrangedSubview(titleLabel)
        vStack.axis = .vertical
        vStack.alignment = .center
        vStack.spacing = 10
        vStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(vStack)

        dropView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(dropView)

        NSLayoutConstraint.activate([
            vStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            vStack.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 2),

            dropView.topAnchor.constraint(equalTo: topAnchor),
            dropView.leadingAnchor.constraint(equalTo: leadingAnchor),
            dropView.trailingAnchor.constraint(equalTo: trailingAnchor),
            dropView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        alpha = 0
        applyRefreshStyle()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyRefreshStyle),
            name: .appInteractionStyleDidChange,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func applyRefreshStyle() {
        let useCustom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        vStack.isHidden = useCustom
        dropView.isHidden = !useCustom
        if !useCustom {
            dropView.reset()
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func updatePullProgress(_ rawProgress: CGFloat) {
        guard state != .refreshing else { return }
        let p = max(0, min(1, rawProgress))
        if AppInteractionStyleManager.shared.refreshStyle.usesCustomShape {
            alpha = p > 0.02 ? 1 : 0
            dropView.setPullProgress(p)
        } else {
            alpha = p
            let scale = 0.72 + 0.28 * p
            for dot in dots {
                dot.transform = CGAffineTransform(scaleX: scale, y: scale)
            }
        }
    }

    private func updateForState() {
        let useCustom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        switch state {
        case .idle:
            stopBounceAnimation()
            titleLabel.text = "下拉刷新"
            if useCustom { dropView.reset() }
        case .ready:
            stopBounceAnimation()
            alpha = 1
            titleLabel.text = "松开刷新"
            if useCustom {
                dropView.setPullProgress(1.0)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        case .refreshing:
            alpha = 1
            titleLabel.text = "正在刷新"
            if useCustom {
                dropView.startRefreshingAnimation()
            } else {
                startBounceAnimation()
            }
        }
    }

    private func startBounceAnimation() {
        let now = CACurrentMediaTime()
        for (i, dot) in dots.enumerated() {
            dot.transform = .identity
            dot.layer.removeAnimation(forKey: "dotBounce")

            let bounce = CAKeyframeAnimation(keyPath: "transform.translation.y")
            bounce.values = [0, -5.5, 0, 0]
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
            opacity.values = [0.55, 1.0, 0.55, 0.55]
            opacity.keyTimes = [0, 0.28, 0.56, 1.0]
            opacity.duration = 0.78
            opacity.beginTime = now + Double(i) * 0.14
            opacity.repeatCount = .infinity
            opacity.isRemovedOnCompletion = false

            dot.layer.add(bounce, forKey: "dotBounce")
            dot.layer.add(opacity, forKey: "dotOpacity")
        }
    }

    private func stopBounceAnimation() {
        for dot in dots {
            dot.layer.removeAnimation(forKey: "dotBounce")
            dot.layer.removeAnimation(forKey: "dotOpacity")
        }
    }
}

// MARK: - 上滑吸顶一体清透渐变底板（贯穿状态栏 + 导航栏 + 胶囊栏）

private final class MarketScrolledHeaderCoverView: UIView {
    private let skyClip = MarketSkyHeaderBackdropView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true

        skyClip.isFullPageMode = true
        skyClip.translatesAutoresizingMaskIntoConstraints = false
        addSubview(skyClip)
        NSLayoutConstraint.activate([
            skyClip.topAnchor.constraint(equalTo: topAnchor),
            skyClip.leadingAnchor.constraint(equalTo: leadingAnchor),
            skyClip.trailingAnchor.constraint(equalTo: trailingAnchor),
            skyClip.heightAnchor.constraint(equalToConstant: UIScreen.main.bounds.height),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func syncSky(mood: MarketSkyMood, isFullPage: Bool, showsWeatherEffects: Bool) {
        skyClip.isFullPageMode = isFullPage
        skyClip.showsWeatherEffects = showsWeatherEffects
        skyClip.setMood(mood)
    }

    @objc func refreshAppearance() {
        skyClip.setNeedsLayout()
    }
}

// MarketSkyHeaderBackdropView 已独立至 ZhiXing/Market/MarketSkyHeaderBackdropView.swift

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
        let fillColor: UIColor = {
            switch score {
            case 80...: return MarketTheme.upColor
            case 60 ..< 80: return UIColor(red: 0.96, green: 0.45, blue: 0.20, alpha: 1)
            case 40 ..< 60: return UIColor(red: 0.93, green: 0.62, blue: 0.16, alpha: 1)
            case 20 ..< 40: return UIColor(red: 0.25, green: 0.64, blue: 0.96, alpha: 1)
            default: return UIColor(red: 0.16, green: 0.52, blue: 0.95, alpha: 1)
            }
        }()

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
    var series: [Double] = [] { didSet { setNeedsDisplay() } }
    var baselineScore: Int = 50 { didSet { setNeedsDisplay() } }
    var score: Int = 50 { didSet { setNeedsDisplay() } }
    var accentColor: UIColor = MarketTheme.upColor { didSet { setNeedsDisplay() } }
    var showLiveDot: Bool = true { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 40, rect.height > 28 else { return }
        let plotTop: CGFloat = 6
        let plotBottom = rect.height - 17
        let plotH = max(12, plotBottom - plotTop)

        // 计算真实分时横坐标进度（A 股全天 241 分钟）
        let pts = series.count >= 2 ? series : [Double(score), Double(score)]
        let totalSlots: CGFloat = max(240, CGFloat(pts.count - 1))
        let maxX = max(14, rect.width * min(1.0, CGFloat(pts.count - 1) / totalSlots))

        // 自适应纵轴区间（包含昨日收盘基准线与当日最高/最低），让盘中曲线趋势清晰自然
        let minVal = min(pts.min() ?? Double(score), Double(baselineScore))
        let maxVal = max(pts.max() ?? Double(score), Double(baselineScore))
        let pad = max(8.0, (maxVal - minVal) * 0.28)
        let yLow = max(0.0, minVal - pad)
        let yHigh = min(100.0, maxVal + pad)
        let ySpan = max(18.0, yHigh - yLow)

        func yFor(_ val: Double) -> CGFloat {
            let norm = CGFloat((val - yLow) / ySpan)
            return plotBottom - plotH * max(0.06, min(0.94, norm))
        }

        // 昨日收盘温度水平参考虚线
        let baseY = yFor(Double(baselineScore))
        let dash = UIBezierPath()
        dash.move(to: CGPoint(x: 0, y: baseY))
        dash.addLine(to: CGPoint(x: rect.width, y: baseY))
        dash.setLineDash([3, 3], count: 2, phase: 0)
        UIColor.separator.withAlphaComponent(0.55).setStroke()
        dash.lineWidth = 0.8
        dash.stroke()

        let linePath = UIBezierPath()
        let fillPath = UIBezierPath()
        var lastPt = CGPoint(x: maxX, y: baseY)

        for (i, val) in pts.enumerated() {
            let x = maxX * CGFloat(i) / CGFloat(max(1, pts.count - 1))
            let y = yFor(val)
            let pt = CGPoint(x: x, y: y)
            if i == 0 {
                linePath.move(to: pt)
                fillPath.move(to: CGPoint(x: x, y: plotBottom))
                fillPath.addLine(to: pt)
            } else {
                linePath.addLine(to: pt)
                fillPath.addLine(to: pt)
            }
            lastPt = pt
        }
        fillPath.addLine(to: CGPoint(x: lastPt.x, y: plotBottom))
        fillPath.close()

        // 线下方柔和浅红渐变填充
        if let ctx = UIGraphicsGetCurrentContext() {
            ctx.saveGState()
            fillPath.addClip()
            let colors = [
                accentColor.withAlphaComponent(0.14).cgColor,
                accentColor.withAlphaComponent(0.0).cgColor,
            ] as CFArray
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0.0, 1.0]
            ) {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: plotTop),
                    end: CGPoint(x: 0, y: plotBottom),
                    options: []
                )
            }
            ctx.restoreGState()
        }

        accentColor.setStroke()
        linePath.lineWidth = 1.6
        linePath.lineJoinStyle = .round
        linePath.lineCapStyle = .round
        linePath.stroke()

        // 末端发光红点（仅交易时段显示，已收盘后隐藏）
        if showLiveDot {
            let halo = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 6.5, y: lastPt.y - 6.5, width: 13, height: 13))
            accentColor.withAlphaComponent(0.20).setFill()
            halo.fill()

            let dot = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 3.2, y: lastPt.y - 3.2, width: 6.4, height: 6.4))
            accentColor.setFill()
            dot.fill()
        }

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

/// 沪深主板提示深色气泡（上方三角指向 ⓘ 图标 + 白色文案 + 右侧 ✕ 关闭，对齐图 6）
final class MainBoardTooltipBubbleView: UIView {
    var onClose: (() -> Void)?
    private let arrowCenterX: CGFloat
    private let arrowHeight: CGFloat = 7
    private let bubbleFill = UIColor(red: 0.30, green: 0.31, blue: 0.33, alpha: 0.96)

    init(text: String, arrowCenterX: CGFloat) {
        self.arrowCenterX = arrowCenterX
        super.init(frame: .zero)
        backgroundColor = .clear

        let para = NSMutableParagraphStyle()
        para.lineSpacing = 4
        let lbl = UILabel()
        lbl.attributedText = NSAttributedString(
            string: text,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .regular),
                .foregroundColor: UIColor.white,
                .paragraphStyle: para,
            ]
        )
        lbl.numberOfLines = 0

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)),
            for: .normal
        )
        closeBtn.tintColor = UIColor.white.withAlphaComponent(0.65)
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            closeBtn.widthAnchor.constraint(equalToConstant: 24),
            closeBtn.heightAnchor.constraint(equalToConstant: 24),
        ])
        closeBtn.addAction(UIAction { [weak self] _ in self?.onClose?() }, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [lbl, closeBtn])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: arrowHeight + 12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let bodyRect = CGRect(x: 0, y: arrowHeight, width: rect.width, height: max(1, rect.height - arrowHeight))
        let path = UIBezierPath(roundedRect: bodyRect, cornerRadius: 12)

        let tri = UIBezierPath()
        let ax = max(18, min(rect.width - 18, arrowCenterX))
        tri.move(to: CGPoint(x: ax, y: 0))
        tri.addLine(to: CGPoint(x: ax - 7, y: arrowHeight + 1))
        tri.addLine(to: CGPoint(x: ax + 7, y: arrowHeight + 1))
        tri.close()

        bubbleFill.setFill()
        path.fill()
        tri.fill()
    }
}
