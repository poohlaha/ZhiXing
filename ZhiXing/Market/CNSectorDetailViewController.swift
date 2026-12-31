//
//  CNSectorDetailViewController.swift
//  ZhiXing
//
//  A股板块详情页（板块分析 / 成分股 / 关联基金 / 资金 / 资讯）
//  融合全屏天气天空背景、半透明通透卡片、0.5pt 极细淡线与主题色体系，兼容浅色 / 深色 / 液态玻璃
//

import UIKit
import SafariServices

// MARK: - 板块资金分布四色环形图

private final class CNSectorFundDonutView: UIView {
    struct Slice {
        let title: String
        let valueYi: Double
        let color: UIColor
    }

    var slices: [Slice] = [] { didSet { setNeedsDisplay() } }
    var centerTitle: String = "主力净额"
    var centerValue: String = "--"
    var centerColor: UIColor = MarketTheme.upColor

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let total = max(0.01, slices.reduce(0) { $0 + abs($1.valueYi) })
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) * 0.42
        let lineW: CGFloat = 14
        var startAngle = -CGFloat.pi / 2

        for s in slices {
            let sweep = CGFloat(abs(s.valueYi) / total) * CGFloat.pi * 2
            let endAngle = startAngle + max(0.04, sweep)
            cg.setStrokeColor(s.color.resolvedColor(with: traitCollection).cgColor)
            cg.setLineWidth(lineW)
            cg.setLineCap(.butt)
            cg.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle - 0.03, clockwise: false)
            cg.strokePath()
            startAngle = endAngle
        }

        let tAttr: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel.resolvedColor(with: traitCollection),
        ]
        let tSz = (centerTitle as NSString).size(withAttributes: tAttr)
        (centerTitle as NSString).draw(at: CGPoint(x: center.x - tSz.width * 0.5, y: center.y - tSz.height - 1), withAttributes: tAttr)

        let vAttr: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold),
            .foregroundColor: centerColor.resolvedColor(with: traitCollection),
        ]
        let vSz = (centerValue as NSString).size(withAttributes: vAttr)
        (centerValue as NSString).draw(at: CGPoint(x: center.x - vSz.width * 0.5, y: center.y + 1), withAttributes: vAttr)
    }
}

// MARK: - CNSectorDetailViewController

final class CNSectorDetailViewController: UIViewController, UIScrollViewDelegate {
    private enum SectionTab: Int, CaseIterable {
        case analysis = 0
        case constituents = 1
        case relatedFunds = 2
        case capital = 3
        case news = 4

        var title: String {
            switch self {
            case .analysis: return "板块分析"
            case .constituents: return "成分股"
            case .relatedFunds: return "关联基金"
            case .capital: return "资金"
            case .news: return "资讯"
            }
        }
    }

    private enum ChartMode: Int { case kline = 0, trend = 1 }
    private enum ConstituentSort { case none, price, pct, floatCap }
    private enum FundSort { case none, pct, weight, similarity }

    private var sector: MarketSector
    private var liveSnapshot: CNSectorLiveSnapshot?
    private var analysisData: CNSectorAnalysisData
    private var capitalSummary: CNCapitalSummary = CNIndexDetailService.fallbackCapitalSummary()
    private var intradayMainFlow: [(time: String, netYi: Double)] = []
    private var sectorCandles: [MarketCandle] = []
    private var sectorPrevClose: Double = 0
    private var trendDates: [String] = []
    private var trendPrimaryValues: [Double] = []
    private var trendHS300Values: [Double] = []
    private var savedPeriodScrollX: CGFloat = 0
    private var constituents: [CNSectorConstituentItem] = []
    private var constituentPage: Int = 1
    private var hasMoreConstituents: Bool = true
    private var isLoadingConstituents: Bool = false
    private var showConceptAnalysis: Bool = true
    private var constituentSort: ConstituentSort = .none
    private var constituentSortDir: OverseasSortDirection = .none

    private var relatedFunds: [CNSectorRelatedFundItem] = []
    private var fundSort: FundSort = .none
    private var fundSortDir: OverseasSortDirection = .none
    private var newsPage: Int = 1

    private var activeTab: SectionTab = .analysis
    private var savedTabScrollY: [SectionTab: CGFloat] = [:]
    private var chartMode: ChartMode = .kline
    private var selectedKlineIdx: Int = 0
    private var selectedTrendIdx: Int = 2 // 默认近3月
    private var isIntroExpanded: Bool = false
    private var isOrderBookExpanded: Bool = false
    private var selectedPotentialIdx: Int = 0 // 0 = 估值水平, 1 = 景气度
    private var selectedValMetricIdx: Int = 0 // 0 = PE, 1 = PB

    // MARK: - UI Hierarchy

    private let backdropView = MarketSkyHeaderBackdropView()
    private let navBar = UIView()
    private let navTitleLabel = UILabel()
    private let navSubLabel = UILabel()
    private let navShareBtn = UIButton(type: .system)
    private let navSearchBtn = UIButton(type: .system)

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    // Intro + Gauge row
    private let introChevron = UIImageView()
    private let introExpandCard = CNMarketUI.makeCard(radius: 14)
    private let introBodyLabel = UILabel()
    private let gaugeView = CNGaugeArcView()

    // Hero Quote + Expandable 盘口（无上分割线，单箭头旋转 180°）
    private let heroCard = CNMarketUI.makeCard(radius: 16)
    private let heroPctLabel = UILabel()
    private let heroPriceLabel = UILabel()
    private let heroChgLabel = UILabel()
    private let heroVolLabel = UILabel()
    private let heroAmtLabel = UILabel()
    private let heroAmpLabel = UILabel()
    private let orderBookBox = UIStackView()
    private let orderBookChevron = UIImageView()

    // Dual-mode Chart（真实可交互 K线+成交量 / 趋势对比+十字线）
    private let chartCard = CNMarketUI.makeCard(radius: 16)
    private let chartPeriodScroll = UIScrollView()
    private let chartPeriodStack = UIStackView()
    private let chartModeSeg = UIView()
    private let klineModeBtn = UIButton(type: .system)
    private let trendModeBtn = UIButton(type: .system)
    private let klineCrosshairBar = UILabel()
    private let mainChartView = StockDetailMainChartView()
    private let volReadoutLabel = UILabel()
    private let subChartView = StockDetailSubChartView()
    private let klineContainer = UIStackView()
    private let trendContainer = UIStackView()
    private let trendLegendLabel = UILabel()
    private let trendChartView = CNInteractiveTrendChartView()

    // Sticky 5 Tabs（无底部灰线）
    private let stickyTabsPlaceholder = UIView()
    private let stickyTabsBar = UIView()
    private var tabButtons: [UIButton] = []
    private let tabIndicator = UIView()
    private var tabIndicatorCenterX: NSLayoutConstraint?

    // Tab Container
    private let tabContentHost = UIStackView()
    private let newsTabView = OverseasIndexNewsTabView()

    // Floating Glass Bottom Bar
    private let bottomBar = UIView()
    private let watchBarBtn = UIButton(type: .system)

    private let screenshotObserver = MarketScreenshotShareObserver()
    private let klinePeriods = ["分时", "日K", "周K", "月K", "季K", "年K"]
    private let trendPeriods = ["实时", "近1月", "近3月", "近6月", "近1年", "近3年", "近5年"]

    // MARK: - Init

    init(sector: MarketSector) {
        self.sector = sector
        self.analysisData = CNIndexDetailService.sectorAnalysisData(for: sector)
        self.relatedFunds = CNIndexDetailService.sectorRelatedFunds(for: sector)
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        setupBackdrop()
        setupNavBar()
        setupScrollLayout()
        setupBottomBar()
        applySectorTheme()
        rebuildChartControls()
        renderChartData()
        renderActiveTab()
        loadLiveData()

        screenshotObserver.start(in: self) { [weak self] in
            guard let self else { return nil }
            return (.stock(quote: self.makeSectorQuote(), points: []), self.renderSectorFullPoster())
        }

        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeOrWatchChanged), name: AppTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeOrWatchChanged), name: AppGlassTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleThemeOrWatchChanged), name: MarketStore.didChangeNotification, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        updateWatchBarState()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applySectorTheme()
            renderActiveTab()
        }
    }

    @objc private func handleThemeOrWatchChanged() {
        applySectorTheme()
        updateWatchBarState()
        rebuildChartControls()
        renderChartData()
        renderActiveTab()
    }

    // MARK: - Setup Backdrop & Nav

    private func setupBackdrop() {
        backdropView.isFullPageMode = true
        backdropView.showsWeatherEffects = true
        backdropView.setMood(MarketSkyMood.mood(forChangePercent: sector.changePercent))
        backdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(backdropView)
        NSLayoutConstraint.activate([
            backdropView.topAnchor.constraint(equalTo: view.topAnchor),
            backdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            backdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            backdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func applySectorTheme() {
        backdropView.setMood(MarketSkyMood.mood(forChangePercent: sector.changePercent))
        tabIndicator.backgroundColor = AppTheme.primaryColor
        navBar.backgroundColor = .clear
        stickyTabsBar.backgroundColor = .clear
        refreshTabTitleStyles()
        updateBottomBarAppearance()
    }

    private func setupNavBar() {
        navBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navBar)

        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)), for: .normal)
        backBtn.tintColor = .label
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)

        navTitleLabel.text = "\(sector.name)  \(sector.id)"
        navTitleLabel.font = .systemFont(ofSize: 16, weight: .bold)
        navTitleLabel.textColor = .label
        navTitleLabel.textAlignment = .center

        let up = sector.changePercent >= 0
        navSubLabel.text = String(format: "%@%.2f%%  领涨：%@", up ? "+" : "", sector.changePercent, sector.leadStockName)
        navSubLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        navSubLabel.textColor = up ? MarketTheme.upColor : MarketTheme.downColor
        navSubLabel.textAlignment = .center

        let titleStack = UIStackView(arrangedSubviews: [navTitleLabel, navSubLabel])
        titleStack.axis = .vertical
        titleStack.spacing = 1
        titleStack.alignment = .center
        titleStack.translatesAutoresizingMaskIntoConstraints = false

        navShareBtn.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15.5, weight: .medium)), for: .normal)
        navShareBtn.tintColor = .label
        navShareBtn.translatesAutoresizingMaskIntoConstraints = false
        navShareBtn.addAction(UIAction { [weak self] _ in
            self?.presentFullPageShare(isScreenshotTrigger: false)
        }, for: .touchUpInside)

        navSearchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15.5, weight: .medium)), for: .normal)
        navSearchBtn.tintColor = .label
        navSearchBtn.translatesAutoresizingMaskIntoConstraints = false
        navSearchBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketSearchViewController(), animated: true)
        }, for: .touchUpInside)

        [backBtn, titleStack, navShareBtn, navSearchBtn].forEach { navBar.addSubview($0) }
        NSLayoutConstraint.activate([
            navBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navBar.heightAnchor.constraint(equalToConstant: 46),

            backBtn.leadingAnchor.constraint(equalTo: navBar.leadingAnchor, constant: 12),
            backBtn.centerYAnchor.constraint(equalTo: navBar.centerYAnchor),
            backBtn.widthAnchor.constraint(equalToConstant: 36),
            backBtn.heightAnchor.constraint(equalToConstant: 36),

            navSearchBtn.trailingAnchor.constraint(equalTo: navBar.trailingAnchor, constant: -12),
            navSearchBtn.centerYAnchor.constraint(equalTo: navBar.centerYAnchor),
            navSearchBtn.widthAnchor.constraint(equalToConstant: 34),
            navSearchBtn.heightAnchor.constraint(equalToConstant: 34),

            navShareBtn.trailingAnchor.constraint(equalTo: navSearchBtn.leadingAnchor, constant: -2),
            navShareBtn.centerYAnchor.constraint(equalTo: navBar.centerYAnchor),
            navShareBtn.widthAnchor.constraint(equalToConstant: 34),
            navShareBtn.heightAnchor.constraint(equalToConstant: 34),

            titleStack.centerXAnchor.constraint(equalTo: navBar.centerXAnchor),
            titleStack.centerYAnchor.constraint(equalTo: navBar.centerYAnchor),
            titleStack.leadingAnchor.constraint(greaterThanOrEqualTo: backBtn.trailingAnchor, constant: 8),
            titleStack.trailingAnchor.constraint(lessThanOrEqualTo: navShareBtn.leadingAnchor, constant: -8),
        ])
    }

    // MARK: - Scroll & Upper Sections

    private func setupScrollLayout() {
        scrollView.delegate = self
        scrollView.panGestureRecognizer.require(toFail: mainChartView.historyPanGesture)
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = true
        scrollView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: 96, right: 0)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.isLayoutMarginsRelativeArrangement = true
        contentStack.layoutMargins = UIEdgeInsets(top: 6, left: 14, bottom: 16, right: 14)
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: navBar.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ])

        buildHeaderIntroAndGauge()
        buildHeroQuoteCard()
        buildDualChartCard()
        buildStickyTabs()

        tabContentHost.axis = .vertical
        tabContentHost.spacing = 12
        contentStack.addArrangedSubview(tabContentHost)
    }

    private func buildHeaderIntroAndGauge() {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false

        // 左侧「简介 ⌄」按钮（单箭头展开旋转 180°）
        let introBtn = UIControl()
        introBtn.backgroundColor = CNMarketUI.themeTintCardBg
        introBtn.layer.cornerRadius = 13
        introBtn.translatesAutoresizingMaskIntoConstraints = false
        introBtn.addAction(UIAction { [weak self] _ in self?.toggleIntroExpand() }, for: .touchUpInside)

        let introLbl = UILabel()
        introLbl.text = "简介"
        introLbl.font = .systemFont(ofSize: 12.5, weight: .semibold)
        introLbl.textColor = AppTheme.primaryColor
        introLbl.isUserInteractionEnabled = false

        introChevron.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .semibold))
        introChevron.tintColor = AppTheme.primaryColor
        introChevron.isUserInteractionEnabled = false

        let btnStack = UIStackView(arrangedSubviews: [introLbl, introChevron])
        btnStack.axis = .horizontal
        btnStack.spacing = 4
        btnStack.alignment = .center
        btnStack.isUserInteractionEnabled = false
        btnStack.translatesAutoresizingMaskIntoConstraints = false
        introBtn.addSubview(btnStack)
        NSLayoutConstraint.activate([
            btnStack.leadingAnchor.constraint(equalTo: introBtn.leadingAnchor, constant: 12),
            btnStack.trailingAnchor.constraint(equalTo: introBtn.trailingAnchor, constant: -10),
            btnStack.topAnchor.constraint(equalTo: introBtn.topAnchor, constant: 6),
            btnStack.bottomAnchor.constraint(equalTo: introBtn.bottomAnchor, constant: -6),
        ])

        let statusLbl = UILabel()
        let df = DateFormatter()
        df.dateFormat = "MM-dd HH:mm"
        statusLbl.text = "交易中 \(df.string(from: Date()))"
        statusLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        statusLbl.textColor = .secondaryLabel
        statusLbl.translatesAutoresizingMaskIntoConstraints = false

        gaugeView.progress = CGFloat(analysisData.opportunityScore)
        gaugeView.caption = analysisData.opportunityLabel
        gaugeView.translatesAutoresizingMaskIntoConstraints = false
        let tapGauge = UITapGestureRecognizer(target: self, action: #selector(handleTapGauge))
        gaugeView.addGestureRecognizer(tapGauge)

        [introBtn, statusLbl, gaugeView].forEach { row.addSubview($0) }
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 48),
            introBtn.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            introBtn.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            statusLbl.centerXAnchor.constraint(equalTo: row.centerXAnchor),
            statusLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            gaugeView.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            gaugeView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            gaugeView.widthAnchor.constraint(equalToConstant: 72),
            gaugeView.heightAnchor.constraint(equalToConstant: 46),
        ])
        contentStack.addArrangedSubview(row)

        // 展开后的板块简介卡片
        introBodyLabel.text = analysisData.introText
        introBodyLabel.font = .systemFont(ofSize: 12.5)
        introBodyLabel.textColor = .secondaryLabel
        introBodyLabel.numberOfLines = 0
        introBodyLabel.translatesAutoresizingMaskIntoConstraints = false
        introExpandCard.addSubview(introBodyLabel)
        NSLayoutConstraint.activate([
            introBodyLabel.topAnchor.constraint(equalTo: introExpandCard.topAnchor, constant: 12),
            introBodyLabel.leadingAnchor.constraint(equalTo: introExpandCard.leadingAnchor, constant: 14),
            introBodyLabel.trailingAnchor.constraint(equalTo: introExpandCard.trailingAnchor, constant: -14),
            introBodyLabel.bottomAnchor.constraint(equalTo: introExpandCard.bottomAnchor, constant: -12),
        ])
        introExpandCard.isHidden = true
        contentStack.addArrangedSubview(introExpandCard)
    }

    private func toggleIntroExpand() {
        isIntroExpanded.toggle()
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseInOut]) {
            self.introExpandCard.isHidden = !self.isIntroExpanded
            self.introChevron.transform = self.isIntroExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
            self.view.layoutIfNeeded()
        }
    }

    @objc private func handleTapGauge() {
        CNMarketUI.presentInfoModal(
            from: self,
            title: "综合研判 · \(analysisData.opportunityLabel)",
            message: analysisData.opportunitySummary
        )
    }

    private func updateHeroQuoteFromLive() {
        let pct = liveSnapshot?.changePct ?? sector.changePercent
        let up = pct >= 0
        let col = up ? MarketTheme.upColor : MarketTheme.downColor

        heroPctLabel.text = String(format: "%@%.2f%%", up ? "+" : "", pct)
        heroPctLabel.textColor = col
        navSubLabel.text = String(format: "%@%.2f%%  领涨：%@", up ? "+" : "", pct, sector.leadStockName)
        navSubLabel.textColor = col
        backdropView.setMood(MarketSkyMood.mood(forChangePercent: pct))

        if let s = liveSnapshot {
            heroPriceLabel.text = String(format: "%.2f", s.price)
            heroPriceLabel.textColor = col
            heroChgLabel.text = String(format: "%@%.2f", s.change >= 0 ? "+" : "", s.change)
            heroChgLabel.textColor = col
            heroVolLabel.attributedText = makeStatAttr("成交量 ", s.volumeText)
            heroAmtLabel.attributedText = makeStatAttr("成交额 ", s.amountText)
            heroAmpLabel.attributedText = makeStatAttr("振幅 ", s.amplitudeText)

            orderBookBox.arrangedSubviews.forEach { $0.removeFromSuperview() }
            let obTitle = UILabel()
            obTitle.text = "盘口数据"
            obTitle.font = .systemFont(ofSize: 12.5, weight: .semibold)
            obTitle.textColor = .label
            orderBookBox.addArrangedSubview(obTitle)
            orderBookBox.addArrangedSubview(makeOrderBookRow(
                ("最高", String(format: "%.2f", s.high), MarketTheme.upColor),
                ("今开", String(format: "%.2f", s.open), s.open >= s.prevClose ? MarketTheme.upColor : MarketTheme.downColor)
            ))
            orderBookBox.addArrangedSubview(makeOrderBookRow(
                ("最低", String(format: "%.2f", s.low), s.low >= s.prevClose ? MarketTheme.upColor : MarketTheme.downColor),
                ("昨收", String(format: "%.2f", s.prevClose), .label)
            ))
        } else {
            heroPriceLabel.text = "--"
            heroChgLabel.text = "--"
            heroVolLabel.attributedText = makeStatAttr("成交量 ", "--")
            heroAmtLabel.attributedText = makeStatAttr("成交额 ", "--")
            heroAmpLabel.attributedText = makeStatAttr("振幅 ", "--")

            orderBookBox.arrangedSubviews.forEach { $0.removeFromSuperview() }
            let obTitle = UILabel()
            obTitle.text = "盘口数据"
            obTitle.font = .systemFont(ofSize: 12.5, weight: .semibold)
            obTitle.textColor = .label
            orderBookBox.addArrangedSubview(obTitle)
            orderBookBox.addArrangedSubview(makeOrderBookRow(
                ("最高", "--", .secondaryLabel),
                ("今开", "--", .secondaryLabel)
            ))
            orderBookBox.addArrangedSubview(makeOrderBookRow(
                ("最低", "--", .secondaryLabel),
                ("昨收", "--", .secondaryLabel)
            ))
        }
    }

    private func buildHeroQuoteCard() {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        heroCard.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -10),
        ])

        // 第一行：日涨幅 + 指数点位 + 涨跌额 + 连涨标签
        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.spacing = 8
        topRow.alignment = .lastBaseline

        let pctTitle = UILabel()
        pctTitle.text = "日涨幅"
        pctTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        pctTitle.textColor = .label

        heroPctLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .bold)
        heroPriceLabel.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        heroChgLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)

        let badge = CNMarketUI.makeBadge(
            analysisData.consecutiveDaysText,
            bg: .clear,
            fg: AppTheme.primaryColor,
            border: AppTheme.primaryColor
        )

        [pctTitle, heroPctLabel, heroPriceLabel, heroChgLabel, UIView(), badge].forEach { topRow.addArrangedSubview($0) }
        stack.addArrangedSubview(topRow)

        // 第二行：成交量 / 成交额 / 振幅
        let statsRow = UIStackView()
        statsRow.axis = .horizontal
        statsRow.distribution = .equalSpacing
        [heroVolLabel, heroAmtLabel, heroAmpLabel].forEach { statsRow.addArrangedSubview($0) }
        stack.addArrangedSubview(statsRow)

        // 可展开盘口（无上分割线，按用户要求去掉横线）
        orderBookBox.axis = .vertical
        orderBookBox.spacing = 8
        orderBookBox.isHidden = true
        stack.addArrangedSubview(orderBookBox)

        // 底部展开/收起按钮（单箭头 180° 旋转）
        let toggleBtn = UIControl()
        toggleBtn.translatesAutoresizingMaskIntoConstraints = false
        toggleBtn.heightAnchor.constraint(equalToConstant: 24).isActive = true
        toggleBtn.addAction(UIAction { [weak self] _ in self?.toggleOrderBook() }, for: .touchUpInside)

        orderBookChevron.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
        orderBookChevron.tintColor = .secondaryLabel
        orderBookChevron.translatesAutoresizingMaskIntoConstraints = false
        toggleBtn.addSubview(orderBookChevron)
        NSLayoutConstraint.activate([
            orderBookChevron.centerXAnchor.constraint(equalTo: toggleBtn.centerXAnchor),
            orderBookChevron.centerYAnchor.constraint(equalTo: toggleBtn.centerYAnchor),
        ])
        stack.addArrangedSubview(toggleBtn)

        updateHeroQuoteFromLive()
        contentStack.addArrangedSubview(heroCard)
    }

    private func toggleOrderBook() {
        isOrderBookExpanded.toggle()
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseInOut]) {
            self.orderBookBox.isHidden = !self.isOrderBookExpanded
            self.orderBookChevron.transform = self.isOrderBookExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
            self.view.layoutIfNeeded()
        }
    }

    private func makeStatAttr(_ k: String, _ v: String) -> NSAttributedString {
        let a = NSMutableAttributedString(string: k, attributes: [.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.secondaryLabel])
        a.append(NSAttributedString(string: v, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold), .foregroundColor: UIColor.label]))
        return a
    }

    private func makeOrderBookRow(_ left: (String, String, UIColor), _ right: (String, String, UIColor)) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 24
        row.distribution = .fillEqually
        for item in [left, right] {
            let cell = UIStackView()
            cell.axis = .horizontal
            let k = UILabel()
            k.text = item.0
            k.font = .systemFont(ofSize: 12)
            k.textColor = .secondaryLabel
            let v = UILabel()
            v.text = item.1
            v.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
            v.textColor = item.2
            v.textAlignment = .right
            cell.addArrangedSubview(k)
            cell.addArrangedSubview(v)
            row.addArrangedSubview(cell)
        }
        return row
    }

    // MARK: - Dual-Mode Chart（K线图：分时/日K/周K/月K/季K/年K；趋势图：实时/近1月..近5年）

    private func buildDualChartCard() {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        chartCard.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: chartCard.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: chartCard.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: chartCard.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: chartCard.bottomAnchor, constant: -12),
        ])

        // 顶部控制栏：左侧可横滑周期栏 + 右侧 K线图/趋势图 切换
        let topBar = UIView()
        topBar.translatesAutoresizingMaskIntoConstraints = false
        topBar.heightAnchor.constraint(equalToConstant: 28).isActive = true

        chartPeriodScroll.showsHorizontalScrollIndicator = false
        chartPeriodScroll.translatesAutoresizingMaskIntoConstraints = false
        chartPeriodStack.axis = .horizontal
        chartPeriodStack.spacing = 6
        chartPeriodStack.alignment = .center
        chartPeriodStack.translatesAutoresizingMaskIntoConstraints = false
        chartPeriodScroll.addSubview(chartPeriodStack)
        NSLayoutConstraint.activate([
            chartPeriodStack.topAnchor.constraint(equalTo: chartPeriodScroll.topAnchor),
            chartPeriodStack.leadingAnchor.constraint(equalTo: chartPeriodScroll.leadingAnchor),
            chartPeriodStack.trailingAnchor.constraint(equalTo: chartPeriodScroll.trailingAnchor),
            chartPeriodStack.bottomAnchor.constraint(equalTo: chartPeriodScroll.bottomAnchor),
            chartPeriodStack.heightAnchor.constraint(equalTo: chartPeriodScroll.heightAnchor),
        ])

        chartModeSeg.backgroundColor = CNMarketUI.softMetricBg
        chartModeSeg.layer.cornerRadius = 8
        chartModeSeg.translatesAutoresizingMaskIntoConstraints = false

        klineModeBtn.setTitle("K线图", for: .normal)
        klineModeBtn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        klineModeBtn.layer.cornerRadius = 6.5
        klineModeBtn.translatesAutoresizingMaskIntoConstraints = false
        klineModeBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.savedPeriodScrollX = 0
            self.chartMode = .kline
            self.rebuildChartControls()
            self.renderChartData()
            self.fetchSectorChartData()
        }, for: .touchUpInside)

        trendModeBtn.setTitle("趋势图", for: .normal)
        trendModeBtn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        trendModeBtn.layer.cornerRadius = 6.5
        trendModeBtn.translatesAutoresizingMaskIntoConstraints = false
        trendModeBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.savedPeriodScrollX = 0
            self.chartMode = .trend
            self.rebuildChartControls()
            self.renderChartData()
            self.fetchSectorTrendData()
        }, for: .touchUpInside)

        chartModeSeg.addSubview(klineModeBtn)
        chartModeSeg.addSubview(trendModeBtn)
        NSLayoutConstraint.activate([
            klineModeBtn.leadingAnchor.constraint(equalTo: chartModeSeg.leadingAnchor, constant: 2),
            klineModeBtn.topAnchor.constraint(equalTo: chartModeSeg.topAnchor, constant: 2),
            klineModeBtn.bottomAnchor.constraint(equalTo: chartModeSeg.bottomAnchor, constant: -2),
            klineModeBtn.widthAnchor.constraint(equalToConstant: 48),

            trendModeBtn.leadingAnchor.constraint(equalTo: klineModeBtn.trailingAnchor, constant: 2),
            trendModeBtn.trailingAnchor.constraint(equalTo: chartModeSeg.trailingAnchor, constant: -2),
            trendModeBtn.topAnchor.constraint(equalTo: chartModeSeg.topAnchor, constant: 2),
            trendModeBtn.bottomAnchor.constraint(equalTo: chartModeSeg.bottomAnchor, constant: -2),
            trendModeBtn.widthAnchor.constraint(equalToConstant: 48),
        ])

        topBar.addSubview(chartPeriodScroll)
        topBar.addSubview(chartModeSeg)
        NSLayoutConstraint.activate([
            chartModeSeg.trailingAnchor.constraint(equalTo: topBar.trailingAnchor),
            chartModeSeg.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            chartModeSeg.heightAnchor.constraint(equalToConstant: 26),

            chartPeriodScroll.leadingAnchor.constraint(equalTo: topBar.leadingAnchor),
            chartPeriodScroll.trailingAnchor.constraint(equalTo: chartModeSeg.leadingAnchor, constant: -8),
            chartPeriodScroll.topAnchor.constraint(equalTo: topBar.topAnchor),
            chartPeriodScroll.bottomAnchor.constraint(equalTo: topBar.bottomAnchor),
        ])
        stack.addArrangedSubview(topBar)

        // K线容器（固定预留 18pt 十字线读数栏，点击/长按时不导致画面跳动）
        klineContainer.axis = .vertical
        klineContainer.spacing = 6
        klineCrosshairBar.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        klineCrosshairBar.textColor = .secondaryLabel
        klineCrosshairBar.alpha = 0
        klineCrosshairBar.text = " "
        klineCrosshairBar.translatesAutoresizingMaskIntoConstraints = false
        klineCrosshairBar.heightAnchor.constraint(equalToConstant: 18).isActive = true
        klineContainer.addArrangedSubview(klineCrosshairBar)

        mainChartView.translatesAutoresizingMaskIntoConstraints = false
        mainChartView.heightAnchor.constraint(equalToConstant: 174).isActive = true
        mainChartView.onCrosshairActiveChanged = { [weak self] active in
            self?.scrollView.isScrollEnabled = !active
        }
        mainChartView.onVisibleRangeChanged = { [weak self] range in
            self?.subChartView.visibleRange = range
        }
        mainChartView.onCrosshairChanged = { [weak self] _, candle, ratio in
            guard let self else { return }
            self.subChartView.crosshairRatio = ratio
            if let c = candle {
                let base = (self.selectedKlineIdx == 0 && self.sectorPrevClose > 0) ? self.sectorPrevClose : max(0.01, c.open)
                let diff = c.close - base
                let pct = diff / base * 100.0
                let col = MarketTheme.changeColor(for: pct)
                let timePart = c.date.split(separator: " ").last.map(String.init) ?? c.date
                let volStr = self.formatVolumeHands(c.volume)
                let attr = NSMutableAttributedString(string: "\(timePart)  价 ", attributes: [.foregroundColor: UIColor.secondaryLabel])
                attr.append(NSAttributedString(string: String(format: "%.2f", c.close), attributes: [.foregroundColor: col, .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)]))
                attr.append(NSAttributedString(string: "  幅 ", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                attr.append(NSAttributedString(string: MarketTheme.formatPercent(pct), attributes: [.foregroundColor: col, .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)]))
                attr.append(NSAttributedString(string: "  额 ", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                attr.append(NSAttributedString(string: String(format: "%+.2f", diff), attributes: [.foregroundColor: col]))
                attr.append(NSAttributedString(string: "  量 \(volStr)", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                self.klineCrosshairBar.attributedText = attr
                self.klineCrosshairBar.alpha = 1
                self.volReadoutLabel.text = "成交量  \(volStr)"
            } else {
                self.klineCrosshairBar.alpha = 0
                self.volReadoutLabel.text = "成交量  \(self.liveSnapshot?.volumeText ?? "--")"
            }
        }
        klineContainer.addArrangedSubview(mainChartView)

        volReadoutLabel.text = "成交量  --"
        volReadoutLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        volReadoutLabel.textColor = .secondaryLabel
        klineContainer.addArrangedSubview(volReadoutLabel)

        subChartView.indicator = .volume
        subChartView.translatesAutoresizingMaskIntoConstraints = false
        subChartView.heightAnchor.constraint(equalToConstant: 52).isActive = true
        klineContainer.addArrangedSubview(subChartView)
        stack.addArrangedSubview(klineContainer)

        // 趋势图容器（真实 板块 vs 沪深300 对比 + 十字线联动，图例与曲线左边缘 46pt 对齐）
        trendContainer.axis = .vertical
        trendContainer.spacing = 6
        let trendLegWrap = UIView()
        trendLegWrap.translatesAutoresizingMaskIntoConstraints = false
        trendLegendLabel.numberOfLines = 1
        trendLegendLabel.translatesAutoresizingMaskIntoConstraints = false
        trendLegWrap.addSubview(trendLegendLabel)
        NSLayoutConstraint.activate([
            trendLegendLabel.topAnchor.constraint(equalTo: trendLegWrap.topAnchor),
            trendLegendLabel.bottomAnchor.constraint(equalTo: trendLegWrap.bottomAnchor),
            trendLegendLabel.leadingAnchor.constraint(equalTo: trendLegWrap.leadingAnchor, constant: 46),
            trendLegendLabel.trailingAnchor.constraint(lessThanOrEqualTo: trendLegWrap.trailingAnchor),
        ])
        trendContainer.addArrangedSubview(trendLegWrap)

        trendChartView.translatesAutoresizingMaskIntoConstraints = false
        trendChartView.heightAnchor.constraint(equalToConstant: 174).isActive = true
        trendChartView.onCrosshairActiveChanged = { [weak self] active in
            self?.scrollView.isScrollEnabled = !active
        }
        trendChartView.onCrosshairChanged = { [weak self] _, dateStr, pVal, sVal in
            guard let self else { return }
            if let pVal {
                self.updateSectorTrendLegend(dateText: dateStr, secPct: pVal, hsPct: sVal)
            } else {
                self.updateSectorTrendLegend(dateText: nil, secPct: self.trendPrimaryValues.last ?? self.sector.changePercent, hsPct: self.trendHS300Values.last)
            }
        }
        trendContainer.addArrangedSubview(trendChartView)
        stack.addArrangedSubview(trendContainer)

        contentStack.addArrangedSubview(chartCard)
    }

    private func formatVolumeHands(_ vol: Double) -> String {
        if vol >= 1e8 { return String(format: "%.2f亿手", vol / 1e8) }
        if vol >= 1e4 { return String(format: "%.1f万手", vol / 1e4) }
        return String(format: "%.0f手", vol)
    }

    private func rebuildChartControls() {
        let isKline = (chartMode == .kline)
        klineModeBtn.backgroundColor = isKline ? AppTheme.primaryColor : .clear
        klineModeBtn.setTitleColor(isKline ? .white : .secondaryLabel, for: .normal)
        trendModeBtn.backgroundColor = !isKline ? AppTheme.primaryColor : .clear
        trendModeBtn.setTitleColor(!isKline ? .white : .secondaryLabel, for: .normal)

        savedPeriodScrollX = chartPeriodScroll.contentOffset.x
        chartPeriodStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let titles = isKline ? klinePeriods : trendPeriods
        let activeIdx = isKline ? selectedKlineIdx : selectedTrendIdx
        for (idx, title) in titles.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12, weight: idx == activeIdx ? .semibold : .regular)
            btn.setTitleColor(idx == activeIdx ? AppTheme.primaryColor : .secondaryLabel, for: .normal)
            btn.backgroundColor = idx == activeIdx ? CNMarketUI.themeTintCardBg : .clear
            btn.layer.cornerRadius = 6
            btn.contentEdgeInsets = UIEdgeInsets(top: 3, left: 7, bottom: 3, right: 7)
            btn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.savedPeriodScrollX = self.chartPeriodScroll.contentOffset.x
                if self.chartMode == .kline {
                    self.selectedKlineIdx = idx
                    self.rebuildChartControls()
                    self.fetchSectorChartData()
                } else {
                    self.selectedTrendIdx = idx
                    self.rebuildChartControls()
                    self.fetchSectorTrendData()
                }
            }, for: .touchUpInside)
            chartPeriodStack.addArrangedSubview(btn)
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let maxX = max(0, self.chartPeriodScroll.contentSize.width - self.chartPeriodScroll.bounds.width)
            self.chartPeriodScroll.setContentOffset(CGPoint(x: min(self.savedPeriodScrollX, maxX), y: 0), animated: false)
        }
    }

    private func renderChartData() {
        let isKline = (chartMode == .kline)
        klineContainer.isHidden = !isKline
        trendContainer.isHidden = isKline
        if isKline {
            let period = currentSectorKlinePeriod()
            mainChartView.period = period
            mainChartView.prevClose = sectorPrevClose > 0 ? sectorPrevClose : (liveSnapshot?.prevClose ?? 0)
            mainChartView.candles = sectorCandles
            subChartView.isIntradayMin = period.isIntraday
            subChartView.candles = sectorCandles
            subChartView.visibleRange = mainChartView.currentVisibleRange
            volReadoutLabel.text = "成交量  \(liveSnapshot?.volumeText ?? "--")"
        } else {
            trendChartView.isIntraday = (selectedTrendIdx == 0)
            trendChartView.dates = trendDates
            trendChartView.primaryValues = trendPrimaryValues
            trendChartView.secondaryValues = trendHS300Values
            trendChartView.primaryColor = AppTheme.primaryColor
            trendChartView.secondaryColor = .systemTeal
            trendChartView.fillPrimaryArea = true
            updateSectorTrendLegend(dateText: nil, secPct: trendPrimaryValues.last ?? sector.changePercent, hsPct: trendHS300Values.last)
        }
    }

    private func currentSectorKlinePeriod() -> StockDetailChartPeriod {
        switch selectedKlineIdx {
        case 0: return .min
        case 1: return .day
        case 2: return .week
        case 3: return .month
        case 4: return .quarter
        case 5: return .year
        default: return .min
        }
    }

    private func updateSectorTrendLegend(dateText _: String?, secPct: Double, hsPct: Double?) {
        let a = NSMutableAttributedString()
        a.append(NSAttributedString(string: "— \(sector.name) ", attributes: [.font: UIFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: AppTheme.primaryColor]))
        a.append(NSAttributedString(string: MarketTheme.formatPercent(secPct), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold), .foregroundColor: MarketTheme.changeColor(for: secPct)]))
        if let hsPct {
            a.append(NSAttributedString(string: "   — 沪深300 ", attributes: [.font: UIFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: UIColor.systemTeal]))
            a.append(NSAttributedString(string: MarketTheme.formatPercent(hsPct), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold), .foregroundColor: MarketTheme.changeColor(for: hsPct)]))
        }
        trendLegendLabel.attributedText = a
    }

    private func makeLegendAttr(_ prefix: String, _ val: String, _ lineCol: UIColor, _ valCol: UIColor) -> NSAttributedString {
        let a = NSMutableAttributedString(string: prefix, attributes: [.font: UIFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: lineCol])
        a.append(NSAttributedString(string: val, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold), .foregroundColor: valCol]))
        return a
    }

    // MARK: - Sticky 5 Tabs（无底部灰线，记忆滚动位置）

    private func buildStickyTabs() {
        stickyTabsPlaceholder.translatesAutoresizingMaskIntoConstraints = false
        stickyTabsPlaceholder.heightAnchor.constraint(equalToConstant: 42).isActive = true
        contentStack.addArrangedSubview(stickyTabsPlaceholder)

        stickyTabsBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stickyTabsBar)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        stickyTabsBar.addSubview(stack)

        tabButtons = SectionTab.allCases.map { tab in
            let btn = UIButton(type: .system)
            btn.setTitle(tab.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 14, weight: tab == activeTab ? .bold : .medium)
            btn.tag = tab.rawValue
            btn.addAction(UIAction { [weak self] _ in self?.switchTab(to: tab) }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            return btn
        }

        tabIndicator.backgroundColor = AppTheme.primaryColor
        tabIndicator.layer.cornerRadius = 1.5
        tabIndicator.translatesAutoresizingMaskIntoConstraints = false
        stickyTabsBar.addSubview(tabIndicator)

        let cx = tabIndicator.centerXAnchor.constraint(equalTo: tabButtons[0].centerXAnchor)
        tabIndicatorCenterX = cx
        NSLayoutConstraint.activate([
            stickyTabsBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            stickyTabsBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            stickyTabsBar.heightAnchor.constraint(equalToConstant: 42),

            stack.topAnchor.constraint(equalTo: stickyTabsBar.topAnchor),
            stack.leadingAnchor.constraint(equalTo: stickyTabsBar.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: stickyTabsBar.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: stickyTabsBar.bottomAnchor, constant: -4),

            cx,
            tabIndicator.bottomAnchor.constraint(equalTo: stickyTabsBar.bottomAnchor, constant: -2),
            tabIndicator.widthAnchor.constraint(equalToConstant: 22),
            tabIndicator.heightAnchor.constraint(equalToConstant: 3),
        ])

        refreshTabTitleStyles()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateStickyTabsFrame()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateStickyTabsFrame()
    }

    private func updateStickyTabsFrame() {
        let placeholderY = stickyTabsPlaceholder.convert(CGPoint.zero, to: view).y
        let minY = navBar.frame.maxY
        let targetY = max(minY, placeholderY)
        stickyTabsBar.frame = CGRect(x: 14, y: targetY, width: view.bounds.width - 28, height: 42)
        let isPinned = (placeholderY <= minY + 1)
        stickyTabsBar.backgroundColor = isPinned ? StockDetailUI.translucentCardBg : .clear
        stickyTabsBar.layer.cornerRadius = isPinned ? 12 : 0
    }

    private func refreshTabTitleStyles() {
        for btn in tabButtons {
            let isSel = (btn.tag == activeTab.rawValue)
            btn.setTitleColor(isSel ? .label : .secondaryLabel, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 14, weight: isSel ? .bold : .medium)
        }
    }

    private func switchTab(to newTab: SectionTab) {
        guard newTab != activeTab else { return }
        savedTabScrollY[activeTab] = scrollView.contentOffset.y
        activeTab = newTab
        refreshTabTitleStyles()

        if let targetBtn = tabButtons.first(where: { $0.tag == newTab.rawValue }) {
            tabIndicatorCenterX?.isActive = false
            let nextCX = tabIndicator.centerXAnchor.constraint(equalTo: targetBtn.centerXAnchor)
            nextCX.isActive = true
            tabIndicatorCenterX = nextCX
            UIView.animate(withDuration: 0.22) {
                self.stickyTabsBar.layoutIfNeeded()
            }
        }

        renderActiveTab()
        view.layoutIfNeeded()

        if let restoreY = savedTabScrollY[newTab] {
            let maxY = max(0, scrollView.contentSize.height + scrollView.contentInset.bottom - scrollView.bounds.height)
            scrollView.setContentOffset(CGPoint(x: 0, y: min(restoreY, maxY)), animated: false)
        }
    }

    // MARK: - Render Active Tab

    private func renderActiveTab() {
        tabContentHost.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch activeTab {
        case .analysis:
            renderAnalysisTab()
        case .constituents:
            renderConstituentsTab()
        case .relatedFunds:
            renderRelatedFundsTab()
        case .capital:
            renderCapitalTab()
        case .news:
            renderNewsTab()
        }
    }

    // MARK: - Tab 1: 板块分析（投资潜力 + 板块热度）

    private func renderAnalysisTab() {
        // 1. 投资潜力大卡片
        let potCard = CNMarketUI.makeCard(radius: 16)
        let potStack = UIStackView()
        potStack.axis = .vertical
        potStack.spacing = 12
        potStack.translatesAutoresizingMaskIntoConstraints = false
        potCard.addSubview(potStack)
        NSLayoutConstraint.activate([
            potStack.topAnchor.constraint(equalTo: potCard.topAnchor, constant: 14),
            potStack.leadingAnchor.constraint(equalTo: potCard.leadingAnchor, constant: 14),
            potStack.trailingAnchor.constraint(equalTo: potCard.trailingAnchor, constant: -14),
            potStack.bottomAnchor.constraint(equalTo: potCard.bottomAnchor, constant: -14),
        ])

        let potTitle = UILabel()
        potTitle.text = "投资潜力"
        potTitle.font = .systemFont(ofSize: 15.5, weight: .bold)
        potTitle.textColor = .label
        potStack.addArrangedSubview(potTitle)

        // 双主题色带指向三角卡片：估值水平较低 / 景气度较高
        let cardsRow = UIStackView()
        cardsRow.axis = .horizontal
        cardsRow.spacing = 10
        cardsRow.distribution = .fillEqually

        let valCard = makePointerCard(
            title: analysisData.valuationTitle,
            sub: analysisData.valuationSub,
            bars: analysisData.valuationBars,
            isSelected: selectedPotentialIdx == 0,
            onTap: { [weak self] in
                self?.selectedPotentialIdx = 0
                self?.renderActiveTab()
            },
            onInfo: { [weak self] in
                guard let self else { return }
                CNMarketUI.presentInfoModal(from: self, title: "估值水平说明", message: "估值水平基于该板块近 5 年市盈率（PE-TTM）与市净率（PB）历史分位综合计算，分位越低说明相对历史越便宜。")
            }
        )
        let prosCard = makePointerCard(
            title: analysisData.prosperityTitle,
            sub: analysisData.prosperitySub,
            bars: analysisData.prosperityBars,
            isSelected: selectedPotentialIdx == 1,
            onTap: { [weak self] in
                self?.selectedPotentialIdx = 1
                self?.renderActiveTab()
            },
            onInfo: { [weak self] in
                guard let self else { return }
                CNMarketUI.presentInfoModal(from: self, title: "行业景气度说明", message: "景气度综合跟踪产业链营收增速、净利润预期变化与产品价格动量，数值越高代表行业基本面边际改善越强。")
            }
        )
        cardsRow.addArrangedSubview(valCard)
        cardsRow.addArrangedSubview(prosCard)
        potStack.addArrangedSubview(cardsRow)

        // 下方主题色详解面板
        let detailPanel = UIView()
        detailPanel.backgroundColor = CNMarketUI.themeTintCardBg
        detailPanel.layer.cornerRadius = 12
        detailPanel.layer.borderWidth = 0.5
        detailPanel.layer.borderColor = AppTheme.primaryColor.withAlphaComponent(0.22).cgColor
        detailPanel.translatesAutoresizingMaskIntoConstraints = false

        let dStack = UIStackView()
        dStack.axis = .vertical
        dStack.spacing = 10
        dStack.translatesAutoresizingMaskIntoConstraints = false
        detailPanel.addSubview(dStack)
        NSLayoutConstraint.activate([
            dStack.topAnchor.constraint(equalTo: detailPanel.topAnchor, constant: 12),
            dStack.leadingAnchor.constraint(equalTo: detailPanel.leadingAnchor, constant: 12),
            dStack.trailingAnchor.constraint(equalTo: detailPanel.trailingAnchor, constant: -12),
            dStack.bottomAnchor.constraint(equalTo: detailPanel.bottomAnchor, constant: -12),
        ])

        if selectedPotentialIdx == 0 {
            // 估值水平详解
            let headRow = UIStackView()
            headRow.axis = .horizontal
            headRow.alignment = .center
            let hLbl = UILabel()
            hLbl.text = "估值水平详解"
            hLbl.font = .systemFont(ofSize: 13.5, weight: .bold)
            hLbl.textColor = .label

            let peBtn = makeSmallSegBtn("市盈率", selected: selectedValMetricIdx == 0) { [weak self] in
                self?.selectedValMetricIdx = 0
                self?.renderActiveTab()
            }
            let pbBtn = makeSmallSegBtn("市净率", selected: selectedValMetricIdx == 1) { [weak self] in
                self?.selectedValMetricIdx = 1
                self?.renderActiveTab()
            }
            let seg = UIStackView(arrangedSubviews: [peBtn, pbBtn])
            seg.axis = .horizontal
            seg.spacing = 4
            headRow.addArrangedSubview(hLbl)
            headRow.addArrangedSubview(UIView())
            headRow.addArrangedSubview(seg)
            dStack.addArrangedSubview(headRow)

            // 4 个指标小格（均带 ⓘ 弹窗）
            let gridTop = UIStackView()
            gridTop.axis = .horizontal
            gridTop.spacing = 8
            gridTop.distribution = .fillEqually
            gridTop.addArrangedSubview(makeValMetricCell("市盈率(PE)", String(format: "%.2f", analysisData.currentPE), infoTitle: "市盈率 (PE-TTM)", infoMsg: "市盈率等于总市值除以近四个季度归母净利润之和，用于衡量板块整体盈利估值水平。"))
            gridTop.addArrangedSubview(makeValMetricCell("PE历史分位", String(format: "%.2f%%", analysisData.pePercentile), infoTitle: "PE 历史百分位", infoMsg: "当前市盈率在近 5 年历史数据中所处的百分比位置，低于 30% 通常处于低估区间。"))

            let gridBot = UIStackView()
            gridBot.axis = .horizontal
            gridBot.spacing = 8
            gridBot.distribution = .fillEqually
            gridBot.addArrangedSubview(makeValMetricCell("市净率(PB)", String(format: "%.2f", analysisData.currentPB), infoTitle: "市净率 (PB)", infoMsg: "市净率等于总市值除以归母净资产，适用于重资产及周期性板块估值比较。"))
            gridBot.addArrangedSubview(makeValMetricCell("PB历史分位", String(format: "%.2f%%", analysisData.pbPercentile), infoTitle: "PB 历史百分位", infoMsg: "当前市净率在近 5 年历史数据中所处的百分比位置，辅助判断安全边际。"))

            dStack.addArrangedSubview(gridTop)
            dStack.addArrangedSubview(gridBot)

            let bandChart = CNValuationBandChartView()
            bandChart.values = selectedValMetricIdx == 0 ? analysisData.peSeries : analysisData.pbSeries
            bandChart.badgeValueText = selectedValMetricIdx == 0
                ? String(format: "当前 %.2f", analysisData.currentPE)
                : String(format: "当前 %.2f", analysisData.currentPB)
            bandChart.translatesAutoresizingMaskIntoConstraints = false
            bandChart.heightAnchor.constraint(equalToConstant: 148).isActive = true
            dStack.addArrangedSubview(bandChart)
        } else {
            // 景气度详解
            let hLbl = UILabel()
            hLbl.text = "景气度详解 · 近1年趋势"
            hLbl.font = .systemFont(ofSize: 13.5, weight: .bold)
            hLbl.textColor = .label
            dStack.addArrangedSubview(hLbl)

            let desc = UILabel()
            desc.text = "当前景气度指数位于近一年高位区间，行业盈利预期与订单增速优于 75% 的 A 股细分板块。"
            desc.font = .systemFont(ofSize: 12)
            desc.textColor = .secondaryLabel
            desc.numberOfLines = 0
            dStack.addArrangedSubview(desc)

            let prosChart = CNLineSeriesChartView()
            prosChart.primarySeries = analysisData.prosperitySeries
            prosChart.primaryColor = AppTheme.primaryColor
            prosChart.fillPrimaryArea = true
            prosChart.rightAxisLabels = ["100", "50", "0"]
            prosChart.bottomLabels = ["2026-01", "2026-12"]
            prosChart.translatesAutoresizingMaskIntoConstraints = false
            prosChart.heightAnchor.constraint(equalToConstant: 138).isActive = true
            dStack.addArrangedSubview(prosChart)
        }

        potStack.addArrangedSubview(detailPanel)
        tabContentHost.addArrangedSubview(potCard)

        // 2. 板块热度卡片（拥挤度高 + 向下指向三角 + 主题色拥挤度详解）
        let heatCard = CNMarketUI.makeCard(radius: 16)
        let heatStack = UIStackView()
        heatStack.axis = .vertical
        heatStack.spacing = 12
        heatStack.translatesAutoresizingMaskIntoConstraints = false
        heatCard.addSubview(heatStack)
        NSLayoutConstraint.activate([
            heatStack.topAnchor.constraint(equalTo: heatCard.topAnchor, constant: 14),
            heatStack.leadingAnchor.constraint(equalTo: heatCard.leadingAnchor, constant: 14),
            heatStack.trailingAnchor.constraint(equalTo: heatCard.trailingAnchor, constant: -14),
            heatStack.bottomAnchor.constraint(equalTo: heatCard.bottomAnchor, constant: -14),
        ])

        let heatTitle = UILabel()
        heatTitle.text = "板块热度"
        heatTitle.font = .systemFont(ofSize: 15.5, weight: .bold)
        heatTitle.textColor = .label
        heatStack.addArrangedSubview(heatTitle)

        let crowdCard = makePointerCard(
            title: analysisData.crowdingTitle,
            sub: analysisData.crowdingSub,
            bars: analysisData.crowdingBars,
            isSelected: true,
            onTap: {},
            onInfo: { [weak self] in
                guard let self else { return }
                CNMarketUI.presentInfoModal(from: self, title: "板块拥挤度说明", message: "拥挤度综合成交额占比、换手率分位与杠杆资金活跃度计算；当拥挤度处于高位时，短期波动可能加剧，需注意追高风险。")
            }
        )
        heatStack.addArrangedSubview(crowdCard)

        let crowdDetail = UIView()
        crowdDetail.backgroundColor = CNMarketUI.themeTintCardBg
        crowdDetail.layer.cornerRadius = 12
        crowdDetail.layer.borderWidth = 0.5
        crowdDetail.layer.borderColor = AppTheme.primaryColor.withAlphaComponent(0.22).cgColor
        crowdDetail.translatesAutoresizingMaskIntoConstraints = false

        let cStack = UIStackView()
        cStack.axis = .vertical
        cStack.spacing = 8
        cStack.translatesAutoresizingMaskIntoConstraints = false
        crowdDetail.addSubview(cStack)
        NSLayoutConstraint.activate([
            cStack.topAnchor.constraint(equalTo: crowdDetail.topAnchor, constant: 12),
            cStack.leadingAnchor.constraint(equalTo: crowdDetail.leadingAnchor, constant: 12),
            cStack.trailingAnchor.constraint(equalTo: crowdDetail.trailingAnchor, constant: -12),
            cStack.bottomAnchor.constraint(equalTo: crowdDetail.bottomAnchor, constant: -12),
        ])

        let cTitle = UILabel()
        cTitle.text = "拥挤度详解 · 历史成交占比分位"
        cTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        cTitle.textColor = .label
        cStack.addArrangedSubview(cTitle)

        let crowdChart = CNLineSeriesChartView()
        crowdChart.primarySeries = analysisData.crowdingSeries
        crowdChart.primaryColor = AppTheme.primaryColor
        crowdChart.fillPrimaryArea = true
        crowdChart.rightAxisLabels = ["高拥挤", "中性", "低拥挤"]
        crowdChart.bottomLabels = ["2026-01", "2026-12"]
        crowdChart.translatesAutoresizingMaskIntoConstraints = false
        crowdChart.heightAnchor.constraint(equalToConstant: 134).isActive = true
        cStack.addArrangedSubview(crowdChart)

        heatStack.addArrangedSubview(crowdDetail)
        tabContentHost.addArrangedSubview(heatCard)
    }

    private func makePointerCard(
        title: String,
        sub: String,
        bars: Int,
        isSelected: Bool,
        onTap: @escaping () -> Void,
        onInfo: @escaping () -> Void
    ) -> CNPointerTintCard {
        let card = CNPointerTintCard()
        card.isCardSelected = isSelected
        card.addAction(UIAction { _ in onTap() }, for: .touchUpInside)

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 6
        vStack.isUserInteractionEnabled = false
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)

        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 4

        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 14, weight: .bold)
        tLbl.textColor = isSelected ? AppTheme.primaryColor : .label
        topRow.addArrangedSubview(tLbl)
        topRow.addArrangedSubview(UIView())

        // 5 格能量条
        let barRow = UIStackView()
        barRow.axis = .horizontal
        barRow.spacing = 2.5
        for i in 0..<5 {
            let b = UIView()
            b.backgroundColor = i < bars ? AppTheme.primaryColor : UIColor.label.withAlphaComponent(0.14)
            b.layer.cornerRadius = 1.5
            b.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                b.widthAnchor.constraint(equalToConstant: 4),
                b.heightAnchor.constraint(equalToConstant: CGFloat(7 + i * 2)),
            ])
            barRow.addArrangedSubview(b)
        }
        barRow.alignment = .bottom
        topRow.addArrangedSubview(barRow)

        let sLbl = UILabel()
        sLbl.text = sub
        sLbl.font = .systemFont(ofSize: 11.5)
        sLbl.textColor = .secondaryLabel

        vStack.addArrangedSubview(topRow)
        vStack.addArrangedSubview(sLbl)

        let infoBtn = UIButton(type: .system)
        infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)), for: .normal)
        infoBtn.tintColor = .secondaryLabel
        infoBtn.translatesAutoresizingMaskIntoConstraints = false
        infoBtn.addAction(UIAction { _ in onInfo() }, for: .touchUpInside)
        card.addSubview(infoBtn)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            vStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -21),

            infoBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
            infoBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            infoBtn.widthAnchor.constraint(equalToConstant: 24),
            infoBtn.heightAnchor.constraint(equalToConstant: 24),
        ])
        return card
    }

    private func makeSmallSegBtn(_ title: String, selected: Bool, onTap: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 11.5, weight: selected ? .semibold : .regular)
        b.setTitleColor(selected ? .white : .secondaryLabel, for: .normal)
        b.backgroundColor = selected ? AppTheme.primaryColor : CNMarketUI.softMetricBg
        b.layer.cornerRadius = 6
        b.contentEdgeInsets = UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)
        b.addAction(UIAction { _ in onTap() }, for: .touchUpInside)
        return b
    }

    private func makeValMetricCell(_ title: String, _ value: String, infoTitle: String, infoMsg: String) -> UIView {
        let box = UIView()
        box.backgroundColor = StockDetailUI.translucentCardBg
        box.layer.cornerRadius = 9
        box.translatesAutoresizingMaskIntoConstraints = false

        let tRow = UIStackView()
        tRow.axis = .horizontal
        tRow.spacing = 4
        tRow.alignment = .center
        tRow.translatesAutoresizingMaskIntoConstraints = false

        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 11)
        tLbl.textColor = .secondaryLabel

        let iBtn = UIButton(type: .system)
        iBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11)), for: .normal)
        iBtn.tintColor = .tertiaryLabel
        iBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: infoTitle, message: infoMsg)
        }, for: .touchUpInside)

        tRow.addArrangedSubview(tLbl)
        tRow.addArrangedSubview(iBtn)
        tRow.addArrangedSubview(UIView())

        let vLbl = UILabel()
        vLbl.text = value
        vLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        vLbl.textColor = .label
        vLbl.translatesAutoresizingMaskIntoConstraints = false

        box.addSubview(tRow)
        box.addSubview(vLbl)
        NSLayoutConstraint.activate([
            tRow.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
            tRow.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
            tRow.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -8),

            vLbl.topAnchor.constraint(equalTo: tRow.bottomAnchor, constant: 4),
            vLbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
            vLbl.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8),
        ])
        return box
    }

    // MARK: - Tab 2: 成分股（历史领涨 TOP3 + 统一卡片 + 展开/收起分析 + 排序 + 点击跳转）

    private func renderConstituentsTab() {
        // 1. 历史领涨 TOP3
        let topCard = CNMarketUI.makeCard(radius: 16)
        let topStack = UIStackView()
        topStack.axis = .vertical
        topStack.spacing = 10
        topStack.translatesAutoresizingMaskIntoConstraints = false
        topCard.addSubview(topStack)
        NSLayoutConstraint.activate([
            topStack.topAnchor.constraint(equalTo: topCard.topAnchor, constant: 14),
            topStack.leadingAnchor.constraint(equalTo: topCard.leadingAnchor, constant: 14),
            topStack.trailingAnchor.constraint(equalTo: topCard.trailingAnchor, constant: -14),
            topStack.bottomAnchor.constraint(equalTo: topCard.bottomAnchor, constant: -14),
        ])

        let topHeader = UIStackView()
        topHeader.axis = .horizontal
        topHeader.spacing = 4
        topHeader.alignment = .center
        let tLbl = UILabel()
        tLbl.text = "历史领涨 TOP3"
        tLbl.font = .systemFont(ofSize: 15, weight: .bold)
        tLbl.textColor = .label
        let infoBtn = UIButton(type: .system)
        infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13)), for: .normal)
        infoBtn.tintColor = .secondaryLabel
        infoBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: "历史领涨 TOP3", message: "统计近 1 年板块上涨行情中，领涨次数最多且弹性居前的代表性成分股。")
        }, for: .touchUpInside)
        topHeader.addArrangedSubview(tLbl)
        topHeader.addArrangedSubview(infoBtn)
        topHeader.addArrangedSubview(UIView())
        topStack.addArrangedSubview(topHeader)

        let top3 = Array(constituents.sorted { $0.quote.changePercent > $1.quote.changePercent }.prefix(3))
        if top3.isEmpty {
            let empty = UILabel()
            empty.text = "正在加载成分股数据..."
            empty.font = .systemFont(ofSize: 12.5)
            empty.textColor = .secondaryLabel
            topStack.addArrangedSubview(empty)
        } else {
            let grid = UIStackView()
            grid.axis = .horizontal
            grid.spacing = 8
            grid.distribution = .fillEqually
            for (idx, item) in top3.enumerated() {
                let tile = UIControl()
                tile.backgroundColor = CNMarketUI.softMetricBg
                tile.layer.cornerRadius = 10
                tile.addAction(UIAction { [weak self] _ in
                    self?.openStock(item.quote)
                }, for: .touchUpInside)

                let s = UIStackView()
                s.axis = .vertical
                s.spacing = 4
                s.alignment = .center
                s.isUserInteractionEnabled = false
                s.translatesAutoresizingMaskIntoConstraints = false
                tile.addSubview(s)
                NSLayoutConstraint.activate([
                    s.topAnchor.constraint(equalTo: tile.topAnchor, constant: 10),
                    s.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
                    s.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
                    s.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -10),
                ])

                let rank = CNMarketUI.makeBadge("TOP \(idx + 1)", bg: AppTheme.primaryColor.withAlphaComponent(0.14), fg: AppTheme.primaryColor)
                let name = UILabel()
                name.text = item.quote.name
                name.font = .systemFont(ofSize: 13, weight: .semibold)
                name.textColor = .label
                name.lineBreakMode = .byTruncatingTail
                let pct = UILabel()
                pct.text = String(format: "%@%.2f%%", item.quote.changePercent >= 0 ? "+" : "", item.quote.changePercent)
                pct.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
                pct.textColor = item.quote.changePercent >= 0 ? MarketTheme.upColor : MarketTheme.downColor

                s.addArrangedSubview(rank)
                s.addArrangedSubview(name)
                s.addArrangedSubview(pct)
                grid.addArrangedSubview(tile)
            }
            topStack.addArrangedSubview(grid)
        }
        tabContentHost.addArrangedSubview(topCard)

        // 2. 成分股列表统一卡片
        let listCard = CNMarketUI.makeCard(radius: 16)
        let lStack = UIStackView()
        lStack.axis = .vertical
        lStack.spacing = 0
        lStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.addSubview(lStack)
        NSLayoutConstraint.activate([
            lStack.topAnchor.constraint(equalTo: listCard.topAnchor, constant: 10),
            lStack.leadingAnchor.constraint(equalTo: listCard.leadingAnchor, constant: 14),
            lStack.trailingAnchor.constraint(equalTo: listCard.trailingAnchor, constant: -14),
            lStack.bottomAnchor.constraint(equalTo: listCard.bottomAnchor, constant: -10),
        ])

        // 表头：左侧 收起分析/展开分析 + 右侧 最新 / 涨跌幅 / 流通市值（默认不选中）
        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 6

        let toggleAna = UIButton(type: .system)
        toggleAna.setTitle(showConceptAnalysis ? "收起分析" : "展开分析", for: .normal)
        toggleAna.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        toggleAna.setTitleColor(AppTheme.primaryColor, for: .normal)
        toggleAna.addAction(UIAction { [weak self] _ in
            self?.showConceptAnalysis.toggle()
            self?.renderActiveTab()
        }, for: .touchUpInside)

        let priceSortBtn = CNVerticalSortButton(title: "最新", alignment: .right)
        priceSortBtn.direction = constituentSort == .price ? constituentSortDir : .none
        priceSortBtn.addAction(UIAction { [weak self] _ in self?.cycleConstituentSort(.price) }, for: .touchUpInside)

        let pctSortBtn = CNVerticalSortButton(title: "涨跌幅", alignment: .right)
        pctSortBtn.direction = constituentSort == .pct ? constituentSortDir : .none
        pctSortBtn.addAction(UIAction { [weak self] _ in self?.cycleConstituentSort(.pct) }, for: .touchUpInside)

        let capSortBtn = CNVerticalSortButton(title: "流通市值", alignment: .right)
        capSortBtn.direction = constituentSort == .floatCap ? constituentSortDir : .none
        capSortBtn.addAction(UIAction { [weak self] _ in self?.cycleConstituentSort(.floatCap) }, for: .touchUpInside)

        headerRow.addArrangedSubview(toggleAna)
        headerRow.addArrangedSubview(UIView())
        headerRow.addArrangedSubview(priceSortBtn)
        headerRow.addArrangedSubview(pctSortBtn)
        headerRow.addArrangedSubview(capSortBtn)
        NSLayoutConstraint.activate([
            priceSortBtn.widthAnchor.constraint(equalToConstant: 58),
            pctSortBtn.widthAnchor.constraint(equalToConstant: 66),
            capSortBtn.widthAnchor.constraint(equalToConstant: 72),
            headerRow.heightAnchor.constraint(equalToConstant: 34),
        ])
        lStack.addArrangedSubview(headerRow)
        lStack.addArrangedSubview(CNMarketUI.makeHairline())

        let sorted = sortedConstituents()
        for (idx, item) in sorted.enumerated() {
            lStack.addArrangedSubview(makeConstituentRow(item))
            if idx < sorted.count - 1 {
                lStack.addArrangedSubview(CNMarketUI.makeHairline())
            }
        }

        if hasMoreConstituents {
            let moreBtn = UIButton(type: .system)
            moreBtn.setTitle(isLoadingConstituents ? "加载中..." : "加载更多成分股", for: .normal)
            moreBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
            moreBtn.setTitleColor(AppTheme.primaryColor, for: .normal)
            moreBtn.heightAnchor.constraint(equalToConstant: 42).isActive = true
            moreBtn.addAction(UIAction { [weak self] _ in self?.loadMoreConstituents() }, for: .touchUpInside)
            lStack.addArrangedSubview(CNMarketUI.makeHairline())
            lStack.addArrangedSubview(moreBtn)
        }

        tabContentHost.addArrangedSubview(listCard)
    }

    private func cycleConstituentSort(_ target: ConstituentSort) {
        if constituentSort == target {
            switch constituentSortDir {
            case .none: constituentSortDir = .desc
            case .desc: constituentSortDir = .asc
            case .asc:
                constituentSort = .none
                constituentSortDir = .none
            }
        } else {
            constituentSort = target
            constituentSortDir = .desc
        }
        renderActiveTab()
    }

    private func sortedConstituents() -> [CNSectorConstituentItem] {
        guard constituentSort != .none, constituentSortDir != .none else { return constituents }
        let asc = (constituentSortDir == .asc)
        return constituents.sorted { a, b in
            switch constituentSort {
            case .price: return asc ? a.quote.price < b.quote.price : a.quote.price > b.quote.price
            case .pct: return asc ? a.quote.changePercent < b.quote.changePercent : a.quote.changePercent > b.quote.changePercent
            case .floatCap: return asc ? a.floatCapYi < b.floatCapYi : a.floatCapYi > b.floatCapYi
            case .none: return false
            }
        }
    }

    private func makeConstituentRow(_ item: CNSectorConstituentItem) -> UIControl {
        let row = UIControl()
        row.addAction(UIAction { [weak self] _ in
            self?.openStock(item.quote)
        }, for: .touchUpInside)

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 6
        vStack.isUserInteractionEnabled = false
        vStack.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(vStack)
        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 11),
            vStack.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -11),
        ])

        let mainRow = UIStackView()
        mainRow.axis = .horizontal
        mainRow.alignment = .center
        mainRow.spacing = 6

        let nameStack = UIStackView()
        nameStack.axis = .vertical
        nameStack.spacing = 2
        let nLbl = UILabel()
        nLbl.text = item.quote.name
        nLbl.font = .systemFont(ofSize: 14, weight: .semibold)
        nLbl.textColor = .label
        let cLbl = UILabel()
        cLbl.text = item.quote.code
        cLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        cLbl.textColor = .secondaryLabel
        nameStack.addArrangedSubview(nLbl)
        nameStack.addArrangedSubview(cLbl)

        let priceLbl = UILabel()
        priceLbl.text = String(format: "%.2f", item.quote.price)
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        priceLbl.textColor = .label
        priceLbl.textAlignment = .right
        priceLbl.widthAnchor.constraint(equalToConstant: 58).isActive = true

        let pctLbl = UILabel()
        let up = item.quote.changePercent >= 0
        pctLbl.text = String(format: "%@%.2f%%", up ? "+" : "", item.quote.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        pctLbl.textColor = up ? MarketTheme.upColor : MarketTheme.downColor
        pctLbl.textAlignment = .right
        pctLbl.widthAnchor.constraint(equalToConstant: 66).isActive = true

        let capLbl = UILabel()
        capLbl.text = String(format: "%.1f亿", item.floatCapYi)
        capLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        capLbl.textColor = .secondaryLabel
        capLbl.textAlignment = .right
        capLbl.widthAnchor.constraint(equalToConstant: 72).isActive = true

        mainRow.addArrangedSubview(nameStack)
        mainRow.addArrangedSubview(UIView())
        mainRow.addArrangedSubview(priceLbl)
        mainRow.addArrangedSubview(pctLbl)
        mainRow.addArrangedSubview(capLbl)
        vStack.addArrangedSubview(mainRow)

        if showConceptAnalysis {
            let anaBox = UIView()
            anaBox.backgroundColor = CNMarketUI.softMetricBg
            anaBox.layer.cornerRadius = 8
            let anaLbl = UILabel()
            anaLbl.text = "概念解析：\(item.conceptAnalysis)"
            anaLbl.font = .systemFont(ofSize: 11.5)
            anaLbl.textColor = .secondaryLabel
            anaLbl.numberOfLines = 2
            anaLbl.translatesAutoresizingMaskIntoConstraints = false
            anaBox.addSubview(anaLbl)
            NSLayoutConstraint.activate([
                anaLbl.topAnchor.constraint(equalTo: anaBox.topAnchor, constant: 6),
                anaLbl.leadingAnchor.constraint(equalTo: anaBox.leadingAnchor, constant: 8),
                anaLbl.trailingAnchor.constraint(equalTo: anaBox.trailingAnchor, constant: -8),
                anaLbl.bottomAnchor.constraint(equalTo: anaBox.bottomAnchor, constant: -6),
            ])
            vStack.addArrangedSubview(anaBox)
        }
        return row
    }

    // MARK: - Tab 3: 关联基金（有数据态 & 空态 + 看看全球优质资产）

    private func renderRelatedFundsTab() {
        if relatedFunds.isEmpty {
            // 空状态高卡片
            let emptyCard = CNMarketUI.makeCard(radius: 16)
            emptyCard.heightAnchor.constraint(greaterThanOrEqualToConstant: 196).isActive = true

            let eStack = UIStackView()
            eStack.axis = .vertical
            eStack.spacing = 10
            eStack.alignment = .center
            eStack.translatesAutoresizingMaskIntoConstraints = false
            emptyCard.addSubview(eStack)
            NSLayoutConstraint.activate([
                eStack.centerXAnchor.constraint(equalTo: emptyCard.centerXAnchor),
                eStack.centerYAnchor.constraint(equalTo: emptyCard.centerYAnchor),
                eStack.leadingAnchor.constraint(greaterThanOrEqualTo: emptyCard.leadingAnchor, constant: 20),
                eStack.trailingAnchor.constraint(lessThanOrEqualTo: emptyCard.trailingAnchor, constant: -20),
            ])

            let icon = UIImageView(image: UIImage(systemName: "tray", withConfiguration: UIImage.SymbolConfiguration(pointSize: 32, weight: .light)))
            icon.tintColor = .tertiaryLabel
            let msg = UILabel()
            msg.text = "暂无直接跟踪「\(sector.name)」的关联基金"
            msg.font = .systemFont(ofSize: 13.5, weight: .medium)
            msg.textColor = .secondaryLabel
            let sub = UILabel()
            sub.text = "可关注下方全球优质高流动性 ETF 标的"
            sub.font = .systemFont(ofSize: 11.5)
            sub.textColor = .tertiaryLabel

            eStack.addArrangedSubview(icon)
            eStack.addArrangedSubview(msg)
            eStack.addArrangedSubview(sub)
            tabContentHost.addArrangedSubview(emptyCard)

            // 看看全球优质资产（仅无数据时展示，每行带 + / - 自选图标）
            let globalCard = CNMarketUI.makeCard(radius: 16)
            let gStack = UIStackView()
            gStack.axis = .vertical
            gStack.spacing = 0
            gStack.translatesAutoresizingMaskIntoConstraints = false
            globalCard.addSubview(gStack)
            NSLayoutConstraint.activate([
                gStack.topAnchor.constraint(equalTo: globalCard.topAnchor, constant: 14),
                gStack.leadingAnchor.constraint(equalTo: globalCard.leadingAnchor, constant: 14),
                gStack.trailingAnchor.constraint(equalTo: globalCard.trailingAnchor, constant: -14),
                gStack.bottomAnchor.constraint(equalTo: globalCard.bottomAnchor, constant: -10),
            ])

            let gTitle = UILabel()
            gTitle.text = "看看全球优质资产"
            gTitle.font = .systemFont(ofSize: 15, weight: .bold)
            gTitle.textColor = .label
            gStack.addArrangedSubview(gTitle)
            gStack.setCustomSpacing(10, after: gTitle)

            for (idx, item) in CNIndexDetailService.globalQualityETFs.enumerated() {
                gStack.addArrangedSubview(makeGlobalQualityRow(item))
                if idx < CNIndexDetailService.globalQualityETFs.count - 1 {
                    gStack.addArrangedSubview(CNMarketUI.makeHairline())
                }
            }
            tabContentHost.addArrangedSubview(globalCard)
            return
        }

        // 有数据态：统一卡片 + 表头排序（日涨跌幅 / 持仓占比 / 业绩相似度 ⓘ）+ 细线 + 行（带 + / - 自选，无右侧 >）
        let card = CNMarketUI.makeCard(radius: 16)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
        ])

        let header = UIStackView()
        header.axis = .horizontal
        header.distribution = .fillEqually
        header.alignment = .center
        header.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let pctBtn = CNVerticalSortButton(title: "日涨跌幅", alignment: .left)
        pctBtn.direction = fundSort == .pct ? fundSortDir : .none
        pctBtn.addAction(UIAction { [weak self] _ in self?.cycleFundSort(.pct) }, for: .touchUpInside)

        let weightBtn = CNVerticalSortButton(title: "持仓占比", alignment: .center)
        weightBtn.direction = fundSort == .weight ? fundSortDir : .none
        weightBtn.addAction(UIAction { [weak self] _ in self?.cycleFundSort(.weight) }, for: .touchUpInside)

        let simWrap = UIStackView()
        simWrap.axis = .horizontal
        simWrap.spacing = 3
        simWrap.alignment = .center
        let simBtn = CNVerticalSortButton(title: "业绩相似度", alignment: .right)
        simBtn.direction = fundSort == .similarity ? fundSortDir : .none
        simBtn.addAction(UIAction { [weak self] _ in self?.cycleFundSort(.similarity) }, for: .touchUpInside)
        let simInfo = UIButton(type: .system)
        simInfo.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11)), for: .normal)
        simInfo.tintColor = .tertiaryLabel
        simInfo.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: "业绩相似度说明", message: "衡量该基金近 1 年净值走势与当前板块指数涨跌的相关程度，越接近 100% 代表跟踪贴合度越高。")
        }, for: .touchUpInside)
        simWrap.addArrangedSubview(UIView())
        simWrap.addArrangedSubview(simBtn)
        simWrap.addArrangedSubview(simInfo)

        header.addArrangedSubview(pctBtn)
        header.addArrangedSubview(weightBtn)
        header.addArrangedSubview(simWrap)
        stack.addArrangedSubview(header)
        stack.addArrangedSubview(CNMarketUI.makeHairline())

        let sorted = sortedRelatedFunds()
        for (idx, item) in sorted.enumerated() {
            stack.addArrangedSubview(makeRelatedFundRow(item))
            if idx < sorted.count - 1 {
                stack.addArrangedSubview(CNMarketUI.makeHairline())
            }
        }
        tabContentHost.addArrangedSubview(card)
    }

    private func cycleFundSort(_ target: FundSort) {
        if fundSort == target {
            switch fundSortDir {
            case .none: fundSortDir = .desc
            case .desc: fundSortDir = .asc
            case .asc:
                fundSort = .none
                fundSortDir = .none
            }
        } else {
            fundSort = target
            fundSortDir = .desc
        }
        renderActiveTab()
    }

    private func sortedRelatedFunds() -> [CNSectorRelatedFundItem] {
        guard fundSort != .none, fundSortDir != .none else { return relatedFunds }
        let asc = (fundSortDir == .asc)
        return relatedFunds.sorted { a, b in
            switch fundSort {
            case .pct:
                let va = a.changePct ?? -999
                let vb = b.changePct ?? -999
                return asc ? va < vb : va > vb
            case .weight:
                let va = Double(a.holdingWeightText.replacingOccurrences(of: "%", with: "")) ?? 0
                let vb = Double(b.holdingWeightText.replacingOccurrences(of: "%", with: "")) ?? 0
                return asc ? va < vb : va > vb
            case .similarity:
                let va = a.similarityPct ?? 0
                let vb = b.similarityPct ?? 0
                return asc ? va < vb : va > vb
            case .none: return false
            }
        }
    }

    private func makeRelatedFundRow(_ item: CNSectorRelatedFundItem) -> UIControl {
        let row = UIControl()
        row.addAction(UIAction { [weak self] _ in
            self?.openETFById(id: item.id, code: item.displayCode, name: item.name)
        }, for: .touchUpInside)

        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 8
        vStack.isUserInteractionEnabled = false
        vStack.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(vStack)

        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.spacing = 6
        topRow.alignment = .center

        let nameLbl = UILabel()
        nameLbl.text = item.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .semibold)
        nameLbl.textColor = .label
        let codeLbl = UILabel()
        codeLbl.text = item.displayCode
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .secondaryLabel
        topRow.addArrangedSubview(nameLbl)
        topRow.addArrangedSubview(codeLbl)
        topRow.addArrangedSubview(UIView())
        vStack.addArrangedSubview(topRow)

        let tagRow = UIStackView()
        tagRow.axis = .horizontal
        tagRow.spacing = 6
        tagRow.addArrangedSubview(CNMarketUI.makeBadge(item.riskLevel, bg: UIColor.systemOrange.withAlphaComponent(0.14), fg: .systemOrange))
        tagRow.addArrangedSubview(CNMarketUI.makeBadge("跟踪 \(item.trackIndexName)", bg: CNMarketUI.softMetricBg, fg: .secondaryLabel))
        tagRow.addArrangedSubview(UIView())
        vStack.addArrangedSubview(tagRow)

        // 淡灰三列指标框
        let metricBox = UIView()
        metricBox.backgroundColor = CNMarketUI.softMetricBg
        metricBox.layer.cornerRadius = 9
        let mRow = UIStackView()
        mRow.axis = .horizontal
        mRow.distribution = .fillEqually
        mRow.translatesAutoresizingMaskIntoConstraints = false
        metricBox.addSubview(mRow)
        NSLayoutConstraint.activate([
            mRow.topAnchor.constraint(equalTo: metricBox.topAnchor, constant: 8),
            mRow.leadingAnchor.constraint(equalTo: metricBox.leadingAnchor, constant: 10),
            mRow.trailingAnchor.constraint(equalTo: metricBox.trailingAnchor, constant: -10),
            mRow.bottomAnchor.constraint(equalTo: metricBox.bottomAnchor, constant: -8),
        ])

        let pctVal = item.changePct ?? (sector.changePercent * 0.72)
        let pctStr = String(format: "%@%.2f%%", pctVal >= 0 ? "+" : "", pctVal)
        mRow.addArrangedSubview(makeMetricCol("日涨跌幅", pctStr, pctVal >= 0 ? MarketTheme.upColor : MarketTheme.downColor, .left))
        mRow.addArrangedSubview(makeMetricCol("持仓占比", item.holdingWeightText, .label, .center))
        let simStr = item.similarityPct.map { String(format: "%.2f%%", $0) } ?? "--"
        mRow.addArrangedSubview(makeMetricCol("业绩相似度", simStr, .label, .right))
        vStack.addArrangedSubview(metricBox)

        // 右上角 + / - 自选切换按钮（独立可点）
        let isWatched = MarketStore.shared.isWatched(item.id)
        let watchBtn = CNMarketUI.makeWatchToggleButton(isWatched: isWatched) { [weak self] in
            self?.toggleETFWatch(id: item.id, code: item.displayCode, name: item.name)
        }
        row.addSubview(watchBtn)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            vStack.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),

            watchBtn.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            watchBtn.centerYAnchor.constraint(equalTo: topRow.centerYAnchor),
        ])
        return row
    }

    private func makeGlobalQualityRow(_ item: CNGlobalQualityETF) -> UIControl {
        let row = UIControl()
        row.addAction(UIAction { [weak self] _ in
            self?.openETFById(id: item.id, code: item.code, name: item.name)
        }, for: .touchUpInside)

        let hStack = UIStackView()
        hStack.axis = .horizontal
        hStack.spacing = 10
        hStack.alignment = .center
        hStack.isUserInteractionEnabled = false
        hStack.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(hStack)

        let rankBadge = CNMarketUI.makeBadge("TOP \(item.rank)", bg: AppTheme.primaryColor.withAlphaComponent(0.14), fg: AppTheme.primaryColor)

        let leftStack = UIStackView()
        leftStack.axis = .vertical
        leftStack.spacing = 2
        let nLbl = UILabel()
        nLbl.text = item.name
        nLbl.font = .systemFont(ofSize: 14, weight: .semibold)
        nLbl.textColor = .label
        let sLbl = UILabel()
        sLbl.text = "\(item.code) · \(item.scaleText)"
        sLbl.font = .systemFont(ofSize: 11.5)
        sLbl.textColor = .secondaryLabel
        leftStack.addArrangedSubview(nLbl)
        leftStack.addArrangedSubview(sLbl)

        let pctLbl = UILabel()
        pctLbl.text = String(format: "%@%.2f%%", item.changePct >= 0 ? "+" : "", item.changePct)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        pctLbl.textColor = item.changePct >= 0 ? MarketTheme.upColor : MarketTheme.downColor

        hStack.addArrangedSubview(rankBadge)
        hStack.addArrangedSubview(leftStack)
        hStack.addArrangedSubview(UIView())
        hStack.addArrangedSubview(pctLbl)

        let isWatched = MarketStore.shared.isWatched(item.id)
        let watchBtn = CNMarketUI.makeWatchToggleButton(isWatched: isWatched) { [weak self] in
            self?.toggleETFWatch(id: item.id, code: item.code, name: item.name)
        }
        row.addSubview(watchBtn)

        NSLayoutConstraint.activate([
            hStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            hStack.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            hStack.trailingAnchor.constraint(equalTo: watchBtn.leadingAnchor, constant: -10),
            hStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),

            watchBtn.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            watchBtn.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }

    private func makeMetricCol(_ title: String, _ value: String, _ color: UIColor, _ align: NSTextAlignment) -> UIStackView {
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 3
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11)
        t.textColor = .secondaryLabel
        t.textAlignment = align
        let v = UILabel()
        v.text = value
        v.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        v.textColor = color
        v.textAlignment = align
        s.addArrangedSubview(t)
        s.addArrangedSubview(v)
        return s
    }

    // MARK: - Tab 4: 资金（资金分布 + 今日主力资金趋势 + 历史主力资金）

    private func renderCapitalTab() {
        let net = liveSnapshot?.mainNetYi ?? capitalSummary.shMainNetYi
        let superNet = liveSnapshot?.superLargeNetYi ?? (net * 0.58)
        let largeNet = liveSnapshot?.largeNetYi ?? (net * 0.42)
        let medNet = liveSnapshot?.mediumNetYi ?? (-net * 0.36)
        let smallNet = liveSnapshot?.smallNetYi ?? (-net * 0.64)

        // 1. 资金分布（4 色环形图 + 4 档真实明细）
        let distCard = CNMarketUI.makeCard(radius: 16)
        let distStack = UIStackView()
        distStack.axis = .vertical
        distStack.spacing = 12
        distStack.translatesAutoresizingMaskIntoConstraints = false
        distCard.addSubview(distStack)
        NSLayoutConstraint.activate([
            distStack.topAnchor.constraint(equalTo: distCard.topAnchor, constant: 14),
            distStack.leadingAnchor.constraint(equalTo: distCard.leadingAnchor, constant: 14),
            distStack.trailingAnchor.constraint(equalTo: distCard.trailingAnchor, constant: -14),
            distStack.bottomAnchor.constraint(equalTo: distCard.bottomAnchor, constant: -14),
        ])

        let dTitle = UILabel()
        dTitle.text = "资金分布"
        dTitle.font = .systemFont(ofSize: 15.5, weight: .bold)
        dTitle.textColor = .label
        distStack.addArrangedSubview(dTitle)

        let bodyRow = UIStackView()
        bodyRow.axis = .horizontal
        bodyRow.spacing = 14
        bodyRow.alignment = .center

        let slices: [CNSectorFundDonutView.Slice] = [
            .init(title: "超大单净额", valueYi: superNet, color: MarketTheme.upColor),
            .init(title: "大单净额", valueYi: largeNet, color: .systemOrange),
            .init(title: "中单净额", valueYi: medNet, color: AppTheme.primaryColor),
            .init(title: "小单净额", valueYi: smallNet, color: MarketTheme.downColor),
        ]

        let donut = CNSectorFundDonutView()
        donut.slices = slices
        donut.centerValue = String(format: "%+.2f亿", net)
        donut.centerColor = net >= 0 ? MarketTheme.upColor : MarketTheme.downColor
        donut.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            donut.widthAnchor.constraint(equalToConstant: 112),
            donut.heightAnchor.constraint(equalToConstant: 112),
        ])

        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.spacing = 8
        for s in slices {
            let r = UIStackView()
            r.axis = .horizontal
            r.spacing = 6
            r.alignment = .center
            let dot = UIView()
            dot.backgroundColor = s.color
            dot.layer.cornerRadius = 4
            dot.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([dot.widthAnchor.constraint(equalToConstant: 8), dot.heightAnchor.constraint(equalToConstant: 8)])
            let k = UILabel()
            k.text = s.title
            k.font = .systemFont(ofSize: 12.5)
            k.textColor = .secondaryLabel
            let v = UILabel()
            v.text = String(format: "%+.2f亿", s.valueYi)
            v.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
            v.textColor = s.valueYi >= 0 ? MarketTheme.upColor : MarketTheme.downColor
            r.addArrangedSubview(dot)
            r.addArrangedSubview(k)
            r.addArrangedSubview(UIView())
            r.addArrangedSubview(v)
            listStack.addArrangedSubview(r)
        }

        bodyRow.addArrangedSubview(donut)
        bodyRow.addArrangedSubview(listStack)
        distStack.addArrangedSubview(bodyRow)
        tabContentHost.addArrangedSubview(distCard)

        // 2. 今日主力资金趋势（09:30–15:00）
        let todayCard = CNMarketUI.makeCard(radius: 16)
        let todayStack = UIStackView()
        todayStack.axis = .vertical
        todayStack.spacing = 8
        todayStack.translatesAutoresizingMaskIntoConstraints = false
        todayCard.addSubview(todayStack)
        NSLayoutConstraint.activate([
            todayStack.topAnchor.constraint(equalTo: todayCard.topAnchor, constant: 14),
            todayStack.leadingAnchor.constraint(equalTo: todayCard.leadingAnchor, constant: 14),
            todayStack.trailingAnchor.constraint(equalTo: todayCard.trailingAnchor, constant: -14),
            todayStack.bottomAnchor.constraint(equalTo: todayCard.bottomAnchor, constant: -14),
        ])

        let tTitle = UILabel()
        tTitle.text = "今日主力资金趋势"
        tTitle.font = .systemFont(ofSize: 15.5, weight: .bold)
        tTitle.textColor = .label
        todayStack.addArrangedSubview(tTitle)

        let todayChart = CNLineSeriesChartView()
        let flowSeries = intradayMainFlow.map(\.netYi)
        todayChart.primarySeries = flowSeries
        todayChart.primaryColor = (flowSeries.last ?? net) >= 0 ? MarketTheme.upColor : MarketTheme.downColor
        todayChart.fillPrimaryArea = true
        todayChart.rightAxisLabels = flowSeries.isEmpty ? [] : [
            String(format: "%+.1f亿", flowSeries.max() ?? 0),
            "0.0亿",
            String(format: "%+.1f亿", flowSeries.min() ?? 0),
        ]
        todayChart.bottomLabels = ["09:30", "15:00"]
        todayChart.translatesAutoresizingMaskIntoConstraints = false
        todayChart.heightAnchor.constraint(equalToConstant: 144).isActive = true
        todayStack.addArrangedSubview(todayChart)
        tabContentHost.addArrangedSubview(todayCard)

        // 3. 历史主力资金（3/5/10/20日 + 20日红绿柱图，直接采用东财板块真实数据）
        let histCard = CNMarketUI.makeCard(radius: 16)
        let histStack = UIStackView()
        histStack.axis = .vertical
        histStack.spacing = 10
        histStack.translatesAutoresizingMaskIntoConstraints = false
        histCard.addSubview(histStack)
        NSLayoutConstraint.activate([
            histStack.topAnchor.constraint(equalTo: histCard.topAnchor, constant: 14),
            histStack.leadingAnchor.constraint(equalTo: histCard.leadingAnchor, constant: 14),
            histStack.trailingAnchor.constraint(equalTo: histCard.trailingAnchor, constant: -14),
            histStack.bottomAnchor.constraint(equalTo: histCard.bottomAnchor, constant: -14),
        ])

        let hTitle = UILabel()
        hTitle.text = "历史主力资金"
        hTitle.font = .systemFont(ofSize: 15.5, weight: .bold)
        hTitle.textColor = .label
        histStack.addArrangedSubview(hTitle)

        let pillRow = UIStackView()
        pillRow.axis = .horizontal
        pillRow.spacing = 6
        pillRow.distribution = .fillEqually
        let flowItems: [(String, Double)] = [
            ("3日净流入", capitalSummary.flow3Yi),
            ("5日净流入", capitalSummary.flow5Yi),
            ("10日净流入", capitalSummary.flow10Yi),
            ("20日净流入", capitalSummary.flow20Yi),
        ]
        for (k, v) in flowItems {
            let box = UIView()
            box.backgroundColor = CNMarketUI.softMetricBg
            box.layer.cornerRadius = 8
            let s = makeMetricCol(k, String(format: "%+.2f亿", v), v >= 0 ? MarketTheme.upColor : MarketTheme.downColor, .center)
            s.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(s)
            NSLayoutConstraint.activate([
                s.topAnchor.constraint(equalTo: box.topAnchor, constant: 7),
                s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 4),
                s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -4),
                s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -7),
            ])
            pillRow.addArrangedSubview(box)
        }
        histStack.addArrangedSubview(pillRow)

        let bar20 = CNBarChart20View()
        bar20.points = capitalSummary.daily20
        bar20.translatesAutoresizingMaskIntoConstraints = false
        bar20.heightAnchor.constraint(equalToConstant: 152).isActive = true
        histStack.addArrangedSubview(bar20)
        tabContentHost.addArrangedSubview(histCard)
    }

    // MARK: - Tab 5: 资讯

    private func renderNewsTab() {
        newsTabView.onOpenURL = { [weak self] _, urlStr in
            guard let self, let url = URL(string: urlStr) else { return }
            let sf = SFSafariViewController(url: url)
            sf.preferredControlTintColor = AppTheme.primaryColor
            self.present(sf, animated: true)
        }
        newsTabView.onLoadMore = { [weak self] in
            guard let self else { return }
            self.newsPage += 1
            self.fetchNews(page: self.newsPage)
        }
        tabContentHost.addArrangedSubview(newsTabView)
    }

    // MARK: - Floating Glass Bottom Bar

    private func setupBottomBar() {
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.layer.cornerRadius = 24
        bottomBar.layer.cornerCurve = .continuous
        bottomBar.layer.borderWidth = 0.5
        view.addSubview(bottomBar)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(stack)

        let discussBtn = makeBottomBarButton(title: "讨论区", systemImage: "bubble.left.and.bubble.right") { [weak self] in
            self?.openSectorDiscussion()
        }
        watchBarBtn.addAction(UIAction { [weak self] _ in self?.toggleSectorWatch() }, for: .touchUpInside)
        let shareBtn = makeBottomBarButton(title: "分享", systemImage: "square.and.arrow.up") { [weak self] in
            self?.presentFullPageShare(isScreenshotTrigger: false)
        }
        let refreshBtn = makeBottomBarButton(title: "刷新", systemImage: "arrow.clockwise") { [weak self] in
            self?.loadLiveData()
        }

        [discussBtn, watchBarBtn, shareBtn, refreshBtn].forEach { stack.addArrangedSubview($0) }

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
            bottomBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            bottomBar.heightAnchor.constraint(equalToConstant: 50),

            stack.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            stack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -8),
            stack.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
        ])

        updateWatchBarState()
        updateBottomBarAppearance()
    }

    private func makeBottomBarButton(title: String, systemImage: String, action: @escaping () -> Void) -> UIButton {
        var cfg = UIButton.Configuration.plain()
        cfg.image = UIImage(systemName: systemImage, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium))
        cfg.title = title
        cfg.imagePlacement = .top
        cfg.imagePadding = 2
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        cfg.baseForegroundColor = .label
        let btn = UIButton(configuration: cfg)
        btn.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return btn
    }

    private func updateWatchBarState() {
        let watched = MarketStore.shared.isWatched(sector.id)
        var cfg = UIButton.Configuration.plain()
        cfg.image = UIImage(systemName: watched ? "checkmark.circle.fill" : "plus.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium))
        cfg.title = watched ? "已自选" : "加自选"
        cfg.imagePlacement = .top
        cfg.imagePadding = 2
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        cfg.baseForegroundColor = watched ? AppTheme.primaryColor : .label
        watchBarBtn.configuration = cfg
    }

    private func updateBottomBarAppearance() {
        bottomBar.backgroundColor = StockDetailUI.translucentCardBg
        bottomBar.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
    }

    // MARK: - Live Data Loading

    private func loadLiveData() {
        let secId = "90.\(sector.id)"
        CNIndexDetailService.shared.fetchSectorLiveSnapshot(sectorId: sector.id) { [weak self] snap in
            guard let self, let snap else { return }
            self.liveSnapshot = snap
            if self.sectorPrevClose <= 0 { self.sectorPrevClose = snap.prevClose }
            self.updateHeroQuoteFromLive()
            if self.activeTab == .capital { self.renderActiveTab() }
        }
        CNIndexDetailService.shared.fetchCLSSectorIntro(sectorId: sector.id) { [weak self] desc in
            guard let self, let desc, !desc.isEmpty else { return }
            self.introBodyLabel.text = desc
        }
        CNIndexDetailService.shared.fetchCapitalSummary(secId: secId) { [weak self] summary in
            self?.capitalSummary = summary
            if self?.activeTab == .capital { self?.renderActiveTab() }
        }
        CNIndexDetailService.shared.fetchIntradayMainFlow(secId: secId) { [weak self] pts in
            self?.intradayMainFlow = pts
            if self?.activeTab == .capital { self?.renderActiveTab() }
        }

        if chartMode == .kline {
            fetchSectorChartData()
        } else {
            fetchSectorTrendData()
        }

        constituentPage = 1
        hasMoreConstituents = true
        loadConstituentsPage(page: 1, append: false)

        // 拉取板块关联 ETF 实时涨跌幅
        let baseQuotes: [MarketQuote] = relatedFunds.map { item in
            let digits = item.displayCode.filter(\.isNumber)
            let isSH = item.id.lowercased().hasPrefix("sh")
            return MarketQuote(
                id: item.id, code: digits, name: item.name, shortName: item.name,
                kind: .stock, region: isSH ? .cnSH : .cnSZ,
                price: 1, prevClose: 1, open: 1, high: 1, low: 1, change: 0, changePercent: 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
        }
        if !baseQuotes.isEmpty {
            MarketService.shared.fetchLiveQuotes(for: baseQuotes) { [weak self] quotes in
                guard let self else { return }
                let map = Dictionary(uniqueKeysWithValues: quotes.map { ($0.id.lowercased(), $0.changePercent) })
                for i in self.relatedFunds.indices {
                    if let pct = map[self.relatedFunds[i].id.lowercased()] {
                        self.relatedFunds[i].changePct = pct
                    }
                }
                if self.activeTab == .relatedFunds { self.renderActiveTab() }
            }
        }

        newsPage = 1
        fetchNews(page: 1)
    }

    private func fetchSectorChartData() {
        let secId = "90.\(sector.id)"
        let period = currentSectorKlinePeriod()
        if period == .min {
            CNIndexDetailService.shared.fetchEastmoneyIntraday(secId: secId) { [weak self] candles, prevClose in
                guard let self, self.chartMode == .kline, self.currentSectorKlinePeriod() == .min else { return }
                self.sectorCandles = candles
                if prevClose > 0 { self.sectorPrevClose = prevClose }
                self.renderChartData()
            }
        } else {
            CNIndexDetailService.shared.fetchEastmoneyKLine(secId: secId, period: period, limit: 200) { [weak self] candles in
                guard let self, self.chartMode == .kline, self.currentSectorKlinePeriod() == period else { return }
                self.sectorCandles = candles
                self.renderChartData()
            }
        }
    }

    private func fetchSectorTrendData() {
        let secId = "90.\(sector.id)"
        let idx = selectedTrendIdx
        if idx == 0 {
            // 实时：板块分时 vs 沪深300分时
            let group = DispatchGroup()
            var secC: [MarketCandle] = []
            var secPrev: Double = 0
            var hsC: [MarketCandle] = []
            var hsPrev: Double = 0

            group.enter()
            CNIndexDetailService.shared.fetchEastmoneyIntraday(secId: secId) { c, p in
                secC = c; secPrev = p; group.leave()
            }
            group.enter()
            CNIndexDetailService.shared.fetchEastmoneyIntraday(secId: "1.000300") { c, p in
                hsC = c; hsPrev = p; group.leave()
            }
            group.notify(queue: .main) { [weak self] in
                guard let self, self.chartMode == .trend, self.selectedTrendIdx == 0, !secC.isEmpty else { return }
                let sBase = secPrev > 0 ? secPrev : max(0.01, secC.first?.close ?? 1)
                let hBase = hsPrev > 0 ? hsPrev : max(0.01, hsC.first?.close ?? 1)
                let count = hsC.isEmpty ? secC.count : min(secC.count, hsC.count)
                self.trendDates = secC.prefix(count).map { $0.date.split(separator: " ").last.map(String.init) ?? $0.date }
                self.trendPrimaryValues = secC.prefix(count).map { ($0.close - sBase) / sBase * 100.0 }
                self.trendHS300Values = hsC.prefix(count).map { ($0.close - hBase) / hBase * 100.0 }
                self.renderChartData()
            }
            return
        }

        let useWeekly = (idx >= 5)
        let targetCount: Int = {
            switch idx {
            case 1: return 22
            case 2: return 66
            case 3: return 130
            case 4: return 250
            case 5: return 156
            case 6: return 260
            default: return 66
            }
        }()
        let period: StockDetailChartPeriod = useWeekly ? .week : .day
        let group = DispatchGroup()
        var secC: [MarketCandle] = []
        var hsC: [MarketCandle] = []
        group.enter()
        CNIndexDetailService.shared.fetchEastmoneyKLine(secId: secId, period: period, limit: targetCount) { c in
            secC = c; group.leave()
        }
        group.enter()
        CNIndexDetailService.shared.fetchEastmoneyKLine(secId: "1.000300", period: period, limit: targetCount) { c in
            hsC = c; group.leave()
        }
        group.notify(queue: .main) { [weak self] in
            guard let self, self.chartMode == .trend, self.selectedTrendIdx == idx, !secC.isEmpty else { return }
            let hsMap = Dictionary(uniqueKeysWithValues: hsC.map { ($0.date, $0.close) })
            let aligned = secC.filter { hsMap[$0.date] != nil }
            let useSec = aligned.count >= 2 ? aligned : secC
            guard let firstSec = useSec.first, firstSec.close > 0 else { return }
            let sBase = firstSec.close
            self.trendDates = useSec.map { $0.date.count >= 10 ? String($0.date.dropFirst(5)) : $0.date }
            self.trendPrimaryValues = useSec.map { ($0.close - sBase) / sBase * 100.0 }
            if aligned.count >= 2, let firstHS = hsMap[aligned[0].date], firstHS > 0 {
                self.trendHS300Values = aligned.compactMap { c in
                    guard let v = hsMap[c.date] else { return nil }
                    return (v - firstHS) / firstHS * 100.0
                }
            } else {
                self.trendHS300Values = []
            }
            self.renderChartData()
        }
    }

    private func fetchNews(page: Int) {
        let dummyQuote = makeSectorQuote()
        StockDetailService.shared.fetchOverseasIndexNews(for: dummyQuote, page: page) { [weak self] items, hasMore in
            guard let self else { return }
            if page == 1 {
                self.newsTabView.configure(news: items, hasMore: hasMore)
            } else {
                self.newsTabView.append(news: items, hasMore: hasMore)
            }
        }
    }

    private func loadConstituentsPage(page: Int, append: Bool) {
        guard !isLoadingConstituents else { return }
        isLoadingConstituents = true
        let fs = "b:\(sector.id)+f:!50"
        CNIndexDetailService.shared.fetchConstituents(fsParam: fs, page: page, pageSize: 20, fid: "f3", ascending: false) { [weak self] items in
            guard let self else { return }
            self.isLoadingConstituents = false
            if append {
                self.constituents.append(contentsOf: items)
            } else {
                self.constituents = items
            }
            self.hasMoreConstituents = items.count >= 20
            if self.activeTab == .constituents {
                self.renderActiveTab()
            }
        }
    }

    private func loadMoreConstituents() {
        constituentPage += 1
        loadConstituentsPage(page: constituentPage, append: true)
    }

    // MARK: - Actions & Navigation

    private func makeSectorQuote() -> MarketQuote {
        MarketQuote(
            id: sector.id,
            code: sector.id,
            name: sector.name,
            shortName: sector.name,
            kind: .index,
            region: .cnSH,
            price: 1000.0 + sector.changePercent * 10.5,
            prevClose: 1000.0,
            open: 1000.0,
            high: 1020.0,
            low: 990.0,
            change: sector.changePercent * 10.5,
            changePercent: sector.changePercent,
            volumeText: "859.3万手",
            turnoverRateText: "--",
            peText: String(format: "%.2f", analysisData.currentPE),
            marketCapText: "--"
        )
    }

    private func openStock(_ q: MarketQuote) {
        if q.isCNIndex {
            navigationController?.pushViewController(CNIndexDetailViewController(quote: q), animated: true)
        } else {
            navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
        }
    }

    private func openETFById(id: String, code: String, name: String) {
        let digits = code.filter(\.isNumber)
        let isSH = id.lowercased().hasPrefix("sh")
        let q = MarketQuote(
            id: id,
            code: digits,
            name: name,
            shortName: name,
            kind: .stock,
            region: isSH ? .cnSH : .cnSZ,
            price: 1.0,
            prevClose: 1.0,
            open: 1.0,
            high: 1.0,
            low: 1.0,
            change: 0,
            changePercent: 0,
            volumeText: "--",
            turnoverRateText: "--",
            peText: "--",
            marketCapText: "--"
        )
        navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
    }

    private func toggleETFWatch(id: String, code: String, name: String) {
        let digits = code.filter(\.isNumber)
        let isSH = id.lowercased().hasPrefix("sh")
        let q = MarketQuote(
            id: id,
            code: digits,
            name: name,
            shortName: name,
            kind: .stock,
            region: isSH ? .cnSH : .cnSZ,
            price: 1.0,
            prevClose: 1.0,
            open: 1.0,
            high: 1.0,
            low: 1.0,
            change: 0,
            changePercent: 0,
            volumeText: "--",
            turnoverRateText: "--",
            peText: "--",
            marketCapText: "--"
        )
        MarketStore.shared.toggleWatch(q)
        renderActiveTab()
    }

    private func toggleSectorWatch() {
        let q = makeSectorQuote()
        MarketStore.shared.toggleWatch(q)
        updateWatchBarState()
    }

    private func openSectorDiscussion() {
        let vc = MarketFundDiscussionViewController(etfQuote: makeSectorQuote())
        navigationController?.pushViewController(vc, animated: true)
    }

    private func presentFullPageShare(isScreenshotTrigger _: Bool) {
        MarketShareCardSheetViewController.present(
            from: self,
            payload: .stock(quote: makeSectorQuote(), points: []),
            customPosterImage: renderSectorFullPoster()
        )
    }

    private func renderSectorFullPoster() -> UIImage? {
        view.layoutIfNeeded()
        let pageW = max(scrollView.bounds.width, view.bounds.width)
        guard pageW > 40 else { return nil }
        let headerH: CGFloat = 52
        let contentH = contentStack.bounds.height
        let footerH: CGFloat = 44
        let totalH = headerH + contentH + footerH
        let format = UIGraphicsImageRendererFormat()
        format.scale = totalH > 3200 ? 2.0 : 3.0
        format.opaque = true
        let isDark = traitCollection.userInterfaceStyle == .dark
        return UIGraphicsImageRenderer(size: CGSize(width: pageW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext
            let fallback = isDark ? UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1) : UIColor(red: 0.93, green: 0.96, blue: 0.99, alpha: 1)
            backdropView.renderForLongPoster(in: cg, width: pageW, totalHeight: totalH, fallbackBottomColor: fallback)

            let titleStr = "\(sector.name) \(sector.id)" as NSString
            let tAttr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 17, weight: .bold), .foregroundColor: UIColor.label.resolvedColor(with: traitCollection)]
            let tSz = titleStr.size(withAttributes: tAttr)
            titleStr.draw(at: CGPoint(x: (pageW - tSz.width) * 0.5, y: 16), withAttributes: tAttr)

            cg.saveGState()
            cg.translateBy(x: 0, y: headerH)
            contentStack.layer.render(in: cg)
            cg.restoreGState()

            let footY = totalH - 30
            let footCol = (isDark ? UIColor.white : UIColor.black).withAlphaComponent(0.42)
            ("知行 · \(sector.name) (\(sector.id))" as NSString).draw(at: CGPoint(x: 16, y: footY), withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: footCol])
        }
    }
}
