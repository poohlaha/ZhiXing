//
//  MarketFundHoldingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/29.
//

import UIKit

// MARK: - 持仓视图模式与排序类型

enum FundHoldingsViewMode: String, CaseIterable {
    case risk = "risk"
    case company = "company"
    case single = "single"

    var title: String {
        switch self {
        case .risk: return "风险等级视图"
        case .company: return "基金公司视图"
        case .single: return "单个基金视图"
        }
    }

    var subtitle: String {
        switch self {
        case .risk: return "进阶类、稳健类，基金将按照以上逻辑聚合显示"
        case .company: return "如易方达、长信、建信，将按照以上逻辑聚合显示"
        case .single: return "仅按单个基金单独排列"
        }
    }

    var previewTag: String? {
        switch self {
        case .risk: return "进阶类"
        case .company: return "长信基金"
        case .single: return nil
        }
    }

    /// 对应图 2 / 图 5 / 图 7 / 图 8 的三种矢量视图图标
    func iconImage(size: CGFloat = 18) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.setStrokeColor(UIColor.black.cgColor)
            cg.setLineWidth(1.55)
            cg.setLineJoin(.round)
            cg.setLineCap(.round)
            let s = size / 20.0
            switch self {
            case .company:
                UIBezierPath(roundedRect: CGRect(x: 6.5 * s, y: 2.5 * s, width: 7 * s, height: 5.5 * s), cornerRadius: 1.5 * s).stroke()
                UIBezierPath(roundedRect: CGRect(x: 2 * s, y: 11 * s, width: 6.5 * s, height: 6 * s), cornerRadius: 1.5 * s).stroke()
                UIBezierPath(roundedRect: CGRect(x: 11.5 * s, y: 11 * s, width: 6.5 * s, height: 6 * s), cornerRadius: 1.5 * s).stroke()
            case .risk:
                UIBezierPath(roundedRect: CGRect(x: 3 * s, y: 3 * s, width: 14 * s, height: 14 * s), cornerRadius: 2.5 * s).stroke()
                let lines = UIBezierPath()
                lines.lineWidth = 1.55
                lines.lineCapStyle = .round
                lines.move(to: CGPoint(x: 6.5 * s, y: 8 * s))
                lines.addLine(to: CGPoint(x: 13.5 * s, y: 8 * s))
                lines.move(to: CGPoint(x: 6.5 * s, y: 12.5 * s))
                lines.addLine(to: CGPoint(x: 13.5 * s, y: 12.5 * s))
                lines.stroke()
            case .single:
                UIBezierPath(roundedRect: CGRect(x: 3 * s, y: 3 * s, width: 14 * s, height: 5.5 * s), cornerRadius: 1.8 * s).stroke()
                UIBezierPath(roundedRect: CGRect(x: 3 * s, y: 11.5 * s, width: 14 * s, height: 5.5 * s), cornerRadius: 1.8 * s).stroke()
            }
        }
        return img.withRenderingMode(.alwaysTemplate)
    }
}

enum FundHoldingsSortField: String, CaseIterable {
    case holdProfit = "holdProfit"
    case holdRate = "holdRate"
    case amount = "amount"
    case yesterday = "yesterday"
    case updatedAt = "updatedAt"

    var title: String {
        switch self {
        case .holdProfit: return "持有收益排序"
        case .holdRate: return "持有收益率排序"
        case .amount: return "金额排序"
        case .yesterday: return "昨日收益排序"
        case .updatedAt: return "更新时间排序"
        }
    }
}

private enum FundHoldingRiskBucket: Int {
    case growth = 0
    case steady = 1

    var title: String {
        switch self {
        case .growth: return "进阶类"
        case .steady: return "稳健类"
        }
    }

    var desc: String {
        switch self {
        case .growth: return "| 主要包含股票、混合、指数"
        case .steady: return "| 主要包含债券、货币、偏债"
        }
    }

    var badgeText: String {
        switch self {
        case .growth: return "进"
        case .steady: return "稳"
        }
    }

    var badgeColor: UIColor {
        switch self {
        case .growth: return UIColor(red: 0.945, green: 0.427, blue: 0.125, alpha: 1)
        case .steady: return UIColor(red: 0.063, green: 0.659, blue: 0.451, alpha: 1)
        }
    }
}

private struct FundHoldingRowModel {
    let quote: MarketQuote
    let holding: MarketHolding
    let companyName: String
    let fundType: String
    let riskBucket: FundHoldingRiskBucket
    let amount: Double
    let yesterdayProfit: Double
    let holdProfit: Double
    let holdRate: Double
    let navUpdatedTimestamp: TimeInterval
}

// MARK: - 基金持仓主页面（对齐支付宝风格 + 全局主题色 + 浅/深色 + 液态玻璃 + 吸顶贴边）

final class MarketFundHoldingsViewController: UIViewController, UIScrollViewDelegate {
    private static let viewModeStorageKey = "ZhiXing.FundHoldings.viewMode.v1"
    private static let sortFieldStorageKey = "ZhiXing.FundHoldings.sortField.v1"
    private static let sortDescStorageKey = "ZhiXing.FundHoldings.sortDesc.v1"
    private static let privacyStorageKey = "ZhiXing.FundHoldings.privacyHidden.v1"

    // MARK: - 状态

    private var viewMode: FundHoldingsViewMode = {
        if let raw = UserDefaults.standard.string(forKey: viewModeStorageKey),
           let m = FundHoldingsViewMode(rawValue: raw)
        {
            return m
        }
        return .company // 默认基金公司视图
    }() {
        didSet { UserDefaults.standard.set(viewMode.rawValue, forKey: Self.viewModeStorageKey) }
    }

    private var sortField: FundHoldingsSortField = {
        if let raw = UserDefaults.standard.string(forKey: sortFieldStorageKey),
           let s = FundHoldingsSortField(rawValue: raw)
        {
            return s
        }
        return .amount // 默认金额排序
    }() {
        didSet { UserDefaults.standard.set(sortField.rawValue, forKey: Self.sortFieldStorageKey) }
    }

    private var sortDescending: Bool = {
        if UserDefaults.standard.object(forKey: sortDescStorageKey) == nil { return true }
        return UserDefaults.standard.bool(forKey: sortDescStorageKey)
    }() {
        didSet { UserDefaults.standard.set(sortDescending, forKey: Self.sortDescStorageKey) }
    }

    private var isPrivacyHidden: Bool = UserDefaults.standard.bool(forKey: privacyStorageKey) {
        didSet { UserDefaults.standard.set(isPrivacyHidden, forKey: Self.privacyStorageKey) }
    }

    private var activeGroup: FundWatchGroupItem = .smart(.all)
    private var availableGroups: [FundWatchGroupItem] = [.smart(.all)]
    private var briefCache: [String: MarketService.FundSearchBrief] = [:]
    private var estCache: [String: (estPct: Double, estTime: String)] = [:]
    private var fetchingEstCodes: Set<String> = []
    private var pendingEstRenderWorkItem: DispatchWorkItem?
    private var lastSnapshotUpdatedAt: Date? = MarketStore.shared.fundAccountSnapshot?.updatedAt
    private var activeHoliday: FundHolidayRuleSchedule?
    private var isHeaderPinned = false
    private var isSortDropdownOpen = false
    private var isFetching = false

    // MARK: - 顶部固定 Chrome

    private let themeChromeView = UIView()
    private let themeChromeGradient = CAGradientLayer()
    private var themeChromeHeightConstraint: NSLayoutConstraint?

    private let pinnedTopChrome = UIView()
    private let pinnedNavBlurView = UIVisualEffectView(effect: nil)
    private let pinnedNavTintView = UIView()
    private let backButton = UIButton(type: .system)
    private let navTitleLabel = UILabel()
    private let alipayJumpButton = UIControl()
    private let shareHoldingsButton = UIButton(type: .system)
    private let addHoldingButton = UIButton(type: .system)
    private let screenshotObserver = MarketScreenshotShareObserver()

    // 市场热点（额度放开提醒 + 基金公告 + 实时财经新闻，最多 5 张轮播，不含板块）
    private var liveHotNews: [MarketService.MarketHotNewsItem] = []
    private var liveFundNotices: [(dateGroup: String, timeText: String, title: String, quote: MarketQuote)] = []
    private let hotspotCarouselView = FundHoldingsHotspotCarouselView()
    private var hotspotLeadingConstraint: NSLayoutConstraint?
    private var hotspotTrailingConstraint: NSLayoutConstraint?

    // 切回自动截屏导入提示浮条
    private var recentScreenshotBanner: UIView?

    // 假期交易规则通知条（固定在导航栏正下方，非假期或已关闭时隐藏）
    private let noticeBar = UIControl()
    private let noticeBlurView = UIVisualEffectView(effect: nil)
    private let noticeIconView = UIImageView()
    private let noticeLabel = UILabel()
    private let noticeCloseButton = UIButton(type: .system)
    private let noticeHairline = UIView()
    private var noticeBarHeightConstraint: NSLayoutConstraint?

    // 吸顶固定浮层（上滑越过资产区后承接「我的持有 + 分组胶囊 + 列头」，液态玻璃模式下贴边展开）
    private let pinnedHeaderOverlay = UIView()
    private let pinnedHeaderBlurView = UIVisualEffectView(effect: nil)
    private let pinnedHeaderTintView = UIView()
    private let pinnedHeaderBottomHairline = UIView()

    // MARK: - 主滚动区

    private let scrollView = UIScrollView()
    private let refreshControl = WaterDropRefreshControl()
    private let scrollContentView = UIView()

    // 顶部总资产 Hero（无边框，通透融合于主题色背景上）
    private let heroContainer = UIView()
    private let totalCaptionButton = UIButton(type: .system)
    private let totalValueLabel = UILabel()
    private let pillsHeroRow = UIStackView()
    private let estTotalPill = UIControl()
    private let estTotalLabel = UILabel()
    private let pendingPill = UIView()
    private let pendingLabel = UILabel()
    private let yesterdayValueLabel = UILabel()
    private let holdProfitValueLabel = UILabel()
    private let cumulativeValueLabel = UILabel()

    // 下方持仓主体容器（实体模式全宽圆角；液态玻璃模式静止时左右 12pt 悬浮玻璃卡片）
    private let holdingsSheetView = UIView()
    private let holdingsSheetGlassBacking = UIView()
    private var holdingsSheetLeadingConstraint: NSLayoutConstraint?
    private var holdingsSheetTrailingConstraint: NSLayoutConstraint?

    // 内联占位槽（未吸顶时承载 headerControlsView，吸顶后保持高度不抖动）
    private let inlineHeaderSlot = UIView()
    private var inlineHeaderSlotHeightConstraint: NSLayoutConstraint?
    private let headerControlsView = FundHoldingsStickyHeaderView()

    private let holdingsListStack = UIStackView()

    // 排序浮动下拉菜单（图 6）
    private weak var sortOverlayBackdrop: UIControl?
    private weak var sortDropdownCard: UIView?

    // MARK: - 生命周期

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view)

        setupLayout()
        resolveHolidayNotice()
        reloadGroups()
        applyThemeAndGlassChrome()
        renderAll()
        refreshLiveFundData()
        loadLiveHotspotFeeds()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStoreOrGroupsChanged),
            name: MarketStore.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStoreOrGroupsChanged),
            name: .fundGroupsDidChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        resolveHolidayNotice()
        reloadGroups()
        renderAll()
        refreshLiveFundData()
        hotspotCarouselView.startAutoScroll()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        screenshotObserver.start(in: self) { [weak self] in
            guard let self else { return nil }
            return (self.buildHoldingsSharePayload(), self.renderHoldingsFullPoster())
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        screenshotObserver.stop()
        hotspotCarouselView.stopAutoScroll()
        closeSortDropdown(animated: false)
        if let top = navigationController?.topViewController,
           !(top is MarketFundDetailViewController),
           !(top is FundHolidayTradingRulesViewController)
        {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
    }

    @objc private func openShareHoldings() {
        MarketShareCardSheetViewController.present(
            from: self,
            payload: buildHoldingsSharePayload(),
            customPosterImage: renderHoldingsFullPoster()
        )
    }

    private func buildHoldingsSharePayload() -> MarketSharePayload {
        let holdings = MarketStore.shared.holdings
        let fundHoldings = holdings.filter { $0.key.hasPrefix("fund_") && $0.value.shares > 0 }
        var totalAmt = 0.0
        var totalCost = 0.0
        var totalEst = 0.0
        var totalCum = 0.0
        for (itemId, h) in fundHoldings {
            let code = String(itemId.dropFirst(5))
            let nav = MarketFundWatchlistViewController.cachedFundNav(for: code) ?? h.costPrice
            let amt = h.shares * nav
            let holdPnl = (nav - h.costPrice) * h.shares
            totalAmt += amt
            totalCost += h.shares * h.costPrice
            totalCum += holdPnl + h.realizedProfit
            if let est = MarketFundWatchlistViewController.cachedFundEstimate(for: code) {
                totalEst += amt * (est.estPct / 100.0)
            }
        }
        let holdPnl = totalAmt - totalCost
        let estPct = totalAmt > 0 ? (totalEst / totalAmt * 100.0) : nil
        let holdPct = totalCost > 0 ? (holdPnl / totalCost * 100.0) : nil
        return .holdings(
            totalAmount: totalAmt,
            todayEst: totalEst,
            todayEstPct: estPct,
            holdProfit: holdPnl,
            holdProfitPct: holdPct,
            cumProfit: totalCum,
            holdingCount: fundHoldings.count
        )
    }

    /// 合成与基金持仓页视觉完全一致的整页高清长图（同款主题背景 + 全部持仓基金，自动隐藏视图图标/排序按钮/分组栏与市场热点滚动卡片）
    private func renderHoldingsFullPoster() -> UIImage? {
        let prevGroup = activeGroup
        let switchedGroup = (prevGroup != .smart(.all))
        if switchedGroup {
            activeGroup = .smart(.all)
            renderAll()
        }
        headerControlsView.setShareExportMode(true)
        inlineHeaderSlotHeightConstraint?.constant = FundHoldingsStickyHeaderView.exportHeight
        view.layoutIfNeeded()
        defer {
            headerControlsView.setShareExportMode(false)
            inlineHeaderSlotHeightConstraint?.constant = FundHoldingsStickyHeaderView.fixedHeight
            if switchedGroup {
                activeGroup = prevGroup
                renderAll()
            }
            view.layoutIfNeeded()
        }

        let pageW = max(scrollView.bounds.width, view.bounds.width)
        guard pageW > 40 else { return nil }
        let isDark = traitCollection.userInterfaceStyle == .dark
        let primary = AppTheme.primaryColor.resolvedColor(with: traitCollection)
        let pageBg = FundSurfaceTheme.pageBackground.resolvedColor(with: traitCollection)

        let topPad: CGFloat = 14
        let heroH = heroContainer.bounds.height
        // 精确按持仓列表实际内容高度裁剪，去掉底部多余空白
        let sheetContentH = max(140, holdingsListStack.frame.maxY + 18)
        let footerH: CGFloat = 44
        let totalH = topPad + heroH + 6 + sheetContentH + footerH

        let scale: CGFloat = totalH > 3200 ? 2.0 : 3.0
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true

        return UIGraphicsImageRenderer(size: CGSize(width: pageW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext

            // 1. 与基金持仓页完全一致的背景：上半部分纯主题色，下半部分平滑衔接页面底色
            pageBg.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: pageW, height: totalH))
            let purpleH = topPad + heroH + 34
            primary.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: pageW, height: purpleH))

            // 2. 顶部资产与收益汇总区
            cg.saveGState()
            cg.translateBy(x: 0, y: topPad)
            heroContainer.layer.render(in: cg)
            cg.restoreGState()

            // 3. 持仓主体圆角卡片（仅保留「我的持有 + 列头 + 全部持仓列表」，无红框控件与热点滚动卡）
            let sheetY = topPad + heroH + 6
            let sheetRect = CGRect(x: 0, y: sheetY, width: pageW, height: sheetContentH)
            cg.saveGState()
            let clipPath = UIBezierPath(
                roundedRect: sheetRect,
                byRoundingCorners: [.topLeft, .topRight],
                cornerRadii: CGSize(width: 20, height: 20)
            )
            clipPath.addClip()
            cg.translateBy(x: 0, y: sheetY)
            holdingsSheetView.layer.render(in: cg)
            cg.restoreGState()

            // 4. 底部品牌水印
            let footY = totalH - 30
            let footCol: UIColor = isDark ? UIColor.white.withAlphaComponent(0.45) : UIColor.black.withAlphaComponent(0.40)
            ("知行 · 我的基金持仓" as NSString).draw(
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

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        themeChromeGradient.frame = themeChromeView.bounds
        updateThemeChromeHeight()
        updateStickyPinningState()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyThemeAndGlassChrome()
            renderAll()
        }
    }

    @objc private func handleStoreOrGroupsChanged() {
        reloadGroups()
        renderAll()
        refreshLiveFundData()
    }

    @objc private func handleAppearanceChanged() {
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        applyThemeAndGlassChrome()
        renderAll()
    }

    // MARK: - 布局构建

    private func setupLayout() {
        // 1. 顶部主题背景渐变层（严格纵向渐变，完整包覆资产区并自然过渡至市场热点卡片后方，绝无斜切发白）
        themeChromeView.isUserInteractionEnabled = false
        themeChromeView.translatesAutoresizingMaskIntoConstraints = false
        themeChromeGradient.startPoint = CGPoint(x: 0.5, y: 0)
        themeChromeGradient.endPoint = CGPoint(x: 0.5, y: 1)
        themeChromeView.layer.insertSublayer(themeChromeGradient, at: 0)
        view.addSubview(themeChromeView)

        let chromeH = themeChromeView.heightAnchor.constraint(equalToConstant: 390)
        themeChromeHeightConstraint = chromeH
        NSLayoutConstraint.activate([
            themeChromeView.topAnchor.constraint(equalTo: view.topAnchor),
            themeChromeView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            themeChromeView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chromeH,
        ])

        // 2. 固定顶部导航栏 + 假期规则通知条
        setupPinnedTopChrome()

        // 3. 主体滚动区
        scrollView.delegate = self
        scrollView.backgroundColor = .clear
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.tintColor = .white
        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        scrollView.refreshControl = refreshControl
        view.addSubview(scrollView)

        scrollContentView.backgroundColor = .clear
        scrollContentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(scrollContentView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: noticeBar.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scrollContentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            scrollContentView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            scrollContentView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            scrollContentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            scrollContentView.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.heightAnchor),
        ])

        // 4. 顶部资产 Hero（无边框，紧密贴合自身内容高度绝不被撑高）
        setupHeroSection()
        scrollContentView.addSubview(heroContainer)

        // 5. 市场热点最多 5 张自动轮播卡片（位于总资产与我的持有之间）
        hotspotCarouselView.translatesAutoresizingMaskIntoConstraints = false
        hotspotCarouselView.setContentHuggingPriority(.required, for: .vertical)
        hotspotCarouselView.setContentCompressionResistancePriority(.required, for: .vertical)
        hotspotCarouselView.onSelectItem = { [weak self] item in
            self?.handleHotspotTap(item)
        }
        scrollContentView.addSubview(hotspotCarouselView)

        // 6. 持仓主体容器（优先吸收底部剩余视口高度，绝不把上方紫色总资产区拉高）
        setupHoldingsSheet()
        holdingsSheetView.setContentHuggingPriority(.fittingSizeLevel, for: .vertical)
        scrollContentView.addSubview(holdingsSheetView)

        let hsLead = hotspotCarouselView.leadingAnchor.constraint(equalTo: scrollContentView.leadingAnchor, constant: 12)
        let hsTrail = hotspotCarouselView.trailingAnchor.constraint(equalTo: scrollContentView.trailingAnchor, constant: -12)
        hotspotLeadingConstraint = hsLead
        hotspotTrailingConstraint = hsTrail

        let sheetLead = holdingsSheetView.leadingAnchor.constraint(equalTo: scrollContentView.leadingAnchor, constant: 0)
        let sheetTrail = holdingsSheetView.trailingAnchor.constraint(equalTo: scrollContentView.trailingAnchor, constant: 0)
        holdingsSheetLeadingConstraint = sheetLead
        holdingsSheetTrailingConstraint = sheetTrail

        NSLayoutConstraint.activate([
            heroContainer.topAnchor.constraint(equalTo: scrollContentView.topAnchor),
            heroContainer.leadingAnchor.constraint(equalTo: scrollContentView.leadingAnchor),
            heroContainer.trailingAnchor.constraint(equalTo: scrollContentView.trailingAnchor),

            hotspotCarouselView.topAnchor.constraint(equalTo: heroContainer.bottomAnchor),
            hsLead,
            hsTrail,

            holdingsSheetView.topAnchor.constraint(equalTo: hotspotCarouselView.bottomAnchor, constant: 10),
            sheetLead,
            sheetTrail,
            holdingsSheetView.bottomAnchor.constraint(equalTo: scrollContentView.bottomAnchor),
        ])

        // 7. 吸顶浮层（置于 scrollView 之上，紧贴 noticeBar 下沿，全宽贴边）
        setupPinnedHeaderOverlay()

        // 保证导航栏与通知条处于最顶层
        view.bringSubviewToFront(pinnedHeaderOverlay)
        view.bringSubviewToFront(noticeBar)
        view.bringSubviewToFront(pinnedTopChrome)
    }

    private func setupPinnedTopChrome() {
        pinnedTopChrome.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pinnedTopChrome)

        pinnedNavBlurView.translatesAutoresizingMaskIntoConstraints = false
        pinnedTopChrome.addSubview(pinnedNavBlurView)

        pinnedNavTintView.translatesAutoresizingMaskIntoConstraints = false
        pinnedTopChrome.addSubview(pinnedNavTintView)

        let navRow = UIView()
        navRow.translatesAutoresizingMaskIntoConstraints = false
        pinnedTopChrome.addSubview(navRow)

        backButton.setImage(
            UIImage(
                systemName: "chevron.backward",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
            ),
            for: .normal
        )
        backButton.tintColor = .white
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.addAction(UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)

        navTitleLabel.text = "基金持仓"
        navTitleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        navTitleLabel.textColor = .white
        navTitleLabel.textAlignment = .center
        navTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        // 右上角：支付宝直达胶囊按钮 + 添加持仓「+」按钮
        alipayJumpButton.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        alipayJumpButton.layer.cornerRadius = 14
        alipayJumpButton.layer.cornerCurve = .continuous
        alipayJumpButton.layer.borderWidth = 0.5
        alipayJumpButton.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        alipayJumpButton.translatesAutoresizingMaskIntoConstraints = false
        alipayJumpButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            FundAlipayJumpHelper.openAlipayFundHoldings(from: self)
        }, for: .touchUpInside)

        let aliBadge = UILabel()
        aliBadge.text = "支"
        aliBadge.font = .systemFont(ofSize: 10, weight: .heavy)
        aliBadge.textColor = .white
        aliBadge.textAlignment = .center
        aliBadge.backgroundColor = UIColor(red: 0.086, green: 0.467, blue: 1.0, alpha: 1)
        aliBadge.layer.cornerRadius = 4.5
        aliBadge.clipsToBounds = true
        aliBadge.isUserInteractionEnabled = false
        aliBadge.translatesAutoresizingMaskIntoConstraints = false

        let aliText = UILabel()
        aliText.text = "支付宝"
        aliText.font = .systemFont(ofSize: 11.5, weight: .semibold)
        aliText.textColor = .white
        aliText.isUserInteractionEnabled = false
        aliText.translatesAutoresizingMaskIntoConstraints = false

        alipayJumpButton.addSubview(aliBadge)
        alipayJumpButton.addSubview(aliText)
        NSLayoutConstraint.activate([
            alipayJumpButton.heightAnchor.constraint(equalToConstant: 28),
            aliBadge.leadingAnchor.constraint(equalTo: alipayJumpButton.leadingAnchor, constant: 6),
            aliBadge.centerYAnchor.constraint(equalTo: alipayJumpButton.centerYAnchor),
            aliBadge.widthAnchor.constraint(equalToConstant: 16),
            aliBadge.heightAnchor.constraint(equalToConstant: 16),
            aliText.leadingAnchor.constraint(equalTo: aliBadge.trailingAnchor, constant: 4),
            aliText.trailingAnchor.constraint(equalTo: alipayJumpButton.trailingAnchor, constant: -9),
            aliText.centerYAnchor.constraint(equalTo: alipayJumpButton.centerYAnchor),
        ])

        addHoldingButton.setImage(
            UIImage(
                systemName: "plus",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
            ),
            for: .normal
        )
        addHoldingButton.tintColor = .white
        addHoldingButton.accessibilityLabel = "添加持仓基金"
        addHoldingButton.translatesAutoresizingMaskIntoConstraints = false
        addHoldingButton.addAction(UIAction { [weak self] _ in
            self?.presentAddHoldingPicker()
        }, for: .touchUpInside)

        shareHoldingsButton.setImage(
            UIImage(
                systemName: "square.and.arrow.up",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)
            ),
            for: .normal
        )
        shareHoldingsButton.tintColor = .white
        shareHoldingsButton.accessibilityLabel = "分享基金持仓"
        shareHoldingsButton.translatesAutoresizingMaskIntoConstraints = false
        shareHoldingsButton.addTarget(self, action: #selector(openShareHoldings), for: .touchUpInside)

        navRow.addSubview(backButton)
        navRow.addSubview(navTitleLabel)
        navRow.addSubview(alipayJumpButton)
        navRow.addSubview(shareHoldingsButton)
        navRow.addSubview(addHoldingButton)

        // 假期通知条
        noticeBar.clipsToBounds = true
        noticeBar.translatesAutoresizingMaskIntoConstraints = false
        noticeBar.addTarget(self, action: #selector(openHolidayRulesPage), for: .touchUpInside)
        view.addSubview(noticeBar)

        noticeBlurView.isUserInteractionEnabled = false
        noticeBlurView.translatesAutoresizingMaskIntoConstraints = false
        noticeBar.addSubview(noticeBlurView)

        noticeIconView.image = UIImage(
            systemName: "speaker.wave.2",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)
        )
        noticeIconView.isUserInteractionEnabled = false
        noticeIconView.translatesAutoresizingMaskIntoConstraints = false

        noticeLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        noticeLabel.lineBreakMode = .byTruncatingTail
        noticeLabel.isUserInteractionEnabled = false
        noticeLabel.translatesAutoresizingMaskIntoConstraints = false

        noticeCloseButton.setImage(
            UIImage(
                systemName: "xmark",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .semibold)
            ),
            for: .normal
        )
        noticeCloseButton.translatesAutoresizingMaskIntoConstraints = false
        noticeCloseButton.addTarget(self, action: #selector(dismissHolidayNotice), for: .touchUpInside)

        noticeHairline.translatesAutoresizingMaskIntoConstraints = false

        noticeBar.addSubview(noticeIconView)
        noticeBar.addSubview(noticeLabel)
        noticeBar.addSubview(noticeCloseButton)
        noticeBar.addSubview(noticeHairline)

        let nH = noticeBar.heightAnchor.constraint(equalToConstant: 36)
        noticeBarHeightConstraint = nH

        NSLayoutConstraint.activate([
            pinnedTopChrome.topAnchor.constraint(equalTo: view.topAnchor),
            pinnedTopChrome.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pinnedTopChrome.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pinnedTopChrome.bottomAnchor.constraint(equalTo: navRow.bottomAnchor),

            pinnedNavBlurView.topAnchor.constraint(equalTo: pinnedTopChrome.topAnchor),
            pinnedNavBlurView.leadingAnchor.constraint(equalTo: pinnedTopChrome.leadingAnchor),
            pinnedNavBlurView.trailingAnchor.constraint(equalTo: pinnedTopChrome.trailingAnchor),
            pinnedNavBlurView.bottomAnchor.constraint(equalTo: pinnedTopChrome.bottomAnchor),

            pinnedNavTintView.topAnchor.constraint(equalTo: pinnedTopChrome.topAnchor),
            pinnedNavTintView.leadingAnchor.constraint(equalTo: pinnedTopChrome.leadingAnchor),
            pinnedNavTintView.trailingAnchor.constraint(equalTo: pinnedTopChrome.trailingAnchor),
            pinnedNavTintView.bottomAnchor.constraint(equalTo: pinnedTopChrome.bottomAnchor),

            navRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            navRow.leadingAnchor.constraint(equalTo: pinnedTopChrome.leadingAnchor),
            navRow.trailingAnchor.constraint(equalTo: pinnedTopChrome.trailingAnchor),
            navRow.heightAnchor.constraint(equalToConstant: 44),

            backButton.leadingAnchor.constraint(equalTo: navRow.leadingAnchor, constant: 10),
            backButton.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            backButton.widthAnchor.constraint(equalToConstant: 36),
            backButton.heightAnchor.constraint(equalToConstant: 36),

            navTitleLabel.centerXAnchor.constraint(equalTo: navRow.centerXAnchor),
            navTitleLabel.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),

            addHoldingButton.trailingAnchor.constraint(equalTo: navRow.trailingAnchor, constant: -8),
            addHoldingButton.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            addHoldingButton.widthAnchor.constraint(equalToConstant: 32),
            addHoldingButton.heightAnchor.constraint(equalToConstant: 32),

            shareHoldingsButton.trailingAnchor.constraint(equalTo: addHoldingButton.leadingAnchor, constant: -2),
            shareHoldingsButton.centerYAnchor.constraint(equalTo: navRow.centerYAnchor, constant: -2.0),
            shareHoldingsButton.widthAnchor.constraint(equalToConstant: 30),
            shareHoldingsButton.heightAnchor.constraint(equalToConstant: 30),

            alipayJumpButton.trailingAnchor.constraint(equalTo: shareHoldingsButton.leadingAnchor, constant: -6),
            alipayJumpButton.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),

            noticeBar.topAnchor.constraint(equalTo: pinnedTopChrome.bottomAnchor),
            noticeBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            noticeBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            nH,

            noticeBlurView.topAnchor.constraint(equalTo: noticeBar.topAnchor),
            noticeBlurView.leadingAnchor.constraint(equalTo: noticeBar.leadingAnchor),
            noticeBlurView.trailingAnchor.constraint(equalTo: noticeBar.trailingAnchor),
            noticeBlurView.bottomAnchor.constraint(equalTo: noticeBar.bottomAnchor),

            noticeIconView.leadingAnchor.constraint(equalTo: noticeBar.leadingAnchor, constant: 14),
            noticeIconView.centerYAnchor.constraint(equalTo: noticeBar.centerYAnchor),
            noticeIconView.widthAnchor.constraint(equalToConstant: 16),

            noticeCloseButton.trailingAnchor.constraint(equalTo: noticeBar.trailingAnchor, constant: -8),
            noticeCloseButton.centerYAnchor.constraint(equalTo: noticeBar.centerYAnchor),
            noticeCloseButton.widthAnchor.constraint(equalToConstant: 28),
            noticeCloseButton.heightAnchor.constraint(equalToConstant: 28),

            noticeLabel.leadingAnchor.constraint(equalTo: noticeIconView.trailingAnchor, constant: 7),
            noticeLabel.trailingAnchor.constraint(equalTo: noticeCloseButton.leadingAnchor, constant: -6),
            noticeLabel.centerYAnchor.constraint(equalTo: noticeBar.centerYAnchor),

            noticeHairline.leadingAnchor.constraint(equalTo: noticeBar.leadingAnchor),
            noticeHairline.trailingAnchor.constraint(equalTo: noticeBar.trailingAnchor),
            noticeHairline.bottomAnchor.constraint(equalTo: noticeBar.bottomAnchor),
            noticeHairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
    }

    private func setupHeroSection() {
        heroContainer.backgroundColor = .clear
        heroContainer.translatesAutoresizingMaskIntoConstraints = false

        totalCaptionButton.tintColor = UIColor.white.withAlphaComponent(0.86)
        totalCaptionButton.setTitleColor(UIColor.white.withAlphaComponent(0.86), for: .normal)
        totalCaptionButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .regular)
        totalCaptionButton.semanticContentAttribute = .forceRightToLeft
        totalCaptionButton.addTarget(self, action: #selector(togglePrivacy), for: .touchUpInside)

        totalValueLabel.font = .monospacedDigitSystemFont(ofSize: 36, weight: .heavy)
        totalValueLabel.textColor = .white
        totalValueLabel.textAlignment = .center
        totalValueLabel.adjustsFontSizeToFitWidth = true
        totalValueLabel.minimumScaleFactor = 0.65

        estTotalPill.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        estTotalPill.layer.cornerRadius = 13
        estTotalPill.layer.cornerCurve = .continuous
        estTotalPill.layer.borderWidth = 0.5
        estTotalPill.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        estTotalPill.addTarget(self, action: #selector(openEstimateBreakdown), for: .touchUpInside)

        estTotalLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        estTotalLabel.textColor = UIColor.white.withAlphaComponent(0.96)
        estTotalLabel.isUserInteractionEnabled = false
        estTotalLabel.translatesAutoresizingMaskIntoConstraints = false
        estTotalPill.addSubview(estTotalLabel)
        NSLayoutConstraint.activate([
            estTotalLabel.topAnchor.constraint(equalTo: estTotalPill.topAnchor, constant: 4.5),
            estTotalLabel.bottomAnchor.constraint(equalTo: estTotalPill.bottomAnchor, constant: -4.5),
            estTotalLabel.leadingAnchor.constraint(equalTo: estTotalPill.leadingAnchor, constant: 12),
            estTotalLabel.trailingAnchor.constraint(equalTo: estTotalPill.trailingAnchor, constant: -12),
        ])

        pendingPill.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        pendingPill.layer.cornerRadius = 13
        pendingPill.layer.cornerCurve = .continuous
        pendingPill.layer.borderWidth = 0.5
        pendingPill.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor

        pendingLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        pendingLabel.textColor = UIColor.white.withAlphaComponent(0.95)
        pendingLabel.translatesAutoresizingMaskIntoConstraints = false
        pendingPill.addSubview(pendingLabel)
        NSLayoutConstraint.activate([
            pendingLabel.topAnchor.constraint(equalTo: pendingPill.topAnchor, constant: 4.5),
            pendingLabel.bottomAnchor.constraint(equalTo: pendingPill.bottomAnchor, constant: -4.5),
            pendingLabel.leadingAnchor.constraint(equalTo: pendingPill.leadingAnchor, constant: 12),
            pendingLabel.trailingAnchor.constraint(equalTo: pendingPill.trailingAnchor, constant: -12),
        ])

        let innerPillsStack = UIStackView(arrangedSubviews: [estTotalPill, pendingPill])
        innerPillsStack.axis = .horizontal
        innerPillsStack.alignment = .center
        innerPillsStack.spacing = 8

        pillsHeroRow.axis = .horizontal
        pillsHeroRow.alignment = .center
        pillsHeroRow.distribution = .equalCentering
        pillsHeroRow.addArrangedSubview(UIView())
        pillsHeroRow.addArrangedSubview(innerPillsStack)
        pillsHeroRow.addArrangedSubview(UIView())

        let m1 = makeHeroMetricCol(title: "昨日收益(元)", valueLabel: yesterdayValueLabel)
        let m2 = makeHeroMetricCol(title: "持有收益(元)", valueLabel: holdProfitValueLabel)
        let m3 = makeHeroMetricCol(title: "累计收益(元)", valueLabel: cumulativeValueLabel)
        let metricsRow = UIStackView(arrangedSubviews: [m1, m2, m3])
        metricsRow.axis = .horizontal
        metricsRow.distribution = .fillEqually
        metricsRow.spacing = 6

        let stack = UIStackView(arrangedSubviews: [totalCaptionButton, totalValueLabel, pillsHeroRow, metricsRow])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 8
        stack.setCustomSpacing(10, after: totalValueLabel)
        stack.setCustomSpacing(16, after: pillsHeroRow)
        stack.setContentHuggingPriority(.required, for: .vertical)
        stack.setContentCompressionResistancePriority(.required, for: .vertical)
        for v in [totalCaptionButton, totalValueLabel, pillsHeroRow, metricsRow] {
            v.setContentHuggingPriority(.required, for: .vertical)
            v.setContentCompressionResistancePriority(.required, for: .vertical)
        }
        stack.translatesAutoresizingMaskIntoConstraints = false

        heroContainer.setContentHuggingPriority(.required, for: .vertical)
        heroContainer.setContentCompressionResistancePriority(.required, for: .vertical)
        heroContainer.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: heroContainer.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: heroContainer.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: heroContainer.trailingAnchor, constant: -18),
            stack.bottomAnchor.constraint(equalTo: heroContainer.bottomAnchor, constant: -18),
        ])
    }

    private func makeHeroMetricCol(title: String, valueLabel: UILabel) -> UIView {
        let cap = UILabel()
        cap.text = title
        cap.font = .systemFont(ofSize: 11.5, weight: .regular)
        cap.textColor = UIColor.white.withAlphaComponent(0.80)
        cap.textAlignment = .center

        valueLabel.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        valueLabel.textColor = .white
        valueLabel.textAlignment = .center
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.72

        let col = UIStackView(arrangedSubviews: [cap, valueLabel])
        col.axis = .vertical
        col.alignment = .center
        col.spacing = 4
        return col
    }

    private func setupHoldingsSheet() {
        holdingsSheetView.layer.cornerRadius = 20
        holdingsSheetView.layer.cornerCurve = .continuous
        holdingsSheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        holdingsSheetView.translatesAutoresizingMaskIntoConstraints = false

        holdingsSheetGlassBacking.isUserInteractionEnabled = false
        holdingsSheetGlassBacking.layer.cornerRadius = 20
        holdingsSheetGlassBacking.layer.cornerCurve = .continuous
        holdingsSheetGlassBacking.clipsToBounds = true
        holdingsSheetGlassBacking.translatesAutoresizingMaskIntoConstraints = false
        holdingsSheetGlassBacking.zx_configureGlassSurface(
            cornerRadius: 20,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        holdingsSheetView.addSubview(holdingsSheetGlassBacking)

        inlineHeaderSlot.backgroundColor = .clear
        inlineHeaderSlot.translatesAutoresizingMaskIntoConstraints = false
        holdingsSheetView.addSubview(inlineHeaderSlot)

        headerControlsView.translatesAutoresizingMaskIntoConstraints = false
        headerControlsView.onTapViewSwitcher = { [weak self] in
            self?.presentViewModeSheet()
        }
        headerControlsView.onTapSortDropdown = { [weak self] in
            self?.toggleSortDropdown()
        }
        headerControlsView.onTapSortDirection = { [weak self] in
            self?.toggleSortDirection()
        }
        headerControlsView.onSelectGroup = { [weak self] group in
            self?.selectGroup(group)
        }
        attachHeaderControls(to: inlineHeaderSlot, pinned: false)

        holdingsListStack.axis = .vertical
        holdingsListStack.spacing = 0
        holdingsListStack.translatesAutoresizingMaskIntoConstraints = false
        holdingsSheetView.addSubview(holdingsListStack)

        let exactBottom = holdingsListStack.bottomAnchor.constraint(equalTo: holdingsSheetView.bottomAnchor, constant: -28)
        exactBottom.priority = .fittingSizeLevel

        let slotH = inlineHeaderSlot.heightAnchor.constraint(equalToConstant: FundHoldingsStickyHeaderView.fixedHeight)
        inlineHeaderSlotHeightConstraint = slotH

        NSLayoutConstraint.activate([
            holdingsSheetGlassBacking.topAnchor.constraint(equalTo: holdingsSheetView.topAnchor),
            holdingsSheetGlassBacking.leadingAnchor.constraint(equalTo: holdingsSheetView.leadingAnchor),
            holdingsSheetGlassBacking.trailingAnchor.constraint(equalTo: holdingsSheetView.trailingAnchor),
            holdingsSheetGlassBacking.bottomAnchor.constraint(equalTo: holdingsSheetView.bottomAnchor),

            inlineHeaderSlot.topAnchor.constraint(equalTo: holdingsSheetView.topAnchor),
            inlineHeaderSlot.leadingAnchor.constraint(equalTo: holdingsSheetView.leadingAnchor),
            inlineHeaderSlot.trailingAnchor.constraint(equalTo: holdingsSheetView.trailingAnchor),
            slotH,

            holdingsListStack.topAnchor.constraint(equalTo: inlineHeaderSlot.bottomAnchor),
            holdingsListStack.leadingAnchor.constraint(equalTo: holdingsSheetView.leadingAnchor),
            holdingsListStack.trailingAnchor.constraint(equalTo: holdingsSheetView.trailingAnchor),
            holdingsListStack.bottomAnchor.constraint(lessThanOrEqualTo: holdingsSheetView.bottomAnchor, constant: -28),
            exactBottom,
        ])
    }

    private func setupPinnedHeaderOverlay() {
        pinnedHeaderOverlay.isHidden = true
        pinnedHeaderOverlay.clipsToBounds = false
        pinnedHeaderOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pinnedHeaderOverlay)

        pinnedHeaderBlurView.translatesAutoresizingMaskIntoConstraints = false
        pinnedHeaderOverlay.addSubview(pinnedHeaderBlurView)

        pinnedHeaderTintView.translatesAutoresizingMaskIntoConstraints = false
        pinnedHeaderOverlay.addSubview(pinnedHeaderTintView)

        pinnedHeaderBottomHairline.backgroundColor = FundSurfaceTheme.divider
        pinnedHeaderBottomHairline.translatesAutoresizingMaskIntoConstraints = false
        pinnedHeaderOverlay.addSubview(pinnedHeaderBottomHairline)

        NSLayoutConstraint.activate([
            pinnedHeaderOverlay.topAnchor.constraint(equalTo: noticeBar.bottomAnchor),
            pinnedHeaderOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pinnedHeaderOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pinnedHeaderOverlay.heightAnchor.constraint(equalToConstant: FundHoldingsStickyHeaderView.fixedHeight),

            pinnedHeaderBlurView.topAnchor.constraint(equalTo: pinnedHeaderOverlay.topAnchor),
            pinnedHeaderBlurView.leadingAnchor.constraint(equalTo: pinnedHeaderOverlay.leadingAnchor),
            pinnedHeaderBlurView.trailingAnchor.constraint(equalTo: pinnedHeaderOverlay.trailingAnchor),
            pinnedHeaderBlurView.bottomAnchor.constraint(equalTo: pinnedHeaderOverlay.bottomAnchor),

            pinnedHeaderTintView.topAnchor.constraint(equalTo: pinnedHeaderOverlay.topAnchor),
            pinnedHeaderTintView.leadingAnchor.constraint(equalTo: pinnedHeaderOverlay.leadingAnchor),
            pinnedHeaderTintView.trailingAnchor.constraint(equalTo: pinnedHeaderOverlay.trailingAnchor),
            pinnedHeaderTintView.bottomAnchor.constraint(equalTo: pinnedHeaderOverlay.bottomAnchor),

            pinnedHeaderBottomHairline.leadingAnchor.constraint(equalTo: pinnedHeaderOverlay.leadingAnchor),
            pinnedHeaderBottomHairline.trailingAnchor.constraint(equalTo: pinnedHeaderOverlay.trailingAnchor),
            pinnedHeaderBottomHairline.bottomAnchor.constraint(equalTo: pinnedHeaderOverlay.bottomAnchor),
            pinnedHeaderBottomHairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
    }

    private func attachHeaderControls(to host: UIView, pinned: Bool) {
        headerControlsView.removeFromSuperview()
        host.addSubview(headerControlsView)
        NSLayoutConstraint.activate([
            headerControlsView.topAnchor.constraint(equalTo: host.topAnchor),
            headerControlsView.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            headerControlsView.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            headerControlsView.bottomAnchor.constraint(equalTo: host.bottomAnchor),
        ])
        // 液态玻璃模式吸顶时外层全宽贴边，内边距 +12pt 保持文字与下方 12pt 悬浮卡片列表完全垂直对齐
        let horizontalInset: CGFloat = (pinned && AppGlassTheme.isEnabled) ? 28 : 16
        headerControlsView.setHorizontalContentInset(horizontalInset, hideBottomHairline: pinned)
    }

    // MARK: - 滚动吸顶（图 9 + 玻璃吸顶贴边）

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if isSortDropdownOpen {
            closeSortDropdown(animated: true)
        }
        updateThemeChromeHeight()
        updateStickyPinningState()
    }

    private func updateThemeChromeHeight() {
        let topUsed = pinnedTopChrome.bounds.height + (noticeBarHeightConstraint?.constant ?? 0)
        let heroH = heroContainer.bounds.height
        let pullExtra = max(0, -scrollView.contentOffset.y)
        // 完整包覆总资产区并向市场热点卡片中上部自然延伸，确保所有白色收益数字永远落在饱满主题色上
        let extra = AppGlassTheme.isEnabled ? 96.0 : 54.0
        let desired = max(290, topUsed + heroH + extra + pullExtra)
        if abs((themeChromeHeightConstraint?.constant ?? 0) - desired) > 1 {
            themeChromeHeightConstraint?.constant = desired
        }
    }

    private func updateStickyPinningState() {
        let pinY = holdingsSheetView.frame.minY
        guard pinY > 20 else { return }
        let offsetY = scrollView.contentOffset.y

        // 顶部导航栏在滚入后呈现稳定主题底色
        let scrolledIntoNav = offsetY > 16
        let theme = AppTheme.primaryColor
        let glass = AppGlassTheme.isEnabled
        if scrolledIntoNav {
            pinnedNavBlurView.effect = glass ? AppGlassTheme.blurEffect(level: .elevated) : nil
            pinnedNavTintView.backgroundColor = glass
                ? theme.withAlphaComponent(traitCollection.userInterfaceStyle == .dark ? 0.78 : 0.88)
                : theme
        } else {
            pinnedNavBlurView.effect = nil
            pinnedNavTintView.backgroundColor = .clear
        }

        let shouldPin = offsetY >= pinY - 1
        if shouldPin != isHeaderPinned {
            isHeaderPinned = shouldPin
            if shouldPin {
                attachHeaderControls(to: pinnedHeaderOverlay, pinned: true)
                pinnedHeaderOverlay.isHidden = false
                pinnedHeaderOverlay.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.30 : 0.08
            } else {
                pinnedHeaderOverlay.isHidden = true
                attachHeaderControls(to: inlineHeaderSlot, pinned: false)
            }
        }
    }

    // MARK: - 外观与玻璃主题同步

    private func applyThemeAndGlassChrome() {
        let theme = AppTheme.primaryColor
        let darker = Self.darken(theme, amount: 0.22)
        let glass = AppGlassTheme.isEnabled
        let isDark = traitCollection.userInterfaceStyle == .dark

        if glass {
            themeChromeGradient.colors = [
                theme.withAlphaComponent(isDark ? 0.88 : 0.94).cgColor,
                theme.withAlphaComponent(isDark ? 0.72 : 0.86).cgColor,
                theme.withAlphaComponent(0.0).cgColor,
            ]
            themeChromeGradient.locations = [0.0, 0.78, 1.0]
        } else {
            themeChromeGradient.colors = [theme.cgColor, darker.cgColor]
            themeChromeGradient.locations = [0.0, 1.0]
        }

        hotspotCarouselView.refreshAppearance()

        // 通知条外观
        noticeBlurView.effect = glass ? AppGlassTheme.blurEffect(level: .regular) : nil
        noticeBar.backgroundColor = isDark
            ? UIColor(red: 0.85, green: 0.47, blue: 0.02, alpha: glass ? 0.22 : 0.20)
            : UIColor(red: 1.0, green: 0.969, blue: 0.902, alpha: glass ? 0.76 : 1.0)
        let noticeTextCol = isDark
            ? UIColor(red: 0.984, green: 0.749, blue: 0.141, alpha: 1)
            : UIColor(red: 0.722, green: 0.420, blue: 0.067, alpha: 1)
        noticeIconView.tintColor = noticeTextCol
        noticeLabel.textColor = noticeTextCol
        noticeCloseButton.tintColor = noticeTextCol.withAlphaComponent(0.75)
        noticeHairline.backgroundColor = noticeTextCol.withAlphaComponent(0.16)

        // 持仓容器：玻璃模式下静止左右留 12pt 悬浮玻璃卡片；实体模式左右贴边
        let sideMargin: CGFloat = glass ? 12 : 0
        holdingsSheetLeadingConstraint?.constant = sideMargin
        holdingsSheetTrailingConstraint?.constant = -sideMargin
        holdingsSheetGlassBacking.layer.maskedCorners = glass
            ? [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
            : [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        holdingsSheetGlassBacking.zx_refreshGlassSurfaceIfNeeded()

        // 吸顶固定浮层外观（玻璃模式下保持通透磨砂质感，不压厚重不透明暗底）
        pinnedHeaderBlurView.effect = glass ? AppGlassTheme.blurEffect(level: .regular) : nil
        pinnedHeaderTintView.backgroundColor = glass
            ? (isDark
                ? UIColor(red: 0.08, green: 0.11, blue: 0.18, alpha: 0.28)
                : UIColor.white.withAlphaComponent(0.38))
            : FundSurfaceTheme.cardBackground.withAlphaComponent(0.98)
        pinnedHeaderOverlay.layer.shadowColor = UIColor.black.cgColor
        pinnedHeaderOverlay.layer.shadowRadius = 10
        pinnedHeaderOverlay.layer.shadowOffset = CGSize(width: 0, height: 4)
        pinnedHeaderOverlay.layer.shadowOpacity = isHeaderPinned ? (glass ? 0.10 : (isDark ? 0.30 : 0.08)) : 0

        let inset: CGFloat = (isHeaderPinned && glass) ? 28 : 16
        headerControlsView.setHorizontalContentInset(inset, hideBottomHairline: isHeaderPinned)
        headerControlsView.refreshAppearance()
        updateStickyPinningState()
    }

    // MARK: - 假期交易规则通知条

    private func resolveHolidayNotice() {
        // 仅在当次进入页面点击 ✕ 时临时收起，下次再进入若仍处于假期窗口依然正常提示
        if let holiday = FundHolidayTradingCalendar.activeHoliday() {
            activeHoliday = holiday
            noticeLabel.text = holiday.noticeBannerText
            noticeBar.isHidden = false
            noticeBarHeightConstraint?.constant = 36
        } else {
            activeHoliday = nil
            noticeBar.isHidden = true
            noticeBarHeightConstraint?.constant = 0
        }
        view.setNeedsLayout()
    }

    @objc private func openEstimateBreakdown() {
        closeSortDropdown(animated: false)
        let allModels = buildRowModels(from: allHeldQuotesAndHoldings())
        let breakdownItems: [FundEstimateBreakdownViewController.Item] = allModels.map { m in
            let est = MarketFundWatchlistViewController.cachedFundEstimate(for: m.quote.code) ?? estCache[m.quote.code]
            let estPnl = est.map { m.amount * ($0.estPct / 100.0) }
            let tag = FundEstimateBreakdownViewController.inferTag(name: m.quote.name, hasEstimate: est != nil)
            return FundEstimateBreakdownViewController.Item(
                quote: m.quote,
                amount: m.amount,
                estPct: est?.estPct,
                estProfit: estPnl,
                tagText: tag
            )
        }
        let vc = FundEstimateBreakdownViewController(initialItems: breakdownItems)
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openHolidayRulesPage() {
        guard let schedule = activeHoliday else { return }
        closeSortDropdown(animated: false)
        let vc = FundHolidayTradingRulesViewController(schedule: schedule)
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func dismissHolidayNotice() {
        activeHoliday = nil
        UIView.animate(withDuration: 0.20) {
            self.noticeBarHeightConstraint?.constant = 0
            self.noticeBar.alpha = 0
            self.view.layoutIfNeeded()
        } completion: { _ in
            self.noticeBar.isHidden = true
            self.noticeBar.alpha = 1
            self.updateThemeChromeHeight()
        }
    }

    // MARK: - 分组、持仓数据与实时拉取

    private func reloadGroups() {
        // 同步基金自选页面分组（去掉冗余的「持有」分组，不展示分组管理按钮）
        let ordered = FundGroupStore.shared.allGroupsOrdered(onlyEnabled: true).filter {
            if case .smart(.hold) = $0 { return false }
            return true
        }
        availableGroups = ordered.isEmpty ? [.smart(.all)] : ordered
        if !availableGroups.contains(activeGroup) {
            activeGroup = availableGroups.first ?? .smart(.all)
        }
        headerControlsView.configureGroups(availableGroups, active: activeGroup)
    }

    private func allHeldQuotesAndHoldings() -> [(quote: MarketQuote, holding: MarketHolding)] {
        let holdingsMap = MarketStore.shared.holdings.filter { $0.value.shares > 0 || $0.value.pendingBuyAmount > 0 }
        guard !holdingsMap.isEmpty else { return [] }

        let knownMap = Dictionary(
            (MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let browseMap = Dictionary(
            MarketStore.shared.fundBrowseRecords.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        var list: [(MarketQuote, MarketHolding)] = []
        for (itemId, h) in holdingsMap {
            if let q = knownMap[itemId] {
                guard q.kind == .fund else { continue }
                list.append((q, h))
            } else if itemId.hasPrefix("fund_") {
                let code = String(itemId.dropFirst(5))
                let fallbackName = browseMap[itemId]?.name ?? "基金 \(code)"
                let q = MarketQuote(
                    id: itemId,
                    code: code,
                    name: fallbackName,
                    shortName: String(fallbackName.prefix(6)),
                    kind: .fund,
                    region: .fund,
                    price: h.costPrice,
                    prevClose: h.costPrice,
                    open: h.costPrice,
                    high: h.costPrice,
                    low: h.costPrice,
                    change: 0,
                    changePercent: 0,
                    volumeText: "--",
                    turnoverRateText: "--",
                    peText: "--",
                    marketCapText: "--",
                    customStatusText: "基金"
                )
                list.append((q, h))
            }
        }
        return list
    }

    private func buildRowModels(from pairs: [(quote: MarketQuote, holding: MarketHolding)]) -> [FundHoldingRowModel] {
        let dateFmt = DateFormatter()
        dateFmt.dateFormat = "yyyy-MM-dd"

        return pairs.map { pair in
            let q = pair.quote
            let h = pair.holding
            let brief = briefCache[q.code]

            let latestNav = brief?.nav ?? (q.price > 0 ? q.price : h.costPrice)
            let dayPct = brief?.dayPct ?? q.changePercent
            let amount = h.shares * latestNav
            let costAmount = h.shares * h.costPrice
            let holdProfit = amount - costAmount
            let holdRate = costAmount > 0 ? (holdProfit / costAmount) * 100.0 : 0
            let prevNav = (dayPct != -100) ? (latestNav / (1.0 + dayPct / 100.0)) : latestNav
            let yesterdayProfit = h.shares * (latestNav - prevNav)

            let company: String = {
                if let c = brief?.fundCompany, !c.isEmpty { return c }
                return Self.inferFundCompany(from: q.name)
            }()
            let fType = brief?.fundType ?? q.statusText
            let risk = Self.classifyRiskBucket(fundType: fType, riskCode: brief?.riskLevelCode, name: q.name)

            let navTs: TimeInterval = {
                if let full = brief?.navDateFull, let d = dateFmt.date(from: full) {
                    return max(d.timeIntervalSince1970, h.updatedAt.timeIntervalSince1970)
                }
                return h.updatedAt.timeIntervalSince1970
            }()

            return FundHoldingRowModel(
                quote: q,
                holding: h,
                companyName: company,
                fundType: fType,
                riskBucket: risk,
                amount: amount,
                yesterdayProfit: yesterdayProfit,
                holdProfit: holdProfit,
                holdRate: holdRate,
                navUpdatedTimestamp: navTs
            )
        }
    }

    private func matchesActiveGroup(_ model: FundHoldingRowModel) -> Bool {
        let q = model.quote
        switch activeGroup {
        case let .smart(kind):
            switch kind {
            case .all, .hold:
                return true
            case .equity:
                return q.name.contains("混合") || q.name.contains("股票") || q.name.contains("医疗")
                    || q.name.contains("蓝筹") || q.name.contains("成长") || model.fundType.contains("股票") || model.fundType.contains("混合")
            case .bond:
                return q.name.contains("债") || model.fundType.contains("债") || model.fundType.contains("货币")
            case .index:
                return q.name.contains("指数") || q.name.contains("ETF") || q.name.contains("联接")
                    || q.name.contains("标普") || q.name.contains("纳斯达克") || q.name.contains("富时") || model.fundType.contains("指数")
            case .global:
                return q.name.uppercased().contains("QDII") || q.name.contains("美国") || q.name.contains("标普")
                    || q.name.contains("纳斯达克") || q.name.contains("富时") || q.name.contains("全球")
                    || q.name.contains("恒生") || q.name.contains("港股") || q.name.contains("日经") || model.fundType.contains("海外")
            }
        case let .custom(g):
            let latest = FundGroupStore.shared.customGroups.first(where: { $0.id == g.id }) ?? g
            return latest.fundIds.contains(q.id)
        }
    }

    private func sortMetric(_ m: FundHoldingRowModel) -> Double {
        switch sortField {
        case .holdProfit: return m.holdProfit
        case .holdRate: return m.holdRate
        case .amount: return m.amount
        case .yesterday: return m.yesterdayProfit
        case .updatedAt: return m.navUpdatedTimestamp
        }
    }

    @objc private func handlePullRefresh() {
        refreshLiveFundData(force: true)
    }

    private func refreshLiveFundData(force: Bool = false) {
        let pairs = allHeldQuotesAndHoldings()
        let allCodes = pairs.map(\.quote.code)
        let codesToFetchBrief = allCodes.filter { force || briefCache[$0] == nil }
        let pairsToFetchEst = pairs.filter { force || estCache[$0.quote.code] == nil }

        // 1. 先走快速 fundgz 批量通道（A 股基金毫秒级出估值）
        let fastCodes = pairsToFetchEst.map(\.quote.code)
        if !fastCodes.isEmpty {
            MarketService.shared.fetchFundRealtimeEstimates(codes: fastCodes) { [weak self] estMap in
                guard let self else { return }
                for (c, v) in estMap {
                    self.estCache[c] = v
                    MarketFundWatchlistViewController.storeFundEstimate(code: c, estPct: v.estPct, estTime: v.estTime)
                }
                self.scheduleCoalescedEstimateRender()
            }
        }

        // 2. 同时对全部持仓启用多通道实时估值引擎（覆盖 QDII / 美股 / 港股 / 全球指数 / ETF 联接 / 十大重仓 + 实时汇率；纯债无持仓时自然返回 nil 显示 --）
        for pair in pairsToFetchEst {
            let code = pair.quote.code
            guard force || !fetchingEstCodes.contains(code) else { continue }
            fetchingEstCodes.insert(code)
            let nav = briefCache[code]?.nav ?? (pair.quote.price > 0 ? pair.quote.price : pair.holding.costPrice)
            MarketFundWatchlistViewController.fetchRealTimeFundEstimate(
                code: code,
                name: pair.quote.name,
                nav: nav
            ) { [weak self] estPct, _, estTime in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.fetchingEstCodes.remove(code)
                    if let estPct {
                        self.estCache[code] = (estPct: estPct, estTime: estTime ?? "")
                        self.scheduleCoalescedEstimateRender()
                    }
                }
            }
        }

        guard !codesToFetchBrief.isEmpty else {
            refreshControl.endRefreshing()
            return
        }
        guard !isFetching else { return }
        isFetching = true
        MarketService.shared.fetchFundSearchBriefs(codes: codesToFetchBrief, maxCount: 60) { [weak self] map in
            guard let self else { return }
            self.isFetching = false
            for (code, brief) in map {
                self.briefCache[code] = brief
                if brief.nav > 0 {
                    MarketFundWatchlistViewController.storeFundNav(code: code, nav: brief.nav)
                }
            }
            self.refreshControl.endRefreshing()
            self.renderAll()
        }
    }

    private func scheduleCoalescedEstimateRender() {
        pendingEstRenderWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.renderAll()
        }
        pendingEstRenderWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    // MARK: - 渲染 Hero 与持仓列表

    private func renderAll() {
        // 若刚刚完成新一轮支付宝同步，清理旧的 briefCache 防止过期净值干扰刚同步的份额金额
        let curSnapTs = MarketStore.shared.fundAccountSnapshot?.updatedAt
        if curSnapTs != lastSnapshotUpdatedAt {
            lastSnapshotUpdatedAt = curSnapTs
            briefCache.removeAll()
        }

        let allModels = buildRowModels(from: allHeldQuotesAndHoldings())
        renderHero(allModels: allModels)
        rebuildHotspotCarousel(allModels: allModels)

        headerControlsView.configureControls(
            viewMode: viewMode,
            sortField: sortField,
            descending: sortDescending,
            dropdownOpen: isSortDropdownOpen
        )
        headerControlsView.configureGroups(availableGroups, active: activeGroup)

        let filtered = allModels.filter { matchesActiveGroup($0) }
        let sorted = filtered.sorted { a, b in
            let va = sortMetric(a)
            let vb = sortMetric(b)
            if abs(va - vb) < 1e-9 { return a.quote.code < b.quote.code }
            return sortDescending ? (va > vb) : (va < vb)
        }

        renderList(sorted, totalHeldCount: allModels.count)
    }

    private func renderHero(allModels: [FundHoldingRowModel]) {
        let eyeName = isPrivacyHidden ? "eye.slash" : "eye"
        totalCaptionButton.setTitle("总金额(元)  ", for: .normal)
        totalCaptionButton.setImage(
            UIImage(systemName: eyeName, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)),
            for: .normal
        )

        let snapshot = MarketStore.shared.fundAccountSnapshot
        let totalAsset: Double
        let totalPending: Double
        let totalYesterday: Double
        let totalHoldProfit: Double
        let totalCumulative: Double

        if allModels.isEmpty, let snap = snapshot {
            totalAsset = snap.totalAmount
            totalPending = snap.pendingBuyAmount
            totalYesterday = snap.yesterdayProfit
            totalHoldProfit = snap.holdProfit
            totalCumulative = snap.cumulativeProfit
        } else {
            let totalMarketValue = allModels.reduce(0) { $0 + $1.amount }
            let sumPending = allModels.reduce(0) { $0 + max(0, $1.holding.pendingBuyAmount) }
            totalPending = sumPending > 0.005 ? sumPending : (snapshot?.pendingBuyAmount ?? 0)
            let sumYesterday = allModels.reduce(0) { $0 + $1.yesterdayProfit }
            let sumHoldProfit = allModels.reduce(0) { $0 + $1.holdProfit }

            if let snap = snapshot, snap.baselineHoldingsAmount > 0.01 {
                // 使用导入时刻基线差额校准：刚导入时与图 2 精确一致，后续交易日仍跟随每只基金最新净值实时波动
                let untrackedAmt = snap.totalAmount - snap.pendingBuyAmount - snap.baselineHoldingsAmount
                let untrackedHold = snap.holdProfit - snap.baselineHoldProfit
                let untrackedYest = snap.yesterdayProfit - snap.baselineYesterdayProfit
                totalAsset = max(0, totalMarketValue + totalPending + untrackedAmt)
                totalYesterday = sumYesterday + untrackedYest
                totalHoldProfit = sumHoldProfit + untrackedHold
                totalCumulative = totalHoldProfit + allModels.reduce(0) { $0 + $1.holding.realizedProfit } + snap.realizedProfitOffset
            } else {
                totalAsset = totalMarketValue + totalPending
                totalYesterday = sumYesterday
                totalHoldProfit = sumHoldProfit
                totalCumulative = totalHoldProfit + allModels.reduce(0) { $0 + $1.holding.realizedProfit } + (snapshot?.realizedProfitOffset ?? 0)
            }
        }

        // 需求 1：隐藏金额时不显示小数点
        totalValueLabel.text = isPrivacyHidden ? "****" : Self.formatMoney(totalAsset, signed: false)

        // 需求 5：顶部总估值金额胶囊（统一读取全局共享估算缓存，保证与基金首页完全一致）
        var totalEstProfit = 0.0
        var hasAnyEstimate = false
        for m in allModels {
            if let est = MarketFundWatchlistViewController.cachedFundEstimate(for: m.quote.code) ?? estCache[m.quote.code] {
                hasAnyEstimate = true
                totalEstProfit += m.amount * (est.estPct / 100.0)
            }
        }
        estTotalPill.isHidden = allModels.isEmpty
        if !allModels.isEmpty {
            if isPrivacyHidden {
                estTotalLabel.text = "今日预估 **** ›"
            } else if hasAnyEstimate {
                estTotalLabel.text = "今日预估 \(Self.formatMoney(totalEstProfit, signed: true)) 元 ›"
            } else {
                estTotalLabel.text = "今日预估 -- ›"
            }
        }

        pendingPill.isHidden = totalPending <= 0.005
        if totalPending > 0.005 {
            pendingLabel.text = isPrivacyHidden
                ? "买入待确认 **** 元"
                : "买入待确认 \(Self.formatMoney(totalPending, signed: false)) 元"
        }
        pillsHeroRow.isHidden = estTotalPill.isHidden && pendingPill.isHidden

        yesterdayValueLabel.text = isPrivacyHidden ? "****" : Self.formatMoney(totalYesterday, signed: true)
        holdProfitValueLabel.text = isPrivacyHidden ? "****" : Self.formatMoney(totalHoldProfit, signed: true)
        cumulativeValueLabel.text = isPrivacyHidden ? "****" : Self.formatMoney(totalCumulative, signed: true)

        view.setNeedsLayout()
    }

    // MARK: - 市场热点（额度放开提醒 + 基金重要公告 + 实时财经新闻，最多 5 张自动轮播，不含板块）

    private func loadLiveHotspotFeeds() {
        // 1. 拉取实时财经要闻 / 7×24 快讯
        MarketService.shared.fetchLiveFinanceHotNews(limit: 8) { [weak self] news in
            guard let self else { return }
            self.liveHotNews = news
            let allModels = self.buildRowModels(from: self.allHeldQuotesAndHoldings())
            self.rebuildHotspotCarousel(allModels: allModels)
        }

        // 2. 拉取自选/持仓基金的申购限额与重要公告
        var targets: [MarketQuote] = []
        var seen = Set<String>()
        for pair in allHeldQuotesAndHoldings() where !seen.contains(pair.quote.id) {
            seen.insert(pair.quote.id)
            targets.append(pair.quote)
        }
        for q in MarketStore.shared.watchlist where q.kind == .fund && !seen.contains(q.id) {
            seen.insert(q.id)
            targets.append(q)
        }
        MarketService.shared.fetchFundMajorNotices(for: targets) { [weak self] notices in
            guard let self else { return }
            self.liveFundNotices = notices
            let allModels = self.buildRowModels(from: self.allHeldQuotesAndHoldings())
            self.rebuildHotspotCarousel(allModels: allModels)
        }
    }

    private func rebuildHotspotCarousel(allModels _: [FundHoldingRowModel]) {
        var items: [FundHotspotCardItem] = []
        var usedTitles = Set<String>()

        let allKnownFunds = MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog

        // 1. 优先展示「额度放开 / 限额变动提醒」（来自本地基金额度监控消息，最多 2 张）
        let quotaMessages = AppMessageDataStore.shared.loadMessages().filter {
            $0.title.contains("额度") || $0.title.contains("限额")
        }
        for msg in quotaMessages {
            guard items.count < 2 else { break }
            let isOpen = msg.body.contains("开放") || msg.body.contains("放开") || msg.body.contains("恢复")
            let badge = isOpen ? "额度放开" : "额度提醒"
            let code = Self.extractFundCode(from: msg.body)
            let matchedFund = code.flatMap { c in allKnownFunds.first { $0.code == c } }
            let fundTitle = matchedFund?.name ?? Self.extractBracketName(from: msg.body) ?? msg.title
            let headline = isOpen ? "额度放开！\(fundTitle)" : "\(fundTitle) 申购额度动态"
            guard !usedTitles.contains(headline) else { continue }
            usedTitles.insert(headline)

            let shortTime = Self.formatShortTime(msg.createdAt)
            items.append(FundHotspotCardItem(
                kind: .quotaAlert,
                badge: badge,
                title: headline,
                subtitle: msg.body,
                visualCaption: isOpen ? "已开放" : shortTime,
                fund: matchedFund,
                news: nil
            ))
        }

        // 2. 其次展示基金「申购限额 / 分红」真实公告（最多补至 3 张）
        let quotaKeywords = ["恢复", "申购", "大额", "限额", "分红", "暂停"]
        let sortedNotices = liveFundNotices.sorted { a, b in
            let ka = quotaKeywords.contains { a.title.contains($0) }
            let kb = quotaKeywords.contains { b.title.contains($0) }
            if ka != kb { return ka }
            return a.dateGroup > b.dateGroup
        }
        for notice in sortedNotices where items.count < 3 {
            let isQuotaNotice = notice.title.contains("申购") || notice.title.contains("限额") || notice.title.contains("大额")
            guard isQuotaNotice || notice.title.contains("分红") else { continue }
            guard !usedTitles.contains(notice.title) else { continue }
            usedTitles.insert(notice.title)

            let badge = isQuotaNotice ? "额度动态" : "基金公告"
            let shortDate = String(notice.dateGroup.prefix(10))
            items.append(FundHotspotCardItem(
                kind: isQuotaNotice ? .quotaAlert : .fundNotice,
                badge: badge,
                title: notice.title,
                subtitle: "\(notice.quote.name)（\(notice.quote.code)）· \(shortDate)",
                visualCaption: isQuotaNotice ? "申购公告" : "基金公告",
                fund: notice.quote,
                news: nil
            ))
        }

        // 3. 其余用实时「财经要闻 / 市场快讯」补足至最多 5 张（过滤纯板块异动）
        for n in liveHotNews where items.count < 5 {
            guard !usedTitles.contains(n.title) else { continue }
            usedTitles.insert(n.title)
            items.append(FundHotspotCardItem(
                kind: .news,
                badge: n.isHeadline ? "市场热点" : "财经快讯",
                title: n.title,
                subtitle: n.summary,
                visualCaption: n.shortTime,
                fund: nil,
                news: n
            ))
        }

        hotspotCarouselView.configure(items: Array(items.prefix(5)))
    }

    private func handleHotspotTap(_ item: FundHotspotCardItem) {
        closeSortDropdown(animated: false)
        if let fund = item.fund {
            let vc = MarketFundDetailViewController(quote: fund)
            vc.hidesBottomBarWhenPushed = true
            navigationController?.pushViewController(vc, animated: true)
            return
        }
        if let news = item.news {
            if let urlStr = news.articleURL, !urlStr.isEmpty {
                let webVC = WebViewController()
                webVC.website = Website(name: news.title, url: urlStr)
                webVC.hidesBottomBarWhenPushed = true
                navigationController?.pushViewController(webVC, animated: true)
                return
            }
            let timeNote = news.showTime.isEmpty ? "" : "\n\n发布时间：\(news.showTime)"
            let alert = UIAlertController(
                title: news.title,
                message: "\(news.summary)\(timeNote)",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "关闭", style: .cancel))
            present(alert, animated: true)
            return
        }
        // 本地额度提醒但未命中自选时，直接弹窗展示完整提醒内容
        let alert = UIAlertController(title: item.title, message: item.subtitle, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "知道了", style: .default))
        present(alert, animated: true)
    }

    private static func extractFundCode(from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: #"[(\（](\d{6})[)\）]"#),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text)
        else { return nil }
        return String(text[r])
    }

    private static func extractBracketName(from text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: #"「([^」]+)」"#),
              let m = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text)
        else { return nil }
        let raw = String(text[r])
        if let p = raw.range(of: #"\s*[(\（]\d{6}[)\）]$"#, options: .regularExpression) {
            return String(raw[..<p.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return raw
    }

    private static func formatShortTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "M/d"
        return f.string(from: date)
    }

    @objc private func handleAppDidBecomeActive() {
        guard isViewLoaded, view.window != nil,
              let jumpDate = FundAlipayJumpHelper.lastJumpDate,
              Date().timeIntervalSince(jumpDate) < 300
        else { return }
        FundAlipayJumpHelper.lastJumpDate = nil

        FundAlipayOCRParser.fetchRecentScreenshotsSince(jumpDate) { [weak self] images in
            guard let self else { return }
            if !images.isEmpty {
                self.showRecentScreenshotImportBanner(images: images)
            } else {
                self.showRecentScreenshotImportBanner(images: [])
            }
        }
    }

    private func showRecentScreenshotImportBanner(images: [UIImage]) {
        recentScreenshotBanner?.removeFromSuperview()
        let bar = UIView()
        bar.layer.cornerRadius = 14
        bar.layer.cornerCurve = .continuous
        bar.clipsToBounds = true
        bar.layer.shadowColor = UIColor.black.cgColor
        bar.layer.shadowRadius = 14
        bar.layer.shadowOffset = CGSize(width: 0, height: 6)
        bar.layer.shadowOpacity = 0.22
        bar.zx_configureGlassSurface(
            cornerRadius: 14,
            level: .elevated,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        bar.translatesAutoresizingMaskIntoConstraints = false

        let msg = UILabel()
        msg.text = images.isEmpty
            ? "刚从支付宝返回？点此选截图一键同步持仓"
            : "检测到刚截取的 \(images.count) 张截屏，是否一键识别同步？"
        msg.font = .systemFont(ofSize: 13, weight: .semibold)
        msg.textColor = .label
        msg.numberOfLines = 2

        let goBtn = UIButton(type: .system)
        goBtn.setTitle(images.isEmpty ? "选图同步" : "一键识别", for: .normal)
        goBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        goBtn.setTitleColor(.white, for: .normal)
        goBtn.backgroundColor = AppTheme.primaryColor
        goBtn.layer.cornerRadius = 13
        goBtn.applyContentInsets(UIEdgeInsets(top: 5, left: 11, bottom: 5, right: 11))
        goBtn.setContentHuggingPriority(.required, for: .horizontal)
        goBtn.addAction(UIAction { [weak self, weak bar] _ in
            bar?.removeFromSuperview()
            let vc = FundAlipayScreenshotImportViewController(preloadedImages: images)
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)), for: .normal)
        closeBtn.tintColor = .tertiaryLabel
        closeBtn.addAction(UIAction { [weak bar] _ in
            UIView.animate(withDuration: 0.18, animations: { bar?.alpha = 0 }) { _ in bar?.removeFromSuperview() }
        }, for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [msg, goBtn, closeBtn])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(row)
        view.addSubview(bar)
        recentScreenshotBanner = bar

        NSLayoutConstraint.activate([
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            bar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),

            row.topAnchor.constraint(equalTo: bar.topAnchor, constant: 11),
            row.bottomAnchor.constraint(equalTo: bar.bottomAnchor, constant: -11),
            row.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -10),
        ])

        bar.alpha = 0
        bar.transform = CGAffineTransform(translationX: 0, y: 18)
        UIView.animate(withDuration: 0.24) {
            bar.alpha = 1
            bar.transform = .identity
        }
    }

    private func renderList(_ rows: [FundHoldingRowModel], totalHeldCount: Int) {
        holdingsListStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        guard !rows.isEmpty else {
            holdingsListStack.addArrangedSubview(makeEmptyStateView(hasAnyHolding: totalHeldCount > 0))
            return
        }

        switch viewMode {
        case .single:
            for (idx, item) in rows.enumerated() {
                if idx > 0 { holdingsListStack.addArrangedSubview(makeInsetHairline()) }
                holdingsListStack.addArrangedSubview(makeHoldingRowView(item))
            }

        case .risk:
            let growth = rows.filter { $0.riskBucket == .growth }
            let steady = rows.filter { $0.riskBucket == .steady }
            let sections: [(FundHoldingRiskBucket, [FundHoldingRowModel])] = [
                (.growth, growth),
                (.steady, steady),
            ].filter { !$0.1.isEmpty }

            for (secIdx, sec) in sections.enumerated() {
                if secIdx > 0 { holdingsListStack.addArrangedSubview(makeSectionGapView()) }
                holdingsListStack.addArrangedSubview(makeRiskSectionHeader(sec.0))
                for (idx, item) in sec.1.enumerated() {
                    if idx > 0 { holdingsListStack.addArrangedSubview(makeInsetHairline()) }
                    holdingsListStack.addArrangedSubview(makeHoldingRowView(item))
                }
            }

        case .company:
            var orderedCompanies: [String] = []
            var grouped: [String: [FundHoldingRowModel]] = [:]
            for item in rows {
                if grouped[item.companyName] == nil {
                    orderedCompanies.append(item.companyName)
                    grouped[item.companyName] = []
                }
                grouped[item.companyName]?.append(item)
            }

            for (secIdx, comp) in orderedCompanies.enumerated() {
                guard let items = grouped[comp], !items.isEmpty else { continue }
                if secIdx > 0 { holdingsListStack.addArrangedSubview(makeSectionGapView()) }
                holdingsListStack.addArrangedSubview(makeCompanySectionHeader(company: comp, count: items.count))
                for (idx, item) in items.enumerated() {
                    if idx > 0 { holdingsListStack.addArrangedSubview(makeInsetHairline()) }
                    holdingsListStack.addArrangedSubview(makeHoldingRowView(item))
                }
            }
        }
    }

    // MARK: - 列表区块与行视图

    private func makeCompanySectionHeader(company: String, count: Int) -> UIView {
        let wrap = UIView()
        let badge = UILabel()
        badge.text = String(company.prefix(1))
        badge.font = .systemFont(ofSize: 10.5, weight: .bold)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = Self.companyBadgeColor(for: company)
        badge.layer.cornerRadius = 6
        badge.layer.cornerCurve = .continuous
        badge.clipsToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false

        let nameLbl = UILabel()
        nameLbl.text = company
        nameLbl.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nameLbl.textColor = .secondaryLabel

        let countLbl = UILabel()
        countLbl.text = "(\(count)只)"
        countLbl.font = .systemFont(ofSize: 12, weight: .regular)
        countLbl.textColor = .tertiaryLabel

        let row = UIStackView(arrangedSubviews: [badge, nameLbl, countLbl, UIView()])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false

        let hairline = UIView()
        hairline.backgroundColor = FundSurfaceTheme.divider
        hairline.translatesAutoresizingMaskIntoConstraints = false

        wrap.addSubview(row)
        wrap.addSubview(hairline)
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 18),
            badge.heightAnchor.constraint(equalToConstant: 18),

            row.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 12),
            row.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            row.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -9),

            hairline.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            hairline.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            hairline.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
        return wrap
    }

    private func makeRiskSectionHeader(_ bucket: FundHoldingRiskBucket) -> UIView {
        let wrap = UIView()
        let badge = UILabel()
        badge.text = bucket.badgeText
        badge.font = .systemFont(ofSize: 10.5, weight: .bold)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = bucket.badgeColor
        badge.layer.cornerRadius = 5
        badge.layer.cornerCurve = .continuous
        badge.clipsToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = bucket.title
        titleLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLbl.textColor = .label

        let descLbl = UILabel()
        descLbl.text = bucket.desc
        descLbl.font = .systemFont(ofSize: 12, weight: .regular)
        descLbl.textColor = .tertiaryLabel

        let row = UIStackView(arrangedSubviews: [badge, titleLbl, descLbl, UIView()])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false

        let hairline = UIView()
        hairline.backgroundColor = FundSurfaceTheme.divider
        hairline.translatesAutoresizingMaskIntoConstraints = false

        wrap.addSubview(row)
        wrap.addSubview(hairline)
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 18),
            badge.heightAnchor.constraint(equalToConstant: 18),

            row.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 12),
            row.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            row.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -9),

            hairline.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            hairline.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            hairline.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
        return wrap
    }

    private func makeHoldingRowView(_ item: FundHoldingRowModel) -> UIView {
        let row = UIControl()
        row.backgroundColor = .clear

        // 左列：基金名称 + 标签 + 代码
        let nameLbl = UILabel()
        nameLbl.text = item.quote.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .semibold)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 2
        nameLbl.lineBreakMode = .byTruncatingTail

        let tagRow = UIStackView()
        tagRow.axis = .horizontal
        tagRow.alignment = .center
        tagRow.spacing = 5
        if let goldBadge = item.holding.featureBadge, !goldBadge.isEmpty {
            tagRow.addArrangedSubview(makeGoldFeatureBadge(goldBadge))
        }
        if item.holding.isAIP {
            tagRow.addArrangedSubview(makeTagPill("定投", tint: AppTheme.primaryColor))
        }
        let codeLbl = UILabel()
        codeLbl.text = item.quote.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        codeLbl.textColor = .tertiaryLabel
        tagRow.addArrangedSubview(codeLbl)
        tagRow.addArrangedSubview(UIView())

        // 实时估值单独一行在标签下方（避免金选+定投+代码+估值挤在一行被截断）
        let estLbl = UILabel()
        estLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        if isPrivacyHidden {
            estLbl.text = "估值 ****"
            estLbl.textColor = .tertiaryLabel
        } else if let est = MarketFundWatchlistViewController.cachedFundEstimate(for: item.quote.code) ?? estCache[item.quote.code] {
            let estMoney = item.amount * (est.estPct / 100.0)
            let pctStr = MarketTheme.formatPercent(est.estPct)
            let moneyStr = Self.formatMoney(estMoney, signed: true)
            estLbl.text = "估值 \(pctStr) (\(moneyStr))"
            estLbl.textColor = FundSurfaceTheme.changeColor(for: est.estPct)
        } else {
            estLbl.text = "估值 --"
            estLbl.textColor = .tertiaryLabel
        }
        estLbl.lineBreakMode = .byTruncatingTail

        let leftCol = UIStackView(arrangedSubviews: [nameLbl, tagRow, estLbl])
        leftCol.axis = .vertical
        leftCol.spacing = 4
        leftCol.isUserInteractionEnabled = false

        // 中列：持仓金额 / 昨日收益
        let amountLbl = UILabel()
        amountLbl.text = isPrivacyHidden ? "****" : Self.formatMoney(item.amount, signed: false)
        amountLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        amountLbl.textColor = .label
        amountLbl.textAlignment = .right
        amountLbl.adjustsFontSizeToFitWidth = true
        amountLbl.minimumScaleFactor = 0.78

        let yestLbl = UILabel()
        yestLbl.text = isPrivacyHidden ? "****" : Self.formatMoney(item.yesterdayProfit, signed: true)
        yestLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        yestLbl.textColor = isPrivacyHidden ? .secondaryLabel : FundSurfaceTheme.changeColor(for: item.yesterdayProfit)
        yestLbl.textAlignment = .right

        let midCol = UIStackView(arrangedSubviews: [amountLbl, yestLbl])
        midCol.axis = .vertical
        midCol.spacing = 4
        midCol.isUserInteractionEnabled = false

        // 右列：持有收益 / 持有收益率
        let profitLbl = UILabel()
        profitLbl.text = isPrivacyHidden ? "****" : Self.formatMoney(item.holdProfit, signed: true)
        profitLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        profitLbl.textColor = isPrivacyHidden ? .secondaryLabel : FundSurfaceTheme.changeColor(for: item.holdProfit)
        profitLbl.textAlignment = .right
        profitLbl.adjustsFontSizeToFitWidth = true
        profitLbl.minimumScaleFactor = 0.78

        let rateLbl = UILabel()
        rateLbl.text = isPrivacyHidden ? "****" : Self.formatRate(item.holdRate)
        rateLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        rateLbl.textColor = isPrivacyHidden ? .secondaryLabel : FundSurfaceTheme.changeColor(for: item.holdRate)
        rateLbl.textAlignment = .right

        let rightCol = UIStackView(arrangedSubviews: [profitLbl, rateLbl])
        rightCol.axis = .vertical
        rightCol.spacing = 4
        rightCol.isUserInteractionEnabled = false

        [leftCol, midCol, rightCol].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview($0)
        }

        NSLayoutConstraint.activate([
            leftCol.topAnchor.constraint(equalTo: row.topAnchor, constant: 13),
            leftCol.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -13),
            leftCol.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),

            midCol.leadingAnchor.constraint(equalTo: leftCol.trailingAnchor, constant: 10),
            midCol.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            midCol.widthAnchor.constraint(equalToConstant: 92),

            rightCol.leadingAnchor.constraint(equalTo: midCol.trailingAnchor, constant: 8),
            rightCol.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            rightCol.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            rightCol.widthAnchor.constraint(equalToConstant: 92),
        ])

        // 需求 6：点击单条记录直达基金详情页
        row.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.closeSortDropdown(animated: false)
            let detailVC = MarketFundDetailViewController(quote: item.quote)
            detailVC.hidesBottomBarWhenPushed = true
            self.navigationController?.pushViewController(detailVC, animated: true)
        }, for: .touchUpInside)

        // 长按快捷编辑该笔持仓
        let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleRowLongPress(_:)))
        lp.minimumPressDuration = 0.45
        row.accessibilityIdentifier = item.quote.id
        row.addGestureRecognizer(lp)

        return row
    }

    @objc private func handleRowLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began,
              let id = gesture.view?.accessibilityIdentifier,
              let pair = allHeldQuotesAndHoldings().first(where: { $0.quote.id == id })
        else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        presentHoldingEditor(for: pair.quote)
    }

    private func makeGoldFeatureBadge(_ raw: String) -> UIView {
        let parts = raw.components(separatedBy: "|")
        let leftText = parts.first ?? "金选"
        let rightText = parts.count > 1 ? parts[1] : ""

        let isDark = traitCollection.userInterfaceStyle == .dark
        let container = UIView()
        container.layer.cornerRadius = 4
        container.layer.cornerCurve = .continuous
        container.clipsToBounds = true
        container.backgroundColor = isDark
            ? UIColor(red: 0.78, green: 0.60, blue: 0.25, alpha: 0.26)
            : UIColor(red: 0.965, green: 0.898, blue: 0.745, alpha: 1)

        let leftPill = UILabel()
        leftPill.text = " \(leftText) "
        leftPill.font = .systemFont(ofSize: 9.5, weight: .heavy)
        leftPill.textColor = UIColor(red: 0.99, green: 0.92, blue: 0.72, alpha: 1)
        leftPill.backgroundColor = UIColor(red: 0.40, green: 0.27, blue: 0.08, alpha: 1)
        leftPill.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [leftPill])
        stack.axis = .horizontal
        stack.alignment = .fill
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false

        if !rightText.isEmpty {
            let rightLbl = UILabel()
            rightLbl.text = " \(rightText) "
            rightLbl.font = .systemFont(ofSize: 9.5, weight: .bold)
            rightLbl.textColor = isDark
                ? UIColor(red: 0.97, green: 0.84, blue: 0.54, alpha: 1)
                : UIColor(red: 0.45, green: 0.30, blue: 0.07, alpha: 1)
            stack.addArrangedSubview(rightLbl)
        }

        container.addSubview(stack)
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(equalToConstant: 16),
            stack.topAnchor.constraint(equalTo: container.topAnchor),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
        ])
        return container
    }

    private func makeTagPill(_ text: String, tint: UIColor) -> UIView {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: 10, weight: .semibold)
        lbl.textColor = tint
        lbl.translatesAutoresizingMaskIntoConstraints = false

        let pill = UIView()
        pill.backgroundColor = tint.withAlphaComponent(0.12)
        pill.layer.cornerRadius = 4
        pill.layer.cornerCurve = .continuous
        pill.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.topAnchor.constraint(equalTo: pill.topAnchor, constant: 1.5),
            lbl.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -1.5),
            lbl.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 5),
            lbl.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -5),
        ])
        return pill
    }

    /// 与基金详情页完全一致的 0.5pt 缩进细线
    private func makeInsetHairline() -> UIView {
        let wrap = UIView()
        let line = UIView()
        line.backgroundColor = FundSurfaceTheme.divider
        line.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(line)
        NSLayoutConstraint.activate([
            line.topAnchor.constraint(equalTo: wrap.topAnchor),
            line.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            line.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            line.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            line.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
        return wrap
    }

    private func makeSectionGapView() -> UIView {
        let gap = UIView()
        gap.backgroundColor = AppGlassTheme.isEnabled
            ? AppTheme.primaryColor.withAlphaComponent(0.05)
            : FundSurfaceTheme.pageBackground
        let topLine = UIView()
        topLine.backgroundColor = FundSurfaceTheme.divider
        topLine.translatesAutoresizingMaskIntoConstraints = false
        let botLine = UIView()
        botLine.backgroundColor = FundSurfaceTheme.divider
        botLine.translatesAutoresizingMaskIntoConstraints = false
        gap.addSubview(topLine)
        gap.addSubview(botLine)
        let px = 1.0 / UIScreen.main.scale
        NSLayoutConstraint.activate([
            gap.heightAnchor.constraint(equalToConstant: 8),
            topLine.topAnchor.constraint(equalTo: gap.topAnchor),
            topLine.leadingAnchor.constraint(equalTo: gap.leadingAnchor),
            topLine.trailingAnchor.constraint(equalTo: gap.trailingAnchor),
            topLine.heightAnchor.constraint(equalToConstant: px),
            botLine.bottomAnchor.constraint(equalTo: gap.bottomAnchor),
            botLine.leadingAnchor.constraint(equalTo: gap.leadingAnchor),
            botLine.trailingAnchor.constraint(equalTo: gap.trailingAnchor),
            botLine.heightAnchor.constraint(equalToConstant: px),
        ])
        return gap
    }

    private func makeEmptyStateView(hasAnyHolding: Bool) -> UIView {
        let wrap = UIView()
        let icon = UIImageView(image: UIImage(
            systemName: "briefcase",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 34, weight: .light)
        ))
        icon.tintColor = .tertiaryLabel

        let title = UILabel()
        title.text = hasAnyHolding ? "当前分组暂无持仓基金" : "暂未记录持仓基金"
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.textColor = .secondaryLabel

        let sub = UILabel()
        sub.text = hasAnyHolding
            ? "可切换「全部」查看全部持有基金，或点击右上角 + 记一笔持仓"
            : "点击下方按钮记一笔基金持仓，实时追踪总资产与每日收益"
        sub.font = .systemFont(ofSize: 12.5)
        sub.textColor = .tertiaryLabel
        sub.textAlignment = .center
        sub.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [icon, title, sub])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        if !hasAnyHolding {
            let addBtn = UIButton(type: .system)
            addBtn.setTitle("添加持仓基金", for: .normal)
            addBtn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            addBtn.setTitleColor(.white, for: .normal)
            addBtn.backgroundColor = AppTheme.primaryColor
            addBtn.layer.cornerRadius = 18
            addBtn.layer.cornerCurve = .continuous
            addBtn.applyContentInsets(UIEdgeInsets(top: 9, left: 18, bottom: 9, right: 18))
            addBtn.addAction(UIAction { [weak self] _ in
                self?.presentAddHoldingPicker()
            }, for: .touchUpInside)

            let ocrBtn = UIButton(type: .system)
            ocrBtn.setTitle("支付宝截图导入", for: .normal)
            ocrBtn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            ocrBtn.setTitleColor(AppTheme.primaryColor, for: .normal)
            ocrBtn.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
            ocrBtn.layer.cornerRadius = 18
            ocrBtn.layer.cornerCurve = .continuous
            ocrBtn.applyContentInsets(UIEdgeInsets(top: 9, left: 16, bottom: 9, right: 16))
            ocrBtn.addAction(UIAction { [weak self] _ in
                let vc = FundAlipayScreenshotImportViewController()
                vc.hidesBottomBarWhenPushed = true
                self?.navigationController?.pushViewController(vc, animated: true)
            }, for: .touchUpInside)

            let btnRow = UIStackView(arrangedSubviews: [addBtn, ocrBtn])
            btnRow.axis = .horizontal
            btnRow.spacing = 10
            stack.setCustomSpacing(16, after: sub)
            stack.addArrangedSubview(btnRow)
        }

        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 54),
            stack.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -28),
            stack.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -60),
        ])
        return wrap
    }

    // MARK: - 交互操作：隐私开关 / 分组 / 视图切换（图5）/ 排序菜单（图6）

    @objc private func togglePrivacy() {
        isPrivacyHidden.toggle()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        renderAll()
    }

    private func selectGroup(_ group: FundWatchGroupItem) {
        guard group != activeGroup else { return }
        activeGroup = group
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        renderAll()
    }

    private func toggleSortDirection() {
        sortDescending.toggle()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        renderAll()
    }

    private func presentViewModeSheet() {
        closeSortDropdown(animated: false)
        let sheet = FundHoldingsViewModeSheetController(currentMode: viewMode) { [weak self] chosen in
            guard let self else { return }
            self.viewMode = chosen
            self.renderAll()
        }
        present(sheet, animated: false)
    }

    private func toggleSortDropdown() {
        if isSortDropdownOpen {
            closeSortDropdown(animated: true)
        } else {
            openSortDropdown()
        }
    }

    private func openSortDropdown() {
        closeSortDropdown(animated: false)
        isSortDropdownOpen = true
        headerControlsView.setSortDropdownExpanded(true, animated: true)

        let backdrop = UIControl(frame: view.bounds)
        backdrop.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backdrop.backgroundColor = .clear
        backdrop.addAction(UIAction { [weak self] _ in
            self?.closeSortDropdown(animated: true)
        }, for: .touchUpInside)
        view.addSubview(backdrop)
        sortOverlayBackdrop = backdrop

        let anchorRect = headerControlsView.sortButtonFrame(in: view)
        let menuW: CGFloat = 158
        let card = UIView()
        card.layer.cornerRadius = 14
        card.layer.cornerCurve = .continuous
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowRadius = 18
        card.layer.shadowOffset = CGSize(width: 0, height: 8)
        card.layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.42 : 0.14
        card.translatesAutoresizingMaskIntoConstraints = false

        let surface = UIView()
        surface.layer.cornerRadius = 14
        surface.layer.cornerCurve = .continuous
        surface.clipsToBounds = true
        surface.translatesAutoresizingMaskIntoConstraints = false
        surface.zx_configureGlassSurface(
            cornerRadius: 14,
            level: .elevated,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        card.addSubview(surface)
        NSLayoutConstraint.activate([
            surface.topAnchor.constraint(equalTo: card.topAnchor),
            surface.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            surface.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            surface.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        surface.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: surface.topAnchor, constant: 4),
            stack.leadingAnchor.constraint(equalTo: surface.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: surface.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: surface.bottomAnchor, constant: -4),
        ])

        for (idx, field) in FundHoldingsSortField.allCases.enumerated() {
            if idx > 0 {
                let sepWrap = UIView()
                let sep = UIView()
                sep.backgroundColor = FundSurfaceTheme.divider
                sep.translatesAutoresizingMaskIntoConstraints = false
                sepWrap.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.topAnchor.constraint(equalTo: sepWrap.topAnchor),
                    sep.bottomAnchor.constraint(equalTo: sepWrap.bottomAnchor),
                    sep.leadingAnchor.constraint(equalTo: sepWrap.leadingAnchor, constant: 14),
                    sep.trailingAnchor.constraint(equalTo: sepWrap.trailingAnchor, constant: -14),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
                stack.addArrangedSubview(sepWrap)
            }

            let isActive = (field == sortField)
            let btn = UIControl()
            let lbl = UILabel()
            lbl.text = field.title
            lbl.font = .systemFont(ofSize: 14, weight: isActive ? .semibold : .regular)
            lbl.textColor = isActive ? AppTheme.primaryColor : .label
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false
            btn.addSubview(lbl)

            if isActive {
                let check = UIImageView(image: UIImage(
                    systemName: "checkmark",
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
                ))
                check.tintColor = AppTheme.primaryColor
                check.isUserInteractionEnabled = false
                check.translatesAutoresizingMaskIntoConstraints = false
                btn.addSubview(check)
                NSLayoutConstraint.activate([
                    check.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -14),
                    check.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
                    lbl.trailingAnchor.constraint(lessThanOrEqualTo: check.leadingAnchor, constant: -6),
                ])
            } else {
                lbl.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -14).isActive = true
            }

            NSLayoutConstraint.activate([
                btn.heightAnchor.constraint(equalToConstant: 44),
                lbl.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 16),
                lbl.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
            ])
            btn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.sortField = field
                self.closeSortDropdown(animated: true)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                self.renderAll()
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
        }

        backdrop.addSubview(card)
        let trailingSpace = max(12, view.bounds.width - anchorRect.maxX - 18)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: backdrop.topAnchor, constant: anchorRect.maxY + 6),
            card.trailingAnchor.constraint(equalTo: backdrop.trailingAnchor, constant: -trailingSpace),
            card.widthAnchor.constraint(equalToConstant: menuW),
        ])
        sortDropdownCard = card

        card.alpha = 0
        card.transform = CGAffineTransform(scaleX: 0.94, y: 0.94).translatedBy(x: 0, y: -6)
        UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut]) {
            card.alpha = 1
            card.transform = .identity
        }
    }

    private func closeSortDropdown(animated: Bool) {
        guard isSortDropdownOpen || sortOverlayBackdrop != nil else { return }
        isSortDropdownOpen = false
        headerControlsView.setSortDropdownExpanded(false, animated: animated)

        let backdrop = sortOverlayBackdrop
        let card = sortDropdownCard
        sortOverlayBackdrop = nil
        sortDropdownCard = nil

        if animated, let card {
            UIView.animate(withDuration: 0.14, animations: {
                card.alpha = 0
                card.transform = CGAffineTransform(scaleX: 0.95, y: 0.95).translatedBy(x: 0, y: -4)
            }) { _ in
                backdrop?.removeFromSuperview()
            }
        } else {
            backdrop?.removeFromSuperview()
        }
    }

    // MARK: - 添加持仓基金 / 编辑单条持仓（新版独立选基页与双模式明细页）

    private func presentAddHoldingPicker() {
        closeSortDropdown(animated: false)
        let vc = FundHoldingAddPickerViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    private func presentHoldingEditor(for quote: MarketQuote) {
        closeSortDropdown(animated: false)
        let vc = FundHoldingEditViewController(quote: quote, brief: briefCache[quote.code])
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    // MARK: - 格式化与归类辅助

    private static let numberFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    private static func formatMoney(_ value: Double, signed: Bool) -> String {
        let absVal = abs(value)
        let formatted = numberFormatter.string(from: NSNumber(value: absVal)) ?? String(format: "%.2f", absVal)
        guard signed else { return formatted }
        if value > 0.004 { return "+\(formatted)" }
        if value < -0.004 { return "-\(formatted)" }
        return "0.00"
    }

    private static func formatRate(_ rate: Double) -> String {
        if rate > 0.004 { return String(format: "+%.2f%%", rate) }
        if rate < -0.004 { return String(format: "%.2f%%", rate) }
        return "0.00%"
    }

    private static func classifyRiskBucket(fundType: String, riskCode: Int?, name: String) -> FundHoldingRiskBucket {
        if fundType.contains("债") || fundType.contains("货币") || fundType.contains("同业存单") || fundType.contains("理财") {
            return .steady
        }
        if let rc = riskCode, rc <= 2 {
            return .steady
        }
        if (name.contains("债") || name.contains("货币") || name.contains("短融") || name.contains("存单")),
           !name.contains("股票"), !name.contains("指数")
        {
            return .steady
        }
        return .growth
    }

    private static func inferFundCompany(from name: String) -> String {
        let knownPrefixes = [
            "易方达", "景顺长城", "兴证全球", "中信保诚", "华泰柏瑞", "前海开源", "创金合信", "西部利得",
            "工银瑞信", "交银施罗德", "汇添富", "国投瑞银", "申万菱信", "泰康", "华夏", "广发",
            "南方", "嘉实", "富国", "博时", "招商", "鹏华", "中欧", "建信", "长信", "大成",
            "银华", "华安", "天弘", "蜂巢", "国泰", "永赢", "平安", "诺安", "摩根", "国联安",
            "华宝", "中银", "东吴", "长城", "银河", "信澳", "德邦", "中加", "上银", "工银",
            "交银", "农银", "兴全", "万家", "安信", "华商", "国富", "泓德", "睿远", "财通",
        ]
        for p in knownPrefixes where name.hasPrefix(p) {
            return "\(p)基金"
        }
        return "其他基金公司"
    }

    private static func companyBadgeColor(for company: String) -> UIColor {
        let palette: [UIColor] = [
            UIColor(red: 0.878, green: 0.478, blue: 0.180, alpha: 1),
            UIColor(red: 0.114, green: 0.388, blue: 0.722, alpha: 1),
            UIColor(red: 0.784, green: 0.196, blue: 0.196, alpha: 1),
            UIColor(red: 0.184, green: 0.522, blue: 0.353, alpha: 1),
            UIColor(red: 0.722, green: 0.231, blue: 0.369, alpha: 1),
            UIColor(red: 0.851, green: 0.608, blue: 0.000, alpha: 1),
            UIColor(red: 0.431, green: 0.380, blue: 0.580, alpha: 1),
        ]
        let hash = company.unicodeScalars.reduce(0) { ($0 &* 31) &+ Int($1.value) }
        return palette[abs(hash) % palette.count]
    }

    private static func darken(_ color: UIColor, amount: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        guard color.getRed(&r, green: &g, blue: &b, alpha: &a) else { return color }
        return UIColor(
            red: max(0, r * (1 - amount)),
            green: max(0, g * (1 - amount)),
            blue: max(0, b * (1 - amount)),
            alpha: a
        )
    }
}

// MARK: - 吸顶头部控制条（「我的持有 + 视图图标 + 排序下拉 + 升降序」+ 分组胶囊 + 三列表头）

private final class FundHoldingsStickyHeaderView: UIView {
    static let fixedHeight: CGFloat = 122
    static let exportHeight: CGFloat = 80

    var onTapViewSwitcher: (() -> Void)?
    var onTapSortDropdown: (() -> Void)?
    var onTapSortDirection: (() -> Void)?
    var onSelectGroup: ((FundWatchGroupItem) -> Void)?

    private let toolbarRow = UIView()
    private let titleLabel = UILabel()
    private let viewSwitchButton = UIButton(type: .system)
    private let sortButton = UIControl()
    private let sortTitleLabel = UILabel()
    private let sortChevronView = UIImageView()
    private let verticalHairline = UIView()
    private let sortDirButton = SortDirectionTrianglesButton()

    private let pillsScrollView = UIScrollView()
    private let pillsStack = UIStackView()
    private var pillButtons: [(group: FundWatchGroupItem, button: UIButton)] = []
    private var activeGroup: FundWatchGroupItem = .smart(.all)

    private let colHeaderRow = UIView()
    private let bottomHairline = UIView()

    private var toolbarLead: NSLayoutConstraint?
    private var toolbarTrail: NSLayoutConstraint?
    private var colLead: NSLayoutConstraint?
    private var colTrail: NSLayoutConstraint?
    private var pillsTopConstraint: NSLayoutConstraint?
    private var pillsHeightConstraint: NSLayoutConstraint?
    private var colTopConstraint: NSLayoutConstraint?

    /// 分享导出模式：隐藏视图图标、排序下拉/箭头与分组胶囊并收拢高度，保留紧凑干净的「我的持有 + 列头」
    func setShareExportMode(_ enabled: Bool) {
        viewSwitchButton.isHidden = enabled
        sortButton.isHidden = enabled
        verticalHairline.isHidden = enabled
        sortDirButton.isHidden = enabled
        pillsScrollView.isHidden = enabled
        pillsTopConstraint?.constant = enabled ? 0 : 8
        pillsHeightConstraint?.constant = enabled ? 0 : 32
        colTopConstraint?.constant = enabled ? 6 : 8
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        backgroundColor = .clear

        // 1. 工具栏行
        toolbarRow.translatesAutoresizingMaskIntoConstraints = false
        addSubview(toolbarRow)

        titleLabel.text = "我的持有"
        titleLabel.font = .systemFont(ofSize: 17, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        viewSwitchButton.tintColor = AppTheme.primaryColor
        viewSwitchButton.translatesAutoresizingMaskIntoConstraints = false
        viewSwitchButton.addAction(UIAction { [weak self] _ in
            self?.onTapViewSwitcher?()
        }, for: .touchUpInside)

        sortButton.translatesAutoresizingMaskIntoConstraints = false
        sortButton.addAction(UIAction { [weak self] _ in
            self?.onTapSortDropdown?()
        }, for: .touchUpInside)

        sortTitleLabel.text = "金额排序"
        sortTitleLabel.font = .systemFont(ofSize: 13, weight: .medium)
        sortTitleLabel.textColor = .label
        sortTitleLabel.isUserInteractionEnabled = false
        sortTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        sortChevronView.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        )
        sortChevronView.tintColor = .secondaryLabel
        sortChevronView.isUserInteractionEnabled = false
        sortChevronView.translatesAutoresizingMaskIntoConstraints = false

        sortButton.addSubview(sortTitleLabel)
        sortButton.addSubview(sortChevronView)
        NSLayoutConstraint.activate([
            sortTitleLabel.leadingAnchor.constraint(equalTo: sortButton.leadingAnchor, constant: 4),
            sortTitleLabel.centerYAnchor.constraint(equalTo: sortButton.centerYAnchor),
            sortChevronView.leadingAnchor.constraint(equalTo: sortTitleLabel.trailingAnchor, constant: 4),
            sortChevronView.trailingAnchor.constraint(equalTo: sortButton.trailingAnchor, constant: -4),
            sortChevronView.centerYAnchor.constraint(equalTo: sortButton.centerYAnchor),
            sortButton.heightAnchor.constraint(equalToConstant: 28),
        ])

        verticalHairline.backgroundColor = FundSurfaceTheme.divider
        verticalHairline.translatesAutoresizingMaskIntoConstraints = false

        sortDirButton.translatesAutoresizingMaskIntoConstraints = false
        sortDirButton.addAction(UIAction { [weak self] _ in
            self?.onTapSortDirection?()
        }, for: .touchUpInside)

        toolbarRow.addSubview(titleLabel)
        toolbarRow.addSubview(viewSwitchButton)
        toolbarRow.addSubview(sortButton)
        toolbarRow.addSubview(verticalHairline)
        toolbarRow.addSubview(sortDirButton)

        // 2. 自选分组胶囊横向滚条（无分组管理）
        pillsScrollView.showsHorizontalScrollIndicator = false
        pillsScrollView.alwaysBounceHorizontal = true
        pillsScrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pillsScrollView)

        pillsStack.axis = .horizontal
        pillsStack.spacing = 8
        pillsStack.alignment = .center
        pillsStack.translatesAutoresizingMaskIntoConstraints = false
        pillsScrollView.addSubview(pillsStack)

        // 3. 三列表头 + 0.5pt 细底线
        colHeaderRow.translatesAutoresizingMaskIntoConstraints = false
        addSubview(colHeaderRow)

        let c1 = makeColHeaderLabel("名称", align: .left)
        let c2 = makeColHeaderLabel("金额/昨日收益", align: .right)
        let c3 = makeColHeaderLabel("持有收益/率", align: .right)
        [c1, c2, c3].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            colHeaderRow.addSubview($0)
        }

        bottomHairline.backgroundColor = FundSurfaceTheme.divider
        bottomHairline.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bottomHairline)

        let tL = toolbarRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16)
        let tT = toolbarRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16)
        let cL = colHeaderRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16)
        let cT = colHeaderRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16)
        let pTop = pillsScrollView.topAnchor.constraint(equalTo: toolbarRow.bottomAnchor, constant: 8)
        let pH = pillsScrollView.heightAnchor.constraint(equalToConstant: 32)
        let colTop = colHeaderRow.topAnchor.constraint(equalTo: pillsScrollView.bottomAnchor, constant: 8)
        toolbarLead = tL
        toolbarTrail = tT
        colLead = cL
        colTrail = cT
        pillsTopConstraint = pTop
        pillsHeightConstraint = pH
        colTopConstraint = colTop

        NSLayoutConstraint.activate([
            toolbarRow.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            tL, tT,
            toolbarRow.heightAnchor.constraint(equalToConstant: 32),

            titleLabel.leadingAnchor.constraint(equalTo: toolbarRow.leadingAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: toolbarRow.centerYAnchor),

            viewSwitchButton.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 4),
            viewSwitchButton.centerYAnchor.constraint(equalTo: toolbarRow.centerYAnchor),
            viewSwitchButton.widthAnchor.constraint(equalToConstant: 28),
            viewSwitchButton.heightAnchor.constraint(equalToConstant: 28),

            sortDirButton.trailingAnchor.constraint(equalTo: toolbarRow.trailingAnchor),
            sortDirButton.centerYAnchor.constraint(equalTo: toolbarRow.centerYAnchor),
            sortDirButton.widthAnchor.constraint(equalToConstant: 24),
            sortDirButton.heightAnchor.constraint(equalToConstant: 28),

            verticalHairline.trailingAnchor.constraint(equalTo: sortDirButton.leadingAnchor, constant: -6),
            verticalHairline.centerYAnchor.constraint(equalTo: toolbarRow.centerYAnchor),
            verticalHairline.widthAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            verticalHairline.heightAnchor.constraint(equalToConstant: 13),

            sortButton.trailingAnchor.constraint(equalTo: verticalHairline.leadingAnchor, constant: -6),
            sortButton.centerYAnchor.constraint(equalTo: toolbarRow.centerYAnchor),

            // 需求 4：分组胶囊横滑区域左右与 toolbarRow 对称留白（滑动时右侧也保留与左侧相同的空距）
            pTop,
            pillsScrollView.leadingAnchor.constraint(equalTo: toolbarRow.leadingAnchor),
            pillsScrollView.trailingAnchor.constraint(equalTo: toolbarRow.trailingAnchor),
            pH,

            pillsStack.topAnchor.constraint(equalTo: pillsScrollView.contentLayoutGuide.topAnchor),
            pillsStack.bottomAnchor.constraint(equalTo: pillsScrollView.contentLayoutGuide.bottomAnchor),
            pillsStack.leadingAnchor.constraint(equalTo: pillsScrollView.contentLayoutGuide.leadingAnchor),
            pillsStack.trailingAnchor.constraint(equalTo: pillsScrollView.contentLayoutGuide.trailingAnchor),
            pillsStack.heightAnchor.constraint(equalTo: pillsScrollView.frameLayoutGuide.heightAnchor),

            colTop,
            cL, cT,
            colHeaderRow.heightAnchor.constraint(equalToConstant: 24),

            c1.leadingAnchor.constraint(equalTo: colHeaderRow.leadingAnchor),
            c1.centerYAnchor.constraint(equalTo: colHeaderRow.centerYAnchor),

            c2.leadingAnchor.constraint(greaterThanOrEqualTo: c1.trailingAnchor, constant: 8),
            c2.centerYAnchor.constraint(equalTo: colHeaderRow.centerYAnchor),
            c2.widthAnchor.constraint(equalToConstant: 92),

            c3.leadingAnchor.constraint(equalTo: c2.trailingAnchor, constant: 8),
            c3.trailingAnchor.constraint(equalTo: colHeaderRow.trailingAnchor),
            c3.centerYAnchor.constraint(equalTo: colHeaderRow.centerYAnchor),
            c3.widthAnchor.constraint(equalToConstant: 92),

            bottomHairline.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomHairline.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomHairline.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomHairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
    }

    private func makeColHeaderLabel(_ text: String, align: NSTextAlignment) -> UILabel {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: 12, weight: .regular)
        lbl.textColor = .tertiaryLabel
        lbl.textAlignment = align
        return lbl
    }

    func setHorizontalContentInset(_ inset: CGFloat, hideBottomHairline: Bool) {
        toolbarLead?.constant = inset
        toolbarTrail?.constant = -inset
        colLead?.constant = inset
        colTrail?.constant = -inset
        bottomHairline.isHidden = hideBottomHairline
    }

    func configureControls(
        viewMode: FundHoldingsViewMode,
        sortField: FundHoldingsSortField,
        descending: Bool,
        dropdownOpen: Bool
    ) {
        viewSwitchButton.setImage(viewMode.iconImage(size: 18), for: .normal)
        viewSwitchButton.tintColor = AppTheme.primaryColor
        sortTitleLabel.text = sortField.title
        sortDirButton.isDescending = descending
        sortDirButton.activeColor = AppTheme.primaryColor
        setSortDropdownExpanded(dropdownOpen, animated: false)
    }

    /// 需求 7：下拉选择箭头展开旋转 180° 向上，收起转回向下
    func setSortDropdownExpanded(_ expanded: Bool, animated: Bool) {
        let apply = {
            self.sortChevronView.transform = expanded ? CGAffineTransform(rotationAngle: .pi) : .identity
            self.sortChevronView.tintColor = expanded ? AppTheme.primaryColor : .secondaryLabel
        }
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseInOut], animations: apply)
        } else {
            apply()
        }
    }

    func sortButtonFrame(in targetView: UIView) -> CGRect {
        sortButton.convert(sortButton.bounds, to: targetView)
    }

    func configureGroups(_ groups: [FundWatchGroupItem], active: FundWatchGroupItem) {
        activeGroup = active
        let sameOrder = pillButtons.count == groups.count
            && zip(pillButtons, groups).allSatisfy { $0.0.group == $0.1 && $0.0.button.title(for: .normal) == $0.1.title }
        if !sameOrder {
            pillsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            pillButtons.removeAll()
            for g in groups {
                let btn = UIButton(type: .system)
                btn.setTitle(g.title, for: .normal)
                btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
                btn.layer.cornerRadius = 14.5
                btn.layer.cornerCurve = .continuous
                btn.applyContentInsets(UIEdgeInsets(top: 5.5, left: 14, bottom: 5.5, right: 14))
                btn.addAction(UIAction { [weak self] _ in
                    self?.onSelectGroup?(g)
                }, for: .touchUpInside)
                pillsStack.addArrangedSubview(btn)
                pillButtons.append((g, btn))
            }
        }
        refreshPillStyles()
    }

    func refreshAppearance() {
        viewSwitchButton.tintColor = AppTheme.primaryColor
        sortDirButton.activeColor = AppTheme.primaryColor
        verticalHairline.backgroundColor = FundSurfaceTheme.divider
        bottomHairline.backgroundColor = FundSurfaceTheme.divider
        refreshPillStyles()
    }

    private func refreshPillStyles() {
        let glass = AppGlassTheme.isEnabled
        let theme = AppTheme.primaryColor
        let inactiveBg = glass ? AppGlassTheme.cardTintColor(level: .regular) : FundSurfaceTheme.subtleFill
        let inactiveBorder = glass
            ? AppGlassTheme.cardBorderColor(level: .regular).resolvedColor(with: traitCollection).cgColor
            : UIColor.clear.cgColor

        for item in pillButtons {
            let active = (item.group == activeGroup)
            item.button.backgroundColor = active ? theme : inactiveBg
            item.button.setTitleColor(active ? .white : .secondaryLabel, for: .normal)
            item.button.titleLabel?.font = .systemFont(ofSize: 13, weight: active ? .semibold : .medium)
            item.button.layer.borderWidth = (!active && glass) ? 0.8 : 0
            item.button.layer.borderColor = inactiveBorder
        }
    }
}

// MARK: - 升序/降序双三角控件（▲▼）

private final class SortDirectionTrianglesButton: UIControl {
    var isDescending: Bool = true { didSet { setNeedsDisplay() } }
    var activeColor: UIColor = AppTheme.primaryColor { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let cx = rect.midX
        let cy = rect.midY
        let halfW: CGFloat = 4.0
        let h: CGFloat = 4.8
        let gap: CGFloat = 2.0

        let upPath = UIBezierPath()
        upPath.move(to: CGPoint(x: cx, y: cy - gap * 0.5 - h))
        upPath.addLine(to: CGPoint(x: cx - halfW, y: cy - gap * 0.5))
        upPath.addLine(to: CGPoint(x: cx + halfW, y: cy - gap * 0.5))
        upPath.close()
        (isDescending ? UIColor.tertiaryLabel : activeColor).setFill()
        upPath.fill()

        let downPath = UIBezierPath()
        downPath.move(to: CGPoint(x: cx, y: cy + gap * 0.5 + h))
        downPath.addLine(to: CGPoint(x: cx - halfW, y: cy + gap * 0.5))
        downPath.addLine(to: CGPoint(x: cx + halfW, y: cy + gap * 0.5))
        downPath.close()
        (isDescending ? activeColor : UIColor.tertiaryLabel).setFill()
        downPath.fill()
    }
}

// MARK: - 视图切换底部弹层（对齐图 5，主题色高亮 + 浅/深色 + 液态玻璃）

private final class FundHoldingsViewModeSheetController: UIViewController {
    private let currentMode: FundHoldingsViewMode
    private let onSelect: (FundHoldingsViewMode) -> Void

    private let dimView = UIControl()
    private let sheetCard = UIView()
    private var sheetBottomConstraint: NSLayoutConstraint?

    init(currentMode: FundHoldingsViewMode, onSelect: @escaping (FundHoldingsViewMode) -> Void) {
        self.currentMode = currentMode
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        dimView.alpha = 0
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addAction(UIAction { [weak self] _ in
            self?.dismissAnimated()
        }, for: .touchUpInside)
        view.addSubview(dimView)

        sheetCard.layer.cornerRadius = 24
        sheetCard.layer.cornerCurve = .continuous
        sheetCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetCard.clipsToBounds = true
        sheetCard.translatesAutoresizingMaskIntoConstraints = false
        sheetCard.zx_configureGlassSurface(
            cornerRadius: 24,
            level: .modal,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        view.addSubview(sheetCard)

        let titleLbl = UILabel()
        titleLbl.text = "视图切换"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)),
            for: .normal
        )
        closeBtn.tintColor = .secondaryLabel
        closeBtn.backgroundColor = FundSurfaceTheme.subtleFill
        closeBtn.layer.cornerRadius = 15
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addAction(UIAction { [weak self] _ in
            self?.dismissAnimated()
        }, for: .touchUpInside)

        let optionsStack = UIStackView()
        optionsStack.axis = .vertical
        optionsStack.spacing = 12
        optionsStack.translatesAutoresizingMaskIntoConstraints = false

        for mode in FundHoldingsViewMode.allCases {
            optionsStack.addArrangedSubview(makeOptionCard(mode: mode, selected: mode == currentMode))
        }

        sheetCard.addSubview(titleLbl)
        sheetCard.addSubview(closeBtn)
        sheetCard.addSubview(optionsStack)

        let botC = sheetCard.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: 420)
        sheetBottomConstraint = botC

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetCard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetCard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            botC,

            titleLbl.topAnchor.constraint(equalTo: sheetCard.topAnchor, constant: 18),
            titleLbl.centerXAnchor.constraint(equalTo: sheetCard.centerXAnchor),

            closeBtn.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor, constant: -16),
            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.widthAnchor.constraint(equalToConstant: 30),
            closeBtn.heightAnchor.constraint(equalToConstant: 30),

            optionsStack.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 18),
            optionsStack.leadingAnchor.constraint(equalTo: sheetCard.leadingAnchor, constant: 16),
            optionsStack.trailingAnchor.constraint(equalTo: sheetCard.trailingAnchor, constant: -16),
            optionsStack.bottomAnchor.constraint(equalTo: sheetCard.safeAreaLayoutGuide.bottomAnchor, constant: -18),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        sheetBottomConstraint?.constant = 0
        UIView.animate(
            withDuration: 0.28,
            delay: 0,
            usingSpringWithDamping: 0.88,
            initialSpringVelocity: 0.4,
            options: [.curveEaseOut]
        ) {
            self.dimView.alpha = 1
            self.view.layoutIfNeeded()
        }
    }

    private func dismissAnimated(completion: (() -> Void)? = nil) {
        sheetBottomConstraint?.constant = 420
        UIView.animate(withDuration: 0.20, animations: {
            self.dimView.alpha = 0
            self.view.layoutIfNeeded()
        }) { _ in
            self.dismiss(animated: false, completion: completion)
        }
    }

    private func makeOptionCard(mode: FundHoldingsViewMode, selected: Bool) -> UIView {
        let card = UIControl()
        card.layer.cornerRadius = 14
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        card.backgroundColor = selected ? AppTheme.primaryColor : FundSurfaceTheme.subtleFill

        // 单选圆环
        let radio = UIView()
        radio.layer.cornerRadius = 10.5
        radio.layer.borderWidth = 1.5
        radio.layer.borderColor = selected ? UIColor.white.cgColor : UIColor.tertiaryLabel.cgColor
        radio.backgroundColor = selected ? .white : .clear
        radio.isUserInteractionEnabled = false
        radio.translatesAutoresizingMaskIntoConstraints = false

        if selected {
            let check = UIImageView(image: UIImage(
                systemName: "checkmark",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .heavy)
            ))
            check.tintColor = AppTheme.primaryColor
            check.translatesAutoresizingMaskIntoConstraints = false
            radio.addSubview(check)
            NSLayoutConstraint.activate([
                check.centerXAnchor.constraint(equalTo: radio.centerXAnchor),
                check.centerYAnchor.constraint(equalTo: radio.centerYAnchor),
            ])
        }

        let titleLbl = UILabel()
        titleLbl.text = mode.title
        titleLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        titleLbl.textColor = selected ? .white : .label

        let iconView = UIImageView(image: mode.iconImage(size: 16))
        iconView.tintColor = selected ? .white : .secondaryLabel
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleRow = UIStackView(arrangedSubviews: [titleLbl, iconView, UIView()])
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 6

        let descLbl = UILabel()
        descLbl.text = mode.subtitle
        descLbl.font = .systemFont(ofSize: 12)
        descLbl.textColor = selected ? UIColor.white.withAlphaComponent(0.86) : .secondaryLabel
        descLbl.numberOfLines = 2

        let textCol = UIStackView(arrangedSubviews: [titleRow, descLbl])
        textCol.axis = .vertical
        textCol.spacing = 4
        textCol.isUserInteractionEnabled = false
        textCol.translatesAutoresizingMaskIntoConstraints = false

        // 右侧缩略布局预览卡
        let preview = makeMiniPreview(tag: mode.previewTag, selected: selected)
        preview.isUserInteractionEnabled = false
        preview.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(radio)
        card.addSubview(textCol)
        card.addSubview(preview)

        NSLayoutConstraint.activate([
            radio.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            radio.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            radio.widthAnchor.constraint(equalToConstant: 21),
            radio.heightAnchor.constraint(equalToConstant: 21),

            preview.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            preview.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            preview.widthAnchor.constraint(equalToConstant: 78),
            preview.heightAnchor.constraint(equalToConstant: 54),

            textCol.topAnchor.constraint(equalTo: card.topAnchor, constant: 15),
            textCol.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -15),
            textCol.leadingAnchor.constraint(equalTo: radio.trailingAnchor, constant: 12),
            textCol.trailingAnchor.constraint(equalTo: preview.leadingAnchor, constant: -10),
        ])

        card.addAction(UIAction { [weak self] _ in
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            self?.dismissAnimated {
                self?.onSelect(mode)
            }
        }, for: .touchUpInside)

        return card
    }

    private func makeMiniPreview(tag: String?, selected: Bool) -> UIView {
        let box = UIView()
        box.layer.cornerRadius = 8
        box.layer.cornerCurve = .continuous
        box.backgroundColor = selected
            ? UIColor.white.withAlphaComponent(0.15)
            : UIColor.label.withAlphaComponent(0.045)
        box.layer.borderWidth = 0.5
        box.layer.borderColor = (selected ? UIColor.white.withAlphaComponent(0.24) : UIColor.label.withAlphaComponent(0.06)).cgColor

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -6),
        ])

        if let tag {
            let lbl = UILabel()
            lbl.text = tag
            lbl.font = .systemFont(ofSize: 8.5, weight: .bold)
            lbl.textColor = selected ? UIColor.white.withAlphaComponent(0.85) : .tertiaryLabel
            stack.addArrangedSubview(lbl)
        }

        let barCount = tag == nil ? 3 : 2
        for _ in 0 ..< barCount {
            let bar = UIView()
            bar.backgroundColor = selected
                ? UIColor.white.withAlphaComponent(0.22)
                : UIColor.label.withAlphaComponent(0.08)
            bar.layer.cornerRadius = 3
            bar.heightAnchor.constraint(equalToConstant: 9).isActive = true
            stack.addArrangedSubview(bar)
        }
        return box
    }
}

// MARK: - 市场热点轮播卡片（额度放开提醒 + 基金公告 + 实时财经新闻，最多 5 张，不含板块）

private enum FundHotspotKind {
    case quotaAlert
    case fundNotice
    case news
}

private struct FundHotspotCardItem {
    let kind: FundHotspotKind
    let badge: String
    let title: String
    let subtitle: String
    let visualCaption: String
    let fund: MarketQuote?
    let news: MarketService.MarketHotNewsItem?
}

private final class FundHoldingsHotspotCarouselView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    var onSelectItem: ((FundHotspotCardItem) -> Void)?

    private var items: [FundHotspotCardItem] = []
    private var currentIndex = 0
    private var autoTimer: Timer?

    private let cardSurface = UIView()
    private let collectionView: UICollectionView
    private let dotsStack = UIStackView()
    private var dotViews: [UIView] = []
    private var dotWidthConstraints: [NSLayoutConstraint] = []

    override init(frame: CGRect) {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.minimumLineSpacing = 0
        layout.minimumInteritemSpacing = 0
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        stopAutoScroll()
    }

    private func setupUI() {
        backgroundColor = .clear

        cardSurface.layer.cornerRadius = 16
        cardSurface.layer.cornerCurve = .continuous
        cardSurface.clipsToBounds = true
        cardSurface.translatesAutoresizingMaskIntoConstraints = false
        cardSurface.zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        addSubview(cardSurface)

        collectionView.backgroundColor = .clear
        collectionView.isPagingEnabled = true
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.clipsToBounds = true
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(FundHotspotSlideCell.self, forCellWithReuseIdentifier: FundHotspotSlideCell.reuseId)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        cardSurface.addSubview(collectionView)

        dotsStack.axis = .horizontal
        dotsStack.alignment = .center
        dotsStack.spacing = 5
        dotsStack.translatesAutoresizingMaskIntoConstraints = false
        cardSurface.addSubview(dotsStack)

        NSLayoutConstraint.activate([
            cardSurface.topAnchor.constraint(equalTo: topAnchor),
            cardSurface.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardSurface.trailingAnchor.constraint(equalTo: trailingAnchor),
            cardSurface.bottomAnchor.constraint(equalTo: bottomAnchor),

            collectionView.topAnchor.constraint(equalTo: cardSurface.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: cardSurface.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: cardSurface.trailingAnchor),
            collectionView.heightAnchor.constraint(equalToConstant: 82),

            dotsStack.topAnchor.constraint(equalTo: collectionView.bottomAnchor, constant: 2),
            dotsStack.centerXAnchor.constraint(equalTo: cardSurface.centerXAnchor),
            dotsStack.heightAnchor.constraint(equalToConstant: 8),
            dotsStack.bottomAnchor.constraint(equalTo: cardSurface.bottomAnchor, constant: -9),
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        collectionView.collectionViewLayout.invalidateLayout()
    }

    func configure(items newItems: [FundHotspotCardItem]) {
        items = Array(newItems.prefix(5))
        isHidden = items.isEmpty
        if currentIndex >= items.count { currentIndex = 0 }
        rebuildDots()
        collectionView.reloadData()
        startAutoScroll()
    }

    func refreshAppearance() {
        cardSurface.zx_refreshGlassSurfaceIfNeeded()
        updateDots(animated: false)
        collectionView.reloadData()
    }

    func startAutoScroll() {
        stopAutoScroll()
        guard items.count > 1 else { return }
        autoTimer = Timer.scheduledTimer(withTimeInterval: 4.2, repeats: true) { [weak self] _ in
            guard let self, self.items.count > 1, self.window != nil, !self.collectionView.isDragging else { return }
            let next = (self.currentIndex + 1) % self.items.count
            self.currentIndex = next
            self.collectionView.scrollToItem(at: IndexPath(item: next, section: 0), at: .centeredHorizontally, animated: true)
            self.updateDots(animated: true)
        }
    }

    func stopAutoScroll() {
        autoTimer?.invalidate()
        autoTimer = nil
    }

    private func rebuildDots() {
        dotsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        dotViews.removeAll()
        dotWidthConstraints.removeAll()
        dotsStack.isHidden = items.count <= 1
        for i in 0 ..< items.count {
            let v = UIView()
            v.layer.cornerRadius = 2.5
            v.translatesAutoresizingMaskIntoConstraints = false
            let wC = v.widthAnchor.constraint(equalToConstant: i == currentIndex ? 15 : 5)
            NSLayoutConstraint.activate([wC, v.heightAnchor.constraint(equalToConstant: 5)])
            dotsStack.addArrangedSubview(v)
            dotViews.append(v)
            dotWidthConstraints.append(wC)
        }
        updateDots(animated: false)
    }

    private func updateDots(animated: Bool) {
        let theme = AppTheme.primaryColor
        let apply = {
            for (i, dot) in self.dotViews.enumerated() {
                let on = (i == self.currentIndex)
                self.dotWidthConstraints[i].constant = on ? 15 : 5
                dot.backgroundColor = on ? theme : UIColor.tertiaryLabel.withAlphaComponent(0.42)
            }
            self.dotsStack.layoutIfNeeded()
        }
        if animated {
            UIView.animate(withDuration: 0.22, animations: apply)
        } else {
            apply()
        }
    }

    // MARK: - UICollectionView

    func collectionView(_: UICollectionView, numberOfItemsInSection _: Int) -> Int {
        items.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: FundHotspotSlideCell.reuseId,
            for: indexPath
        ) as? FundHotspotSlideCell else {
            return UICollectionViewCell()
        }
        cell.configure(with: items[indexPath.item])
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, layout _: UICollectionViewLayout, sizeForItemAt _: IndexPath) -> CGSize {
        CGSize(width: max(1, collectionView.bounds.width), height: 82)
    }

    func collectionView(_: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard items.indices.contains(indexPath.item) else { return }
        onSelectItem?(items[indexPath.item])
    }

    func scrollViewWillBeginDragging(_: UIScrollView) {
        stopAutoScroll()
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        let w = max(1, scrollView.bounds.width)
        let idx = Int(round(scrollView.contentOffset.x / w))
        if idx >= 0, idx < items.count {
            currentIndex = idx
            updateDots(animated: true)
        }
        startAutoScroll()
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate {
            scrollViewDidEndDecelerating(scrollView)
        }
    }
}

private final class FundHotspotSlideCell: UICollectionViewCell {
    static let reuseId = "FundHotspotSlideCell"

    private let badgeContainer = UIView()
    private let badgeIcon = UIImageView()
    private let badgeLabel = UILabel()
    private let titleLabel = UILabel()
    private let subLabel = UILabel()
    private let visualTile = UIView()
    private let visualIcon = UIImageView()
    private let visualLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        badgeContainer.layer.cornerRadius = 10
        badgeContainer.layer.cornerCurve = .continuous

        badgeIcon.contentMode = .scaleAspectFit
        badgeIcon.translatesAutoresizingMaskIntoConstraints = false

        badgeLabel.font = .systemFont(ofSize: 11, weight: .bold)
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false

        let badgeRow = UIStackView(arrangedSubviews: [badgeIcon, badgeLabel])
        badgeRow.axis = .horizontal
        badgeRow.alignment = .center
        badgeRow.spacing = 4
        badgeRow.translatesAutoresizingMaskIntoConstraints = false
        badgeContainer.addSubview(badgeRow)
        NSLayoutConstraint.activate([
            badgeIcon.widthAnchor.constraint(equalToConstant: 12),
            badgeIcon.heightAnchor.constraint(equalToConstant: 12),
            badgeRow.topAnchor.constraint(equalTo: badgeContainer.topAnchor, constant: 3),
            badgeRow.bottomAnchor.constraint(equalTo: badgeContainer.bottomAnchor, constant: -3),
            badgeRow.leadingAnchor.constraint(equalTo: badgeContainer.leadingAnchor, constant: 8),
            badgeRow.trailingAnchor.constraint(equalTo: badgeContainer.trailingAnchor, constant: -8),
        ])

        let badgeWrap = UIStackView(arrangedSubviews: [badgeContainer, UIView()])
        badgeWrap.axis = .horizontal

        titleLabel.font = .systemFont(ofSize: 14, weight: .bold)
        titleLabel.textColor = .label
        titleLabel.lineBreakMode = .byTruncatingTail

        subLabel.font = .systemFont(ofSize: 12)
        subLabel.textColor = .secondaryLabel
        subLabel.lineBreakMode = .byTruncatingTail

        let leftStack = UIStackView(arrangedSubviews: [badgeWrap, titleLabel, subLabel])
        leftStack.axis = .vertical
        leftStack.spacing = 4
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        visualTile.layer.cornerRadius = 13
        visualTile.layer.cornerCurve = .continuous
        visualTile.translatesAutoresizingMaskIntoConstraints = false

        visualIcon.contentMode = .scaleAspectFit
        visualIcon.translatesAutoresizingMaskIntoConstraints = false
        visualTile.addSubview(visualIcon)

        visualLabel.font = .monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        visualLabel.textColor = .tertiaryLabel
        visualLabel.textAlignment = .center
        visualLabel.translatesAutoresizingMaskIntoConstraints = false

        let rightWrap = UIView()
        rightWrap.translatesAutoresizingMaskIntoConstraints = false
        rightWrap.addSubview(visualTile)
        rightWrap.addSubview(visualLabel)

        contentView.addSubview(leftStack)
        contentView.addSubview(rightWrap)

        NSLayoutConstraint.activate([
            rightWrap.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            rightWrap.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            rightWrap.widthAnchor.constraint(equalToConstant: 56),
            rightWrap.heightAnchor.constraint(equalToConstant: 64),

            visualTile.topAnchor.constraint(equalTo: rightWrap.topAnchor, constant: 2),
            visualTile.centerXAnchor.constraint(equalTo: rightWrap.centerXAnchor),
            visualTile.widthAnchor.constraint(equalToConstant: 44),
            visualTile.heightAnchor.constraint(equalToConstant: 44),

            visualIcon.centerXAnchor.constraint(equalTo: visualTile.centerXAnchor),
            visualIcon.centerYAnchor.constraint(equalTo: visualTile.centerYAnchor),
            visualIcon.widthAnchor.constraint(equalToConstant: 21),
            visualIcon.heightAnchor.constraint(equalToConstant: 21),

            visualLabel.bottomAnchor.constraint(equalTo: rightWrap.bottomAnchor),
            visualLabel.leadingAnchor.constraint(equalTo: rightWrap.leadingAnchor),
            visualLabel.trailingAnchor.constraint(equalTo: rightWrap.trailingAnchor),

            leftStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            leftStack.trailingAnchor.constraint(equalTo: rightWrap.leadingAnchor, constant: -10),
            leftStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    func configure(with item: FundHotspotCardItem) {
        let theme = AppTheme.primaryColor
        let accent: UIColor
        let badgeSymbol: String
        let tileSymbol: String

        switch item.kind {
        case .quotaAlert:
            accent = UIColor(red: 0.055, green: 0.608, blue: 0.431, alpha: 1)
            badgeSymbol = "lock.open.fill"
            tileSymbol = "bell.badge.fill"
        case .fundNotice:
            accent = UIColor(red: 0.851, green: 0.467, blue: 0.024, alpha: 1)
            badgeSymbol = "megaphone.fill"
            tileSymbol = "doc.text.fill"
        case .news:
            accent = theme
            badgeSymbol = "flame.fill"
            tileSymbol = "newspaper.fill"
        }

        badgeContainer.backgroundColor = accent.withAlphaComponent(0.13)
        badgeLabel.text = item.badge
        badgeLabel.textColor = accent
        badgeIcon.image = UIImage(
            systemName: badgeSymbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)
        )
        badgeIcon.tintColor = accent

        titleLabel.text = item.title
        subLabel.text = item.subtitle

        visualTile.backgroundColor = accent.withAlphaComponent(0.13)
        visualIcon.image = UIImage(
            systemName: tileSymbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .semibold)
        )
        visualIcon.tintColor = accent
        visualLabel.text = item.visualCaption
    }
}
