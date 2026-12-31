//
//  MarketStockDetailViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import SafariServices
import UIKit

/// 股票 / 指数 / 商品深度详情页（完整重构版）
final class MarketStockDetailViewController: UIViewController, UIScrollViewDelegate {
    private var quote: MarketQuote
    private var pankou: StockPankouDetail?
    private var capitalSnapshot: StockCapitalFlowSnapshot?
    private var profileSnapshot: StockProfileSnapshot?
    private var reportStats: StockReportStats?
    private var oneChartSnapshot: StockOneChartSnapshot?

    private var currentPeriod: StockDetailChartPeriod = .min
    private var currentMainInd: StockMainIndicator = .ma
    private var currentSubInd: StockSubIndicator = .volume
    private var chartSettings = StockChartSettings()
    private var currentCandles: [MarketCandle] = []

    private var liveTimer: Timer?
    private let screenshotObserver = MarketScreenshotShareObserver()
    private var isRefreshingQuote = false
    private var lastDisplayedPrice: Double?

    // 导航栏自定义标题
    private let navTitleLbl = UILabel()
    private let navSubLbl = UILabel()

    // 主滚动容器与内容
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    // 上半部行情控件
    private let priceFlashBgView = UIView()
    private let priceLbl = UILabel()
    private let changeLbl = UILabel()
    private let highValLbl = UILabel()
    private let openValLbl = UILabel()
    private let volValLbl = UILabel()
    private let lowValLbl = UILabel()
    private let turnValLbl = UILabel()
    private let amtValLbl = UILabel()

    // 海外/美股大盘指数顶部扩展指标（图2/3/4/5，不展开）
    private let idxPrevCloseValLbl = UILabel()
    private let idxW52HighValLbl = UILabel()
    private let idxW52LowValLbl = UILabel()
    private let idxAmpValLbl = UILabel()
    private let idxUpCntValLbl = UILabel()
    private let idxFlatCntValLbl = UILabel()
    private let idxDownCntValLbl = UILabel()

    // 场内 ETF 顶部专属控件（图8/9/10）
    private let suspendedBadgeLbl = UILabel()
    private let etfScaleValLbl = UILabel()
    private let etfAmtValLbl = UILabel()
    private let etfPremValLbl = UILabel()
    private let etfTrackRow = UIStackView()
    private let etfTrackLeftLbl = UILabel()
    private let etfTrackRightLbl = UILabel()

    private let etfBar = UIView()
    private let etfNameLbl = UILabel()
    private let etfPctLbl = UILabel()
    private let etfWeightLbl = UILabel()
    private let ahBar = UIView()
    private let ahLeftLbl = UILabel()
    private let ahRightLbl = UILabel()

    // 周期栏 & 十字星读数条
    private let periodBar = UIStackView()
    private var periodButtons: [UIButton] = []
    private let minuteMenuBtn = UIButton(type: .system)
    private let crosshairBar = UIView()
    private let crosshairStack = UIStackView()

    // 图表与副图
    private let legendRow = UIStackView()
    private let maPickerBtn = UIButton(type: .system)
    private let legendLbl = UILabel()
    private let adjustBadgeLbl = UILabel()
    private let mainChart = StockDetailMainChartView()
    private let chartSpinner = SkeletonPresets.chartArea(height: 210)
    private let chartEmptyLabel = UILabel()
    private let timeAxisView = UIView()
    private let timeAxisStack = UIStackView()
    private let crosshairTimePill = UILabel()
    private var crosshairTimeCenterX: NSLayoutConstraint!

    private let subIndBtn = UIButton(type: .system)
    private let subValLbl = UILabel()
    private let subChart = StockDetailSubChartView()
    private let orderBookPanel = StockOrderBookPanelView()
    private let orderBookToggleBtn = UIButton(type: .system)
    private var isOrderBookExpanded = false
    private var supportsOrderBookPanel: Bool {
        (quote.region == .cnSH || quote.region == .cnSZ || quote.region == .us) && quote.kind != .index
    }

    private var canShowOrderBookNow: Bool {
        guard supportsOrderBookPanel, currentPeriod == .min else { return false }
        if quote.region == .us {
            let eff = selectedUSSession == .auto ? USMarketSession.currentLiveSession() : selectedUSSession
            return eff == .regular
        }
        return true
    }

    private func updateOrderBookControlsVisibility() {
        let show = canShowOrderBookNow
        orderBookToggleBtn.isHidden = !show
        if !show {
            orderBookPanel.isHidden = true
            isOrderBookExpanded = false
            orderBookToggleBtn.setImage(
                UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)),
                for: .normal
            )
        }
    }

    private let relatedBoardsStack = UIStackView()

    // 双行吸顶 Tab
    private let stickyPlaceholder = UIView()
    private var stickyPlaceholderHeight: NSLayoutConstraint!
    private let stickyTabsView = StockDetailStickyTabsView()
    private var stickyTopConstraint: NSLayoutConstraint!

    // Tab 内容视图（个股：资金/动态/1图看懂/简况；ETF：动态/持仓/简况；海外指数：关联基金/资讯）
    private let tabContainer = UIView()
    private var tabHostTopConstraint: NSLayoutConstraint!
    private var tabHostLeadingConstraint: NSLayoutConstraint!
    private var tabHostTrailingConstraint: NSLayoutConstraint!
    private let capitalTabView = StockCapitalTabView()
    private let dynamicTabView = StockDynamicTabView()
    private let etfHoldingsTabView = StockETFHoldingsTabView()
    private let etfProfileTabView = StockETFProfileTabView()
    private let oneChartTabView = StockOneChartTabView()
    private let profileTabView = StockProfileTabView()
    private let overseasRelatedFundsView = OverseasIndexRelatedFundsView()
    private let overseasNewsTabView = OverseasIndexNewsTabView()
    private var overseasNewsPage = 1
    /// 资讯列表下滑较多时右下角浮现的磨砂玻璃「回到资讯顶部」按钮
    private let newsScrollTopBtn = UIControl()

    /// 除中国（沪深京）以外的指数（港股、美股、全球指数）底部切换为「关联基金 / 资讯」双 Tab
    private var isOverseasIndexTabMode: Bool {
        guard quote.region != .cnSH && quote.region != .cnSZ else { return false }
        if quote.kind == .index { return true }
        return quote.isUSMajorIndex || quote.isOverseasMajorIndex || quote.id.hasPrefix("em_100_")
    }

    // 底部实用栏 & 快捷大盘弹层
    private let bottomBar = UIView()
    private let etfDiscussionUnreadDot = UIView()
    private var latestETFDiscussionPostId: String?
    private let bottomSectorChev = UIImageView()
    private let bottomSectorPctLbl = UILabel()
    private let bottomSectorNameLbl = UILabel()
    private let watchBtn = UIButton(type: .system)
    private let collapseBottomBtn = UIButton(type: .system)
    private let expandBottomBarBtn = UIButton(type: .system)
    private var isBottomBarCollapsed = false
    private var scrollBottomToBarConstraint: NSLayoutConstraint!
    private var scrollBottomToViewConstraint: NSLayoutConstraint!
    private let quickMarketPopup = StockQuickMarketPopupView()
    private var quickMarketItems: [QuickMarketPopupItem] = []

    // 盘口下拉遮罩 & AH 价格相对走势下拉遮罩（顶部锚定在主行情下方，展开时不遮住主行情）
    private let pankouDropdown = StockPankouDropdownView()
    private let ahDropdown = StockAHPremiumDropdownView()
    private let dropdownScrollCutoutMask: CAShapeLayer = {
        let l = CAShapeLayer()
        l.fillRule = .evenOdd
        return l
    }()

    private var pankouTopConstraint: NSLayoutConstraint!
    private var ahTopConstraint: NSLayoutConstraint!
    private let quoteHeaderRow = UIStackView()
    private weak var pankouChevronIcon: UIImageView?
    private weak var ahChevronIcon: UIImageView?

    /// 美股 23 小时盘前/盘后/夜盘可展开报价区 & 跨市场联动（图5）
    private var selectedUSSession: USMarketSession = MarketStore.shared.selectedUSSession {
        didSet {
            if oldValue != selectedUSSession {
                MarketStore.shared.selectedUSSession = selectedUSSession
            }
        }
    }

    private let usExtSectionStack = UIStackView()
    private var expandedUSSessionTags: Set<String> = []
    private var latestUSCrossLink: CrossMarketQuoteLink?
    private var latestUSExtRows: [USExtendedSessionRow] = []
    private var latestUSEarnings: StockDetailService.StockEarningsDisclosure?

    // 中国大 A 指数顶部（图8：涨跌家数 / 涨跌停 / 净流入 / 更多> / 资金揭秘）
    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let upperBlockContainer = UIView()
    private let cnBreadthValLbl = UILabel()
    private let cnLimitValLbl = UILabel()
    private let cnFlowValLbl = UILabel()
    private let cnSecretLbl = UILabel()
    private var cnOverviewSnapshot: MarketOverviewSnapshot?
    private var cnIndexBreadth: (up: Int, flat: Int, down: Int)?

    init(quote: MarketQuote) {
        self.quote = quote
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        setupNavigationBar()
        setupLayout()
        applyHeaderBackdropAppearance()
        bindCallbacks()
        renderQuoteHeader()
        updateWatchButton()
        setupQuickMarketDefaults()
        if quote.isExchangeETF {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleETFDiscussionReadChanged),
                name: FundDiscussionReadStore.didChangeNotification,
                object: nil
            )
            checkETFDiscussionUnreadDot()
        }
        loadAllData()
        loadCNIndexStatsIfNeeded()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDetailAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDetailAppearanceChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
    }

    deinit {
        liveTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleDetailAppearanceChanged() {
        applyHeaderBackdropAppearance()
    }

    private func applyHeaderBackdropAppearance() {
        skyBackdropView.isHidden = false
        let mood = MarketSkyMood.mood(forChangePercent: quote.changePercent)
        skyBackdropView.setMood(mood)
        stickyTabsView.setSkyMood(mood)
        upperBlockContainer.backgroundColor = .clear
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if quote.isExchangeETF {
            etfHoldingsTabView.refreshWatchBadges()
        }
        liveTimer?.invalidate()
        let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self, self.view.window != nil else { return }
            let isLive = self.quote.region.isTradingNow()
                || self.quote.supportsUSExtendedSessions
                || self.quote.globalIndexSchedule != nil
            guard isLive else { return }
            self.refreshLiveQuote()
        }
        RunLoop.main.add(timer, forMode: .common)
        liveTimer = timer
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        screenshotObserver.start(in: self) { [weak self] in
            guard let self else { return nil }
            let pts = self.currentCandles.suffix(60).map(\.close)
            return (.stock(quote: self.quote, points: pts), self.renderStockDetailFullPoster())
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        screenshotObserver.stop()
        liveTimer?.invalidate()
        liveTimer = nil
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateStickyTabsPosition()
        updateHorizontalSplitBottomBarControls()
    }

    /// 供分屏工作台刷新按钮调用，手动刷新最新报价与图表
    func reloadFromSplitPane() {
        if quote.isExchangeETF {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleETFDiscussionReadChanged),
                name: FundDiscussionReadStore.didChangeNotification,
                object: nil
            )
            checkETFDiscussionUnreadDot()
        }
        loadAllData()
        loadCNIndexStatsIfNeeded()
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        let titleStack = UIStackView(arrangedSubviews: [navTitleLbl, navSubLbl])
        titleStack.axis = .vertical
        titleStack.alignment = .center
        titleStack.spacing = 1

        navTitleLbl.text = quote.name
        navTitleLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        navTitleLbl.textColor = .label

        navSubLbl.text = quote.statusText
        navSubLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        navSubLbl.textColor = .secondaryLabel

        navigationItem.titleView = titleStack

        // 与股票首页一致：透明导航栏让顶部渐入背景无缝衔接到行情与图表区，消除导航栏与正文间的硬割裂线
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithTransparentBackground()
        navigationItem.scrollEdgeAppearance = navAppearance
        navigationItem.standardAppearance = navAppearance

        // 紧凑对齐右上角分享 + 搜索图标（分享图标更小巧并靠近右侧搜索）
        let shareBtn = UIButton(type: .system)
        shareBtn.setImage(
            UIImage(systemName: "square.and.arrow.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)),
            for: .normal
        )
        shareBtn.tintColor = .label
        shareBtn.translatesAutoresizingMaskIntoConstraints = false
        shareBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        shareBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        shareBtn.transform = CGAffineTransform(translationX: 0, y: -1.5)
        shareBtn.addTarget(self, action: #selector(openShareStock), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(
            UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16.5, weight: .medium)),
            for: .normal
        )
        searchBtn.tintColor = .label
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        searchBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let rightStack = UIStackView(arrangedSubviews: [shareBtn, searchBtn])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 6
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)
    }

    @objc private func openShareStock() {
        let pts = currentCandles.suffix(60).map(\.close)
        MarketShareCardSheetViewController.present(
            from: self,
            payload: .stock(quote: quote, points: pts),
            customPosterImage: renderStockDetailFullPoster()
        )
    }

    /// 合成与股票/ETF/指数详情页视觉完全一致的整页高清长图：
    /// - 场内 ETF：自动分享「简况」（保留当前选中的历史业绩/历史净值按钮及下方全部数据）
    /// - 国外指数（如道琼斯）：自动分享「关联基金」（保留当前选中的 ETF基金 / 场外基金）
    /// - 普通个股/A股指数：自动分享「资金」（首个 Tab 完整数据）
    private func renderStockDetailFullPoster() -> UIImage? {
        let prevTab = stickyTabsView.selectedMainTab
        let targetTab: StockDetailMainTab = {
            if quote.isExchangeETF { return .profile }
            if isOverseasIndexTabMode { return .relatedFunds }
            return .capital
        }()
        let shouldSwitchTab = quote.kind != .commodity && prevTab != targetTab
        if shouldSwitchTab {
            stickyTabsView.selectMainTab(targetTab, notify: false)
            showTabPane(targetTab)
        }
        view.layoutIfNeeded()

        defer {
            if shouldSwitchTab {
                stickyTabsView.selectMainTab(prevTab, notify: false)
                showTabPane(prevTab)
                view.layoutIfNeeded()
            }
        }

        let pageW = max(scrollView.bounds.width, view.bounds.width)
        guard pageW > 40 else { return nil }

        let headerH: CGFloat = 54
        let upperH = upperBlockContainer.bounds.height
        let tabsH: CGFloat = stickyTabsView.isHidden ? 0 : stickyTabsView.bounds.height
        let tabBodyH: CGFloat = tabContainer.isHidden ? 0 : tabContainer.bounds.height
        let footerH: CGFloat = 44
        let totalH = headerH + upperH + tabsH + tabBodyH + footerH

        let scale: CGFloat = totalH > 3200 ? 2.0 : 3.0
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let isDark = traitCollection.userInterfaceStyle == .dark

        return UIGraphicsImageRenderer(size: CGSize(width: pageW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext

            // 1. 按 1:1 比例绘制股票详情页天气天空背景（绝不纵向拉伸太阳/云层），下方自然延续底色
            let fallbackBg = isDark ? UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1) : UIColor(red: 0.93, green: 0.96, blue: 0.99, alpha: 1)
            skyBackdropView.renderForLongPoster(in: cg, width: pageW, totalHeight: totalH, fallbackBottomColor: fallbackBg)

            // 2. 顶部股票名称与状态标题栏
            let titleAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 17, weight: .bold),
                .foregroundColor: UIColor.label.resolvedColor(with: traitCollection),
            ]
            let subAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium),
                .foregroundColor: UIColor.secondaryLabel.resolvedColor(with: traitCollection),
            ]
            let tStr = quote.name as NSString
            let sStr = "\(quote.code) · \(quote.statusText)" as NSString
            let tSize = tStr.size(withAttributes: titleAttr)
            let sSize = sStr.size(withAttributes: subAttr)
            tStr.draw(at: CGPoint(x: (pageW - tSize.width) * 0.5, y: 12), withAttributes: titleAttr)
            sStr.draw(at: CGPoint(x: (pageW - sSize.width) * 0.5, y: 34), withAttributes: subAttr)

            // 3. 上部行情报价与分时/K线图
            var curY = headerH
            cg.saveGState()
            cg.translateBy(x: 0, y: curY)
            upperBlockContainer.layer.render(in: cg)
            cg.restoreGState()
            curY += upperH

            // 4. 底部 Tab 栏（如 资金 / 动态 / 1图看懂 / 简况）
            if tabsH > 0 {
                cg.saveGState()
                cg.translateBy(x: 0, y: curY)
                stickyTabsView.layer.render(in: cg)
                cg.restoreGState()
                curY += tabsH
            }

            // 5. 第一个/当前 Tab 完整数据内容（如资金主力散户博弈环形图与大小单明细）
            if tabBodyH > 0 {
                cg.saveGState()
                cg.translateBy(x: 0, y: curY)
                tabContainer.layer.render(in: cg)
                cg.restoreGState()
            }

            // 6. 底部品牌水印
            let footY = totalH - 30
            let footCol: UIColor = isDark ? UIColor.white.withAlphaComponent(0.45) : UIColor.black.withAlphaComponent(0.40)
            let leftText = "知行 · \(quote.name) (\(quote.code))"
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

    @objc private func openSearch() {
        let vc = MarketSearchViewController()
        navigationController?.pushViewController(vc, animated: true)
    }

    private func checkETFDiscussionUnreadDot() {
        let code = quote.code
        FundDiscussionService.shared.fetchLatestPostId(fundCode: code) { [weak self] latestId in
            guard let self else { return }
            self.latestETFDiscussionPostId = latestId
            guard let latestId, !latestId.isEmpty else {
                self.etfDiscussionUnreadDot.isHidden = true
                return
            }
            let seenId = FundDiscussionReadStore.shared.lastSeenPostId(for: code)
            self.etfDiscussionUnreadDot.isHidden = (seenId == latestId)
        }
    }

    @objc private func handleETFDiscussionReadChanged() {
        guard let latestId = latestETFDiscussionPostId else {
            etfDiscussionUnreadDot.isHidden = true
            return
        }
        let seenId = FundDiscussionReadStore.shared.lastSeenPostId(for: quote.code)
        etfDiscussionUnreadDot.isHidden = (seenId == latestId)
    }

    @objc private func openETFDiscussion() {
        if let latestId = latestETFDiscussionPostId {
            FundDiscussionReadStore.shared.markSeen(fundCode: quote.code, latestPostId: latestId)
            etfDiscussionUnreadDot.isHidden = true
        }
        let initialCandles = currentPeriod.isIntraday ? currentCandles : []
        let vc = MarketFundDiscussionViewController(
            etfQuote: quote,
            initialCandles: initialCandles,
            initialPrevClose: mainChart.prevClose > 0 ? mainChart.prevClose : quote.prevClose
        )
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    // MARK: - 页面布局

    private func setupLayout() {
        // 全屏沉浸式动态天气背景（贯通导航栏、行情图表、盘口与底部卡片，整体协调统一）
        skyBackdropView.isFullPageMode = true
        skyBackdropView.isUserInteractionEnabled = false
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        scrollView.delegate = self
        scrollView.backgroundColor = .clear
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 0
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        // 上半部白色行情 + 图表块
        let upperBlock = buildUpperQuoteAndChartBlock()
        contentStack.addArrangedSubview(upperBlock)

        // 配置吸顶 Tab（除中国以外的指数：关联基金/资讯；ETF：动态/持仓/简况；个股/A股指数：资金/动态/1图看懂/简况）
        if isOverseasIndexTabMode {
            stickyTabsView.configureForOverseasIndex(true)
        } else {
            stickyTabsView.configureForETF(quote.isExchangeETF)
            dynamicTabView.isETFMode = quote.isExchangeETF
            if quote.isExchangeETF {
                dynamicTabView.selectSubTab(0)
            }
        }

        // 商品/外汇详情页：隐藏相关板块及下方全部 Tab 卡片（图5）
        let isCommodity = quote.kind == .commodity
        stickyPlaceholder.isHidden = isCommodity
        stickyPlaceholderHeight = stickyPlaceholder.heightAnchor.constraint(equalToConstant: isCommodity ? 0 : stickyTabsView.preferredHeight)
        stickyPlaceholderHeight.isActive = true
        contentStack.addArrangedSubview(stickyPlaceholder)

        // Tab 内容区（透明底直接透出全屏沉浸式天气背景，与上方浑然一体）
        tabContainer.backgroundColor = .clear
        tabContainer.isHidden = isCommodity
        tabContainer.translatesAutoresizingMaskIntoConstraints = false
        contentStack.addArrangedSubview(tabContainer)

        let tabHostStack = UIStackView(arrangedSubviews: [
            capitalTabView, dynamicTabView, etfHoldingsTabView, etfProfileTabView,
            oneChartTabView, profileTabView, overseasRelatedFundsView, overseasNewsTabView,
        ])
        tabHostStack.axis = .vertical
        tabHostStack.spacing = 0
        tabHostStack.translatesAutoresizingMaskIntoConstraints = false
        tabContainer.addSubview(tabHostStack)
        tabHostTopConstraint = tabHostStack.topAnchor.constraint(equalTo: tabContainer.topAnchor, constant: 12)
        tabHostLeadingConstraint = tabHostStack.leadingAnchor.constraint(equalTo: tabContainer.leadingAnchor, constant: 12)
        tabHostTrailingConstraint = tabHostStack.trailingAnchor.constraint(equalTo: tabContainer.trailingAnchor, constant: -12)
        NSLayoutConstraint.activate([
            tabHostTopConstraint,
            tabHostLeadingConstraint,
            tabHostTrailingConstraint,
            tabHostStack.bottomAnchor.constraint(equalTo: tabContainer.bottomAnchor, constant: -24),
        ])
        showTabPane(isOverseasIndexTabMode ? .relatedFunds : (quote.isExchangeETF ? .dynamic : .capital))

        // 浮动吸顶双行 Tab（叠在 scrollView 之上）
        stickyTabsView.isHidden = quote.kind == .commodity
        stickyTabsView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stickyTabsView)
        stickyTopConstraint = stickyTabsView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 0)

        // 底部实用栏
        setupBottomBar()

        // 资讯分页回顶磨砂悬浮按钮（右下角，位于底栏上方，与天气背景融合）
        setupNewsScrollTopButton()

        // 快捷大盘弹层（位于底栏上方）
        quickMarketPopup.isHidden = true
        quickMarketPopup.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(quickMarketPopup)

        // 盘口下拉遮罩 & AH 相对走势遮罩
        pankouDropdown.isHidden = true
        pankouDropdown.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pankouDropdown)

        ahDropdown.isHidden = true
        ahDropdown.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(ahDropdown)

        pankouTopConstraint = pankouDropdown.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 56)
        ahTopConstraint = ahDropdown.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 56)

        scrollBottomToBarConstraint = scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        scrollBottomToViewConstraint = scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        scrollView.contentInset.bottom = 72
        scrollView.verticalScrollIndicatorInsets.bottom = 72

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            bottomBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -4),
            bottomBar.heightAnchor.constraint(equalToConstant: 62),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollBottomToBarConstraint,

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),

            stickyTopConstraint,
            stickyTabsView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stickyTabsView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            quickMarketPopup.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            quickMarketPopup.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            quickMarketPopup.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            quickMarketPopup.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -8),

            pankouTopConstraint,
            pankouDropdown.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pankouDropdown.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pankouDropdown.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            ahTopConstraint,
            ahDropdown.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            ahDropdown.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            ahDropdown.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
        ])
    }

    private func buildUpperQuoteAndChartBlock() -> UIView {
        let container = upperBlockContainer
        container.backgroundColor = .clear
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10),
        ])

        // 1. 顶部行情区（分场景：海外指数图2/4/5、美股指数图3、场内ETF图8、普通个股）
        let quoteTapBox = UIStackView()
        quoteTapBox.axis = .vertical
        quoteTapBox.spacing = 2
        if !quote.isOverseasMajorIndex, !quote.isUSMajorIndex, !quote.isCNMajorIndex {
            quoteTapBox.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.openPankouDropdown() })
        }

        let priceWrap = UIView()
        priceFlashBgView.layer.cornerRadius = 5
        priceFlashBgView.alpha = 0
        priceFlashBgView.translatesAutoresizingMaskIntoConstraints = false
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 28, weight: .bold)
        priceLbl.adjustsFontSizeToFitWidth = true
        priceLbl.minimumScaleFactor = 0.72
        priceLbl.translatesAutoresizingMaskIntoConstraints = false
        priceWrap.addSubview(priceFlashBgView)
        priceWrap.addSubview(priceLbl)
        NSLayoutConstraint.activate([
            priceLbl.topAnchor.constraint(equalTo: priceWrap.topAnchor),
            priceLbl.bottomAnchor.constraint(equalTo: priceWrap.bottomAnchor),
            priceLbl.leadingAnchor.constraint(equalTo: priceWrap.leadingAnchor),
            priceLbl.trailingAnchor.constraint(equalTo: priceWrap.trailingAnchor),

            priceFlashBgView.topAnchor.constraint(equalTo: priceLbl.topAnchor, constant: -1),
            priceFlashBgView.bottomAnchor.constraint(equalTo: priceLbl.bottomAnchor, constant: 1),
            priceFlashBgView.leadingAnchor.constraint(equalTo: priceLbl.leadingAnchor, constant: -4),
            priceFlashBgView.trailingAnchor.constraint(equalTo: priceLbl.trailingAnchor, constant: 4),
        ])

        changeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)

        suspendedBadgeLbl.text = "停牌"
        suspendedBadgeLbl.font = .systemFont(ofSize: 10.5, weight: .regular)
        suspendedBadgeLbl.textColor = .secondaryLabel
        suspendedBadgeLbl.backgroundColor = MarketTheme.softFill
        suspendedBadgeLbl.textAlignment = .center
        suspendedBadgeLbl.layer.cornerRadius = 4
        suspendedBadgeLbl.clipsToBounds = true
        suspendedBadgeLbl.isHidden = true
        suspendedBadgeLbl.widthAnchor.constraint(equalToConstant: 34).isActive = true
        suspendedBadgeLbl.heightAnchor.constraint(equalToConstant: 18).isActive = true

        if quote.isOverseasMajorIndex {
            // 图2/4/5：海外大盘指数（3行，无向下展开箭头）
            let leftPrice = UIStackView(arrangedSubviews: [priceWrap, changeLbl])
            leftPrice.axis = .vertical
            leftPrice.spacing = 2
            leftPrice.setContentHuggingPriority(.required, for: .horizontal)

            let r1 = UIStackView(arrangedSubviews: [
                makeMiniMetric("今开", openValLbl),
                makeMiniMetric("最高", highValLbl),
                makeMiniMetric("最低", lowValLbl),
            ])
            r1.axis = .horizontal
            r1.distribution = .fillEqually
            r1.spacing = 6

            let r2 = UIStackView(arrangedSubviews: [
                makeMiniMetric("总量", volValLbl),
                makeMiniMetric("金额", amtValLbl),
                makeMiniMetric("振幅", idxAmpValLbl),
            ])
            r2.axis = .horizontal
            r2.distribution = .fillEqually
            r2.spacing = 6

            let topRight = UIStackView(arrangedSubviews: [r1, r2])
            topRight.axis = .vertical
            topRight.spacing = 6

            quoteHeaderRow.axis = .horizontal
            quoteHeaderRow.alignment = .center
            quoteHeaderRow.spacing = 10
            quoteHeaderRow.addArrangedSubview(leftPrice)
            quoteHeaderRow.addArrangedSubview(topRight)
            quoteTapBox.addArrangedSubview(quoteHeaderRow)

            let r3 = UIStackView(arrangedSubviews: [
                makeMiniMetric("昨收", idxPrevCloseValLbl),
                makeMiniMetric("52周高", idxW52HighValLbl),
                makeMiniMetric("52周低", idxW52LowValLbl),
            ])
            r3.axis = .horizontal
            r3.distribution = .fillEqually
            r3.spacing = 10
            quoteTapBox.setCustomSpacing(6, after: quoteHeaderRow)
            quoteTapBox.addArrangedSubview(r3)
            stack.addArrangedSubview(quoteTapBox)
            stack.setCustomSpacing(6, after: quoteTapBox)
        } else if quote.isUSMajorIndex {
            // 图3：美股大盘指数（3行，无向下展开箭头）
            let leftPrice = UIStackView(arrangedSubviews: [priceWrap, changeLbl])
            leftPrice.axis = .vertical
            leftPrice.spacing = 2
            leftPrice.setContentHuggingPriority(.required, for: .horizontal)

            let r1 = UIStackView(arrangedSubviews: [
                makeMiniMetric("今开", openValLbl),
                makeMiniMetric("最高", highValLbl),
                makeMiniMetric("最低", lowValLbl),
            ])
            r1.axis = .horizontal
            r1.distribution = .fillEqually
            r1.spacing = 6

            let r2 = UIStackView(arrangedSubviews: [
                makeMiniMetric("昨收", idxPrevCloseValLbl),
                makeMiniMetric("总量", volValLbl),
                makeMiniMetric("振幅", idxAmpValLbl),
            ])
            r2.axis = .horizontal
            r2.distribution = .fillEqually
            r2.spacing = 6

            let topRight = UIStackView(arrangedSubviews: [r1, r2])
            topRight.axis = .vertical
            topRight.spacing = 6

            quoteHeaderRow.axis = .horizontal
            quoteHeaderRow.alignment = .center
            quoteHeaderRow.spacing = 10
            quoteHeaderRow.addArrangedSubview(leftPrice)
            quoteHeaderRow.addArrangedSubview(topRight)
            quoteTapBox.addArrangedSubview(quoteHeaderRow)

            let r3 = UIStackView(arrangedSubviews: [
                makeMiniMetric("上涨家数", idxUpCntValLbl),
                makeMiniMetric("平盘家数", idxFlatCntValLbl),
                makeMiniMetric("下跌家数", idxDownCntValLbl),
            ])
            r3.axis = .horizontal
            r3.distribution = .fillEqually
            r3.spacing = 10
            quoteTapBox.setCustomSpacing(6, after: quoteHeaderRow)
            quoteTapBox.addArrangedSubview(r3)
            stack.addArrangedSubview(quoteTapBox)
            stack.setCustomSpacing(6, after: quoteTapBox)
        } else if quote.isExchangeETF {
            // 图8：场内 ETF 顶部行情（左价+停牌/涨跌，右 规模/成交额/溢价率ⓘ，居中向下箭头，底部跟踪指数/跟踪误差）
            let badgeWrap = UIStackView(arrangedSubviews: [suspendedBadgeLbl, UIView()])
            badgeWrap.axis = .horizontal
            let leftPrice = UIStackView(arrangedSubviews: [priceWrap, changeLbl, badgeWrap])
            leftPrice.axis = .vertical
            leftPrice.spacing = 3
            leftPrice.setContentHuggingPriority(.required, for: .horizontal)

            func makeETFMetricCol(title: String, valLbl: UILabel, hasInfo: Bool = false) -> UIStackView {
                valLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .medium)
                valLbl.textColor = .label
                valLbl.text = "--"

                let tLbl = UILabel()
                tLbl.text = title
                tLbl.font = .systemFont(ofSize: 12, weight: .regular)
                tLbl.textColor = .secondaryLabel

                let headerView: UIView
                if hasInfo {
                    let infoBtn = UIButton(type: .system)
                    infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)), for: .normal)
                    infoBtn.tintColor = .secondaryLabel
                    infoBtn.addAction(UIAction { [weak self] _ in
                        self?.showPremiumInfoModal()
                    }, for: .touchUpInside)
                    let row = UIStackView(arrangedSubviews: [tLbl, infoBtn, UIView()])
                    row.axis = .horizontal
                    row.alignment = .center
                    row.spacing = 2
                    headerView = row
                } else {
                    headerView = tLbl
                }
                let col = UIStackView(arrangedSubviews: [headerView, valLbl])
                col.axis = .vertical
                col.spacing = 5
                return col
            }

            let rightGrid = UIStackView(arrangedSubviews: [
                makeETFMetricCol(title: "规模", valLbl: etfScaleValLbl),
                makeETFMetricCol(title: "成交额", valLbl: etfAmtValLbl),
                makeETFMetricCol(title: "溢价率", valLbl: etfPremValLbl, hasInfo: true),
            ])
            rightGrid.axis = .horizontal
            rightGrid.distribution = .fillEqually
            rightGrid.spacing = 8

            quoteHeaderRow.axis = .horizontal
            quoteHeaderRow.alignment = .center
            quoteHeaderRow.spacing = 14
            quoteHeaderRow.addArrangedSubview(leftPrice)
            quoteHeaderRow.addArrangedSubview(rightGrid)
            quoteTapBox.addArrangedSubview(quoteHeaderRow)

            let chevWrap = UIView()
            chevWrap.heightAnchor.constraint(equalToConstant: 14).isActive = true
            let chevIcon = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)))
            chevIcon.tintColor = .tertiaryLabel
            chevIcon.translatesAutoresizingMaskIntoConstraints = false
            pankouChevronIcon = chevIcon
            chevWrap.addSubview(chevIcon)
            NSLayoutConstraint.activate([
                chevIcon.centerXAnchor.constraint(equalTo: chevWrap.centerXAnchor),
                chevIcon.centerYAnchor.constraint(equalTo: chevWrap.centerYAnchor),
            ])
            quoteTapBox.addArrangedSubview(chevWrap)
            stack.addArrangedSubview(quoteTapBox)
            stack.setCustomSpacing(4, after: quoteTapBox)

            etfTrackLeftLbl.font = .systemFont(ofSize: 12)
            etfTrackRightLbl.font = .systemFont(ofSize: 12)
            etfTrackRightLbl.textAlignment = .right
            let trackChev = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)))
            trackChev.tintColor = .tertiaryLabel
            let trackRightBox = UIStackView(arrangedSubviews: [etfTrackRightLbl, trackChev])
            trackRightBox.axis = .horizontal
            trackRightBox.alignment = .center
            trackRightBox.spacing = 3
            etfTrackRow.axis = .horizontal
            etfTrackRow.alignment = .center
            etfTrackRow.addArrangedSubview(etfTrackLeftLbl)
            etfTrackRow.addArrangedSubview(UIView())
            etfTrackRow.addArrangedSubview(trackRightBox)
            etfTrackRow.isHidden = true
            etfTrackRow.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.openTrackedIndex() })
            stack.addArrangedSubview(etfTrackRow)
            stack.setCustomSpacing(6, after: etfTrackRow)
        } else if quote.isCNMajorIndex {
            // 图8：中国大 A 指数顶部行情（3行 + 更多> + 资金揭秘）
            let leftPrice = UIStackView(arrangedSubviews: [priceWrap, changeLbl])
            leftPrice.axis = .vertical
            leftPrice.spacing = 2
            leftPrice.setContentHuggingPriority(.required, for: .horizontal)

            let r1 = UIStackView(arrangedSubviews: [
                makeMiniMetric("今开", openValLbl),
                makeMiniMetric("最高", highValLbl),
                makeMiniMetric("最低", lowValLbl),
            ])
            r1.axis = .horizontal
            r1.distribution = .fillEqually
            r1.spacing = 6

            let r2 = UIStackView(arrangedSubviews: [
                makeMiniMetric("换手", turnValLbl),
                makeMiniMetric("总手", volValLbl),
                makeMiniMetric("金额", amtValLbl),
            ])
            r2.axis = .horizontal
            r2.distribution = .fillEqually
            r2.spacing = 6

            let topRight = UIStackView(arrangedSubviews: [r1, r2])
            topRight.axis = .vertical
            topRight.spacing = 6

            quoteHeaderRow.axis = .horizontal
            quoteHeaderRow.alignment = .center
            quoteHeaderRow.spacing = 10
            quoteHeaderRow.addArrangedSubview(leftPrice)
            quoteHeaderRow.addArrangedSubview(topRight)
            quoteTapBox.addArrangedSubview(quoteHeaderRow)

            cnBreadthValLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
            cnLimitValLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
            cnFlowValLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)

            let moreBtn = UIButton(type: .system)
            moreBtn.setTitle("更多", for: .normal)
            moreBtn.setImage(UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .medium)), for: .normal)
            moreBtn.semanticContentAttribute = .forceRightToLeft
            moreBtn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .regular)
            moreBtn.setTitleColor(.secondaryLabel, for: .normal)
            moreBtn.tintColor = .tertiaryLabel
            moreBtn.setContentHuggingPriority(.required, for: .horizontal)
            moreBtn.addAction(UIAction { [weak self] _ in self?.openCNIndexMoreDetail() }, for: .touchUpInside)

            let r3 = UIStackView(arrangedSubviews: [
                makeMiniMetric("涨跌家数", cnBreadthValLbl),
                makeMiniMetric("涨跌停", cnLimitValLbl),
                makeMiniMetric("净流入", cnFlowValLbl),
                moreBtn,
            ])
            r3.axis = .horizontal
            r3.alignment = .center
            r3.spacing = 8
            quoteTapBox.setCustomSpacing(7, after: quoteHeaderRow)
            quoteTapBox.addArrangedSubview(r3)

            let secretIcon = UIImageView(image: UIImage(systemName: "chart.bar.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)))
            secretIcon.tintColor = MarketTheme.upColor
            secretIcon.setContentHuggingPriority(.required, for: .horizontal)
            cnSecretLbl.font = .systemFont(ofSize: 12)
            cnSecretLbl.textColor = .label
            cnSecretLbl.lineBreakMode = .byTruncatingTail
            cnSecretLbl.text = "资金揭秘：正在获取沪深两市实时资金与成交额..."
            let secretRow = UIStackView(arrangedSubviews: [secretIcon, cnSecretLbl])
            secretRow.axis = .horizontal
            secretRow.alignment = .center
            secretRow.spacing = 6
            quoteTapBox.setCustomSpacing(8, after: r3)
            quoteTapBox.addArrangedSubview(secretRow)

            stack.addArrangedSubview(quoteTapBox)
            stack.setCustomSpacing(6, after: quoteTapBox)
        } else {
            let leftPrice = UIStackView(arrangedSubviews: [priceWrap, changeLbl])
            leftPrice.axis = .vertical
            leftPrice.spacing = 2
            leftPrice.setContentHuggingPriority(.required, for: .horizontal)

            let isUSStock = quote.region == .us && quote.kind != .index
            let gridTop = UIStackView(arrangedSubviews: [
                makeMiniMetric("高", highValLbl),
                makeMiniMetric(isUSStock ? "今开" : "开", openValLbl),
                makeMiniMetric("量", volValLbl),
            ])
            gridTop.axis = .horizontal
            gridTop.distribution = .fillEqually
            gridTop.spacing = 6

            let gridBot = UIStackView(arrangedSubviews: [
                makeMiniMetric("低", lowValLbl),
                makeMiniMetric(isUSStock ? "昨收" : "换", turnValLbl),
                makeMiniMetric(isUSStock ? "振幅" : "额", amtValLbl),
            ])
            gridBot.axis = .horizontal
            gridBot.distribution = .fillEqually
            gridBot.spacing = 6

            let rightGrid = UIStackView(arrangedSubviews: [gridTop, gridBot])
            rightGrid.axis = .vertical
            rightGrid.spacing = 5

            quoteHeaderRow.axis = .horizontal
            quoteHeaderRow.alignment = .center
            quoteHeaderRow.spacing = 12
            quoteHeaderRow.addArrangedSubview(leftPrice)
            quoteHeaderRow.addArrangedSubview(rightGrid)
            quoteTapBox.addArrangedSubview(quoteHeaderRow)

            // 居中向下小箭头（紧凑贴近主行情，与收起图标同款 SF Symbol）
            let chevWrap = UIView()
            chevWrap.heightAnchor.constraint(equalToConstant: 12).isActive = true
            let chevIcon = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)))
            chevIcon.tintColor = .tertiaryLabel
            chevIcon.translatesAutoresizingMaskIntoConstraints = false
            pankouChevronIcon = chevIcon
            chevWrap.addSubview(chevIcon)
            NSLayoutConstraint.activate([
                chevIcon.centerXAnchor.constraint(equalTo: chevWrap.centerXAnchor),
                chevIcon.centerYAnchor.constraint(equalTo: chevWrap.centerYAnchor),
            ])
            quoteTapBox.addArrangedSubview(chevWrap)
            stack.addArrangedSubview(quoteTapBox)
            stack.setCustomSpacing(4, after: quoteTapBox)
        }

        // 关联 ETF 基金栏（透明无灰底，参考图5：左带框标签 + 右侧 ETF 名/涨跌/权重 ›）
        etfBar.isHidden = true
        etfBar.backgroundColor = .clear
        let etfTagBox = UIView()
        etfTagBox.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.08)
        etfTagBox.layer.cornerRadius = 4
        etfTagBox.layer.borderWidth = 0.7
        etfTagBox.layer.borderColor = MarketTheme.primaryColor.withAlphaComponent(0.32).cgColor
        let etfTagLbl = UILabel()
        let italicDesc = UIFont.systemFont(ofSize: 11, weight: .heavy).fontDescriptor.withSymbolicTraits(.traitItalic)
        let etfItalicFont = italicDesc.map { UIFont(descriptor: $0, size: 11) } ?? UIFont.italicSystemFont(ofSize: 11)
        let etfTagAttr = NSMutableAttributedString(string: "ETF ", attributes: [.font: etfItalicFont, .foregroundColor: MarketTheme.primaryColor])
        etfTagAttr.append(NSAttributedString(string: "关联重仓基金", attributes: [.font: UIFont.systemFont(ofSize: 10.5, weight: .medium), .foregroundColor: MarketTheme.primaryColor]))
        etfTagLbl.attributedText = etfTagAttr
        etfTagLbl.translatesAutoresizingMaskIntoConstraints = false
        etfTagBox.addSubview(etfTagLbl)
        NSLayoutConstraint.activate([
            etfTagLbl.topAnchor.constraint(equalTo: etfTagBox.topAnchor, constant: 3),
            etfTagLbl.bottomAnchor.constraint(equalTo: etfTagBox.bottomAnchor, constant: -3),
            etfTagLbl.leadingAnchor.constraint(equalTo: etfTagBox.leadingAnchor, constant: 6),
            etfTagLbl.trailingAnchor.constraint(equalTo: etfTagBox.trailingAnchor, constant: -6),
        ])

        etfNameLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        etfNameLbl.textColor = .label
        etfPctLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        etfWeightLbl.font = .systemFont(ofSize: 11.5)
        etfWeightLbl.textColor = .secondaryLabel
        let etfRow = UIStackView(arrangedSubviews: [etfTagBox, UIView(), etfNameLbl, etfPctLbl, etfWeightLbl])
        etfRow.axis = .horizontal
        etfRow.alignment = .center
        etfRow.spacing = 5
        etfRow.translatesAutoresizingMaskIntoConstraints = false
        etfBar.addSubview(etfRow)
        NSLayoutConstraint.activate([
            etfRow.topAnchor.constraint(equalTo: etfBar.topAnchor, constant: 2),
            etfRow.leadingAnchor.constraint(equalTo: etfBar.leadingAnchor),
            etfRow.trailingAnchor.constraint(equalTo: etfBar.trailingAnchor),
            etfRow.bottomAnchor.constraint(equalTo: etfBar.bottomAnchor, constant: -2),
        ])
        etfBar.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.openRelatedETF() })
        stack.addArrangedSubview(etfBar)

        // 关联港股 / A 股栏（透明无灰底，右侧向下箭头，点击展开 AH 价格相对走势，参考图3 & 图6）
        ahBar.isHidden = true
        ahBar.backgroundColor = .clear
        ahLeftLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        ahRightLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        let ahChev = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)))
        ahChev.tintColor = .tertiaryLabel
        ahChevronIcon = ahChev
        let ahRow = UIStackView(arrangedSubviews: [ahLeftLbl, UIView(), ahRightLbl, ahChev])
        ahRow.axis = .horizontal
        ahRow.alignment = .center
        ahRow.spacing = 6
        ahRow.translatesAutoresizingMaskIntoConstraints = false
        ahBar.addSubview(ahRow)
        NSLayoutConstraint.activate([
            ahRow.topAnchor.constraint(equalTo: ahBar.topAnchor, constant: 2),
            ahRow.leadingAnchor.constraint(equalTo: ahBar.leadingAnchor),
            ahRow.trailingAnchor.constraint(equalTo: ahBar.trailingAnchor),
            ahRow.bottomAnchor.constraint(equalTo: ahBar.bottomAnchor, constant: -2),
        ])
        ahBar.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.openAHDropdown() })
        stack.addArrangedSubview(ahBar)

        // 美股 23 小时盘前 / 盘后 / 夜盘可展开报价区 + 跨市场联动（图5）
        usExtSectionStack.axis = .vertical
        usExtSectionStack.spacing = 0
        usExtSectionStack.isHidden = true
        stack.addArrangedSubview(usExtSectionStack)

        // 2. 周期切换栏 & 十字星读数条（共享固定 34pt 容器，均匀撑满整行，切换零抖动）
        let periodContainer = UIView()
        periodContainer.heightAnchor.constraint(equalToConstant: 34).isActive = true

        periodBar.axis = .horizontal
        periodBar.distribution = .equalSpacing
        periodBar.alignment = .center
        periodBar.translatesAutoresizingMaskIntoConstraints = false
        let basePeriods: [StockDetailChartPeriod] = [.min, .fiveDay, .day, .week, .month]
        for (i, p) in basePeriods.enumerated() {
            let b = StockDetailUI.makePill(title: p.rawValue, active: p == .min, tag: i, target: self, action: #selector(handlePeriodTap(_:)))
            if i == 0, quote.supportsUSExtendedSessions {
                b.setTitle("\(selectedUSSession.shortTabTitle) ▾", for: .normal)
            }
            periodButtons.append(b)
            periodBar.addArrangedSubview(b)
        }

        minuteMenuBtn.setTitle("更多 ▾", for: .normal)
        minuteMenuBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .regular)
        minuteMenuBtn.titleLabel?.numberOfLines = 1
        minuteMenuBtn.titleLabel?.lineBreakMode = .byClipping
        minuteMenuBtn.setContentCompressionResistancePriority(.required, for: .horizontal)
        minuteMenuBtn.setContentHuggingPriority(.required, for: .horizontal)
        minuteMenuBtn.layer.cornerRadius = 12
        minuteMenuBtn.applyContentInsets(UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9))
        StockDetailUI.stylePill(minuteMenuBtn, active: false)
        minuteMenuBtn.addTarget(self, action: #selector(handleMinuteMenuTap(_:)), for: .touchUpInside)
        periodBar.addArrangedSubview(minuteMenuBtn)

        let gearBtn = UIButton(type: .system)
        gearBtn.setImage(UIImage(systemName: "gearshape", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
        gearBtn.tintColor = .secondaryLabel
        gearBtn.setContentCompressionResistancePriority(.required, for: .horizontal)
        gearBtn.setContentHuggingPriority(.required, for: .horizontal)
        gearBtn.addTarget(self, action: #selector(openChartSettings), for: .touchUpInside)
        periodBar.addArrangedSubview(gearBtn)

        // 十字星读数条（与周期栏完全同高，撑满整行，透明底无白框，松手自动隐藏）
        crosshairBar.isHidden = true
        crosshairBar.backgroundColor = .clear
        crosshairBar.translatesAutoresizingMaskIntoConstraints = false
        crosshairStack.axis = .vertical
        crosshairStack.spacing = 2
        crosshairStack.distribution = .fillEqually
        crosshairStack.translatesAutoresizingMaskIntoConstraints = false
        crosshairBar.addSubview(crosshairStack)

        periodContainer.addSubview(periodBar)
        periodContainer.addSubview(crosshairBar)
        NSLayoutConstraint.activate([
            periodBar.topAnchor.constraint(equalTo: periodContainer.topAnchor),
            periodBar.leadingAnchor.constraint(equalTo: periodContainer.leadingAnchor),
            periodBar.trailingAnchor.constraint(equalTo: periodContainer.trailingAnchor),
            periodBar.bottomAnchor.constraint(equalTo: periodContainer.bottomAnchor),

            crosshairBar.topAnchor.constraint(equalTo: periodContainer.topAnchor),
            crosshairBar.leadingAnchor.constraint(equalTo: periodContainer.leadingAnchor),
            crosshairBar.trailingAnchor.constraint(equalTo: periodContainer.trailingAnchor),
            crosshairBar.bottomAnchor.constraint(equalTo: periodContainer.bottomAnchor),

            crosshairStack.topAnchor.constraint(equalTo: crosshairBar.topAnchor),
            crosshairStack.leadingAnchor.constraint(equalTo: crosshairBar.leadingAnchor),
            crosshairStack.trailingAnchor.constraint(equalTo: crosshairBar.trailingAnchor),
            crosshairStack.bottomAnchor.constraint(equalTo: crosshairBar.bottomAnchor),
        ])
        stack.addArrangedSubview(periodContainer)

        // 3. 均线/指标图例栏（仅 K 线模式显示 MA ▾ + 前复权；分时/五日模式隐藏）
        legendRow.axis = .horizontal
        legendRow.spacing = 6
        legendRow.alignment = .center
        legendRow.isHidden = true
        maPickerBtn.setTitle("MA ▾", for: .normal)
        maPickerBtn.titleLabel?.font = .systemFont(ofSize: 10.5, weight: .semibold)
        maPickerBtn.setTitleColor(.white, for: .normal)
        maPickerBtn.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark ? MarketTheme.primaryColor : UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
        }
        maPickerBtn.layer.cornerRadius = 9
        maPickerBtn.applyContentInsets(UIEdgeInsets(top: 2, left: 7, bottom: 2, right: 7))
        maPickerBtn.showsMenuAsPrimaryAction = true
        maPickerBtn.menu = makeMainIndicatorMenu()
        maPickerBtn.isHidden = true

        legendLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        legendLbl.textColor = .secondaryLabel
        legendLbl.lineBreakMode = .byTruncatingTail

        adjustBadgeLbl.text = " 前复权 "
        adjustBadgeLbl.font = .systemFont(ofSize: 9.5)
        adjustBadgeLbl.textColor = .secondaryLabel
        adjustBadgeLbl.backgroundColor = MarketTheme.softFill
        adjustBadgeLbl.layer.cornerRadius = 4
        adjustBadgeLbl.clipsToBounds = true
        adjustBadgeLbl.isHidden = true

        legendRow.addArrangedSubview(maPickerBtn)
        legendRow.addArrangedSubview(legendLbl)
        legendRow.addArrangedSubview(UIView())
        legendRow.addArrangedSubview(adjustBadgeLbl)
        stack.addArrangedSubview(legendRow)

        // 4. 主图（分时 / K线）+ 居中加载菊花 + 右侧五档/明细折叠箭头（置于主图外层同级，避免被十字星手势拦截，图3）
        let mainChartHost = UIView()
        mainChartHost.heightAnchor.constraint(equalToConstant: 210).isActive = true
        mainChart.translatesAutoresizingMaskIntoConstraints = false
        mainChartHost.addSubview(mainChart)

        chartSpinner.isHidden = true
        chartSpinner.translatesAutoresizingMaskIntoConstraints = false
        mainChartHost.addSubview(chartSpinner)

        chartEmptyLabel.text = "当前时段暂无成交"
        chartEmptyLabel.font = .systemFont(ofSize: 13)
        chartEmptyLabel.textColor = .tertiaryLabel
        chartEmptyLabel.textAlignment = .center
        chartEmptyLabel.isHidden = true
        chartEmptyLabel.translatesAutoresizingMaskIntoConstraints = false
        mainChartHost.addSubview(chartEmptyLabel)

        orderBookToggleBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)), for: .normal)
        orderBookToggleBtn.tintColor = .secondaryLabel
        orderBookToggleBtn.backgroundColor = MarketTheme.softFill
        orderBookToggleBtn.layer.cornerRadius = 4
        orderBookToggleBtn.clipsToBounds = true
        orderBookToggleBtn.isHidden = !canShowOrderBookNow
        orderBookToggleBtn.translatesAutoresizingMaskIntoConstraints = false
        orderBookToggleBtn.addTarget(self, action: #selector(toggleOrderBookPanel), for: .touchUpInside)
        mainChartHost.addSubview(orderBookToggleBtn)

        NSLayoutConstraint.activate([
            mainChart.topAnchor.constraint(equalTo: mainChartHost.topAnchor),
            mainChart.leadingAnchor.constraint(equalTo: mainChartHost.leadingAnchor),
            mainChart.trailingAnchor.constraint(equalTo: mainChartHost.trailingAnchor),
            mainChart.bottomAnchor.constraint(equalTo: mainChartHost.bottomAnchor),

            chartSpinner.topAnchor.constraint(equalTo: mainChartHost.topAnchor),
            chartSpinner.leadingAnchor.constraint(equalTo: mainChartHost.leadingAnchor),
            chartSpinner.trailingAnchor.constraint(equalTo: mainChartHost.trailingAnchor),
            chartSpinner.bottomAnchor.constraint(equalTo: mainChartHost.bottomAnchor),

            chartEmptyLabel.centerXAnchor.constraint(equalTo: mainChartHost.centerXAnchor),
            chartEmptyLabel.centerYAnchor.constraint(equalTo: mainChartHost.centerYAnchor),

            orderBookToggleBtn.trailingAnchor.constraint(equalTo: mainChartHost.trailingAnchor),
            orderBookToggleBtn.centerYAnchor.constraint(equalTo: mainChartHost.centerYAnchor),
            orderBookToggleBtn.widthAnchor.constraint(equalToConstant: 20),
            orderBookToggleBtn.heightAnchor.constraint(equalToConstant: 36),
        ])

        // 时间轴（支持 3 列分时 / 5 列五日日期）+ 十字星时间胶囊
        timeAxisView.heightAnchor.constraint(equalToConstant: 18).isActive = true
        timeAxisStack.axis = .horizontal
        timeAxisStack.distribution = .equalSpacing
        timeAxisStack.alignment = .center
        timeAxisStack.translatesAutoresizingMaskIntoConstraints = false
        timeAxisView.addSubview(timeAxisStack)
        updateTimeAxisLabels(["09:30", "11:30/13:00", "15:00"])

        crosshairTimePill.isHidden = true
        crosshairTimePill.font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold)
        crosshairTimePill.textColor = .white
        crosshairTimePill.backgroundColor = MarketTheme.primaryColor
        crosshairTimePill.layer.cornerRadius = 4
        crosshairTimePill.clipsToBounds = true
        crosshairTimePill.textAlignment = .center
        crosshairTimePill.translatesAutoresizingMaskIntoConstraints = false
        timeAxisView.addSubview(crosshairTimePill)
        crosshairTimeCenterX = crosshairTimePill.centerXAnchor.constraint(equalTo: timeAxisView.leadingAnchor, constant: 40)

        NSLayoutConstraint.activate([
            timeAxisStack.topAnchor.constraint(equalTo: timeAxisView.topAnchor),
            timeAxisStack.leadingAnchor.constraint(equalTo: timeAxisView.leadingAnchor),
            timeAxisStack.trailingAnchor.constraint(equalTo: timeAxisView.trailingAnchor),
            timeAxisStack.bottomAnchor.constraint(equalTo: timeAxisView.bottomAnchor),

            crosshairTimeCenterX,
            crosshairTimePill.centerYAnchor.constraint(equalTo: timeAxisView.centerYAnchor),
            crosshairTimePill.heightAnchor.constraint(equalToConstant: 16),
        ])

        // 5. 副图指标栏 + 副图
        let subBar = UIStackView()
        subBar.axis = .horizontal
        subBar.spacing = 8
        subBar.alignment = .center
        subIndBtn.setTitle("成交量 ▾", for: .normal)
        subIndBtn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        subIndBtn.setTitleColor(.label, for: .normal)
        subIndBtn.backgroundColor = MarketTheme.softFill
        subIndBtn.layer.cornerRadius = 11
        subIndBtn.applyContentInsets(UIEdgeInsets(top: 3, left: 9, bottom: 3, right: 9))
        subIndBtn.addTarget(self, action: #selector(handleSubIndicatorTap(_:)), for: .touchUpInside)

        subValLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        subValLbl.textColor = .secondaryLabel

        let fullscreenBtn = UIButton(type: .system)
        fullscreenBtn.setImage(Self.makeFullscreenExpandIcon(), for: .normal)
        fullscreenBtn.tintColor = .secondaryLabel
        fullscreenBtn.backgroundColor = MarketTheme.softFill
        fullscreenBtn.layer.cornerRadius = 12
        fullscreenBtn.widthAnchor.constraint(equalToConstant: 24).isActive = true
        fullscreenBtn.heightAnchor.constraint(equalToConstant: 24).isActive = true
        fullscreenBtn.addTarget(self, action: #selector(openFullscreenChart), for: .touchUpInside)

        subBar.addArrangedSubview(subIndBtn)
        subBar.addArrangedSubview(subValLbl)
        subBar.addArrangedSubview(UIView())
        subBar.addArrangedSubview(fullscreenBtn)

        subChart.heightAnchor.constraint(equalToConstant: 56).isActive = true

        let leftChartStack = UIStackView(arrangedSubviews: [mainChartHost, timeAxisView, subBar, subChart])
        leftChartStack.axis = .vertical
        leftChartStack.spacing = 6

        orderBookPanel.isHidden = true
        orderBookPanel.widthAnchor.constraint(equalToConstant: 122).isActive = true
        orderBookPanel.onTabChanged = { [weak self] tabIdx in
            guard let self else { return }
            if tabIdx == 1 {
                self.loadOrderBookTicks()
            } else {
                self.refreshOrderBookFiveLevels()
            }
        }

        let chartAreaRow = UIStackView(arrangedSubviews: [leftChartStack, orderBookPanel])
        chartAreaRow.axis = .horizontal
        chartAreaRow.alignment = .fill
        chartAreaRow.spacing = 8
        stack.addArrangedSubview(chartAreaRow)

        // 6. 相关板块横滑条（ETF / 商品 / 外汇 / 除中国以外的指数不显示相关板块）
        if !quote.isExchangeETF && quote.kind != .commodity && !isOverseasIndexTabMode {
            let boardScroll = UIScrollView()
            boardScroll.showsHorizontalScrollIndicator = false
            boardScroll.heightAnchor.constraint(equalToConstant: 44).isActive = true
            relatedBoardsStack.axis = .horizontal
            relatedBoardsStack.spacing = 8
            relatedBoardsStack.alignment = .center
            relatedBoardsStack.translatesAutoresizingMaskIntoConstraints = false
            boardScroll.addSubview(relatedBoardsStack)
            NSLayoutConstraint.activate([
                relatedBoardsStack.topAnchor.constraint(equalTo: boardScroll.contentLayoutGuide.topAnchor),
                relatedBoardsStack.bottomAnchor.constraint(equalTo: boardScroll.contentLayoutGuide.bottomAnchor),
                relatedBoardsStack.leadingAnchor.constraint(equalTo: boardScroll.contentLayoutGuide.leadingAnchor),
                relatedBoardsStack.trailingAnchor.constraint(equalTo: boardScroll.contentLayoutGuide.trailingAnchor),
                relatedBoardsStack.heightAnchor.constraint(equalTo: boardScroll.frameLayoutGuide.heightAnchor),
            ])
            stack.addArrangedSubview(boardScroll)
        }

        return container
    }

    private func setupBottomBar() {
        bottomBar.backgroundColor = .clear
        bottomBar.layer.cornerRadius = 31
        bottomBar.layer.shadowColor = UIColor.black.cgColor
        bottomBar.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.30 : 0.10
        bottomBar.layer.shadowOffset = CGSize(width: 0, height: 4)
        bottomBar.layer.shadowRadius = 14
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let bottomBlur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        bottomBlur.layer.cornerRadius = 31
        bottomBlur.clipsToBounds = true
        bottomBlur.layer.borderWidth = 0.5
        bottomBlur.layer.borderColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.16)
                : UIColor.white.withAlphaComponent(0.78)
        }.cgColor
        bottomBlur.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(bottomBlur)
        NSLayoutConstraint.activate([
            bottomBlur.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            bottomBlur.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            bottomBlur.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            bottomBlur.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
        ])

        // 左下：行业板块快捷弹层触发（使用 SF Symbol 图标，展开时 180° 旋转，避免 Unicode 字符大小不一致）
        bottomSectorChev.image = UIImage(
            systemName: "chevron.up",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold)
        )
        bottomSectorChev.tintColor = .secondaryLabel
        bottomSectorChev.contentMode = .scaleAspectFit
        bottomSectorChev.translatesAutoresizingMaskIntoConstraints = false
        bottomSectorChev.heightAnchor.constraint(equalToConstant: 10).isActive = true

        bottomSectorPctLbl.text = "+0.00%"
        bottomSectorPctLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        bottomSectorPctLbl.textAlignment = .center

        bottomSectorNameLbl.text = "所属行业"
        bottomSectorNameLbl.font = .systemFont(ofSize: 10.5)
        bottomSectorNameLbl.textColor = .secondaryLabel
        bottomSectorNameLbl.textAlignment = .center

        let leftSectorStack = UIStackView(arrangedSubviews: [bottomSectorChev, bottomSectorPctLbl, bottomSectorNameLbl])
        leftSectorStack.axis = .vertical
        leftSectorStack.spacing = 1
        leftSectorStack.alignment = .center
        leftSectorStack.widthAnchor.constraint(equalToConstant: quote.isExchangeETF ? 60 : 72).isActive = true
        leftSectorStack.setContentHuggingPriority(.required, for: .horizontal)
        leftSectorStack.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.toggleQuickMarketPopup() })

        // ETF 专属：上证指数旁「讨论区」入口（含未读更新小红点）
        var barItems: [UIView] = [leftSectorStack]
        if quote.isExchangeETF {
            let discBtn = UIButton(type: .system)
            var discCfg = UIButton.Configuration.plain()
            discCfg.image = UIImage(
                systemName: "bubble.left.and.text.bubble.right",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
            )
            discCfg.title = "讨论区"
            discCfg.imagePlacement = .top
            discCfg.imagePadding = 3
            discCfg.contentInsets = .zero
            discCfg.baseForegroundColor = .secondaryLabel
            discCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = .systemFont(ofSize: 10.5, weight: .medium)
                return out
            }
            discBtn.configuration = discCfg
            discBtn.widthAnchor.constraint(equalToConstant: 44).isActive = true
            discBtn.addTarget(self, action: #selector(openETFDiscussion), for: .touchUpInside)

            etfDiscussionUnreadDot.backgroundColor = .systemRed
            etfDiscussionUnreadDot.layer.cornerRadius = 3.5
            etfDiscussionUnreadDot.layer.borderWidth = 1.0
            etfDiscussionUnreadDot.layer.borderColor = UIColor.systemBackground.cgColor
            etfDiscussionUnreadDot.isHidden = true
            etfDiscussionUnreadDot.isUserInteractionEnabled = false
            etfDiscussionUnreadDot.translatesAutoresizingMaskIntoConstraints = false
            discBtn.addSubview(etfDiscussionUnreadDot)
            NSLayoutConstraint.activate([
                etfDiscussionUnreadDot.topAnchor.constraint(equalTo: discBtn.topAnchor, constant: 1),
                etfDiscussionUnreadDot.trailingAnchor.constraint(equalTo: discBtn.trailingAnchor, constant: -6),
                etfDiscussionUnreadDot.widthAnchor.constraint(equalToConstant: 7),
                etfDiscussionUnreadDot.heightAnchor.constraint(equalToConstant: 7),
            ])
            barItems.append(discBtn)
        }

        // 中间：加入自选按钮（撑满中间区域）
        watchBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .semibold)
        watchBtn.setTitleColor(.white, for: .normal)
        watchBtn.backgroundColor = MarketTheme.primaryColor
        watchBtn.layer.cornerRadius = 21
        watchBtn.heightAnchor.constraint(equalToConstant: 42).isActive = true
        watchBtn.setContentHuggingPriority(.defaultLow, for: .horizontal)
        watchBtn.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        watchBtn.addTarget(self, action: #selector(toggleWatch), for: .touchUpInside)

        // 提醒按钮（复用编辑分组中的铃铛图标与提醒设置页）
        let alertBtn = UIButton(type: .system)
        var alertCfg = UIButton.Configuration.plain()
        let hasAlert = MarketStore.shared.stockPriceAlert(for: quote.id)?.hasAnyRule == true
        alertCfg.image = UIImage(
            systemName: hasAlert ? "bell.fill" : "bell",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        )
        alertCfg.title = "提醒"
        alertCfg.imagePlacement = .top
        alertCfg.imagePadding = 3
        alertCfg.contentInsets = .zero
        alertCfg.baseForegroundColor = hasAlert ? MarketTheme.primaryColor : .secondaryLabel
        alertCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        alertBtn.configuration = alertCfg
        alertBtn.widthAnchor.constraint(equalToConstant: 42).isActive = true
        alertBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let vc = MarketStockAlertSheetViewController(quote: self.quote)
            vc.onSaved = { [weak alertBtn, weak self] in
                guard let self, let alertBtn else { return }
                let active = MarketStore.shared.stockPriceAlert(for: self.quote.id)?.hasAnyRule == true
                var cfg = alertBtn.configuration
                cfg?.image = UIImage(
                    systemName: active ? "bell.fill" : "bell",
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
                )
                cfg?.baseForegroundColor = active ? MarketTheme.primaryColor : .secondaryLabel
                alertBtn.configuration = cfg
            }
            self.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)

        // 右侧：刷新按钮（与提醒按钮图标、字号、间距完全一致）
        let refreshBtn = UIButton(type: .system)
        var refreshCfg = UIButton.Configuration.plain()
        refreshCfg.image = UIImage(
            systemName: "arrow.clockwise",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        )
        refreshCfg.title = "刷新"
        refreshCfg.imagePlacement = .top
        refreshCfg.imagePadding = 3
        refreshCfg.contentInsets = .zero
        refreshCfg.baseForegroundColor = .secondaryLabel
        refreshCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        refreshBtn.configuration = refreshCfg
        refreshBtn.widthAnchor.constraint(equalToConstant: 42).isActive = true
        refreshBtn.addTarget(self, action: #selector(manualRefresh), for: .touchUpInside)

        // 横向分屏专用的底部收起图标按钮（点击收起底栏释放纵向盯盘空间）
        collapseBottomBtn.setImage(
            UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)),
            for: .normal
        )
        collapseBottomBtn.tintColor = .secondaryLabel
        collapseBottomBtn.backgroundColor = MarketTheme.softFill
        collapseBottomBtn.layer.cornerRadius = 13
        collapseBottomBtn.widthAnchor.constraint(equalToConstant: 26).isActive = true
        collapseBottomBtn.heightAnchor.constraint(equalToConstant: 26).isActive = true
        collapseBottomBtn.isHidden = true
        collapseBottomBtn.addTarget(self, action: #selector(collapseBottomBarTapped), for: .touchUpInside)

        barItems.append(contentsOf: [watchBtn, alertBtn, refreshBtn, collapseBottomBtn])
        let barStack = UIStackView(arrangedSubviews: barItems)
        barStack.axis = .horizontal
        barStack.alignment = .center
        barStack.spacing = quote.isExchangeETF ? 6 : 10
        barStack.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(barStack)

        expandBottomBarBtn.setImage(
            UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)),
            for: .normal
        )
        expandBottomBarBtn.tintColor = .secondaryLabel
        expandBottomBarBtn.backgroundColor = MarketTheme.cardBackground.withAlphaComponent(0.94)
        expandBottomBarBtn.layer.cornerRadius = 15
        expandBottomBarBtn.layer.borderWidth = 0.5
        expandBottomBarBtn.layer.borderColor = UIColor.separator.cgColor
        expandBottomBarBtn.layer.shadowColor = UIColor.black.cgColor
        expandBottomBarBtn.layer.shadowOpacity = 0.12
        expandBottomBarBtn.layer.shadowOffset = CGSize(width: 0, height: 2)
        expandBottomBarBtn.layer.shadowRadius = 4
        expandBottomBarBtn.isHidden = true
        expandBottomBarBtn.translatesAutoresizingMaskIntoConstraints = false
        expandBottomBarBtn.addTarget(self, action: #selector(expandBottomBarTapped), for: .touchUpInside)
        view.addSubview(expandBottomBarBtn)

        NSLayoutConstraint.activate([
            barStack.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
            barStack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 16),
            barStack.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -16),

            expandBottomBarBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            expandBottomBarBtn.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            expandBottomBarBtn.widthAnchor.constraint(equalToConstant: 30),
            expandBottomBarBtn.heightAnchor.constraint(equalToConstant: 30),
        ])
    }

    private func updateHorizontalSplitBottomBarControls() {
        let isHorizontalSplit = (parent is SplitScreenViewController)
            && (parent?.view.bounds.width ?? 0) > (parent?.view.bounds.height ?? 0)
        collapseBottomBtn.isHidden = !isHorizontalSplit
        if !isHorizontalSplit, isBottomBarCollapsed {
            setBottomBarCollapsed(false, animated: false)
        }
    }

    @objc private func collapseBottomBarTapped() {
        setBottomBarCollapsed(true, animated: true)
    }

    @objc private func expandBottomBarTapped() {
        setBottomBarCollapsed(false, animated: true)
    }

    private func setBottomBarCollapsed(_ collapsed: Bool, animated: Bool) {
        guard isBottomBarCollapsed != collapsed else { return }
        isBottomBarCollapsed = collapsed
        scrollBottomToBarConstraint.isActive = !collapsed
        scrollBottomToViewConstraint.isActive = collapsed
        scrollView.contentInset.bottom = collapsed ? 0 : 72
        scrollView.verticalScrollIndicatorInsets.bottom = collapsed ? 0 : 72
        bottomBar.isHidden = collapsed
        expandBottomBarBtn.isHidden = !collapsed
        if animated {
            UIView.animate(withDuration: 0.22) {
                self.view.layoutIfNeeded()
            }
        }
    }

    // MARK: - 回调绑定

    private func bindCallbacks() {
        stickyTabsView.onSelectMainTab = { [weak self] tab in
            guard let self else { return }
            self.stickyPlaceholderHeight.constant = self.stickyTabsView.preferredHeight
            self.showTabPane(tab)
            self.view.layoutIfNeeded()
            self.updateStickyTabsPosition()
        }

        stickyTabsView.onSelectDynamicSub = { [weak self] idx in
            self?.dynamicTabView.selectSubTab(idx)
        }

        stickyTabsView.onSelectProfileSub = { [weak self] idx in
            self?.profileTabView.selectSubTab(idx)
        }

        mainChart.onCrosshairChanged = { [weak self] idx, candle, ratio in
            self?.handleCrosshairUpdate(index: idx, candle: candle, ratio: ratio)
        }

        mainChart.onCrosshairActiveChanged = { [weak self] active in
            self?.scrollView.isScrollEnabled = !active
        }

        mainChart.onVisibleRangeChanged = { [weak self] range in
            guard let self, !self.currentPeriod.isIntraday, !range.isEmpty, range.upperBound <= self.currentCandles.count else { return }
            self.subChart.visibleRange = range
            let slice = self.currentCandles[range]
            if let first = slice.first, let last = slice.last {
                let mid = slice[slice.index(slice.startIndex, offsetBy: slice.count / 2)]
                self.updateTimeAxisLabels([first.date, mid.date, last.date])
            }
        }

        dynamicTabView.onOpenURL = { [weak self] _, urlStr in
            self?.openWebPage(urlStr)
        }

        overseasNewsTabView.onOpenURL = { [weak self] _, urlStr in
            self?.openWebPage(urlStr)
        }

        overseasNewsTabView.onLoadMore = { [weak self] in
            guard let self else { return }
            let nextPage = self.overseasNewsPage + 1
            StockDetailService.shared.fetchOverseasIndexNews(for: self.quote, page: nextPage, pageSize: 20) { [weak self] articles, hasMore in
                guard let self else { return }
                self.overseasNewsPage = nextPage
                self.overseasNewsTabView.append(news: articles, hasMore: hasMore)
            }
        }

        overseasRelatedFundsView.onSelectETF = { [weak self] item in
            guard let self else { return }
            let rawCode = String(item.id.dropFirst(2))
            let reg: MarketRegion = item.id.hasPrefix("sh") ? .cnSH : .cnSZ
            let target = MarketQuote(
                id: item.id, code: rawCode, name: item.name, shortName: item.name,
                kind: .stock, region: reg, price: item.nav, prevClose: item.nav,
                open: item.nav, high: item.nav, low: item.nav, change: 0,
                changePercent: item.changePct ?? 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            self.navigationController?.pushViewController(MarketStockDetailViewController(quote: target), animated: true)
        }

        overseasRelatedFundsView.onSelectOTCFund = { [weak self] item in
            guard let self else { return }
            let target = MarketQuote(
                id: "fund_\(item.id)", code: item.id, name: item.name, shortName: item.name,
                kind: .fund, region: .fund, price: item.nav, prevClose: item.nav,
                open: item.nav, high: item.nav, low: item.nav, change: 0,
                changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            self.navigationController?.pushViewController(MarketFundDetailViewController(quote: target), animated: true)
        }

        overseasRelatedFundsView.onTapTrackingErrorInfo = { [weak self] in
            let msg = "跟踪误差衡量指数基金收益率与标的指数收益率之间的偏离程度。跟踪误差越小，说明基金越紧密地拟合标的指数走势。"
            self?.present(StockInfoModalViewController(title: "跟踪误差说明", message: msg), animated: true)
        }

        etfHoldingsTabView.onSelectHolding = { [weak self] targetQuote in
            self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: targetQuote), animated: true)
        }

        etfProfileTabView.onOpenPerformanceMore = { [weak self] initialTab, snap in
            self?.navigationController?.pushViewController(
                StockETFPerformanceFullViewController(initialTab: initialTab, snapshot: snap),
                animated: true
            )
        }

        etfProfileTabView.onSelectManager = { [weak self] mgr in
            self?.navigationController?.pushViewController(
                FundManagerDetailViewController(manager: mgr),
                animated: true
            )
        }

        etfProfileTabView.onShowRankInfo = { [weak self] investType in
            self?.presentRankInfoModal(investType: investType)
        }

        profileTabView.onOpenMainBizInfo = { [weak self] in
            self?.showSimpleAlert(title: "主营构成", message: "即主营业务收入构成。其中，主营业务收入是指企业从事某种主要生产、经营活动所取得的营业收入。")
        }

        profileTabView.onOpenPeerCompareSheet = { [weak self] in
            guard let self else { return }
            self.showSimpleAlert(title: "行业对比", message: "所属行业：\(self.profileSnapshot?.industryName ?? "所属行业")（\(self.profileSnapshot?.industryRankText ?? "--")）")
        }

        profileTabView.onOpenFinanceSheet = { [weak self] in
            self?.presentFinanceRadarSheet()
        }

        oneChartTabView.onOpenFinanceSheet = { [weak self] in
            self?.presentFinanceRadarSheet()
        }

        oneChartTabView.onOpenIndustrySheet = { [weak self] in
            self?.stickyTabsView.selectMainTab(.profile, notify: true)
        }

        oneChartTabView.onOpenAnalysisInfo = { [weak self] in
            self?.showSimpleAlert(
                title: "近期股价影响分析",
                message: "综合分析公司经营、行业动向、题材热点与行情推动四个维度，并结合实时行情、资金流、财报与机构研报综合刻画影响程度，仅供参考，不构成投资建议。"
            )
        }

        oneChartTabView.onOpenDynamicTab = { [weak self] subIdx in
            self?.stickyTabsView.selectMainTab(.dynamic, notify: true)
            self?.dynamicTabView.selectSubTab(subIdx)
        }

        oneChartTabView.onScrollToMarketDriver = { [weak self] targetView in
            guard let self else { return }
            let rect = targetView.convert(targetView.bounds, to: self.scrollView)
            let y = max(0, rect.minY - self.stickyTabsView.preferredHeight - 10)
            self.scrollView.setContentOffset(CGPoint(x: 0, y: y), animated: true)
        }

        pankouDropdown.onCardFrameChanged = { [weak self] cardFrame in
            guard let self, !self.pankouDropdown.isHidden else { return }
            self.applyScrollDropdownCutout(from: self.pankouDropdown, cardFrame: cardFrame)
        }
        pankouDropdown.onDismiss = { [weak self] in
            self?.pankouDropdown.isHidden = true
            self?.clearScrollDropdownCutout()
            self?.pankouChevronIcon?.isHidden = false
        }
        pankouDropdown.onShowInfo = { [weak self] title, msg in
            self?.showSimpleAlert(title: title, message: msg)
        }

        ahDropdown.onCardFrameChanged = { [weak self] cardFrame in
            guard let self, !self.ahDropdown.isHidden else { return }
            self.applyScrollDropdownCutout(from: self.ahDropdown, cardFrame: cardFrame)
        }
        ahDropdown.onDismiss = { [weak self] in
            self?.ahDropdown.isHidden = true
            self?.clearScrollDropdownCutout()
            self?.setAHChevron(expanded: false)
            self?.pankouChevronIcon?.isHidden = false
        }
        ahDropdown.onJumpToPair = { [weak self] in
            self?.ahDropdown.isHidden = true
            self?.clearScrollDropdownCutout()
            self?.setAHChevron(expanded: false)
            self?.pankouChevronIcon?.isHidden = false
            self?.openPairedAHStock()
        }
        ahDropdown.onChangeYears = { [weak self] years in
            self?.loadAHRatioHistory(years: years)
        }
        ahDropdown.onShowInfo = { [weak self] in
            self?.showSimpleAlert(
                title: "AH比价",
                message: "用于对比同一个股票在A股和港股强弱走势。比值变大时，A股走势更强，比值变小时，港股走势更强。AH比价=A股价格/港股价格*港币汇率。"
            )
        }

        quickMarketPopup.onDismiss = { [weak self] in
            self?.closeQuickMarketPopup()
        }

        quickMarketPopup.onSelectItem = { [weak self] item in
            guard let self else { return }
            self.updateBottomSectorButton(name: item.name, pct: item.changePct)
            if let idx = self.quickMarketItems.firstIndex(where: { $0.key == item.key }) {
                StockDetailService.shared.fetchQuickMarketItem(secID: item.secID, fallbackName: item.name) { [weak self] price, chg, pct, pre, pts in
                    guard let self, idx < self.quickMarketItems.count else { return }
                    self.quickMarketItems[idx].price = price
                    self.quickMarketItems[idx].change = chg
                    self.quickMarketItems[idx].changePct = pct
                    self.quickMarketItems[idx].prevClose = pre
                    self.quickMarketItems[idx].points = pts
                    self.quickMarketPopup.updateItem(at: idx, price: price, change: chg, pct: pct, prevClose: pre, points: pts)
                    if self.bottomSectorNameLbl.text == item.name {
                        self.updateBottomSectorButton(name: item.name, pct: pct)
                    }
                }
            }
        }
    }

    // MARK: - 滚动与双行吸顶

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateStickyTabsPosition()
        let y = scrollView.contentOffset.y
        if y > 76 {
            let color = MarketTheme.changeColor(for: quote.changePercent)
            navSubLbl.text = "\(quote.formattedPrice)  \(MarketTheme.formatSigned(quote.change))  \(MarketTheme.formatPercent(quote.changePercent))"
            navSubLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            navSubLbl.textColor = color
        } else {
            navSubLbl.text = quote.statusText
            navSubLbl.font = .systemFont(ofSize: 11, weight: .regular)
            navSubLbl.textColor = .secondaryLabel
        }
    }

    private func setupNewsScrollTopButton() {
        newsScrollTopBtn.alpha = 0
        newsScrollTopBtn.isHidden = true
        newsScrollTopBtn.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.86)
        newsScrollTopBtn.layer.cornerRadius = 21
        newsScrollTopBtn.layer.borderWidth = 0.5
        newsScrollTopBtn.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        newsScrollTopBtn.layer.shadowColor = MarketTheme.primaryColor.cgColor
        newsScrollTopBtn.layer.shadowOpacity = 0.28
        newsScrollTopBtn.layer.shadowRadius = 10
        newsScrollTopBtn.layer.shadowOffset = CGSize(width: 0, height: 4)
        newsScrollTopBtn.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(
            systemName: "arrow.up",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        ))
        icon.tintColor = .white
        icon.isUserInteractionEnabled = false
        icon.translatesAutoresizingMaskIntoConstraints = false
        newsScrollTopBtn.addSubview(icon)

        newsScrollTopBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let targetY = max(0, self.stickyPlaceholder.convert(self.stickyPlaceholder.bounds, to: self.scrollView).minY)
            self.scrollView.setContentOffset(CGPoint(x: 0, y: targetY), animated: true)
        }, for: .touchUpInside)

        view.addSubview(newsScrollTopBtn)
        NSLayoutConstraint.activate([
            newsScrollTopBtn.widthAnchor.constraint(equalToConstant: 42),
            newsScrollTopBtn.heightAnchor.constraint(equalToConstant: 42),
            newsScrollTopBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            newsScrollTopBtn.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -14),

            icon.centerXAnchor.constraint(equalTo: newsScrollTopBtn.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: newsScrollTopBtn.centerYAnchor),
        ])
    }

    private func updateNewsScrollTopButtonVisibility() {
        let placeholderY = stickyPlaceholder.convert(stickyPlaceholder.bounds, to: scrollView).minY
        let shouldShow = isOverseasIndexTabMode
            && !overseasNewsTabView.isHidden
            && scrollView.contentOffset.y > placeholderY + 260
        if shouldShow {
            if newsScrollTopBtn.isHidden {
                newsScrollTopBtn.isHidden = false
                newsScrollTopBtn.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
                UIView.animate(withDuration: 0.20) {
                    self.newsScrollTopBtn.alpha = 1
                    self.newsScrollTopBtn.transform = .identity
                }
            }
        } else if !newsScrollTopBtn.isHidden {
            UIView.animate(withDuration: 0.16, animations: {
                self.newsScrollTopBtn.alpha = 0
                self.newsScrollTopBtn.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
            }) { _ in
                self.newsScrollTopBtn.isHidden = true
            }
        }
    }

    private func updateStickyTabsPosition() {
        let placeholderY = stickyPlaceholder.convert(stickyPlaceholder.bounds, to: scrollView).minY
        let targetTop = max(0, placeholderY - scrollView.contentOffset.y)
        stickyTopConstraint.constant = targetTop
        stickyTabsView.setPinned(targetTop <= 0.5)
        // 海外指数「资讯」Tab 滚到底部自动加载下一页
        if isOverseasIndexTabMode, !overseasNewsTabView.isHidden {
            let maxOffset = scrollView.contentSize.height - scrollView.bounds.height
            if maxOffset > 80, scrollView.contentOffset.y >= maxOffset - 160 {
                overseasNewsTabView.triggerLoadMoreIfNeeded()
            }
        }
        updateNewsScrollTopButtonVisibility()
    }

    private static var softTabContainerBg: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? MarketTheme.pageBackground
                : UIColor(red: 0.973, green: 0.976, blue: 0.984, alpha: 1) // #F8F9FB 浅灰底色
        }
    }

    private func showTabPane(_ tab: StockDetailMainTab) {
        capitalTabView.isHidden = tab != .capital
        dynamicTabView.isHidden = tab != .dynamic
        etfHoldingsTabView.isHidden = tab != .holdings
        oneChartTabView.isHidden = tab != .oneChart
        let isETFProfile = quote.isExchangeETF && tab == .profile
        etfProfileTabView.isHidden = !isETFProfile
        profileTabView.isHidden = !(!quote.isExchangeETF && tab == .profile)
        overseasRelatedFundsView.isHidden = tab != .relatedFunds
        overseasNewsTabView.isHidden = tab != .news
        updateNewsScrollTopButtonVisibility()

        // ETF 简况与持仓均通栏无缝衔接在 Tab 下方，其余模式透出全屏天气背景
        let isETFSeamless = quote.isExchangeETF && (tab == .profile || tab == .holdings)
        tabHostTopConstraint.constant = isETFSeamless ? 0 : 10
        tabHostLeadingConstraint.constant = isETFSeamless ? 0 : 12
        tabHostTrailingConstraint.constant = isETFSeamless ? 0 : -12
        tabContainer.backgroundColor = (isETFSeamless && !AppGlassTheme.isEnabled) ? MarketTheme.cardBackground : .clear
    }

    private func presentRankInfoModal(investType: String) {
        let text = "平台采用最新的同类业绩排名，按照证监会一级分类或者在原一级分类基础上按照资产维度向下细分，在同一维度内进行对比。本基金所在分类为：\(investType)。"
        present(StockInfoModalViewController(title: "同类排名说明", message: text), animated: true)
    }

    // MARK: - 菜单与图表交互

    /// 更多周期（季K / 年K / 分钟K）自定义无下划线圆角气泡弹出框
    @objc private func handleMinuteMenuTap(_ sender: UIButton) {
        let periods: [StockDetailChartPeriod] = [.quarter, .year, .m1, .m5, .m15, .m30, .m60]
        let host = navigationController?.view ?? view!
        let container = UIView()
        container.backgroundColor = .clear
        container.translatesAutoresizingMaskIntoConstraints = false

        let dimDismiss = UIView()
        dimDismiss.backgroundColor = .clear
        dimDismiss.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(dimDismiss)

        let card = UIView()
        card.backgroundColor = .clear
        card.layer.cornerRadius = 14
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.34 : 0.14
        card.layer.shadowRadius = 16
        card.layer.shadowOffset = CGSize(width: 0, height: 6)
        card.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(card)

        let cardBlur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        cardBlur.layer.cornerRadius = 14
        cardBlur.clipsToBounds = true
        cardBlur.layer.borderWidth = 0.5
        cardBlur.layer.borderColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.16)
                : UIColor.white.withAlphaComponent(0.75)
        }.cgColor
        cardBlur.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(cardBlur)
        NSLayoutConstraint.activate([
            cardBlur.topAnchor.constraint(equalTo: card.topAnchor),
            cardBlur.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            cardBlur.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            cardBlur.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        cardBlur.contentView.addSubview(stack)

        let dismissAction: () -> Void = {
            UIView.animate(withDuration: 0.14, animations: { container.alpha = 0 }) { _ in
                container.removeFromSuperview()
            }
        }
        dimDismiss.addGestureRecognizer(ClosureTapGesture { dismissAction() })

        for p in periods {
            let isOn = (currentPeriod == p)
            let rowBtn = UIControl()
            rowBtn.heightAnchor.constraint(equalToConstant: 38).isActive = true

            let titleLbl = UILabel()
            titleLbl.text = p.rawValue
            titleLbl.font = .systemFont(ofSize: 13.5, weight: isOn ? .semibold : .regular)
            titleLbl.textColor = isOn ? MarketTheme.primaryColor : .label
            titleLbl.isUserInteractionEnabled = false
            titleLbl.translatesAutoresizingMaskIntoConstraints = false
            rowBtn.addSubview(titleLbl)

            let checkIV = UIImageView(image: UIImage(systemName: "checkmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)))
            checkIV.tintColor = MarketTheme.primaryColor
            checkIV.isHidden = !isOn
            checkIV.isUserInteractionEnabled = false
            checkIV.translatesAutoresizingMaskIntoConstraints = false
            rowBtn.addSubview(checkIV)

            NSLayoutConstraint.activate([
                titleLbl.leadingAnchor.constraint(equalTo: rowBtn.leadingAnchor, constant: 14),
                titleLbl.centerYAnchor.constraint(equalTo: rowBtn.centerYAnchor),
                checkIV.trailingAnchor.constraint(equalTo: rowBtn.trailingAnchor, constant: -14),
                checkIV.centerYAnchor.constraint(equalTo: rowBtn.centerYAnchor),
            ])

            rowBtn.addAction(UIAction { [weak self] _ in
                dismissAction()
                guard let self, self.currentPeriod != p else { return }
                self.selectPeriod(p)
            }, for: .touchUpInside)
            stack.addArrangedSubview(rowBtn)
        }

        host.addSubview(container)
        let anchorRect = sender.convert(sender.bounds, to: host)
        let cardW: CGFloat = 128
        let leftX = min(max(12, anchorRect.midX - cardW * 0.5), host.bounds.width - cardW - 12)
        let topY = anchorRect.maxY + 6

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: host.topAnchor),
            container.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            dimDismiss.topAnchor.constraint(equalTo: container.topAnchor),
            dimDismiss.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            dimDismiss.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            dimDismiss.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: leftX),
            card.topAnchor.constraint(equalTo: container.topAnchor, constant: topY),
            card.widthAnchor.constraint(equalToConstant: cardW),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])

        container.alpha = 0
        card.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        UIView.animate(withDuration: 0.16, delay: 0, options: .curveEaseOut) {
            container.alpha = 1
            card.transform = .identity
        }
    }

    private func makeMainIndicatorMenu() -> UIMenu {
        let actions = StockMainIndicator.allCases.map { ind in
            UIAction(title: ind.rawValue, state: currentMainInd == ind ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.currentMainInd = ind
                self.mainChart.mainIndicator = ind
                self.maPickerBtn.setTitle("\(ind.rawValue) ▾", for: .normal)
                self.maPickerBtn.menu = self.makeMainIndicatorMenu()
                self.updateLegendText()
            }
        }
        return UIMenu(title: "主图指标", children: actions)
    }

    /// 图4：美股 23 小时分时下拉菜单（自动切换 / 盘前分时 / 盘中分时 / 盘后分时 / 夜盘分时 / 全部分时）
    private func makeUSSessionMenu() -> UIMenu {
        let actions = USMarketSession.allCases.map { session in
            UIAction(title: session.rawValue, state: selectedUSSession == session ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.selectedUSSession = session
                if let firstBtn = self.periodButtons.first {
                    firstBtn.setTitle("\(session.shortTabTitle) ▾", for: .normal)
                    firstBtn.menu = self.makeUSSessionMenu()
                }
                if self.currentPeriod != .min {
                    self.selectPeriod(.min)
                } else {
                    self.updateOrderBookControlsVisibility()
                    self.loadChartData()
                }
            }
        }
        return UIMenu(title: "", children: actions)
    }

    private func loadUSExtendedQuoteIfNeeded() {
        guard quote.region == .us, quote.kind != .index else { return }
        StockDetailService.shared.fetchUSCrossMarketAndExtendedSessions(for: quote) { [weak self] crossLink, rows in
            guard let self else { return }
            self.latestUSCrossLink = crossLink
            self.latestUSExtRows = rows
            self.renderUSExtendedSection()
            self.syncLatestExtendedPointIfNeeded()
        }
        StockDetailService.shared.fetchUpcomingEarningsDisclosure(for: quote) { [weak self] disclosure in
            guard let self else { return }
            self.latestUSEarnings = disclosure
            self.renderUSExtendedSection()
        }
    }

    private func renderUSExtendedSection() {
        usExtSectionStack.spacing = 0
        usExtSectionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let hasCross = latestUSCrossLink != nil
        let hasRows = !latestUSExtRows.isEmpty
        let hasEarnings = latestUSEarnings != nil
        usExtSectionStack.isHidden = !(hasCross || hasRows || hasEarnings)
        guard !usExtSectionStack.isHidden else { return }

        if let link = latestUSCrossLink {
            let rowCtrl = UIControl()
            rowCtrl.heightAnchor.constraint(equalToConstant: 26).isActive = true
            let leftLbl = UILabel()
            let col = MarketTheme.changeColor(for: link.changePercent)
            let attr = NSMutableAttributedString(string: "\(link.marketTitle)  ", attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel])
            attr.append(NSAttributedString(string: "\(link.priceText)  \(MarketTheme.formatPercent(link.changePercent))", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium), .foregroundColor: col]))
            leftLbl.attributedText = attr
            leftLbl.isUserInteractionEnabled = false
            leftLbl.translatesAutoresizingMaskIntoConstraints = false
            let chev = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)))
            chev.tintColor = .tertiaryLabel
            chev.isUserInteractionEnabled = false
            chev.translatesAutoresizingMaskIntoConstraints = false
            rowCtrl.addSubview(leftLbl)
            rowCtrl.addSubview(chev)
            NSLayoutConstraint.activate([
                leftLbl.leadingAnchor.constraint(equalTo: rowCtrl.leadingAnchor),
                leftLbl.centerYAnchor.constraint(equalTo: rowCtrl.centerYAnchor),
                chev.trailingAnchor.constraint(equalTo: rowCtrl.trailingAnchor),
                chev.centerYAnchor.constraint(equalTo: rowCtrl.centerYAnchor),
            ])
            rowCtrl.addAction(UIAction { [weak self] _ in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: link.targetQuote), animated: true)
            }, for: .touchUpInside)
            usExtSectionStack.addArrangedSubview(rowCtrl)
        }

        for item in latestUSExtRows {
            let isExpanded = expandedUSSessionTags.contains(item.sessionTag)

            let headerCtrl = UIControl()
            headerCtrl.heightAnchor.constraint(equalToConstant: 26).isActive = true
            let col = MarketTheme.changeColor(for: item.changePercent)
            let leftLbl = UILabel()
            let attr = NSMutableAttributedString(string: "\(item.sessionTag)  ", attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel])
            let valStr = String(format: "%.3f  %@  %@", item.price, MarketTheme.formatSigned(item.change, decimals: 3), MarketTheme.formatPercent(item.changePercent))
            attr.append(NSAttributedString(string: valStr, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium), .foregroundColor: col]))
            leftLbl.attributedText = attr
            leftLbl.isUserInteractionEnabled = false
            leftLbl.translatesAutoresizingMaskIntoConstraints = false

            let timeLbl = UILabel()
            timeLbl.text = item.timeText
            timeLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            timeLbl.textColor = .secondaryLabel
            timeLbl.isUserInteractionEnabled = false
            timeLbl.translatesAutoresizingMaskIntoConstraints = false

            let chev = UIImageView(image: UIImage(systemName: isExpanded ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)))
            chev.tintColor = .tertiaryLabel
            chev.isUserInteractionEnabled = false
            chev.translatesAutoresizingMaskIntoConstraints = false

            headerCtrl.addSubview(leftLbl)
            headerCtrl.addSubview(timeLbl)
            headerCtrl.addSubview(chev)
            NSLayoutConstraint.activate([
                leftLbl.leadingAnchor.constraint(equalTo: headerCtrl.leadingAnchor),
                leftLbl.centerYAnchor.constraint(equalTo: headerCtrl.centerYAnchor),
                chev.trailingAnchor.constraint(equalTo: headerCtrl.trailingAnchor),
                chev.centerYAnchor.constraint(equalTo: headerCtrl.centerYAnchor),
                timeLbl.trailingAnchor.constraint(equalTo: chev.leadingAnchor, constant: -4),
                timeLbl.centerYAnchor.constraint(equalTo: headerCtrl.centerYAnchor),
            ])
            headerCtrl.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                if self.expandedUSSessionTags.contains(item.sessionTag) {
                    self.expandedUSSessionTags.remove(item.sessionTag)
                } else {
                    self.expandedUSSessionTags.insert(item.sessionTag)
                }
                self.renderUSExtendedSection()
            }, for: .touchUpInside)
            usExtSectionStack.addArrangedSubview(headerCtrl)

            if isExpanded {
                func makeExtKV(_ k1: String, _ v1: String, _ c1: UIColor, _ k2: String, _ v2: String) -> UIView {
                    func pair(_ k: String, _ v: String, _ c: UIColor) -> UIView {
                        let r = UIStackView()
                        r.axis = .horizontal
                        let kl = UILabel()
                        kl.text = k
                        kl.font = .systemFont(ofSize: 12.5)
                        kl.textColor = .secondaryLabel
                        let vl = UILabel()
                        vl.text = v
                        vl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
                        vl.textColor = c
                        vl.textAlignment = .right
                        r.addArrangedSubview(kl)
                        r.addArrangedSubview(vl)
                        return r
                    }
                    let row = UIStackView(arrangedSubviews: [pair(k1, v1, c1), pair(k2, v2, .label)])
                    row.axis = .horizontal
                    row.distribution = .fillEqually
                    row.spacing = 24
                    return row
                }
                let detailBox = UIStackView(arrangedSubviews: [
                    makeExtKV("最高", String(format: "%.3f", item.high), MarketTheme.upColor, "成交额", item.amountText),
                    makeExtKV("最低", String(format: "%.3f", item.low), MarketTheme.downColor, "成交量", item.volumeText),
                ])
                detailBox.axis = .vertical
                detailBox.spacing = 5
                detailBox.layoutMargins = UIEdgeInsets(top: 2, left: 0, bottom: 6, right: 0)
                detailBox.isLayoutMarginsRelativeArrangement = true
                usExtSectionStack.addArrangedSubview(detailBox)
            }
        }

        if let earnings = latestUSEarnings {
            let eCtrl = UIControl()
            eCtrl.heightAnchor.constraint(equalToConstant: 26).isActive = true

            let icon = UIImageView(image: UIImage(systemName: "doc.text", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)))
            icon.tintColor = MarketTheme.primaryColor
            icon.isUserInteractionEnabled = false
            icon.translatesAutoresizingMaskIntoConstraints = false

            let lbl = UILabel()
            lbl.text = earnings.summaryText
            lbl.font = .systemFont(ofSize: 12.5, weight: .regular)
            lbl.textColor = .label
            lbl.lineBreakMode = .byTruncatingTail
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false

            eCtrl.addSubview(icon)
            eCtrl.addSubview(lbl)
            NSLayoutConstraint.activate([
                icon.leadingAnchor.constraint(equalTo: eCtrl.leadingAnchor),
                icon.centerYAnchor.constraint(equalTo: eCtrl.centerYAnchor),
                icon.widthAnchor.constraint(equalToConstant: 14),
                icon.heightAnchor.constraint(equalToConstant: 14),

                lbl.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 6),
                lbl.trailingAnchor.constraint(equalTo: eCtrl.trailingAnchor),
                lbl.centerYAnchor.constraint(equalTo: eCtrl.centerYAnchor),
            ])
            eCtrl.addAction(UIAction { [weak self] _ in
                self?.presentEarningsDisclosurePopup(earnings)
            }, for: .touchUpInside)
            usExtSectionStack.addArrangedSubview(eCtrl)
        }
    }

    private func presentEarningsDisclosurePopup(_ disclosure: StockDetailService.StockEarningsDisclosure) {
        let overlay = UIView()
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        overlay.alpha = 0
        overlay.translatesAutoresizingMaskIntoConstraints = false

        let dismissTap = UIControl()
        dismissTap.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(dismissTap)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 16
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(card)

        let titleLbl = UILabel()
        titleLbl.text = "报表披露"
        titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLbl.textColor = .label
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let dateLbl = UILabel()
        dateLbl.text = disclosure.dateText
        dateLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        dateLbl.textColor = .secondaryLabel
        dateLbl.translatesAutoresizingMaskIntoConstraints = false

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.translatesAutoresizingMaskIntoConstraints = false

        let bodyLbl = UILabel()
        bodyLbl.numberOfLines = 0
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 5
        bodyLbl.attributedText = NSAttributedString(
            string: disclosure.detailText,
            attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.label, .paragraphStyle: para]
        )
        bodyLbl.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(titleLbl)
        card.addSubview(dateLbl)
        card.addSubview(closeBtn)
        card.addSubview(bodyLbl)

        let host = navigationController?.view ?? view!
        host.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: host.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            dismissTap.topAnchor.constraint(equalTo: overlay.topAnchor),
            dismissTap.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
            dismissTap.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
            dismissTap.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),

            card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 28),
            card.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -28),

            titleLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 20),
            titleLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),

            dateLbl.leadingAnchor.constraint(equalTo: titleLbl.trailingAnchor, constant: 8),
            dateLbl.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),

            closeBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.widthAnchor.constraint(equalToConstant: 28),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            bodyLbl.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 14),
            bodyLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            bodyLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            bodyLbl.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])

        let closeAction = UIAction { _ in
            UIView.animate(withDuration: 0.18, animations: {
                overlay.alpha = 0
            }) { _ in
                overlay.removeFromSuperview()
            }
        }
        dismissTap.addAction(closeAction, for: .touchUpInside)
        closeBtn.addAction(closeAction, for: .touchUpInside)

        UIView.animate(withDuration: 0.2) {
            overlay.alpha = 1
        }
    }

    private func loadCNIndexStatsIfNeeded() {
        guard quote.isCNMajorIndex else { return }
        MarketService.shared.fetchLiveMarketOverview { [weak self] snap in
            self?.cnOverviewSnapshot = snap
            self?.renderQuoteHeader()
        }
        MarketService.shared.fetchCNIndexBreadth { [weak self] map in
            guard let self else { return }
            if let b = map[self.quote.id] {
                self.cnIndexBreadth = b
                self.renderQuoteHeader()
            }
        }
    }

    private func openCNIndexMoreDetail() {
        let vc = CNIndexMoreDetailViewController(
            quote: quote,
            pankou: pankou,
            overview: cnOverviewSnapshot,
            breadth: cnIndexBreadth
        )
        navigationController?.pushViewController(vc, animated: true)
    }

    /// 图3：副图指标自定义无下划线圆角气泡弹出框（支持直接点击切换）
    @objc private func handleSubIndicatorTap(_ sender: UIButton) {
        let host = navigationController?.view ?? view!
        let container = UIView()
        container.backgroundColor = .clear
        container.translatesAutoresizingMaskIntoConstraints = false

        let dimDismiss = UIView()
        dimDismiss.backgroundColor = .clear
        dimDismiss.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(dimDismiss)

        let card = UIView()
        card.backgroundColor = .clear
        card.layer.cornerRadius = 14
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.34 : 0.14
        card.layer.shadowRadius = 16
        card.layer.shadowOffset = CGSize(width: 0, height: 6)
        card.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(card)

        let cardBlur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        cardBlur.layer.cornerRadius = 14
        cardBlur.clipsToBounds = true
        cardBlur.layer.borderWidth = 0.5
        cardBlur.layer.borderColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.16)
                : UIColor.white.withAlphaComponent(0.75)
        }.cgColor
        cardBlur.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(cardBlur)
        NSLayoutConstraint.activate([
            cardBlur.topAnchor.constraint(equalTo: card.topAnchor),
            cardBlur.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            cardBlur.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            cardBlur.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        cardBlur.contentView.addSubview(stack)

        let dismissAction: () -> Void = {
            UIView.animate(withDuration: 0.14, animations: { container.alpha = 0 }) { _ in
                container.removeFromSuperview()
            }
        }
        dimDismiss.addGestureRecognizer(ClosureTapGesture { dismissAction() })

        for ind in StockSubIndicator.portraitMenuCases {
            let isOn = (ind == currentSubInd)
            let rowBtn = UIControl()
            rowBtn.heightAnchor.constraint(equalToConstant: 38).isActive = true

            let titleLbl = UILabel()
            titleLbl.text = ind.rawValue
            titleLbl.font = .systemFont(ofSize: 13.5, weight: isOn ? .semibold : .regular)
            titleLbl.textColor = isOn ? MarketTheme.primaryColor : .label
            titleLbl.isUserInteractionEnabled = false
            titleLbl.translatesAutoresizingMaskIntoConstraints = false
            rowBtn.addSubview(titleLbl)

            let checkIV = UIImageView(image: UIImage(systemName: "checkmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)))
            checkIV.tintColor = MarketTheme.primaryColor
            checkIV.isHidden = !isOn
            checkIV.isUserInteractionEnabled = false
            checkIV.translatesAutoresizingMaskIntoConstraints = false
            rowBtn.addSubview(checkIV)

            NSLayoutConstraint.activate([
                titleLbl.leadingAnchor.constraint(equalTo: rowBtn.leadingAnchor, constant: 14),
                titleLbl.centerYAnchor.constraint(equalTo: rowBtn.centerYAnchor),
                checkIV.trailingAnchor.constraint(equalTo: rowBtn.trailingAnchor, constant: -14),
                checkIV.centerYAnchor.constraint(equalTo: rowBtn.centerYAnchor),
            ])

            rowBtn.addAction(UIAction { [weak self] _ in
                dismissAction()
                guard let self, self.currentSubInd != ind else { return }
                self.currentSubInd = ind
                self.subChart.indicator = ind
                self.subIndBtn.setTitle("\(ind.rawValue) ▾", for: .normal)
                if ind == .volume {
                    self.updateLatestSubVolumeText()
                } else {
                    self.subValLbl.text = ""
                }
            }, for: .touchUpInside)
            stack.addArrangedSubview(rowBtn)
        }

        host.addSubview(container)
        let anchorRect = sender.convert(sender.bounds, to: host)
        let cardW: CGFloat = 138
        let cardH = CGFloat(StockSubIndicator.portraitMenuCases.count * 40 + 12)
        let leftX = min(max(12, anchorRect.minX), host.bounds.width - cardW - 12)
        let topY = max(host.safeAreaInsets.top + 8, anchorRect.minY - cardH - 6)

        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: host.topAnchor),
            container.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            dimDismiss.topAnchor.constraint(equalTo: container.topAnchor),
            dimDismiss.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            dimDismiss.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            dimDismiss.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: leftX),
            card.topAnchor.constraint(equalTo: container.topAnchor, constant: topY),
            card.widthAnchor.constraint(equalToConstant: cardW),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])

        container.alpha = 0
        UIView.animate(withDuration: 0.16) { container.alpha = 1 }
    }

    /// 绘制对角双折角全屏图标（右上 ┐ + 左下 └）
    private static func makeFullscreenExpandIcon() -> UIImage {
        let size = CGSize(width: 14, height: 14)
        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setStrokeColor(UIColor.label.cgColor)
            cg.setLineWidth(1.6)
            cg.setLineCap(.round)
            cg.setLineJoin(.round)

            // 右上折角 ┐
            cg.move(to: CGPoint(x: 7.2, y: 2.2))
            cg.addLine(to: CGPoint(x: 11.8, y: 2.2))
            cg.addLine(to: CGPoint(x: 11.8, y: 6.8))

            // 左下折角 └
            cg.move(to: CGPoint(x: 2.2, y: 7.2))
            cg.addLine(to: CGPoint(x: 2.2, y: 11.8))
            cg.addLine(to: CGPoint(x: 6.8, y: 11.8))

            cg.strokePath()
        }
        return img.withRenderingMode(.alwaysTemplate)
    }

    @objc private func toggleOrderBookPanel() {
        isOrderBookExpanded.toggle()
        orderBookPanel.isHidden = !isOrderBookExpanded
        let iconName = isOrderBookExpanded ? "chevron.right" : "chevron.left"
        orderBookToggleBtn.setImage(UIImage(systemName: iconName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold)), for: .normal)
        if isOrderBookExpanded {
            refreshOrderBookFiveLevels()
            if orderBookPanel.selectedTab == 1 {
                loadOrderBookTicks()
            }
        }
        mainChart.setNeedsDisplay()
        subChart.setNeedsDisplay()
    }

    private func refreshOrderBookFiveLevels() {
        if let pk = pankou, pk.isLive, !pk.asks.isEmpty || !pk.bids.isEmpty {
            let prev = pk.prevClose > 0 ? pk.prevClose : quote.prevClose
            orderBookPanel.configureFiveLevels(asks: pk.asks, bids: pk.bids, prevClose: prev, decimals: quote.priceDecimals)
            return
        }
        orderBookPanel.setFiveLevelsLoading(true)
        StockDetailService.shared.fetchPankouDetail(for: quote) { [weak self] latest in
            guard let self else { return }
            self.pankou = latest
            let prev = latest.prevClose > 0 ? latest.prevClose : self.quote.prevClose
            self.orderBookPanel.configureFiveLevels(asks: latest.asks, bids: latest.bids, prevClose: prev, decimals: self.quote.priceDecimals)
        }
    }

    private func loadOrderBookTicks() {
        orderBookPanel.setTicksLoading(true)
        StockDetailService.shared.fetchRealTimeTicks(for: quote, limit: 80) { [weak self] ticks in
            guard let self else { return }
            let prev = (self.pankou?.prevClose ?? 0) > 0 ? self.pankou!.prevClose : self.quote.prevClose
            self.orderBookPanel.configureTicks(ticks, prevClose: prev, decimals: self.quote.priceDecimals)
        }
    }

    @objc private func openFullscreenChart() {
        let vc = StockFullscreenChartViewController(
            quote: quote,
            pankou: pankou,
            period: currentPeriod,
            mainIndicator: currentMainInd,
            subIndicator: currentSubInd,
            settings: chartSettings
        )
        vc.onDismissState = { [weak self] period, mainInd, subInd, settings in
            guard let self else { return }
            let periodChanged = period != self.currentPeriod
            let adjustChanged = settings.adjustType != self.chartSettings.adjustType
            self.chartSettings = settings
            self.mainChart.settings = settings
            self.currentMainInd = mainInd
            self.mainChart.mainIndicator = mainInd
            self.maPickerBtn.setTitle("\(mainInd.rawValue) ▾", for: .normal)
            self.maPickerBtn.menu = self.makeMainIndicatorMenu()
            self.currentSubInd = subInd
            self.subChart.indicator = subInd
            self.subIndBtn.setTitle("\(subInd.rawValue) ▾", for: .normal)
            if periodChanged {
                self.selectPeriod(period)
            } else if adjustChanged, !period.isIntraday {
                self.adjustBadgeLbl.text = " \(settings.adjustType.title) "
                self.loadChartData()
            } else {
                self.updateLegendText()
            }
        }
        present(vc, animated: true)
    }

    @objc private func handlePeriodTap(_ sender: UIButton) {
        let periods: [StockDetailChartPeriod] = [.min, .fiveDay, .day, .week, .month]
        guard sender.tag < periods.count else { return }
        let tapped = periods[sender.tag]
        if sender.tag == 0, quote.supportsUSExtendedSessions {
            presentUSSessionPopover(anchor: sender)
            return
        }
        guard tapped != currentPeriod else { return }
        selectPeriod(tapped)
    }

    /// 图5：无下划线轻量气泡下拉菜单（复用自选弹框风格，不使用系统 UIMenu 分隔线）
    private func presentUSSessionPopover(anchor: UIView) {
        let host = navigationController?.view ?? view!
        let container = UIView()
        container.backgroundColor = .clear
        container.translatesAutoresizingMaskIntoConstraints = false

        let dimDismiss = UIView()
        dimDismiss.backgroundColor = .clear
        dimDismiss.translatesAutoresizingMaskIntoConstraints = false
        dimDismiss.addGestureRecognizer(ClosureTapGesture {
            container.removeFromSuperview()
        })
        container.addSubview(dimDismiss)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 12
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.14
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)
        card.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(card)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        for session in USMarketSession.allCases {
            let isSelected = (session == selectedUSSession)
            let row = UIControl()
            row.layer.cornerRadius = 8
            row.backgroundColor = isSelected ? MarketTheme.primaryColor.withAlphaComponent(0.08) : .clear
            row.heightAnchor.constraint(equalToConstant: 36).isActive = true

            let lbl = UILabel()
            lbl.text = session.rawValue
            lbl.font = .systemFont(ofSize: 13.5, weight: isSelected ? .medium : .regular)
            lbl.textColor = isSelected ? MarketTheme.primaryColor : .label
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(lbl)

            let check = UIImageView(image: UIImage(systemName: "checkmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)))
            check.tintColor = MarketTheme.primaryColor
            check.isHidden = !isSelected
            check.isUserInteractionEnabled = false
            check.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(check)

            NSLayoutConstraint.activate([
                lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
                lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                check.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
                check.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])

            row.addAction(UIAction { [weak self] _ in
                container.removeFromSuperview()
                guard let self else { return }
                let unchanged = (self.selectedUSSession == session && self.currentPeriod == .min)
                guard !unchanged else { return }
                self.selectedUSSession = session
                if let firstBtn = self.periodButtons.first {
                    firstBtn.setTitle("\(session.shortTabTitle) ▾", for: .normal)
                }
                if self.currentPeriod != .min {
                    self.selectPeriod(.min)
                } else {
                    self.updateOrderBookControlsVisibility()
                    self.loadChartData()
                }
            }, for: .touchUpInside)
            stack.addArrangedSubview(row)
        }

        host.addSubview(container)
        let anchorRect = anchor.convert(anchor.bounds, to: host)
        NSLayoutConstraint.activate([
            container.topAnchor.constraint(equalTo: host.topAnchor),
            container.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            dimDismiss.topAnchor.constraint(equalTo: container.topAnchor),
            dimDismiss.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            dimDismiss.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            dimDismiss.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            card.topAnchor.constraint(equalTo: container.topAnchor, constant: anchorRect.maxY + 6),
            card.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: max(12, anchorRect.minX)),
            card.widthAnchor.constraint(equalToConstant: 132),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -6),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])
    }

    private func selectPeriod(_ period: StockDetailChartPeriod) {
        currentPeriod = period
        dismissCrosshair()
        let basePeriods: [StockDetailChartPeriod] = [.min, .fiveDay, .day, .week, .month]
        for (i, b) in periodButtons.enumerated() {
            StockDetailUI.stylePill(b, active: basePeriods[i] == period)
        }
        if period.isMoreSub {
            minuteMenuBtn.setTitle("\(period.rawValue) ▾", for: .normal)
            StockDetailUI.stylePill(minuteMenuBtn, active: true)
        } else {
            minuteMenuBtn.setTitle("更多 ▾", for: .normal)
            StockDetailUI.stylePill(minuteMenuBtn, active: false)
        }

        let isK = !period.isIntraday
        legendRow.isHidden = !isK
        maPickerBtn.isHidden = !isK
        adjustBadgeLbl.isHidden = !isK
        updateOrderBookControlsVisibility()
        adjustBadgeLbl.text = " \(chartSettings.adjustType.title) "
        mainChart.period = period
        subChart.isIntradayMin = period.isIntraday
        loadChartData()
    }

    @objc private func openChartSettings() {
        let sheet = StockChartSettingsSheetViewController(settings: chartSettings)
        sheet.onSave = { [weak self] updated in
            guard let self else { return }
            let needReload = updated.adjustType != self.chartSettings.adjustType && !self.currentPeriod.isIntraday
            self.chartSettings = updated
            self.mainChart.settings = updated
            self.adjustBadgeLbl.text = " \(updated.adjustType.title) "
            if needReload { self.loadChartData() }
        }
        if let presentation = sheet.sheetPresentationController {
            presentation.detents = [.medium()]
            presentation.prefersGrabberVisible = true
        }
        present(sheet, animated: true)
    }

    @objc private func dismissCrosshair() {
        mainChart.clearCrosshair()
        periodBar.isHidden = false
        crosshairBar.isHidden = true
        crosshairTimePill.isHidden = true
        subChart.crosshairRatio = nil
    }

    private func handleCrosshairUpdate(index: Int?, candle: MarketCandle?, ratio: CGFloat?) {
        guard let idx = index, let c = candle, let r = ratio else {
            periodBar.isHidden = false
            crosshairBar.isHidden = true
            crosshairTimePill.isHidden = true
            subChart.crosshairRatio = nil
            updateLatestSubVolumeText()
            return
        }

        periodBar.isHidden = true
        crosshairBar.isHidden = false
        subChart.crosshairRatio = r

        let volStr = formatSubVolume(c.volume)
        subValLbl.text = volStr

        let grayAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]
        let blackAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold),
            .foregroundColor: UIColor.label,
        ]
        func changeAttrs(for val: Double) -> [NSAttributedString.Key: Any] {
            [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold),
                .foregroundColor: MarketTheme.changeColor(for: val),
            ]
        }
        func makeField(_ prefix: String, _ val: String, attrs: [NSAttributedString.Key: Any], align: NSTextAlignment = .left) -> UILabel {
            let l = UILabel()
            l.textAlignment = align
            l.adjustsFontSizeToFitWidth = true
            l.minimumScaleFactor = 0.78
            let a = NSMutableAttributedString()
            if !prefix.isEmpty { a.append(NSAttributedString(string: prefix, attributes: grayAttrs)) }
            a.append(NSAttributedString(string: val, attributes: attrs))
            l.attributedText = a
            return l
        }

        crosshairStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let priceFmt = "%.\(quote.priceDecimals)f"
        if currentPeriod.isIntraday {
            let base = mainChart.prevClose > 0 ? mainChart.prevClose : (quote.prevClose > 0 ? quote.prevClose : c.open)
            let diff = c.close - base
            let pct = base > 0 ? (diff / base) * 100.0 : 0
            let timeLbl = makeField("", c.date, attrs: grayAttrs, align: .left)
            timeLbl.setContentHuggingPriority(.required, for: .horizontal)
            timeLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

            let priceLbl = makeField("价 ", String(format: priceFmt, c.close), attrs: changeAttrs(for: diff))
            priceLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

            let pctLbl = makeField("幅 ", MarketTheme.formatPercent(pct), attrs: changeAttrs(for: diff))
            let diffLbl = makeField("额 ", MarketTheme.formatSigned(diff, decimals: quote.priceDecimals), attrs: changeAttrs(for: diff))
            let volLbl = makeField("量 ", volStr, attrs: blackAttrs, align: .right)
            volLbl.setContentHuggingPriority(.required, for: .horizontal)

            let row = UIStackView(arrangedSubviews: [timeLbl, priceLbl, pctLbl, diffLbl, UIView(), volLbl])
            row.axis = .horizontal
            row.distribution = .fill
            row.spacing = 6
            row.alignment = .center
            crosshairStack.addArrangedSubview(row)
        } else {
            let prevClose = idx > 0 ? currentCandles[idx - 1].close : c.open
            let kDiff = c.close - prevClose
            let kPct = prevClose > 0 ? (kDiff / prevClose) * 100.0 : 0
            let row1 = UIStackView(arrangedSubviews: [
                makeField("", c.date, attrs: grayAttrs, align: .left),
                makeField("开 ", String(format: priceFmt, c.open), attrs: changeAttrs(for: c.open - prevClose), align: .left),
                makeField("高 ", String(format: priceFmt, c.high), attrs: changeAttrs(for: c.high - prevClose), align: .left),
                makeField("幅 ", MarketTheme.formatPercent(kPct), attrs: changeAttrs(for: kDiff), align: .left),
            ])
            row1.axis = .horizontal
            row1.distribution = .fillEqually
            row1.spacing = 4
            row1.alignment = .center

            let row2 = UIStackView(arrangedSubviews: [
                makeField("成交 ", volStr, attrs: blackAttrs, align: .left),
                makeField("收 ", String(format: priceFmt, c.close), attrs: changeAttrs(for: kDiff), align: .left),
                makeField("低 ", String(format: priceFmt, c.low), attrs: changeAttrs(for: c.low - prevClose), align: .left),
                makeField("额 ", MarketTheme.formatSigned(kDiff, decimals: quote.priceDecimals), attrs: changeAttrs(for: kDiff), align: .left),
            ])
            row2.axis = .horizontal
            row2.distribution = .fillEqually
            row2.spacing = 4
            row2.alignment = .center

            crosshairStack.addArrangedSubview(row1)
            crosshairStack.addArrangedSubview(row2)
        }

        crosshairTimePill.text = " \(c.date) "
        crosshairTimePill.isHidden = false
        let rawX = r * timeAxisView.bounds.width
        let clampedX = max(34, min(max(34, timeAxisView.bounds.width - 34), rawX))
        crosshairTimeCenterX.constant = clampedX
    }

    private func formatSubVolume(_ vol: Double) -> String {
        guard vol > 0 else { return "--" }
        let unit = (quote.region == .us || quote.region == .hk || quote.region == .kr) ? "股" : "手"
        if vol >= 1e8 { return String(format: "%.2f亿%@", vol / 1e8, unit) }
        if vol >= 1e4 { return String(format: "%.2f万%@", vol / 1e4, unit) }
        return String(format: "%.0f%@", vol, unit)
    }

    private func updateLatestSubVolumeText() {
        let latestNonZero = currentCandles.last(where: { $0.volume > 0 })?.volume ?? 0
        subValLbl.text = formatSubVolume(latestNonZero)
    }

    private func updateLegendText() {
        guard !currentCandles.isEmpty else { return }
        updateLatestSubVolumeText()
        guard !currentPeriod.isIntraday else { return }
        let closes = currentCandles.map(\.close)
        switch currentMainInd {
        case .ma:
            let m5 = StockDetailMainChartView.sma(closes, period: 5).last ?? nil
            let m10 = StockDetailMainChartView.sma(closes, period: 10).last ?? nil
            let m20 = StockDetailMainChartView.sma(closes, period: 20).last ?? nil
            legendLbl.text = String(format: "MA5:%.2f  MA10:%.2f  MA20:%.2f", m5 ?? quote.price, m10 ?? quote.price, m20 ?? quote.price)
        case .ema:
            let e5 = StockDetailMainChartView.ema(closes, period: 5).last ?? nil
            let e10 = StockDetailMainChartView.ema(closes, period: 10).last ?? nil
            legendLbl.text = String(format: "EMA5:%.2f  EMA10:%.2f", e5 ?? quote.price, e10 ?? quote.price)
        case .boll:
            let (u, m, l) = StockDetailMainChartView.boll(closes, period: 20)
            legendLbl.text = String(format: "UP:%.2f  MID:%.2f  DN:%.2f", (u.last ?? nil) ?? quote.price, (m.last ?? nil) ?? quote.price, (l.last ?? nil) ?? quote.price)
        }
    }

    // MARK: - 盘口 & 快捷大盘弹层 & 底窗

    private func applyScrollDropdownCutout(from dropdown: UIView, cardFrame: CGRect) {
        guard cardFrame.height > 1 else { return }
        let holeInScroll = dropdown.convert(cardFrame, to: scrollView)
        let path = UIBezierPath(rect: scrollView.bounds)
        let hole = UIBezierPath(
            roundedRect: holeInScroll,
            byRoundingCorners: [.bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: 18, height: 18)
        )
        path.append(hole)
        dropdownScrollCutoutMask.frame = scrollView.bounds
        dropdownScrollCutoutMask.path = path.cgPath
        scrollView.layer.mask = dropdownScrollCutoutMask
    }

    private func clearScrollDropdownCutout() {
        scrollView.layer.mask = nil
    }

    private func dropdownTopOffsetUnderQuoteHeader() -> CGFloat {
        let rect = quoteHeaderRow.convert(quoteHeaderRow.bounds, to: view)
        let safeTop = view.safeAreaInsets.top
        return max(0, rect.maxY - safeTop + 18)
    }

    private func openPankouDropdown() {
        guard !quote.isOverseasMajorIndex, !quote.isUSMajorIndex, let pk = pankou else { return }
        // 同时只能展开一个面板：先收起 AH 面板（若有）
        if !ahDropdown.isHidden {
            ahDropdown.isHidden = true
            clearScrollDropdownCutout()
            setAHChevron(expanded: false)
        }
        if !pankouDropdown.isHidden {
            pankouDropdown.isHidden = true
            clearScrollDropdownCutout()
            pankouChevronIcon?.isHidden = false
            return
        }
        pankouTopConstraint.constant = dropdownTopOffsetUnderQuoteHeader()
        let isUSStock = quote.region == .us && quote.kind != .index
        pankouDropdown.setMood(skyBackdropView.mood)
        pankouDropdown.configure(pankou: pk, stockCode: quote.code, isETF: quote.isExchangeETF, isUSStock: isUSStock, priceDecimals: quote.priceDecimals)
        pankouDropdown.isHidden = false
        pankouDropdown.setNeedsLayout()
        pankouDropdown.layoutIfNeeded()
        pankouChevronIcon?.isHidden = true
        // 顺带拉取最新盘口，确保换手率/成交量实时同步
        StockDetailService.shared.fetchPankouDetail(for: quote) { [weak self] latest in
            guard let self, latest.isLive else { return }
            self.pankou = latest
            self.renderQuoteHeader()
            if !self.pankouDropdown.isHidden {
                self.pankouDropdown.configure(pankou: latest, stockCode: self.quote.code, isETF: self.quote.isExchangeETF, isUSStock: isUSStock, priceDecimals: self.quote.priceDecimals)
            }
        }
    }

    /// 图10：溢价率说明弹框（复用全局统一 StockInfoModalViewController）
    private func showPremiumInfoModal() {
        let body = "ETF溢价率是指ETF在场内二级市场的交易价格与实时参考净值（IOPV）之间的差异。\n溢价率为正：当ETF在二级市场的交易价格高于实时参考净值时，就出现了溢价，代表ETF买入情绪较高；\n溢价率为负：当ETF交易价格低于实时参考净值时，就出现了折价。这种情况下，ETF可能会有补涨空间。"
        present(StockInfoModalViewController(title: "什么是溢价率", message: body), animated: true)
    }

    private func setupQuickMarketDefaults() {
        let indCode = pankou?.industryCode ?? ""
        let indName = pankou?.industryName ?? ""
        let hasValidSector = !quote.isExchangeETF && !indCode.isEmpty && !indName.isEmpty && indName != "所属行业"
        var items: [QuickMarketPopupItem] = []
        if hasValidSector {
            items.append(QuickMarketPopupItem(key: "sector", tabTitle: "行业板块", name: indName, secID: indCode, price: 0, change: 0, changePct: pankou?.industryChangePct ?? 0, prevClose: 0, points: []))
        }
        items.append(contentsOf: [
            QuickMarketPopupItem(key: "sh", tabTitle: "上证指数", name: "上证指数", secID: "1.000001", price: 0, change: 0, changePct: 0, prevClose: 0, points: []),
            QuickMarketPopupItem(key: "sz", tabTitle: "深证成指", name: "深证成指", secID: "0.399001", price: 0, change: 0, changePct: 0, prevClose: 0, points: []),
            QuickMarketPopupItem(key: "cyb", tabTitle: "创业板指", name: "创业板指", secID: "0.399006", price: 0, change: 0, changePct: 0, prevClose: 0, points: []),
            QuickMarketPopupItem(key: "kc50", tabTitle: "科创50", name: "科创50", secID: "1.000688", price: 0, change: 0, changePct: 0, prevClose: 0, points: []),
            QuickMarketPopupItem(key: "bz50", tabTitle: "北证50", name: "北证50", secID: "0.899050", price: 0, change: 0, changePct: 0, prevClose: 0, points: []),
        ])
        quickMarketItems = items
        quickMarketPopup.configure(items: quickMarketItems)
        if !hasValidSector, (bottomSectorNameLbl.text ?? "").isEmpty || bottomSectorNameLbl.text == "所属行业" {
            bottomSectorNameLbl.text = "上证指数"
        }
    }

    private func toggleQuickMarketPopup() {
        let willShow = quickMarketPopup.isHidden
        quickMarketPopup.isHidden = !willShow
        UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseInOut]) {
            self.bottomSectorChev.transform = willShow ? CGAffineTransform(rotationAngle: .pi) : .identity
        }
        if willShow, let first = quickMarketItems.first {
            StockDetailService.shared.fetchQuickMarketItem(secID: first.secID, fallbackName: first.name) { [weak self] price, chg, pct, pre, pts in
                guard let self else { return }
                self.quickMarketPopup.updateItem(at: 0, price: price, change: chg, pct: pct, prevClose: pre, points: pts)
                self.updateBottomSectorButton(name: first.name, pct: pct)
            }
        }
    }

    private func closeQuickMarketPopup() {
        quickMarketPopup.isHidden = true
        UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseInOut]) {
            self.bottomSectorChev.transform = .identity
        }
    }

    private func updateBottomSectorButton(name: String, pct: Double) {
        bottomSectorNameLbl.text = name
        bottomSectorPctLbl.text = MarketTheme.formatPercent(pct)
        bottomSectorPctLbl.textColor = MarketTheme.changeColor(for: pct)
    }

    private func presentFinanceRadarSheet() {
        guard let oc = oneChartSnapshot else { return }
        let vc = StockFinanceRadarSheetViewController(stockName: quote.name, rankLabel: oc.financeRankLabel, dims: oc.financeDims)
        if let presentation = vc.sheetPresentationController {
            presentation.detents = [.large()]
            presentation.prefersGrabberVisible = true
        }
        present(vc, animated: true)
    }

    // MARK: - 底部按钮交互

    private func updateWatchButton() {
        let watched = MarketStore.shared.isWatched(quote.id)
        watchBtn.setTitle(watched ? "✓ 已自选" : "自选", for: .normal)
    }

    @objc private func toggleWatch() {
        if MarketStore.shared.isWatched(quote.id) {
            MarketStore.shared.toggleWatch(quote)
            updateWatchButton()
        } else {
            let sheet = MarketAddToGroupSheetViewController(quotes: [quote])
            sheet.modalPresentationStyle = .overFullScreen
            present(sheet, animated: false)
        }
    }

    @objc private func manualRefresh() {
        RefreshSoundManager.shared.playIfEnabled()
        if quote.isExchangeETF {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleETFDiscussionReadChanged),
                name: FundDiscussionReadStore.didChangeNotification,
                object: nil
            )
            checkETFDiscussionUnreadDot()
        }
        loadAllData()
    }

    // MARK: - 数据加载

    private var tradingDayTotalSlots: Int {
        switch quote.region {
        case .hk: return 331
        case .us: return 391
        default: return 241
        }
    }

    private func loadAllData() {
        // 先立即渲染首屏骨架/默认数据，避免页面进入时底部空白等待
        if capitalSnapshot == nil {
            let initCap = StockCapitalFlowSnapshot(
                mainInflowYi: 0, mainOutflowYi: 0, retailInflowYi: 0, retailOutflowYi: 0,
                superLargeYi: 0, largeYi: 0, mediumYi: 0, smallYi: 0, intradayPoints: [], recent20Days: []
            )
            capitalTabView.configure(snapshot: initCap)
        }
        if profileSnapshot == nil {
            let initProf = StockDetailService.shared.makeFallbackProfile(for: quote, pankou: pankou)
            profileTabView.configure(snapshot: initProf)
            rebuildOneChart()
        }

        // 所有请求并行触发，互不阻塞
        refreshLiveQuote()
        loadChartData()

        StockDetailService.shared.fetchPankouDetail(for: quote) { [weak self] detail in
            guard let self else { return }
            if detail.isLive || self.pankou == nil {
                self.pankou = detail
            }
            self.syncGlobalIndexPrevCloseIfNeeded(detail)
            self.renderQuoteHeader()
            if self.quote.isExchangeETF || detail.industryName.isEmpty || detail.industryName == "所属行业" || (detail.industryCode ?? "").isEmpty {
                self.setupQuickMarketDefaults()
                StockDetailService.shared.fetchQuickMarketItem(secID: "1.000001", fallbackName: "上证指数") { [weak self] price, chg, pct, pre, pts in
                    guard let self else { return }
                    self.updateBottomSectorButton(name: "上证指数", pct: pct)
                    if let idx = self.quickMarketItems.firstIndex(where: { $0.secID == "1.000001" }) {
                        self.quickMarketPopup.updateItem(at: idx, price: price, change: chg, pct: pct, prevClose: pre, points: pts)
                    }
                }
            } else {
                self.updateBottomSectorButton(name: detail.industryName, pct: detail.industryChangePct)
                self.setupQuickMarketDefaults()
            }
            if !self.quote.isExchangeETF {
                StockDetailService.shared.fetchRelatedBoards(for: self.quote, industryName: detail.industryName) { [weak self] boards in
                    self?.renderRelatedBoards(boards)
                }
                if detail.isLive {
                    StockDetailService.shared.fetchCapitalFlow(for: self.quote, pankou: detail) { [weak self] cap in
                        guard let self else { return }
                        self.capitalSnapshot = cap
                        self.capitalTabView.configure(snapshot: cap)
                        self.rebuildOneChart()
                    }
                }
            }
        }

        if quote.isExchangeETF {
            etfHoldingsTabView.setLoading()
            StockDetailService.shared.fetchETFHoldings(for: quote) { [weak self] snap in
                self?.etfHoldingsTabView.configure(snapshot: snap)
            }
            etfProfileTabView.setLoading()
            StockDetailService.shared.fetchETFProfile(for: quote) { [weak self] snap in
                self?.etfProfileTabView.configure(snapshot: snap)
            }
        } else {
            StockDetailService.shared.fetchCapitalFlow(for: quote, pankou: pankou) { [weak self] cap in
                guard let self else { return }
                self.capitalSnapshot = cap
                self.capitalTabView.configure(snapshot: cap)
                self.rebuildOneChart()
            }

            StockDetailService.shared.fetchProfileSnapshot(for: quote, pankou: pankou) { [weak self] prof in
                guard let self else { return }
                self.profileSnapshot = prof
                self.profileTabView.configure(snapshot: prof)
                self.rebuildOneChart()
            }
        }

        if isOverseasIndexTabMode {
            let initialFunds = OverseasRelatedFundCatalog.items(for: quote)
            overseasRelatedFundsView.configure(for: quote, items: initialFunds)
            OverseasRelatedFundCatalog.fetchLiveMetrics(for: initialFunds) { [weak self] liveFunds in
                guard let self else { return }
                self.overseasRelatedFundsView.configure(for: self.quote, items: liveFunds)
            }
            overseasNewsPage = 1
            StockDetailService.shared.fetchOverseasIndexNews(for: quote, page: 1, pageSize: 20) { [weak self] articles, hasMore in
                self?.overseasNewsTabView.configure(news: articles, hasMore: hasMore)
            }
        } else {
            StockDetailService.shared.fetchDynamicData(for: quote) { [weak self] news, anns, reports, stats in
                guard let self else { return }
                self.reportStats = stats
                self.dynamicTabView.configure(price: self.quote.price, news: news, announcements: anns, reports: reports, stats: stats)
                self.rebuildOneChart()
            }
        }
    }

    private func updateTimeAxisLabels(_ labels: [String]) {
        timeAxisStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let isFiveDayAxis = currentPeriod == .fiveDay
        timeAxisStack.distribution = isFiveDayAxis && labels.count >= 4 ? .fillEqually : .equalSpacing
        for (i, text) in labels.enumerated() {
            let l = UILabel()
            l.text = text
            l.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
            l.textColor = .secondaryLabel
            if isFiveDayAxis, labels.count >= 4 {
                l.textAlignment = .center
            } else {
                l.textAlignment = i == 0 ? .left : (i == labels.count - 1 ? .right : .center)
            }
            timeAxisStack.addArrangedSubview(l)
        }
    }

    private func loadChartData() {
        let reqPeriod = currentPeriod
        mainChart.candles = []
        subChart.candles = []
        legendLbl.text = ""
        subValLbl.text = "--"
        chartEmptyLabel.isHidden = true
        chartSpinner.isHidden = false
        chartSpinner.startShimmer()

        if reqPeriod.isIntraday {
            loadUSExtendedQuoteIfNeeded()
            StockDetailService.shared.fetchIntradaySeries(for: quote, isFiveDay: reqPeriod == .fiveDay, usSession: selectedUSSession) { [weak self] res in
                guard let self, self.currentPeriod == reqPeriod else { return }
                self.chartSpinner.stopShimmer()
                self.chartSpinner.isHidden = true
                self.currentCandles = res.candles
                let effectiveEmptySession = self.quote.supportsUSExtendedSessions
                    && (self.selectedUSSession == .preMarket || self.selectedUSSession == .postMarket || self.selectedUSSession == .overnight)
                self.chartEmptyLabel.isHidden = !(res.candles.isEmpty && reqPeriod == .min && effectiveEmptySession)
                self.mainChart.intradayTotalSlots = res.totalSlots
                self.mainChart.showLiveDot = res.isLiveSession
                self.subChart.intradayTotalSlots = res.totalSlots
                self.subChart.isIntradayMin = true
                let resolvedPrev: Double = {
                    if self.quote.id.hasPrefix("em_100_") || self.quote.isOverseasMajorIndex, let pkPrev = self.pankou?.prevClose, pkPrev > 0 {
                        return pkPrev
                    }
                    return res.prevClose > 0 ? res.prevClose : self.quote.prevClose
                }()
                self.mainChart.prevClose = resolvedPrev
                self.mainChart.candles = res.candles
                self.subChart.candles = res.candles
                self.syncLatestExtendedPointIfNeeded()
                self.updateLegendText()
                if !res.axisLabels.isEmpty {
                    self.updateTimeAxisLabels(res.axisLabels)
                }
            }
        } else {
            StockDetailService.shared.fetchChartCandles(for: quote, period: reqPeriod, adjust: chartSettings.adjustType) { [weak self] candles in
                guard let self, self.currentPeriod == reqPeriod else { return }
                self.chartSpinner.stopShimmer()
                self.chartSpinner.isHidden = true
                self.currentCandles = candles
                self.subChart.isIntradayMin = false
                self.mainChart.prevClose = self.quote.prevClose
                self.mainChart.candles = candles
                self.subChart.candles = candles
                self.updateLegendText()
                if let first = candles.first, let last = candles.last {
                    self.updateTimeAxisLabels([first.date, candles[candles.count / 2].date, last.date])
                }
            }
        }
    }

    private func refreshLiveQuote() {
        guard !isRefreshingQuote else { return }
        isRefreshingQuote = true
        MarketService.shared.fetchLiveQuotes(for: [quote]) { [weak self] updated in
            guard let self else { return }
            self.isRefreshingQuote = false
            if let latest = updated.first {
                self.quote = latest
                self.renderQuoteHeader()
            }
        }

        // 交易中静默同步盘口（量/额/换/ETF/港股折价/五档买卖）与分时曲线、最新成交手数（不清空画面、不弹转圈）
        StockDetailService.shared.fetchPankouDetail(for: quote) { [weak self] detail in
            guard let self, detail.isLive else { return }
            self.pankou = detail
            self.syncGlobalIndexPrevCloseIfNeeded(detail)
            self.renderQuoteHeader()
            if self.isOrderBookExpanded {
                self.refreshOrderBookFiveLevels()
            }
        }
        if isOrderBookExpanded, orderBookPanel.selectedTab == 1 {
            loadOrderBookTicks()
        }

        if currentPeriod.isIntraday, mainChart.selectedIndex == nil {
            let reqPeriod = currentPeriod
            loadUSExtendedQuoteIfNeeded()
            StockDetailService.shared.fetchIntradaySeries(for: quote, isFiveDay: reqPeriod == .fiveDay, usSession: selectedUSSession) { [weak self] res in
                guard let self, self.currentPeriod == reqPeriod, self.mainChart.selectedIndex == nil, !res.candles.isEmpty else { return }
                self.currentCandles = res.candles
                self.mainChart.intradayTotalSlots = res.totalSlots
                self.mainChart.showLiveDot = res.isLiveSession
                self.subChart.intradayTotalSlots = res.totalSlots
                let resolvedPrev: Double = {
                    if self.quote.id.hasPrefix("em_100_") || self.quote.isOverseasMajorIndex, let pkPrev = self.pankou?.prevClose, pkPrev > 0 {
                        return pkPrev
                    }
                    return res.prevClose > 0 ? res.prevClose : self.quote.prevClose
                }()
                self.mainChart.prevClose = resolvedPrev
                self.mainChart.candles = res.candles
                self.subChart.candles = res.candles
                self.syncLatestExtendedPointIfNeeded()
                if !res.axisLabels.isEmpty {
                    self.updateTimeAxisLabels(res.axisLabels)
                }
                self.updateLatestSubVolumeText()
            }
        }
    }

    /// 将头部实时夜盘/期货/海外指数最新价同步到分时图末点，避免 5 分钟 K 线或 Yahoo 延迟/截断导致图末时间与涨跌幅滞后
    private func syncLatestExtendedPointIfNeeded() {
        guard currentPeriod == .min, mainChart.selectedIndex == nil, !currentCandles.isEmpty else { return }
        if quote.isOverseasMajorIndex, quote.price > 0,
           let sched = quote.globalIndexSchedule, let tz = TimeZone(identifier: sched.tzIdentifier)
        {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = tz
            let comps = cal.dateComponents([.hour, .minute], from: Date())
            let curMin = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let isTrading = quote.region.isTradingNow()
            let targetHM = isTrading ? String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0) : sched.endHM
            if let last = currentCandles.last {
                let lastParts = last.date.split(separator: ":").compactMap { Int($0) }
                let lastMin = lastParts.count == 2 ? (lastParts[0] * 60 + lastParts[1]) : curMin
                let endParts = sched.endHM.split(separator: ":").compactMap { Int($0) }
                let endMin = endParts.count == 2 ? (endParts[0] * 60 + endParts[1]) : curMin
                let targetMin = isTrading ? curMin : endMin
                let lunch = quote.globalIndexLunchBreak
                if targetMin > lastMin {
                    let gap = min(35, targetMin - lastMin)
                    for step in 1 ..< gap {
                        let m = lastMin + step
                        if let lb = lunch, m > lb.startMin, m < lb.endMin { continue }
                        let stepHM = String(format: "%02d:%02d", m / 60, m % 60)
                        currentCandles.append(MarketCandle(date: stepHM, open: last.close, close: last.close, high: last.close, low: last.close, volume: 0))
                    }
                    currentCandles.append(MarketCandle(date: targetHM, open: last.close, close: quote.price, high: max(last.close, quote.price), low: min(last.close, quote.price), volume: 0))
                    mainChart.candles = currentCandles
                    subChart.candles = currentCandles
                } else if abs(last.close - quote.price) > 0.005 {
                    currentCandles[currentCandles.count - 1] = MarketCandle(
                        date: last.date, open: last.open, close: quote.price, high: max(last.high, quote.price), low: min(last.low, quote.price), volume: last.volume
                    )
                    mainChart.candles = currentCandles
                    subChart.candles = currentCandles
                }
            }
            return
        }
        if quote.isUSFuture, quote.price > 0, let last = currentCandles.last, abs(last.close - quote.price) > 0.0001 {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
            let comps = cal.dateComponents([.hour, .minute], from: Date())
            let hm = String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
            let updated = MarketCandle(date: hm, open: last.open, close: quote.price, high: max(last.high, quote.price), low: min(last.low, quote.price), volume: last.volume)
            if last.date == hm {
                currentCandles[currentCandles.count - 1] = updated
            } else {
                currentCandles.append(updated)
            }
            mainChart.candles = currentCandles
            subChart.candles = currentCandles
            return
        }
        let liveSession = USMarketSession.currentLiveSession()
        let effective = selectedUSSession == .auto ? liveSession : selectedUSSession
        guard quote.supportsUSExtendedSessions, !USMarketSession.isWeekend(), effective == .overnight, liveSession == .overnight,
              let nightRow = latestUSExtRows.first(where: { $0.sessionTag == "夜盘" }), nightRow.price > 0,
              let last = currentCandles.last
        else { return }
        let hm = nightRow.timeText.replacingOccurrences(of: " 美东", with: "").trimmingCharacters(in: .whitespaces)
        guard !hm.isEmpty, abs(last.close - nightRow.price) > 0.0001 || last.date != hm else { return }
        let updated = MarketCandle(date: hm, open: last.open, close: nightRow.price, high: max(last.high, nightRow.price), low: min(last.low, nightRow.price), volume: last.volume)
        if last.date == hm {
            currentCandles[currentCandles.count - 1] = updated
        } else {
            currentCandles.append(updated)
        }
        mainChart.candles = currentCandles
        subChart.candles = currentCandles
    }

    /// 外盘指数（如英国富时100 FTSE）盘口拿到真实昨收后，同步修正主价涨跌额/涨跌幅与分时图 0.00% 基准线，避免新浪隔日昨收拉扁曲线
    private func syncGlobalIndexPrevCloseIfNeeded(_ detail: StockPankouDetail) {
        guard quote.id.hasPrefix("em_100_") || quote.isOverseasMajorIndex, detail.prevClose > 0 else { return }
        if abs(detail.prevClose - quote.prevClose) > 0.01 {
            quote.prevClose = detail.prevClose
            if quote.price > 0 {
                quote.change = quote.price - detail.prevClose
                quote.changePercent = (quote.change / detail.prevClose) * 100.0
            }
        }
        if currentPeriod.isIntraday, abs(mainChart.prevClose - detail.prevClose) > 0.01 {
            mainChart.prevClose = detail.prevClose
            mainChart.setNeedsDisplay()
        }
    }

    private func rebuildOneChart() {
        let oc = StockDetailService.shared.buildOneChartSnapshot(
            quote: quote,
            pankou: pankou,
            capital: capitalSnapshot,
            profile: profileSnapshot,
            reportStats: reportStats
        )
        oneChartSnapshot = oc
        oneChartTabView.configure(quote: quote, oneChart: oc, profile: profileSnapshot, reportStats: reportStats)
    }

    private func flashPriceBackground(delta: Double) {
        guard abs(delta) > 0.0001 else { return }
        let baseColor = delta > 0 ? MarketTheme.upColor : MarketTheme.downColor
        priceFlashBgView.layer.removeAllAnimations()
        priceFlashBgView.backgroundColor = baseColor.withAlphaComponent(0.22)
        priceFlashBgView.alpha = 1.0
        UIView.animate(withDuration: 0.8, delay: 0.18, options: [.curveEaseOut, .allowUserInteraction]) {
            self.priceFlashBgView.alpha = 0.0
        }
    }

    private func renderQuoteHeader() {
        let mood = MarketSkyMood.mood(forChangePercent: quote.changePercent)
        skyBackdropView.setMood(mood)
        stickyTabsView.setSkyMood(mood)
        if let prev = lastDisplayedPrice, abs(quote.price - prev) > 0.0001 {
            flashPriceBackground(delta: quote.price - prev)
        }
        lastDisplayedPrice = quote.price

        let livePK = (pankou?.isLive == true) ? pankou : nil
        let isSuspended = quote.isSuspendedNow || (livePK?.isSuspended == true)
        let color = MarketTheme.changeColor(for: quote.changePercent)
        priceLbl.text = quote.formattedPrice
        priceLbl.textColor = (quote.isExchangeETF && isSuspended) ? .label : color
        mainChart.priceDecimals = quote.priceDecimals

        if quote.isOverseasMajorIndex || quote.isUSMajorIndex {
            changeLbl.text = "\(MarketTheme.formatPercent(quote.changePercent))  \(MarketTheme.formatSigned(quote.change, decimals: quote.priceDecimals))"
            changeLbl.textColor = color
            changeLbl.isHidden = false
            suspendedBadgeLbl.isHidden = true

            let prev = livePK?.prevClose ?? quote.prevClose
            let open = livePK?.open ?? quote.open
            let high = livePK?.high ?? quote.high
            let low = livePK?.low ?? quote.low
            openValLbl.text = open > 0 ? String(format: "%.2f", open) : "--"
            openValLbl.textColor = open > 0 ? MarketTheme.changeColor(for: open - prev) : .label
            highValLbl.text = high > 0 ? String(format: "%.2f", high) : "--"
            highValLbl.textColor = high > 0 ? MarketTheme.changeColor(for: high - prev) : .label
            lowValLbl.text = low > 0 ? String(format: "%.2f", low) : "--"
            lowValLbl.textColor = low > 0 ? MarketTheme.changeColor(for: low - prev) : .label
            idxPrevCloseValLbl.text = prev > 0 ? String(format: "%.2f", prev) : "--"
            idxPrevCloseValLbl.textColor = .label
            volValLbl.text = livePK?.volumeText ?? (quote.volumeText.isEmpty ? "--" : quote.volumeText)
            volValLbl.textColor = .label
            amtValLbl.text = livePK?.amountText ?? "--"
            amtValLbl.textColor = .label
            idxAmpValLbl.text = livePK?.amplitudeText ?? (prev > 0 && high > 0 && low > 0 ? String(format: "%.2f%%", (high - low) / prev * 100) : "--")
            idxAmpValLbl.textColor = .label
            if let h52 = livePK?.fiftyTwoWeekHigh, h52 > 0 {
                idxW52HighValLbl.text = String(format: "%.2f", h52)
                idxW52HighValLbl.textColor = MarketTheme.upColor
            } else {
                idxW52HighValLbl.text = "--"
                idxW52HighValLbl.textColor = .label
            }
            if let l52 = livePK?.fiftyTwoWeekLow, l52 > 0 {
                idxW52LowValLbl.text = String(format: "%.2f", l52)
                idxW52LowValLbl.textColor = MarketTheme.downColor
            } else {
                idxW52LowValLbl.text = "--"
                idxW52LowValLbl.textColor = .label
            }
            if let up = livePK?.indexUpCount, let fl = livePK?.indexFlatCount, let dn = livePK?.indexDownCount {
                idxUpCntValLbl.text = "\(up)"
                idxUpCntValLbl.textColor = MarketTheme.upColor
                idxFlatCntValLbl.text = "\(fl)"
                idxFlatCntValLbl.textColor = .label
                idxDownCntValLbl.text = "\(dn)"
                idxDownCntValLbl.textColor = MarketTheme.downColor
            } else {
                idxUpCntValLbl.text = "--"
                idxUpCntValLbl.textColor = .secondaryLabel
                idxFlatCntValLbl.text = "--"
                idxFlatCntValLbl.textColor = .secondaryLabel
                idxDownCntValLbl.text = "--"
                idxDownCntValLbl.textColor = .secondaryLabel
            }
        } else if quote.isExchangeETF {
            if isSuspended {
                changeLbl.isHidden = true
                suspendedBadgeLbl.isHidden = false
            } else {
                changeLbl.isHidden = false
                suspendedBadgeLbl.isHidden = true
                changeLbl.text = "\(MarketTheme.formatSigned(quote.change, decimals: quote.priceDecimals))  \(MarketTheme.formatPercent(quote.changePercent))"
                changeLbl.textColor = color
            }
            etfScaleValLbl.text = livePK?.etfScaleText ?? "--"
            etfAmtValLbl.text = livePK?.amountText ?? (quote.volumeText.isEmpty ? "--" : quote.volumeText)
            if let prem = livePK?.etfPremiumPct {
                etfPremValLbl.text = String(format: "%.2f%%", prem)
                etfPremValLbl.textColor = MarketTheme.changeColor(for: prem)
            } else {
                etfPremValLbl.text = "--"
                etfPremValLbl.textColor = .label
            }
            if let idxName = livePK?.etfTrackIndexName {
                etfTrackRow.isHidden = false
                let lAttr = NSMutableAttributedString(string: "跟踪指数  ", attributes: [.foregroundColor: UIColor.secondaryLabel, .font: UIFont.systemFont(ofSize: 12)])
                lAttr.append(NSAttributedString(string: "\(idxName)  ", attributes: [.foregroundColor: UIColor.label, .font: UIFont.systemFont(ofSize: 12.5, weight: .medium)]))
                if let pct = livePK?.etfTrackIndexPct {
                    lAttr.append(NSAttributedString(string: MarketTheme.formatPercent(pct), attributes: [.foregroundColor: MarketTheme.changeColor(for: pct), .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)]))
                }
                etfTrackLeftLbl.attributedText = lAttr

                let rAttr = NSMutableAttributedString(string: "跟踪误差  ", attributes: [.foregroundColor: UIColor.secondaryLabel, .font: UIFont.systemFont(ofSize: 12)])
                rAttr.append(NSAttributedString(string: livePK?.etfTrackErrorText ?? "--", attributes: [.foregroundColor: UIColor.label, .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)]))
                etfTrackRightLbl.attributedText = rAttr
            } else {
                etfTrackRow.isHidden = true
            }
        } else if quote.isCNMajorIndex {
            changeLbl.text = "\(MarketTheme.formatPercent(quote.changePercent))  \(MarketTheme.formatSigned(quote.change, decimals: 2))"
            changeLbl.textColor = color
            let prev = livePK?.prevClose ?? quote.prevClose
            let open = livePK?.open ?? quote.open
            let high = livePK?.high ?? quote.high
            let low = livePK?.low ?? quote.low
            openValLbl.text = open > 0 ? String(format: "%.2f", open) : "--"
            openValLbl.textColor = open > 0 ? MarketTheme.changeColor(for: open - prev) : .label
            highValLbl.text = high > 0 ? String(format: "%.2f", high) : "--"
            highValLbl.textColor = high > 0 ? MarketTheme.changeColor(for: high - prev) : .label
            lowValLbl.text = low > 0 ? String(format: "%.2f", low) : "--"
            lowValLbl.textColor = low > 0 ? MarketTheme.changeColor(for: low - prev) : .label
            turnValLbl.text = livePK?.turnoverRateText ?? quote.turnoverRateText
            turnValLbl.textColor = .label
            volValLbl.text = livePK?.volumeText ?? quote.volumeText
            volValLbl.textColor = .label
            amtValLbl.text = livePK?.amountText ?? quote.volumeText
            amtValLbl.textColor = .label

            let ov = cnOverviewSnapshot
            let upCnt = cnIndexBreadth?.up ?? ov?.upTotal ?? 0
            let flCnt = cnIndexBreadth?.flat ?? ov?.flatTotal ?? 0
            let dnCnt = cnIndexBreadth?.down ?? ov?.downTotal ?? 0
            if upCnt + flCnt + dnCnt > 0 {
                let bAttr = NSMutableAttributedString(string: "\(upCnt)", attributes: [.foregroundColor: MarketTheme.upColor])
                bAttr.append(NSAttributedString(string: "/\(flCnt)/", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                bAttr.append(NSAttributedString(string: "\(dnCnt)", attributes: [.foregroundColor: MarketTheme.downColor]))
                cnBreadthValLbl.attributedText = bAttr
            } else {
                cnBreadthValLbl.text = "--"
                cnBreadthValLbl.textColor = .secondaryLabel
            }

            if let ov {
                let lAttr = NSMutableAttributedString(string: "\(ov.limitUpCount)", attributes: [.foregroundColor: MarketTheme.upColor])
                lAttr.append(NSAttributedString(string: "/", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                lAttr.append(NSAttributedString(string: "\(ov.limitDownCount)", attributes: [.foregroundColor: MarketTheme.downColor]))
                cnLimitValLbl.attributedText = lAttr

                cnFlowValLbl.text = String(format: "%@%.2f亿", ov.mainNetInflowYi >= 0 ? "+" : "", ov.mainNetInflowYi)
                cnFlowValLbl.textColor = MarketTheme.changeColor(for: ov.mainNetInflowYi)

                let totalYi = ov.totalVolumeYi
                let totalStr = totalYi >= 10000 ? String(format: "%.2f万亿", totalYi / 10000) : String(format: "%.0f亿", totalYi)
                cnSecretLbl.text = "资金揭秘：沪深两市成交额\(totalStr)，\(ov.upTotal)家上涨、\(ov.downTotal)家下跌"
            } else {
                cnLimitValLbl.text = "--"
                cnFlowValLbl.text = "--"
            }
        } else {
            changeLbl.text = "\(MarketTheme.formatSigned(quote.change, decimals: quote.priceDecimals))  \(MarketTheme.formatPercent(quote.changePercent))"
            changeLbl.textColor = color
            let prev = livePK?.prevClose ?? quote.prevClose
            let high = livePK?.high ?? quote.high
            let low = livePK?.low ?? quote.low
            let open = livePK?.open ?? quote.open
            highValLbl.text = String(format: "%.\(quote.priceDecimals)f", high)
            highValLbl.textColor = MarketTheme.changeColor(for: high - prev)
            lowValLbl.text = String(format: "%.\(quote.priceDecimals)f", low)
            lowValLbl.textColor = MarketTheme.changeColor(for: low - prev)
            openValLbl.text = String(format: "%.\(quote.priceDecimals)f", open)
            openValLbl.textColor = MarketTheme.changeColor(for: open - prev)
            volValLbl.text = livePK?.volumeText ?? quote.volumeText
            if quote.region == .us, quote.kind != .index {
                turnValLbl.text = prev > 0 ? String(format: "%.\(quote.priceDecimals)f", prev) : "--"
                let ampText = livePK?.amplitudeText ?? (prev > 0 && high > 0 && low > 0 ? String(format: "%.2f%%", (high - low) / prev * 100) : "--")
                amtValLbl.text = ampText
            } else {
                turnValLbl.text = livePK?.turnoverRateText ?? quote.turnoverRateText
                amtValLbl.text = livePK?.amountText ?? quote.volumeText
            }
        }
        if currentCandles.isEmpty {
            subValLbl.text = "--"
        }

        // 更新关联 ETF 基金栏（中国大 A 指数不展示个股「重仓该股」ETF 栏，图4）
        if !quote.isCNMajorIndex, let name = livePK?.relatedETFName, let pct = livePK?.relatedETFChangePct {
            etfBar.isHidden = false
            etfNameLbl.text = name
            etfPctLbl.text = MarketTheme.formatPercent(pct)
            etfPctLbl.textColor = MarketTheme.changeColor(for: pct)
            etfWeightLbl.text = "\(livePK?.relatedETFWeightText ?? "重仓该股") ›"
        } else {
            etfBar.isHidden = true
        }

        // 更新关联港股 / A 股栏
        if let side = livePK?.ahSideLabel,
           let px = livePK?.hkPrice,
           let pct = livePK?.hkChangePct,
           let ratioTitle = livePK?.ahRatioTitle,
           let ratio = livePK?.hkPremiumPct
        {
            ahBar.isHidden = false
            let leftAttr = NSMutableAttributedString(string: "\(side)  ", attributes: [.foregroundColor: UIColor.secondaryLabel])
            let pxFmt = side == "港股" ? String(format: "%.3f ", px) : String(format: "%.2f ", px)
            leftAttr.append(NSAttributedString(string: "\(pxFmt)\(MarketTheme.formatPercent(pct))", attributes: [
                .foregroundColor: MarketTheme.changeColor(for: pct),
                .font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
            ]))
            ahLeftLbl.attributedText = leftAttr

            let rightAttr = NSMutableAttributedString(string: "\(ratioTitle)  ", attributes: [.foregroundColor: UIColor.secondaryLabel])
            rightAttr.append(NSAttributedString(string: String(format: "%.2f%%", ratio), attributes: [
                .foregroundColor: UIColor.label,
                .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold),
            ]))
            ahRightLbl.attributedText = rightAttr
        } else {
            ahBar.isHidden = true
        }
    }

    private func setAHChevron(expanded: Bool) {
        ahChevronIcon?.image = UIImage(
            systemName: expanded ? "chevron.up" : "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)
        )
    }

    private func openAHDropdown() {
        guard let left = ahLeftLbl.attributedText, let right = ahRightLbl.attributedText else { return }
        // 同时只能展开一个面板：先收起盘口面板（若有）
        if !pankouDropdown.isHidden {
            pankouDropdown.isHidden = true
            clearScrollDropdownCutout()
            pankouChevronIcon?.isHidden = false
        }
        if !ahDropdown.isHidden {
            ahDropdown.isHidden = true
            clearScrollDropdownCutout()
            setAHChevron(expanded: false)
            return
        }
        let ahRect = ahBar.convert(ahBar.bounds, to: view)
        ahTopConstraint.constant = max(0, ahRect.maxY - view.safeAreaInsets.top + 4)
        ahDropdown.configureHeader(left: left, right: right)
        ahDropdown.isHidden = false
        setAHChevron(expanded: true)
        ahDropdown.setNeedsLayout()
        ahDropdown.layoutIfNeeded()
        ahDropdown.setLoading(true)
        loadAHRatioHistory(years: 1)
    }

    private func loadAHRatioHistory(years: Int) {
        guard let pairId = pankou?.ahPairQuoteId else { return }
        let isSelfA = quote.region == .cnSH || quote.region == .cnSZ
        let aId = isSelfA ? quote.id : pairId
        let hkId = isSelfA ? pairId : quote.id
        StockDetailService.shared.fetchAHRatioHistory(aId: aId, hkId: hkId, years: years) { [weak self] pts in
            self?.ahDropdown.updatePoints(pts)
        }
    }

    private func openRelatedETF() {
        guard let etfId = pankou?.relatedETFId, let name = pankou?.relatedETFName else { return }
        if etfId.hasPrefix("fund_") {
            let fundCode = String(etfId.dropFirst(5))
            let navVal = Double(pankou?.relatedETFWeightText ?? "") ?? 1.0
            let target = MarketQuote(
                id: etfId, code: fundCode, name: name, shortName: name, kind: .fund, region: .fund,
                price: navVal, prevClose: navVal, open: navVal, high: navVal, low: navVal, change: 0,
                changePercent: pankou?.relatedETFChangePct ?? 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            navigationController?.pushViewController(MarketFundDetailViewController(quote: target), animated: true)
            return
        }
        let code = String(etfId.dropFirst(2))
        let region: MarketRegion = etfId.hasPrefix("sh") ? .cnSH : .cnSZ
        let target = MarketQuote(
            id: etfId, code: code, name: name, shortName: name, kind: .stock, region: region,
            price: 1.0, prevClose: 1.0, open: 1.0, high: 1.0, low: 1.0, change: 0,
            changePercent: pankou?.relatedETFChangePct ?? 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
        )
        navigationController?.pushViewController(MarketStockDetailViewController(quote: target), animated: true)
    }

    private func openTrackedIndex() {
        guard let rawId = pankou?.etfTrackIndexId, let name = pankou?.etfTrackIndexName else { return }
        let normalizedId: String = {
            switch rawId {
            case "us.NDX": return "usNDX"
            case "us.INX": return "usINX"
            case "us.DJI": return "usDJI"
            case "us.IXIC": return "usIXIC"
            default: return rawId
            }
        }()
        if let existing = MarketService.shared.allIndicesCatalog.first(where: { $0.id == normalizedId }) {
            navigationController?.pushViewController(MarketStockDetailViewController(quote: existing), animated: true)
            return
        }
        let region: MarketRegion = {
            if normalizedId.hasPrefix("us") { return .us }
            if normalizedId.hasPrefix("hk") { return .hk }
            if normalizedId.hasPrefix("sz") { return .cnSZ }
            if normalizedId.hasPrefix("sh") { return .cnSH }
            return .commodity
        }()
        let code: String = {
            if normalizedId.hasPrefix("us") { return ".\(normalizedId.dropFirst(2))" }
            if normalizedId.hasPrefix("hk") { return String(normalizedId.dropFirst(2)) }
            if normalizedId.hasPrefix("em_") { return String(normalizedId.split(separator: "_").last ?? "") }
            return String(normalizedId.dropFirst(2))
        }()
        let target = MarketQuote(
            id: normalizedId, code: code, name: name, shortName: name, kind: .index, region: region,
            price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0,
            changePercent: pankou?.etfTrackIndexPct ?? 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
        )
        navigationController?.pushViewController(MarketStockDetailViewController(quote: target), animated: true)
    }

    private func openPairedAHStock() {
        guard let pairId = pankou?.ahPairQuoteId,
              let name = pankou?.hkName,
              let code = pankou?.hkCode,
              let px = pankou?.hkPrice
        else { return }
        let region: MarketRegion = pairId.hasPrefix("hk") ? .hk : (pairId.hasPrefix("sh") ? .cnSH : .cnSZ)
        let target = MarketQuote(
            id: pairId, code: code, name: name, shortName: name, kind: .stock, region: region,
            price: px, prevClose: px, open: px, high: px, low: px, change: 0,
            changePercent: pankou?.hkChangePct ?? 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
        )
        navigationController?.pushViewController(MarketStockDetailViewController(quote: target), animated: true)
    }

    private func renderRelatedBoards(_ boards: [StockBoardChip]) {
        relatedBoardsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let title = UILabel()
        title.text = "相关\n板块"
        title.numberOfLines = 2
        title.font = .systemFont(ofSize: 11.5, weight: .bold)
        relatedBoardsStack.addArrangedSubview(title)

        for b in boards {
            let chip = UIView()
            chip.backgroundColor = MarketTheme.softFill
            chip.layer.cornerRadius = 8
            let st = UIStackView()
            st.axis = .vertical
            st.alignment = .center
            st.spacing = 1
            st.translatesAutoresizingMaskIntoConstraints = false
            let n = UILabel()
            n.text = b.name
            n.font = .systemFont(ofSize: 11.5, weight: .medium)
            let p = UILabel()
            p.text = MarketTheme.formatPercent(b.changePct)
            p.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
            p.textColor = MarketTheme.changeColor(for: b.changePct)
            st.addArrangedSubview(n)
            st.addArrangedSubview(p)
            chip.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: chip.topAnchor, constant: 4),
                st.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 10),
                st.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -10),
                st.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -4),
            ])
            relatedBoardsStack.addArrangedSubview(chip)
        }
    }

    private func makeMiniMetric(_ title: String, _ valueLabel: UILabel) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 2
        let l = UILabel()
        l.text = title
        l.font = .systemFont(ofSize: 10.5)
        l.textColor = .secondaryLabel
        l.setContentHuggingPriority(.required, for: .horizontal)
        l.setContentCompressionResistancePriority(.required, for: .horizontal)
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        valueLabel.textAlignment = .right
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.72
        row.addArrangedSubview(l)
        row.addArrangedSubview(valueLabel)
        return row
    }

    private func openWebPage(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        let sf = SFSafariViewController(url: url)
        sf.preferredControlTintColor = MarketTheme.primaryColor
        present(sf, animated: true)
    }

    private func showSimpleAlert(title: String, message: String) {
        let modal = StockInfoModalViewController(title: title, message: message)
        present(modal, animated: true)
    }
}
