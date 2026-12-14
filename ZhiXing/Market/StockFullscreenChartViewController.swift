//
//  StockFullscreenChartViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import UIKit

/// 横屏全屏分时 / 五日 / K线看盘页面
final class StockFullscreenChartViewController: UIViewController {
    // MARK: - 状态与数据

    private var quote: MarketQuote
    private var pankou: StockPankouDetail?
    private var currentPeriod: StockDetailChartPeriod
    private var currentMainInd: StockMainIndicator
    private var currentSubInd: StockSubIndicator
    private var chartSettings: StockChartSettings
    private var currentCandles: [MarketCandle] = []

    /// 退出全屏时将用户在横屏修改的周期/指标/复权同步回竖屏详情页
    var onDismissState: ((StockDetailChartPeriod, StockMainIndicator, StockSubIndicator, StockChartSettings) -> Void)?

    private var refreshTimer: Timer?
    private var isRefreshingLive = false

    /// 旋转 90° 的横向浮层容器（保持系统竖屏，避免底层页面旋转闪烁）
    private let rotatedContentView = UIView()
    private let safeContentView = UIView()
    private var safeLeadingConstraint: NSLayoutConstraint!
    private var safeTrailingConstraint: NSLayoutConstraint!

    // MARK: - 顶部栏 UI

    private let headerBar = UIView()
    private let headerInfoRow = UIStackView()
    private let stockNameLbl = UILabel()
    private let priceLbl = UILabel()
    private let volumeInfoLbl = UILabel()
    private let timeInfoLbl = UILabel()
    private let crosshairInfoLbl = UILabel()
    private let closeBtn = UIButton(type: .system)

    // MARK: - 周期栏 UI

    private let periodScroll = UIScrollView()
    private let periodStack = UIStackView()
    private var periodButtons: [UIButton] = []

    // MARK: - 左侧图表区域 UI

    private let bodyStack = UIStackView()
    private let chartContainer = UIView()
    private let legendRow = UIStackView()
    private let legendBadgeLbl = UILabel()
    private let legendDetailLbl = UILabel()

    private let mainChart = StockDetailMainChartView()
    private let chartSpinner = UIActivityIndicatorView(style: .medium)

    private let timeAxisView = UIView()
    private let timeAxisStack = UIStackView()
    private let crosshairTimePill = UILabel()
    private var crosshairTimeCenterX: NSLayoutConstraint!

    private let subBar = UIStackView()
    private let subTitlePill = UILabel()
    private let subValueLbl = UILabel()
    private let subChart = StockDetailSubChartView()

    // MARK: - 右侧面板 UI（分时五档 / K线指标侧栏）

    private let orderBookPanel = UIView()
    private let orderBookHeaderLbl = UILabel()
    private let orderBookHeaderLine = UIView()
    private let asksStack = UIStackView()
    private let bidsStack = UIStackView()
    private var askRows: [(title: UILabel, price: UILabel, hands: UILabel)] = []
    private var bidRows: [(title: UILabel, price: UILabel, hands: UILabel)] = []

    private let klineSidebar = UIView()
    private let klineSidebarScroll = UIScrollView()
    private let klineSidebarStack = UIStackView()
    private var adjustButtons: [(type: StockAdjustType, btn: UIButton)] = []
    private var mainIndButtons: [(ind: StockMainIndicator, btn: UIButton)] = []
    private var subIndButtons: [(ind: StockSubIndicator, btn: UIButton)] = []

    // MARK: - 初始化

    init(
        quote: MarketQuote,
        pankou: StockPankouDetail?,
        period: StockDetailChartPeriod,
        mainIndicator: StockMainIndicator,
        subIndicator: StockSubIndicator,
        settings: StockChartSettings
    ) {
        self.quote = quote
        self.pankou = pankou
        currentPeriod = period
        currentMainInd = mainIndicator
        currentSubInd = subIndicator
        chartSettings = settings
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .coverVertical
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        refreshTimer?.invalidate()
    }

    // MARK: - 屏幕方向与状态栏

    override var prefersStatusBarHidden: Bool {
        true
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .portrait
    }

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.cardBackground
        setupUI()
        wireChartCallbacks()
        renderHeader()
        renderOrderBook()
        applyPeriodUI(currentPeriod, shouldReload: true)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = view.bounds.width
        let h = view.bounds.height
        guard w > 0, h > 0 else { return }

        // 顺时针旋转 90° 铺满竖屏；顶部刘海/灵动岛对应横屏左侧，底部 Home 条对应横屏右侧
        rotatedContentView.transform = .identity
        rotatedContentView.bounds = CGRect(x: 0, y: 0, width: h, height: w)
        rotatedContentView.center = CGPoint(x: w * 0.5, y: h * 0.5)
        rotatedContentView.transform = CGAffineTransform(rotationAngle: .pi / 2)

        safeLeadingConstraint.constant = max(14, view.safeAreaInsets.top)
        safeTrailingConstraint.constant = -max(14, view.safeAreaInsets.bottom)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startLiveTimer()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    // MARK: - 界面搭建

    private func setupUI() {
        rotatedContentView.backgroundColor = MarketTheme.cardBackground
        view.addSubview(rotatedContentView)

        safeContentView.translatesAutoresizingMaskIntoConstraints = false
        rotatedContentView.addSubview(safeContentView)
        safeLeadingConstraint = safeContentView.leadingAnchor.constraint(equalTo: rotatedContentView.leadingAnchor, constant: 48)
        safeTrailingConstraint = safeContentView.trailingAnchor.constraint(equalTo: rotatedContentView.trailingAnchor, constant: -24)
        NSLayoutConstraint.activate([
            safeContentView.topAnchor.constraint(equalTo: rotatedContentView.topAnchor, constant: 8),
            safeLeadingConstraint,
            safeTrailingConstraint,
            safeContentView.bottomAnchor.constraint(equalTo: rotatedContentView.bottomAnchor, constant: -8),
        ])

        // 1. 顶部状态栏（名称 / 最新价 / 成交量 / 时间 / ✕）
        headerBar.translatesAutoresizingMaskIntoConstraints = false
        safeContentView.addSubview(headerBar)

        stockNameLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        stockNameLbl.textColor = .label
        stockNameLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        priceLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
        priceLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        volumeInfoLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        timeInfoLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)

        headerInfoRow.axis = .horizontal
        headerInfoRow.alignment = .center
        headerInfoRow.spacing = 24
        headerInfoRow.translatesAutoresizingMaskIntoConstraints = false
        headerInfoRow.addArrangedSubview(stockNameLbl)
        headerInfoRow.addArrangedSubview(priceLbl)
        headerInfoRow.addArrangedSubview(volumeInfoLbl)
        headerInfoRow.addArrangedSubview(timeInfoLbl)
        headerInfoRow.addArrangedSubview(UIView())

        crosshairInfoLbl.isHidden = true
        crosshairInfoLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        crosshairInfoLbl.lineBreakMode = .byTruncatingTail
        crosshairInfoLbl.translatesAutoresizingMaskIntoConstraints = false

        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)),
            for: .normal
        )
        closeBtn.tintColor = .secondaryLabel
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        let headerSep = UIView()
        headerSep.backgroundColor = UIColor.separator
        headerSep.translatesAutoresizingMaskIntoConstraints = false

        headerBar.addSubview(headerInfoRow)
        headerBar.addSubview(crosshairInfoLbl)
        headerBar.addSubview(closeBtn)
        headerBar.addSubview(headerSep)

        // 2. 10 周期横滑栏（分时 | 五日 | 日K | 周K | 月K | 1分 | 5分 | 15分 | 30分 | 60分）
        periodScroll.showsHorizontalScrollIndicator = false
        periodScroll.translatesAutoresizingMaskIntoConstraints = false
        safeContentView.addSubview(periodScroll)

        periodStack.axis = .horizontal
        periodStack.alignment = .center
        periodStack.spacing = 10
        periodStack.translatesAutoresizingMaskIntoConstraints = false
        periodScroll.addSubview(periodStack)

        for (i, period) in StockDetailChartPeriod.allCases.enumerated() {
            let btn = StockDetailUI.makePill(
                title: period.rawValue,
                active: period == currentPeriod,
                tag: i,
                target: self,
                action: #selector(periodTapped(_:))
            )
            periodButtons.append(btn)
            periodStack.addArrangedSubview(btn)
        }

        // 3. 主体区域：左图 + 右侧面板
        bodyStack.axis = .horizontal
        bodyStack.alignment = .fill
        bodyStack.spacing = 8
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        safeContentView.addSubview(bodyStack)

        setupChartArea()
        setupOrderBookPanel()
        setupKlineSidebar()

        bodyStack.addArrangedSubview(chartContainer)
        bodyStack.addArrangedSubview(orderBookPanel)
        bodyStack.addArrangedSubview(klineSidebar)

        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: safeContentView.topAnchor),
            headerBar.leadingAnchor.constraint(equalTo: safeContentView.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: safeContentView.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 36),

            headerInfoRow.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            headerInfoRow.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -12),
            headerInfoRow.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            crosshairInfoLbl.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            crosshairInfoLbl.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -12),
            crosshairInfoLbl.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            closeBtn.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            closeBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            closeBtn.widthAnchor.constraint(equalToConstant: 34),
            closeBtn.heightAnchor.constraint(equalToConstant: 34),

            headerSep.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            headerSep.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            headerSep.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),
            headerSep.heightAnchor.constraint(equalToConstant: 0.5),

            periodScroll.topAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: 6),
            periodScroll.leadingAnchor.constraint(equalTo: safeContentView.leadingAnchor),
            periodScroll.trailingAnchor.constraint(equalTo: safeContentView.trailingAnchor),
            periodScroll.heightAnchor.constraint(equalToConstant: 28),

            periodStack.topAnchor.constraint(equalTo: periodScroll.topAnchor),
            periodStack.leadingAnchor.constraint(equalTo: periodScroll.leadingAnchor),
            periodStack.trailingAnchor.constraint(equalTo: periodScroll.trailingAnchor),
            periodStack.bottomAnchor.constraint(equalTo: periodScroll.bottomAnchor),
            periodStack.heightAnchor.constraint(equalTo: periodScroll.heightAnchor),

            bodyStack.topAnchor.constraint(equalTo: periodScroll.bottomAnchor, constant: 4),
            bodyStack.leadingAnchor.constraint(equalTo: safeContentView.leadingAnchor),
            bodyStack.trailingAnchor.constraint(equalTo: safeContentView.trailingAnchor),
            bodyStack.bottomAnchor.constraint(equalTo: safeContentView.bottomAnchor),
        ])
    }

    private func setupChartArea() {
        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 2
        vStack.translatesAutoresizingMaskIntoConstraints = false
        chartContainer.addSubview(vStack)

        // K线指标图例行
        legendRow.axis = .horizontal
        legendRow.spacing = 6
        legendRow.alignment = .center
        legendRow.isHidden = true

        legendBadgeLbl.font = .systemFont(ofSize: 10.5, weight: .semibold)
        legendBadgeLbl.textColor = .label
        legendBadgeLbl.backgroundColor = MarketTheme.softFill
        legendBadgeLbl.layer.cornerRadius = 8
        legendBadgeLbl.clipsToBounds = true
        legendBadgeLbl.textAlignment = .center
        legendBadgeLbl.setContentHuggingPriority(.required, for: .horizontal)

        legendDetailLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        legendDetailLbl.lineBreakMode = .byTruncatingTail

        legendRow.addArrangedSubview(legendBadgeLbl)
        legendRow.addArrangedSubview(legendDetailLbl)
        legendRow.addArrangedSubview(UIView())
        legendRow.heightAnchor.constraint(equalToConstant: 18).isActive = true
        vStack.addArrangedSubview(legendRow)

        // 主图（横屏显示 76 根 K 线，空间更舒展）
        mainChart.visibleCandleCount = 76
        mainChart.mainIndicator = currentMainInd
        mainChart.settings = chartSettings
        mainChart.setContentHuggingPriority(.defaultLow, for: .vertical)

        chartSpinner.color = MarketTheme.primaryColor
        chartSpinner.hidesWhenStopped = true
        chartSpinner.translatesAutoresizingMaskIntoConstraints = false
        mainChart.addSubview(chartSpinner)
        NSLayoutConstraint.activate([
            chartSpinner.centerXAnchor.constraint(equalTo: mainChart.centerXAnchor),
            chartSpinner.centerYAnchor.constraint(equalTo: mainChart.centerYAnchor),
        ])
        vStack.addArrangedSubview(mainChart)

        // 时间轴 + 十字星时间胶囊
        timeAxisView.heightAnchor.constraint(equalToConstant: 16).isActive = true
        timeAxisStack.axis = .horizontal
        timeAxisStack.distribution = .equalSpacing
        timeAxisStack.alignment = .center
        timeAxisStack.translatesAutoresizingMaskIntoConstraints = false
        timeAxisView.addSubview(timeAxisStack)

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
            crosshairTimePill.heightAnchor.constraint(equalToConstant: 15),
        ])
        vStack.addArrangedSubview(timeAxisView)

        // 副图标题栏（成交量 / 指标名 + 数值）
        subBar.axis = .horizontal
        subBar.spacing = 6
        subBar.alignment = .center
        subBar.heightAnchor.constraint(equalToConstant: 20).isActive = true

        subTitlePill.text = " 成交量 "
        subTitlePill.font = .systemFont(ofSize: 10.5, weight: .semibold)
        subTitlePill.textColor = .label
        subTitlePill.backgroundColor = MarketTheme.softFill
        subTitlePill.layer.cornerRadius = 9
        subTitlePill.clipsToBounds = true
        subTitlePill.setContentHuggingPriority(.required, for: .horizontal)

        subValueLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        subValueLbl.textColor = .secondaryLabel

        subBar.addArrangedSubview(subTitlePill)
        subBar.addArrangedSubview(subValueLbl)
        subBar.addArrangedSubview(UIView())
        vStack.addArrangedSubview(subBar)

        // 副图
        subChart.indicator = currentSubInd
        vStack.addArrangedSubview(subChart)

        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: chartContainer.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: chartContainer.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: chartContainer.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: chartContainer.bottomAnchor),

            // 主图与副图保持约 2.6 : 1 的视觉比例
            subChart.heightAnchor.constraint(equalTo: mainChart.heightAnchor, multiplier: 0.36),
        ])
    }

    private func setupOrderBookPanel() {
        orderBookPanel.translatesAutoresizingMaskIntoConstraints = false
        orderBookPanel.widthAnchor.constraint(equalToConstant: 154).isActive = true

        let leftSep = UIView()
        leftSep.backgroundColor = UIColor.separator
        leftSep.translatesAutoresizingMaskIntoConstraints = false
        orderBookPanel.addSubview(leftSep)

        // 顶部“五档”标题
        orderBookHeaderLbl.text = "五档"
        orderBookHeaderLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        orderBookHeaderLbl.textColor = .label
        orderBookHeaderLbl.textAlignment = .center
        orderBookHeaderLbl.translatesAutoresizingMaskIntoConstraints = false
        orderBookPanel.addSubview(orderBookHeaderLbl)

        orderBookHeaderLine.backgroundColor = .label
        orderBookHeaderLine.layer.cornerRadius = 1
        orderBookHeaderLine.translatesAutoresizingMaskIntoConstraints = false
        orderBookPanel.addSubview(orderBookHeaderLine)

        let bodyV = UIStackView()
        bodyV.axis = .vertical
        bodyV.spacing = 6
        bodyV.translatesAutoresizingMaskIntoConstraints = false
        orderBookPanel.addSubview(bodyV)

        asksStack.axis = .vertical
        asksStack.distribution = .fillEqually
        asksStack.spacing = 2

        bidsStack.axis = .vertical
        bidsStack.distribution = .fillEqually
        bidsStack.spacing = 2

        for i in (1 ... 5).reversed() {
            let (row, refs) = makeOrderBookRow(title: "卖\(i)")
            askRows.append(refs)
            asksStack.addArrangedSubview(row)
        }

        let midSep = UIView()
        midSep.backgroundColor = UIColor.separator
        midSep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true

        for i in 1 ... 5 {
            let (row, refs) = makeOrderBookRow(title: "买\(i)")
            bidRows.append(refs)
            bidsStack.addArrangedSubview(row)
        }

        bodyV.addArrangedSubview(asksStack)
        bodyV.addArrangedSubview(midSep)
        bodyV.addArrangedSubview(bidsStack)

        NSLayoutConstraint.activate([
            leftSep.leadingAnchor.constraint(equalTo: orderBookPanel.leadingAnchor),
            leftSep.topAnchor.constraint(equalTo: orderBookPanel.topAnchor, constant: 4),
            leftSep.bottomAnchor.constraint(equalTo: orderBookPanel.bottomAnchor, constant: -4),
            leftSep.widthAnchor.constraint(equalToConstant: 0.5),

            orderBookHeaderLbl.topAnchor.constraint(equalTo: orderBookPanel.topAnchor, constant: 2),
            orderBookHeaderLbl.leadingAnchor.constraint(equalTo: orderBookPanel.leadingAnchor, constant: 10),

            orderBookHeaderLine.topAnchor.constraint(equalTo: orderBookHeaderLbl.bottomAnchor, constant: 2),
            orderBookHeaderLine.centerXAnchor.constraint(equalTo: orderBookHeaderLbl.centerXAnchor),
            orderBookHeaderLine.widthAnchor.constraint(equalToConstant: 18),
            orderBookHeaderLine.heightAnchor.constraint(equalToConstant: 2),

            bodyV.topAnchor.constraint(equalTo: orderBookHeaderLine.bottomAnchor, constant: 8),
            bodyV.leadingAnchor.constraint(equalTo: orderBookPanel.leadingAnchor, constant: 10),
            bodyV.trailingAnchor.constraint(equalTo: orderBookPanel.trailingAnchor, constant: -2),
            bodyV.bottomAnchor.constraint(equalTo: orderBookPanel.bottomAnchor, constant: -4),

            asksStack.heightAnchor.constraint(equalTo: bidsStack.heightAnchor),
        ])
    }

    private func makeOrderBookRow(title: String) -> (UIStackView, (title: UILabel, price: UILabel, hands: UILabel)) {
        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 11, weight: .regular)
        tLbl.textColor = .secondaryLabel
        tLbl.widthAnchor.constraint(equalToConstant: 28).isActive = true

        let pLbl = UILabel()
        pLbl.text = "--"
        pLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        pLbl.textColor = .label
        pLbl.textAlignment = .right

        let hLbl = UILabel()
        hLbl.text = "--"
        hLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        hLbl.textColor = .label
        hLbl.textAlignment = .right
        hLbl.widthAnchor.constraint(equalToConstant: 46).isActive = true

        let row = UIStackView(arrangedSubviews: [tLbl, pLbl, hLbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 4
        return (row, (tLbl, pLbl, hLbl))
    }

    private func setupKlineSidebar() {
        klineSidebar.translatesAutoresizingMaskIntoConstraints = false
        klineSidebar.widthAnchor.constraint(equalToConstant: 66).isActive = true
        klineSidebar.backgroundColor = MarketTheme.softFill
        klineSidebar.layer.cornerRadius = 10
        klineSidebar.clipsToBounds = true

        klineSidebarScroll.showsVerticalScrollIndicator = false
        klineSidebarScroll.translatesAutoresizingMaskIntoConstraints = false
        klineSidebar.addSubview(klineSidebarScroll)

        klineSidebarStack.axis = .vertical
        klineSidebarStack.alignment = .fill
        klineSidebarStack.spacing = 2
        klineSidebarStack.translatesAutoresizingMaskIntoConstraints = false
        klineSidebarScroll.addSubview(klineSidebarStack)

        // 1. 复权切换
        for adj in [StockAdjustType.none, StockAdjustType.qfq] {
            let btn = makeSidebarButton(title: adj.title) { [weak self] in
                self?.selectAdjustType(adj)
            }
            adjustButtons.append((adj, btn))
            klineSidebarStack.addArrangedSubview(btn)
        }
        klineSidebarStack.addArrangedSubview(makeSidebarDivider())

        // 2. 主图指标
        for ind in StockMainIndicator.allCases {
            let btn = makeSidebarButton(title: ind.rawValue) { [weak self] in
                self?.selectMainIndicator(ind)
            }
            mainIndButtons.append((ind, btn))
            klineSidebarStack.addArrangedSubview(btn)
        }
        klineSidebarStack.addArrangedSubview(makeSidebarDivider())

        // 3. 副图指标（成交量 / KDJ / MACD / RSI / WR / DMI / CCI / BIAS）
        for ind in StockSubIndicator.fullscreenSidebarCases {
            let btn = makeSidebarButton(title: ind.rawValue) { [weak self] in
                self?.selectSubIndicator(ind)
            }
            subIndButtons.append((ind, btn))
            klineSidebarStack.addArrangedSubview(btn)
        }

        NSLayoutConstraint.activate([
            klineSidebarScroll.topAnchor.constraint(equalTo: klineSidebar.topAnchor, constant: 4),
            klineSidebarScroll.leadingAnchor.constraint(equalTo: klineSidebar.leadingAnchor),
            klineSidebarScroll.trailingAnchor.constraint(equalTo: klineSidebar.trailingAnchor),
            klineSidebarScroll.bottomAnchor.constraint(equalTo: klineSidebar.bottomAnchor, constant: -4),

            klineSidebarStack.topAnchor.constraint(equalTo: klineSidebarScroll.topAnchor),
            klineSidebarStack.leadingAnchor.constraint(equalTo: klineSidebarScroll.leadingAnchor),
            klineSidebarStack.trailingAnchor.constraint(equalTo: klineSidebarScroll.trailingAnchor),
            klineSidebarStack.bottomAnchor.constraint(equalTo: klineSidebarScroll.bottomAnchor),
            klineSidebarStack.widthAnchor.constraint(equalTo: klineSidebarScroll.widthAnchor),
        ])

        refreshSidebarStyles()
    }

    private func makeSidebarButton(title: String, action: @escaping () -> Void) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12, weight: .regular)
        btn.heightAnchor.constraint(equalToConstant: 32).isActive = true
        btn.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return btn
    }

    private func makeSidebarDivider() -> UIView {
        let container = UIView()
        container.heightAnchor.constraint(equalToConstant: 9).isActive = true
        let line = UIView()
        line.backgroundColor = UIColor.separator
        line.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(line)
        NSLayoutConstraint.activate([
            line.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            line.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 10),
            line.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -10),
            line.heightAnchor.constraint(equalToConstant: 0.5),
        ])
        return container
    }

    private func refreshSidebarStyles() {
        for item in adjustButtons {
            let active = item.type == chartSettings.adjustType
            item.btn.setTitleColor(active ? .label : .secondaryLabel, for: .normal)
            item.btn.titleLabel?.font = .systemFont(ofSize: 12, weight: active ? .bold : .regular)
        }
        for item in mainIndButtons {
            let active = item.ind == currentMainInd
            item.btn.setTitleColor(active ? .label : .secondaryLabel, for: .normal)
            item.btn.titleLabel?.font = .systemFont(ofSize: 12, weight: active ? .bold : .regular)
        }
        for item in subIndButtons {
            let active = item.ind == currentSubInd
            item.btn.setTitleColor(active ? .label : .secondaryLabel, for: .normal)
            item.btn.titleLabel?.font = .systemFont(ofSize: 12, weight: active ? .bold : .regular)
        }
    }

    // MARK: - 交互绑定

    private func wireChartCallbacks() {
        mainChart.onCrosshairChanged = { [weak self] idx, candle, ratio in
            self?.handleCrosshairUpdate(index: idx, candle: candle, ratio: ratio)
        }
        mainChart.onVisibleRangeChanged = { [weak self] range in
            guard let self else { return }
            self.subChart.visibleRange = range
            if !self.currentPeriod.isIntraday, range.lowerBound < range.upperBound, range.upperBound <= self.currentCandles.count {
                let first = self.currentCandles[range.lowerBound].date
                let mid = self.currentCandles[(range.lowerBound + range.upperBound - 1) / 2].date
                let last = self.currentCandles[range.upperBound - 1].date
                self.updateTimeAxisLabels([first, mid, last])
            }
        }
    }

    @objc private func closeTapped() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        onDismissState?(currentPeriod, currentMainInd, currentSubInd, chartSettings)
        dismiss(animated: true)
    }

    @objc private func periodTapped(_ sender: UIButton) {
        let all = StockDetailChartPeriod.allCases
        guard sender.tag < all.count else { return }
        applyPeriodUI(all[sender.tag], shouldReload: true)
    }

    private func selectAdjustType(_ type: StockAdjustType) {
        guard chartSettings.adjustType != type else { return }
        chartSettings.adjustType = type
        mainChart.settings = chartSettings
        refreshSidebarStyles()
        if !currentPeriod.isIntraday {
            loadChartData()
        }
    }

    private func selectMainIndicator(_ ind: StockMainIndicator) {
        currentMainInd = ind
        mainChart.mainIndicator = ind
        refreshSidebarStyles()
        updateLegendText()
    }

    private func selectSubIndicator(_ ind: StockSubIndicator) {
        currentSubInd = ind
        subChart.indicator = ind
        subTitlePill.text = " \(ind.rawValue) "
        refreshSidebarStyles()
        updateLatestSubValueText()
    }

    private func applyPeriodUI(_ period: StockDetailChartPeriod, shouldReload: Bool) {
        currentPeriod = period
        mainChart.clearCrosshair()
        headerInfoRow.isHidden = false
        crosshairInfoLbl.isHidden = true
        crosshairTimePill.isHidden = true
        subChart.crosshairRatio = nil

        let all = StockDetailChartPeriod.allCases
        for (i, btn) in periodButtons.enumerated() {
            StockDetailUI.stylePill(btn, active: all[i] == period)
        }

        // 右侧面板根据周期切换：分时=五档，五日=全宽隐藏，K线=指标侧栏
        orderBookPanel.isHidden = period != .min
        klineSidebar.isHidden = period.isIntraday
        legendRow.isHidden = period.isIntraday

        if period.isIntraday {
            subChart.indicator = .volume
            subTitlePill.text = " 成交量 "
        } else {
            subChart.indicator = currentSubInd
            subTitlePill.text = " \(currentSubInd.rawValue) "
        }

        mainChart.period = period
        subChart.isIntradayMin = period.isIntraday
        refreshSidebarStyles()

        if shouldReload {
            loadChartData()
        }
    }

    // MARK: - 头部与五档渲染

    private func renderHeader() {
        stockNameLbl.text = quote.name
        priceLbl.text = quote.formattedPrice
        priceLbl.textColor = MarketTheme.changeColor(for: quote.changePercent)

        let volText = pankou?.volumeText ?? "--"
        let volAttr = NSMutableAttributedString(
            string: "成交量 ",
            attributes: [.foregroundColor: UIColor.secondaryLabel, .font: UIFont.systemFont(ofSize: 12.5)]
        )
        volAttr.append(NSAttributedString(
            string: volText,
            attributes: [.foregroundColor: UIColor.label, .font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold)]
        ))
        volumeInfoLbl.attributedText = volAttr

        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        let timeStr = df.string(from: Date())
        let timeAttr = NSMutableAttributedString(
            string: "时间 ",
            attributes: [.foregroundColor: UIColor.secondaryLabel, .font: UIFont.systemFont(ofSize: 12.5)]
        )
        timeAttr.append(NSAttributedString(
            string: timeStr,
            attributes: [.foregroundColor: UIColor.label, .font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .semibold)]
        ))
        timeInfoLbl.attributedText = timeAttr
    }

    private func renderOrderBook() {
        let prev = pankou?.prevClose ?? quote.prevClose
        let decimals = quote.priceDecimals
        let asks = pankou?.asks ?? []
        let bids = pankou?.bids ?? []

        // asks[0] = 卖1 ... asks[4] = 卖5，界面自上而下展示 卖5 -> 卖1
        for i in 0 ..< 5 {
            let levelIdx = 4 - i
            let row = askRows[i]
            if levelIdx < asks.count, asks[levelIdx].price > 0 {
                let lv = asks[levelIdx]
                row.price.text = String(format: "%.\(decimals)f", lv.price)
                row.price.textColor = MarketTheme.changeColor(for: lv.price - prev)
                row.hands.text = "\(lv.hands)"
            } else {
                row.price.text = "--"
                row.price.textColor = .secondaryLabel
                row.hands.text = "--"
            }
        }

        for i in 0 ..< 5 {
            let row = bidRows[i]
            if i < bids.count, bids[i].price > 0 {
                let lv = bids[i]
                row.price.text = String(format: "%.\(decimals)f", lv.price)
                row.price.textColor = MarketTheme.changeColor(for: lv.price - prev)
                row.hands.text = "\(lv.hands)"
            } else {
                row.price.text = "--"
                row.price.textColor = .secondaryLabel
                row.hands.text = "--"
            }
        }
    }

    // MARK: - 十字星与图例更新

    private func handleCrosshairUpdate(index: Int?, candle: MarketCandle?, ratio: CGFloat?) {
        guard let idx = index, let c = candle, let r = ratio else {
            headerInfoRow.isHidden = false
            crosshairInfoLbl.isHidden = true
            crosshairTimePill.isHidden = true
            subChart.crosshairRatio = nil
            updateLatestSubValueText()
            return
        }

        headerInfoRow.isHidden = true
        crosshairInfoLbl.isHidden = false
        subChart.crosshairRatio = r

        let volStr = c.volume >= 10000
            ? String(format: "%.2f万手", c.volume / 10000.0)
            : String(format: "%.0f手", c.volume)
        subValueLbl.text = volStr

        let grayAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]
        let blackAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: UIColor.label,
        ]
        func colorAttrs(_ v: Double) -> [NSAttributedString.Key: Any] {
            [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: MarketTheme.changeColor(for: v),
            ]
        }

        let attr = NSMutableAttributedString()
        attr.append(NSAttributedString(string: "\(c.date)   ", attributes: grayAttrs))
        if currentPeriod.isIntraday {
            let base = mainChart.prevClose > 0 ? mainChart.prevClose : (quote.prevClose > 0 ? quote.prevClose : c.open)
            let diff = c.close - base
            let pct = base > 0 ? (diff / base) * 100.0 : 0
            attr.append(NSAttributedString(string: "价 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: String(format: "%.2f   ", c.close), attributes: colorAttrs(diff)))
            attr.append(NSAttributedString(string: "幅 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: "\(MarketTheme.formatPercent(pct))   ", attributes: colorAttrs(diff)))
            attr.append(NSAttributedString(string: "额 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: "\(MarketTheme.formatSigned(diff))   ", attributes: colorAttrs(diff)))
            attr.append(NSAttributedString(string: "量 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: volStr, attributes: blackAttrs))
        } else {
            let prev = idx > 0 ? currentCandles[idx - 1].close : c.open
            let diff = c.close - prev
            let pct = prev > 0 ? (diff / prev) * 100.0 : 0
            attr.append(NSAttributedString(string: "开 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: String(format: "%.2f  ", c.open), attributes: colorAttrs(c.open - prev)))
            attr.append(NSAttributedString(string: "高 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: String(format: "%.2f  ", c.high), attributes: colorAttrs(c.high - prev)))
            attr.append(NSAttributedString(string: "低 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: String(format: "%.2f  ", c.low), attributes: colorAttrs(c.low - prev)))
            attr.append(NSAttributedString(string: "收 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: String(format: "%.2f  ", c.close), attributes: colorAttrs(diff)))
            attr.append(NSAttributedString(string: "幅 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: "\(MarketTheme.formatPercent(pct))  ", attributes: colorAttrs(diff)))
            attr.append(NSAttributedString(string: "量 ", attributes: grayAttrs))
            attr.append(NSAttributedString(string: volStr, attributes: blackAttrs))
        }
        crosshairInfoLbl.attributedText = attr

        crosshairTimePill.text = " \(c.date) "
        crosshairTimePill.isHidden = false
        let rawX = r * timeAxisView.bounds.width
        let clampedX = max(34, min(max(34, timeAxisView.bounds.width - 34), rawX))
        crosshairTimeCenterX.constant = clampedX
    }

    private func updateLatestSubValueText() {
        guard let lastVol = currentCandles.last?.volume else {
            subValueLbl.text = ""
            return
        }
        if currentPeriod.isIntraday || currentSubInd == .volume {
            subValueLbl.text = lastVol >= 10000
                ? String(format: "%.2f万手", lastVol / 10000.0)
                : String(format: "%.0f手", lastVol)
        } else {
            subValueLbl.text = currentSubInd.rawValue
        }
    }

    private func updateLegendText() {
        updateLatestSubValueText()
        guard !currentPeriod.isIntraday, !currentCandles.isEmpty else { return }
        legendBadgeLbl.text = " \(currentMainInd.rawValue) "
        let closes = currentCandles.map(\.close)
        let attr = NSMutableAttributedString()
        let font = UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        switch currentMainInd {
        case .ma:
            let m5 = (StockDetailMainChartView.sma(closes, period: 5).last ?? nil) ?? quote.price
            let m10 = (StockDetailMainChartView.sma(closes, period: 10).last ?? nil) ?? quote.price
            let m20 = (StockDetailMainChartView.sma(closes, period: 20).last ?? nil) ?? quote.price
            attr.append(NSAttributedString(string: String(format: "MA5:%.2f  ", m5), attributes: [.font: font, .foregroundColor: UIColor.systemPurple]))
            attr.append(NSAttributedString(string: String(format: "MA10:%.2f  ", m10), attributes: [.font: font, .foregroundColor: UIColor.systemOrange]))
            attr.append(NSAttributedString(string: String(format: "MA20:%.2f", m20), attributes: [.font: font, .foregroundColor: MarketTheme.primaryColor]))
        case .ema:
            let e5 = (StockDetailMainChartView.ema(closes, period: 5).last ?? nil) ?? quote.price
            let e10 = (StockDetailMainChartView.ema(closes, period: 10).last ?? nil) ?? quote.price
            attr.append(NSAttributedString(string: String(format: "EMA5:%.2f  ", e5), attributes: [.font: font, .foregroundColor: UIColor.systemPurple]))
            attr.append(NSAttributedString(string: String(format: "EMA10:%.2f", e10), attributes: [.font: font, .foregroundColor: UIColor.systemOrange]))
        case .boll:
            let (u, m, l) = StockDetailMainChartView.boll(closes, period: 20)
            let uv = (u.last ?? nil) ?? quote.price
            let mv = (m.last ?? nil) ?? quote.price
            let lv = (l.last ?? nil) ?? quote.price
            attr.append(NSAttributedString(string: String(format: "UP:%.2f  ", uv), attributes: [.font: font, .foregroundColor: UIColor.systemOrange]))
            attr.append(NSAttributedString(string: String(format: "MID:%.2f  ", mv), attributes: [.font: font, .foregroundColor: MarketTheme.primaryColor]))
            attr.append(NSAttributedString(string: String(format: "DN:%.2f", lv), attributes: [.font: font, .foregroundColor: UIColor.systemPurple]))
        }
        legendDetailLbl.attributedText = attr
    }

    private func updateTimeAxisLabels(_ labels: [String]) {
        timeAxisStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        timeAxisStack.distribution = labels.count >= 4 ? .fillEqually : .equalSpacing
        for (i, text) in labels.enumerated() {
            let l = UILabel()
            l.text = text
            l.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
            l.textColor = .secondaryLabel
            if labels.count >= 4 {
                l.textAlignment = .center
            } else {
                l.textAlignment = i == 0 ? .left : (i == labels.count - 1 ? .right : .center)
            }
            timeAxisStack.addArrangedSubview(l)
        }
    }

    // MARK: - 数据拉取与定时刷新

    private func loadChartData() {
        let reqPeriod = currentPeriod
        mainChart.candles = []
        subChart.candles = []
        legendDetailLbl.text = ""
        chartSpinner.startAnimating()

        if reqPeriod.isIntraday {
            StockDetailService.shared.fetchIntradaySeries(for: quote, isFiveDay: reqPeriod == .fiveDay) { [weak self] res in
                guard let self, self.currentPeriod == reqPeriod else { return }
                self.chartSpinner.stopAnimating()
                self.currentCandles = res.candles
                self.mainChart.intradayTotalSlots = res.totalSlots
                self.subChart.intradayTotalSlots = res.totalSlots
                self.subChart.isIntradayMin = true
                self.mainChart.prevClose = res.prevClose > 0 ? res.prevClose : self.quote.prevClose
                self.mainChart.candles = res.candles
                self.subChart.candles = res.candles
                self.updateLegendText()
                if !res.axisLabels.isEmpty {
                    self.updateTimeAxisLabels(res.axisLabels)
                }
            }
        } else {
            StockDetailService.shared.fetchChartCandles(for: quote, period: reqPeriod, adjust: chartSettings.adjustType) { [weak self] candles in
                guard let self, self.currentPeriod == reqPeriod else { return }
                self.chartSpinner.stopAnimating()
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

    private func startLiveTimer() {
        refreshTimer?.invalidate()
        let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self, self.view.window != nil, self.quote.region.isTradingNow() else { return }
            self.refreshLiveData()
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    private func refreshLiveData() {
        guard !isRefreshingLive else { return }
        isRefreshingLive = true
        MarketService.shared.fetchLiveQuotes(for: [quote]) { [weak self] updated in
            guard let self else { return }
            self.isRefreshingLive = false
            if let latest = updated.first {
                self.quote = latest
                self.renderHeader()
            }
        }
        StockDetailService.shared.fetchPankouDetail(for: quote) { [weak self] detail in
            guard let self, detail.isLive else { return }
            self.pankou = detail
            self.renderHeader()
            self.renderOrderBook()
        }
        if currentPeriod.isIntraday, mainChart.selectedIndex == nil {
            let reqPeriod = currentPeriod
            StockDetailService.shared.fetchIntradaySeries(for: quote, isFiveDay: reqPeriod == .fiveDay) { [weak self] res in
                guard let self, self.currentPeriod == reqPeriod, self.mainChart.selectedIndex == nil, !res.candles.isEmpty else { return }
                self.currentCandles = res.candles
                self.mainChart.intradayTotalSlots = res.totalSlots
                self.subChart.intradayTotalSlots = res.totalSlots
                self.mainChart.prevClose = res.prevClose > 0 ? res.prevClose : self.quote.prevClose
                self.mainChart.candles = res.candles
                self.subChart.candles = res.candles
                self.updateLatestSubValueText()
            }
        }
    }
}
