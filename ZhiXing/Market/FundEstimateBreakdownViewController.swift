//
//  FundEstimateBreakdownViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/29.
//

import UIKit

/// 基金持仓「今日预估明细」页面
/// - 列表视图（图 1 / 图 2）：支持「盈亏排序 ▲▼」升/降序切换，点击单条直达基金详情
/// - 矩形树图热力图视图（图 3）：Squarified Treemap 算法按预估盈亏绝对值占比划分色块面积，支持点击直达基金详情
/// - 完整兼容浅色模式、深色模式、实体 UI 与液态玻璃 UI，自动跟随全局主题色与红涨绿跌配色
final class FundEstimateBreakdownViewController: UIViewController {
    struct Item {
        let quote: MarketQuote
        let amount: Double
        let estPct: Double?
        let estProfit: Double?
        let tagText: String
    }

    private enum DisplayMode {
        case list
        case treemap
    }

    private var items: [Item] = []
    private var displayMode: DisplayMode = .list
    private var sortDescending = true

    // MARK: - 全屏主题色从上到下渐变背景与顶部导航

    private let fullPageGradientView = UIView()
    private let fullPageGradient = CAGradientLayer()
    private let navRow = UIView()
    private let backButton = UIButton(type: .system)
    private let navTitleLabel = UILabel()

    // MARK: - 主滚动区

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    // 顶部总预估摘要条
    private let heroCard = UIView()
    private let heroValueLabel = UILabel()
    private let heroPctPill = UILabel()
    private let heroStatsLabel = UILabel()

    // 明细主卡片（表头 + 列表 / 热力图）
    private let detailCard = UIView()
    private let cardTitleLabel = UILabel()
    private let cardDateLabel = UILabel()
    private let sortButton = UIControl()
    private let sortLabel = UILabel()
    private let sortUpArrow = UIImageView()
    private let sortDownArrow = UIImageView()

    private let modeSwitchPill = UIView()
    private let listModeBtn = UIButton(type: .system)
    private let treemapModeBtn = UIButton(type: .system)

    private let listStack = UIStackView()
    private let treemapContainer = UIView()
    private let treemapView = FundEstimateTreemapView()
    private let treemapLegendLabel = UILabel()
    private let footerLabel = UILabel()

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    init(initialItems: [Item] = []) {
        items = initialItems
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view)

        setupLayout()
        if items.isEmpty {
            reloadItemsFromStore()
        }
        applyThemeAndGlassChrome()
        renderAll()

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
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStoreChanged),
            name: MarketStore.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent {
            navigationController?.setNavigationBarHidden(true, animated: animated)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        fullPageGradient.frame = fullPageGradientView.bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyThemeAndGlassChrome()
            renderAll()
        }
    }

    // MARK: - 布局搭建

    private func setupLayout() {
        // 全屏主题色（与基金持仓页同色）从上到下平滑渐变背景
        fullPageGradientView.isUserInteractionEnabled = false
        fullPageGradientView.translatesAutoresizingMaskIntoConstraints = false
        fullPageGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        fullPageGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        fullPageGradientView.layer.addSublayer(fullPageGradient)
        view.addSubview(fullPageGradientView)

        // 顶部导航栏
        navRow.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navRow)

        backButton.setImage(
            UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)),
            for: .normal
        )
        backButton.tintColor = .white
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)

        navTitleLabel.text = "今日预估明细"
        navTitleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        navTitleLabel.textColor = .white
        navTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        navRow.addSubview(backButton)
        navRow.addSubview(navTitleLabel)

        // 主滚动区
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        setupHeroCard()
        setupDetailCard()

        footerLabel.text = "没有更多了~"
        footerLabel.font = .systemFont(ofSize: 12)
        footerLabel.textColor = .tertiaryLabel
        footerLabel.textAlignment = .center

        contentStack.addArrangedSubview(heroCard)
        contentStack.addArrangedSubview(detailCard)
        contentStack.addArrangedSubview(footerLabel)
        contentStack.setCustomSpacing(16, after: detailCard)

        NSLayoutConstraint.activate([
            fullPageGradientView.topAnchor.constraint(equalTo: view.topAnchor),
            fullPageGradientView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            fullPageGradientView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            fullPageGradientView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            navRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            navRow.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            navRow.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            navRow.heightAnchor.constraint(equalToConstant: 44),

            backButton.leadingAnchor.constraint(equalTo: navRow.leadingAnchor, constant: 10),
            backButton.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            backButton.widthAnchor.constraint(equalToConstant: 36),
            backButton.heightAnchor.constraint(equalToConstant: 36),

            navTitleLabel.centerXAnchor.constraint(equalTo: navRow.centerXAnchor),
            navTitleLabel.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),

            scrollView.topAnchor.constraint(equalTo: navRow.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 6),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
        ])
    }

    private func setupHeroCard() {
        heroCard.backgroundColor = .clear

        let capLbl = UILabel()
        capLbl.text = "今日预估总盈亏 (元)"
        capLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        capLbl.textColor = UIColor.white.withAlphaComponent(0.84)

        heroValueLabel.font = .monospacedDigitSystemFont(ofSize: 30, weight: .heavy)
        heroValueLabel.textColor = .white

        heroPctPill.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        heroPctPill.textColor = .white
        heroPctPill.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        heroPctPill.layer.cornerRadius = 10
        heroPctPill.clipsToBounds = true
        heroPctPill.heightAnchor.constraint(equalToConstant: 21).isActive = true

        let numRow = UIStackView(arrangedSubviews: [heroValueLabel, heroPctPill, UIView()])
        numRow.axis = .horizontal
        numRow.alignment = .center
        numRow.spacing = 8

        heroStatsLabel.font = .systemFont(ofSize: 12, weight: .regular)
        heroStatsLabel.textColor = UIColor.white.withAlphaComponent(0.86)

        let stack = UIStackView(arrangedSubviews: [capLbl, numRow, heroStatsLabel])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        heroCard.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: heroCard.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: heroCard.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: heroCard.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: heroCard.trailingAnchor, constant: -8),
        ])
    }

    private func setupDetailCard() {
        detailCard.layer.cornerRadius = 18
        detailCard.layer.cornerCurve = .continuous
        detailCard.clipsToBounds = false
        detailCard.layer.borderWidth = 0.5
        detailCard.layer.shadowColor = UIColor.black.cgColor
        detailCard.layer.shadowOpacity = 0.04
        detailCard.layer.shadowRadius = 10
        detailCard.layer.shadowOffset = CGSize(width: 0, height: 3)

        cardTitleLabel.text = "今日预估明细"
        cardTitleLabel.font = .systemFont(ofSize: 16, weight: .bold)
        cardTitleLabel.textColor = .label

        let df = DateFormatter()
        df.dateFormat = "yyyy.MM.dd"
        cardDateLabel.text = "(\(df.string(from: Date())))"
        cardDateLabel.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular)
        cardDateLabel.textColor = .tertiaryLabel

        // 盈亏排序 ▲▼ 按钮
        sortLabel.text = "盈亏排序"
        sortLabel.font = .systemFont(ofSize: 13, weight: .medium)
        sortLabel.textColor = .secondaryLabel
        sortLabel.isUserInteractionEnabled = false

        let arrowCfg = UIImage.SymbolConfiguration(pointSize: 7.5, weight: .bold)
        sortUpArrow.image = UIImage(systemName: "arrowtriangle.up.fill", withConfiguration: arrowCfg)
        sortDownArrow.image = UIImage(systemName: "arrowtriangle.down.fill", withConfiguration: arrowCfg)
        sortUpArrow.isUserInteractionEnabled = false
        sortDownArrow.isUserInteractionEnabled = false

        let arrowsCol = UIStackView(arrangedSubviews: [sortUpArrow, sortDownArrow])
        arrowsCol.axis = .vertical
        arrowsCol.spacing = 1
        arrowsCol.alignment = .center
        arrowsCol.isUserInteractionEnabled = false

        let sortRow = UIStackView(arrangedSubviews: [sortLabel, arrowsCol])
        sortRow.axis = .horizontal
        sortRow.alignment = .center
        sortRow.spacing = 4
        sortRow.isUserInteractionEnabled = false
        sortRow.translatesAutoresizingMaskIntoConstraints = false
        sortButton.addSubview(sortRow)
        NSLayoutConstraint.activate([
            sortRow.topAnchor.constraint(equalTo: sortButton.topAnchor, constant: 4),
            sortRow.bottomAnchor.constraint(equalTo: sortButton.bottomAnchor, constant: -4),
            sortRow.leadingAnchor.constraint(equalTo: sortButton.leadingAnchor, constant: 4),
            sortRow.trailingAnchor.constraint(equalTo: sortButton.trailingAnchor, constant: -4),
        ])
        sortButton.addTarget(self, action: #selector(toggleSortDirection), for: .touchUpInside)

        // 列表 / 热力图 切换胶囊（对齐图 1 & 图 3 右上角双态开关）
        modeSwitchPill.layer.cornerRadius = 14
        modeSwitchPill.layer.cornerCurve = .continuous
        modeSwitchPill.translatesAutoresizingMaskIntoConstraints = false

        let iconCfg = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)
        listModeBtn.setImage(UIImage(systemName: "list.bullet", withConfiguration: iconCfg), for: .normal)
        listModeBtn.layer.cornerRadius = 11.5
        listModeBtn.layer.cornerCurve = .continuous
        listModeBtn.addTarget(self, action: #selector(selectListMode), for: .touchUpInside)

        treemapModeBtn.setImage(UIImage(systemName: "rectangle.grid.2x2.fill", withConfiguration: iconCfg), for: .normal)
        treemapModeBtn.layer.cornerRadius = 11.5
        treemapModeBtn.layer.cornerCurve = .continuous
        treemapModeBtn.addTarget(self, action: #selector(selectTreemapMode), for: .touchUpInside)

        let modeStack = UIStackView(arrangedSubviews: [listModeBtn, treemapModeBtn])
        modeStack.axis = .horizontal
        modeStack.distribution = .fillEqually
        modeStack.spacing = 2
        modeStack.translatesAutoresizingMaskIntoConstraints = false
        modeSwitchPill.addSubview(modeStack)
        NSLayoutConstraint.activate([
            modeSwitchPill.widthAnchor.constraint(equalToConstant: 66),
            modeSwitchPill.heightAnchor.constraint(equalToConstant: 28),
            modeStack.topAnchor.constraint(equalTo: modeSwitchPill.topAnchor, constant: 2.5),
            modeStack.bottomAnchor.constraint(equalTo: modeSwitchPill.bottomAnchor, constant: -2.5),
            modeStack.leadingAnchor.constraint(equalTo: modeSwitchPill.leadingAnchor, constant: 2.5),
            modeStack.trailingAnchor.constraint(equalTo: modeSwitchPill.trailingAnchor, constant: -2.5),
        ])

        let headerRow = UIStackView(arrangedSubviews: [cardTitleLabel, cardDateLabel, UIView(), sortButton, modeSwitchPill])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 6
        headerRow.setCustomSpacing(10, after: sortButton)

        listStack.axis = .vertical
        listStack.spacing = 0

        // 热力图区
        treemapView.translatesAutoresizingMaskIntoConstraints = false
        treemapView.onTapQuote = { [weak self] quote in
            self?.openFundDetail(quote)
        }

        treemapLegendLabel.text = "图表说明：图表最大展示 Top30 的持仓产品，盈亏颜色跟随全局涨跌配色；色块面积大小代表预估盈亏金额的占比大小。"
        treemapLegendLabel.font = .systemFont(ofSize: 11.5)
        treemapLegendLabel.textColor = .tertiaryLabel
        treemapLegendLabel.numberOfLines = 0

        let mapStack = UIStackView(arrangedSubviews: [treemapView, treemapLegendLabel])
        mapStack.axis = .vertical
        mapStack.spacing = 12
        mapStack.translatesAutoresizingMaskIntoConstraints = false
        treemapContainer.addSubview(mapStack)
        NSLayoutConstraint.activate([
            treemapView.heightAnchor.constraint(equalToConstant: 460),
            mapStack.topAnchor.constraint(equalTo: treemapContainer.topAnchor, constant: 4),
            mapStack.bottomAnchor.constraint(equalTo: treemapContainer.bottomAnchor, constant: -4),
            mapStack.leadingAnchor.constraint(equalTo: treemapContainer.leadingAnchor),
            mapStack.trailingAnchor.constraint(equalTo: treemapContainer.trailingAnchor),
        ])

        let cardBody = UIStackView(arrangedSubviews: [headerRow, listStack, treemapContainer])
        cardBody.axis = .vertical
        cardBody.spacing = 10
        cardBody.translatesAutoresizingMaskIntoConstraints = false
        detailCard.addSubview(cardBody)
        NSLayoutConstraint.activate([
            cardBody.topAnchor.constraint(equalTo: detailCard.topAnchor, constant: 14),
            cardBody.bottomAnchor.constraint(equalTo: detailCard.bottomAnchor, constant: -14),
            cardBody.leadingAnchor.constraint(equalTo: detailCard.leadingAnchor, constant: 14),
            cardBody.trailingAnchor.constraint(equalTo: detailCard.trailingAnchor, constant: -14),
        ])
    }

    // MARK: - 数据同步与刷新

    private func reloadItemsFromStore() {
        let holdings = MarketStore.shared.holdings
        let knownQuotes = Dictionary(
            (MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var built: [Item] = []
        for (itemId, h) in holdings where itemId.hasPrefix("fund_") && h.shares > 0 {
            let code = String(itemId.dropFirst(5))
            let q = knownQuotes[itemId] ?? MarketQuote(
                id: itemId, code: code, name: code, shortName: code,
                kind: .fund, region: .fund,
                price: h.costPrice, prevClose: h.costPrice, open: h.costPrice, high: h.costPrice, low: h.costPrice,
                change: 0, changePercent: 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            let nav = MarketFundWatchlistViewController.cachedFundNav(for: code) ?? (q.price > 0 ? q.price : h.costPrice)
            let amt = h.shares * nav
            let est = MarketFundWatchlistViewController.cachedFundEstimate(for: code)
            let estPnl = est.map { amt * ($0.estPct / 100.0) }
            let tag = Self.inferTag(name: q.name, hasEstimate: est != nil)
            built.append(Item(quote: q, amount: amt, estPct: est?.estPct, estProfit: estPnl, tagText: tag))
        }
        items = built
    }

    static func inferTag(name: String, hasEstimate: Bool) -> String {
        if !hasEstimate { return "暂无估值" }
        if name.uppercased().contains("QDII") { return "海外QDII" }
        if name.contains("指数") || name.contains("ETF") || name.contains("联接") { return "指数估值" }
        if name.contains("债") { return "固收稳健" }
        return "实时估值"
    }

    @objc private func handleStoreChanged() {
        reloadItemsFromStore()
        renderAll()
    }

    @objc private func handleAppearanceChanged() {
        applyThemeAndGlassChrome()
        renderAll()
    }

    private func applyThemeAndGlassChrome() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glass = AppGlassTheme.isEnabled
        let primary = AppTheme.primaryColor.resolvedColor(with: traitCollection)

        view.backgroundColor = glass ? AppGlassTheme.pageBackgroundColor : FundSurfaceTheme.pageBackground
        let backdrop = AppGlassTheme.ensureBackdrop(in: view)
        backdrop.isHidden = !glass
        backdrop.refreshAppearance()

        // 整页从上到下以基金持仓同款主题色平滑渐变（不再在 210pt 处硬截断）
        let c0: UIColor
        let c1: UIColor
        let c2: UIColor
        let c3: UIColor
        if glass {
            c0 = primary.withAlphaComponent(isDark ? 0.72 : 0.88)
            c1 = primary.withAlphaComponent(isDark ? 0.36 : 0.44)
            c2 = primary.withAlphaComponent(isDark ? 0.14 : 0.16)
            c3 = primary.withAlphaComponent(isDark ? 0.04 : 0.04)
        } else if isDark {
            c0 = primary.withAlphaComponent(0.86)
            c1 = primary.withAlphaComponent(0.42)
            c2 = primary.withAlphaComponent(0.16)
            c3 = FundSurfaceTheme.pageBackground
        } else {
            c0 = primary
            c1 = primary.withAlphaComponent(0.54)
            c2 = primary.withAlphaComponent(0.18)
            c3 = primary.withAlphaComponent(0.05)
        }
        fullPageGradient.colors = [c0.cgColor, c1.cgColor, c2.cgColor, c3.cgColor]
        fullPageGradient.locations = [0.0, 0.34, 0.72, 1.0]

        // 通透淡化卡片底色，与整页主题渐变背景自然融合
        if glass {
            detailCard.backgroundColor = isDark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.white.withAlphaComponent(0.48)
        } else {
            detailCard.backgroundColor = isDark
                ? UIColor.white.withAlphaComponent(0.09)
                : UIColor.white.withAlphaComponent(0.70)
        }
        detailCard.layer.borderColor = (isDark
            ? UIColor.white.withAlphaComponent(0.14)
            : UIColor.white.withAlphaComponent(0.82)).cgColor

        modeSwitchPill.backgroundColor = isDark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.black.withAlphaComponent(0.06)

        let activeBg: UIColor = isDark
            ? UIColor.white.withAlphaComponent(0.18)
            : UIColor.white.withAlphaComponent(0.78)
        listModeBtn.backgroundColor = displayMode == .list ? activeBg : .clear
        listModeBtn.tintColor = displayMode == .list ? primary : .tertiaryLabel
        treemapModeBtn.backgroundColor = displayMode == .treemap ? activeBg : .clear
        treemapModeBtn.tintColor = displayMode == .treemap ? primary : .tertiaryLabel

        sortUpArrow.tintColor = !sortDescending ? primary : .tertiaryLabel
        sortDownArrow.tintColor = sortDescending ? primary : .tertiaryLabel
    }

    // MARK: - 渲染列表与热力图

    private func renderAll() {
        applyThemeAndGlassChrome()

        // 1. 顶部总预估摘要
        var totalAmount = 0.0
        var totalEstPnl = 0.0
        var upCount = 0
        var downCount = 0
        var flatOrNoneCount = 0
        var hasAnyEst = false

        for item in items {
            totalAmount += item.amount
            if let pnl = item.estProfit {
                hasAnyEst = true
                totalEstPnl += pnl
                if pnl > 0.004 { upCount += 1 }
                else if pnl < -0.004 { downCount += 1 }
                else { flatOrNoneCount += 1 }
            } else {
                flatOrNoneCount += 1
            }
        }

        if hasAnyEst {
            heroValueLabel.text = Self.formatMoney(totalEstPnl, signed: true)
            heroValueLabel.textColor = .white
            let totalPct = totalAmount > 0 ? (totalEstPnl / totalAmount) * 100.0 : 0
            heroPctPill.text = "  \(MarketTheme.formatPercent(totalPct))  "
            heroPctPill.textColor = .white
            heroPctPill.backgroundColor = UIColor.white.withAlphaComponent(0.20)
            heroPctPill.isHidden = false
            let extra = flatOrNoneCount > 0 ? " · \(flatOrNoneCount)只持平/无估值" : ""
            heroStatsLabel.text = "\(upCount)只预估盈利 · \(downCount)只预估回调\(extra)"
        } else {
            heroValueLabel.text = "--"
            heroValueLabel.textColor = .white
            heroPctPill.isHidden = true
            heroStatsLabel.text = "当前持仓暂无可实时估算品种"
        }

        // 2. 控制显示模式
        sortButton.isHidden = (displayMode == .treemap)
        listStack.isHidden = (displayMode != .list)
        treemapContainer.isHidden = (displayMode != .treemap)
        footerLabel.isHidden = (displayMode != .list)

        if displayMode == .list {
            renderList()
        } else {
            renderTreemap()
        }
    }

    private func renderList() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let sorted = items.sorted { a, b in
            switch (a.estProfit, b.estProfit) {
            case let (va?, vb?):
                if abs(va - vb) < 1e-6 { return a.amount > b.amount }
                return sortDescending ? (va > vb) : (va < vb)
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                return a.amount > b.amount
            }
        }

        guard !sorted.isEmpty else {
            let empty = UILabel()
            empty.text = "暂无基金持仓明细"
            empty.font = .systemFont(ofSize: 13.5)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            empty.heightAnchor.constraint(equalToConstant: 80).isActive = true
            listStack.addArrangedSubview(empty)
            return
        }

        for (idx, item) in sorted.enumerated() {
            if idx > 0 {
                let sep = UIView()
                sep.backgroundColor = FundSurfaceTheme.divider
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                listStack.addArrangedSubview(sep)
            }
            listStack.addArrangedSubview(makeListRow(item))
        }
    }

    private func makeListRow(_ item: Item) -> UIView {
        let row = UIControl()
        row.addAction(UIAction { [weak self] _ in
            self?.openFundDetail(item.quote)
        }, for: .touchUpInside)

        let nameLbl = UILabel()
        nameLbl.text = "基金 | \(item.quote.name)"
        nameLbl.font = .systemFont(ofSize: 14, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 2
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let tagLbl = UILabel()
        tagLbl.text = " \(item.tagText) "
        tagLbl.font = .systemFont(ofSize: 10.5, weight: .medium)
        tagLbl.textColor = AppTheme.primaryColor
        tagLbl.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.11)
        tagLbl.layer.cornerRadius = 4
        tagLbl.clipsToBounds = true
        tagLbl.setContentHuggingPriority(.required, for: .horizontal)
        tagLbl.setContentCompressionResistancePriority(.required, for: .horizontal)
        tagLbl.heightAnchor.constraint(equalToConstant: 17).isActive = true

        let pctSubLbl = UILabel()
        if let pct = item.estPct {
            pctSubLbl.text = "\(item.quote.code) · 估值 \(MarketTheme.formatPercent(pct))"
            pctSubLbl.textColor = .secondaryLabel
        } else {
            pctSubLbl.text = "\(item.quote.code) · 暂不支持实时估值"
            pctSubLbl.textColor = .tertiaryLabel
        }
        pctSubLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)

        let subRow = UIStackView(arrangedSubviews: [tagLbl, pctSubLbl, UIView()])
        subRow.axis = .horizontal
        subRow.alignment = .center
        subRow.spacing = 6
        subRow.isUserInteractionEnabled = false

        let leftCol = UIStackView(arrangedSubviews: [nameLbl, subRow])
        leftCol.axis = .vertical
        leftCol.spacing = 5
        leftCol.isUserInteractionEnabled = false
        leftCol.translatesAutoresizingMaskIntoConstraints = false

        let valLbl = UILabel()
        valLbl.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .bold)
        valLbl.textAlignment = .right
        valLbl.setContentHuggingPriority(.required, for: .horizontal)
        valLbl.setContentCompressionResistancePriority(.required, for: .horizontal)
        valLbl.isUserInteractionEnabled = false
        valLbl.translatesAutoresizingMaskIntoConstraints = false
        if let pnl = item.estProfit {
            valLbl.text = Self.formatMoney(pnl, signed: true)
            valLbl.textColor = abs(pnl) < 0.005 ? .secondaryLabel : FundSurfaceTheme.changeColor(for: pnl)
        } else {
            valLbl.text = "--"
            valLbl.textColor = .tertiaryLabel
        }

        row.addSubview(leftCol)
        row.addSubview(valLbl)
        NSLayoutConstraint.activate([
            valLbl.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            valLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            valLbl.widthAnchor.constraint(greaterThanOrEqualToConstant: 72),

            leftCol.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            leftCol.trailingAnchor.constraint(equalTo: valLbl.leadingAnchor, constant: -10),
            leftCol.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
            leftCol.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
        ])
        return row
    }

    private func renderTreemap() {
        let valid = items
            .compactMap { item -> FundEstimateTreemapView.Tile? in
                guard let pnl = item.estProfit, abs(pnl) >= 0.005 else { return nil }
                return FundEstimateTreemapView.Tile(quote: item.quote, estProfit: pnl, estPct: item.estPct ?? 0)
            }
            .sorted { abs($0.estProfit) > abs($1.estProfit) }
        treemapView.configure(tiles: Array(valid.prefix(30)))
    }

    // MARK: - 交互事件

    @objc private func backTapped() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func toggleSortDirection() {
        sortDescending.toggle()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        renderAll()
    }

    @objc private func selectListMode() {
        guard displayMode != .list else { return }
        displayMode = .list
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        renderAll()
    }

    @objc private func selectTreemapMode() {
        guard displayMode != .treemap else { return }
        displayMode = .treemap
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        renderAll()
    }

    private func openFundDetail(_ quote: MarketQuote) {
        let vc = MarketFundDetailViewController(quote: quote)
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    private static func formatMoney(_ value: Double, signed: Bool) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        let s = f.string(from: NSNumber(value: abs(value))) ?? String(format: "%.2f", abs(value))
        guard signed else { return s }
        if value > 0.004 { return "+\(s)" }
        if value < -0.004 { return "-\(s)" }
        return "0.00"
    }
}

// MARK: - 矩形树图热力图视图（Squarified Treemap，对齐图 3）

final class FundEstimateTreemapView: UIView {
    struct Tile {
        let quote: MarketQuote
        let estProfit: Double
        let estPct: Double
    }

    var onTapQuote: ((MarketQuote) -> Void)?

    private var tiles: [Tile] = []
    private var tileViews: [UIControl] = []
    private let emptyLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        emptyLabel.text = "当前暂无可绘制的预估盈亏数据"
        emptyLabel.font = .systemFont(ofSize: 13.5)
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(tiles: [Tile]) {
        self.tiles = tiles
        emptyLabel.isHidden = !tiles.isEmpty
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        rebuildLayout()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            rebuildLayout()
        }
    }

    private func rebuildLayout() {
        tileViews.forEach { $0.removeFromSuperview() }
        tileViews.removeAll()
        guard !tiles.isEmpty, bounds.width > 20, bounds.height > 20 else { return }

        let isDark = traitCollection.userInterfaceStyle == .dark
        // 使用平滑幂次压缩极端贫富差，让 Top1 显眼的同时小色块也清晰可读（对齐支付宝图 3 视觉比例）
        let weights = tiles.map { max(0.35, pow(abs($0.estProfit), 0.68)) }
        let rects = computeSquarifiedRects(weights: weights, in: bounds)
        let gap: CGFloat = 3.0

        for (idx, rect) in rects.enumerated() where idx < tiles.count {
            let tile = tiles[idx]
            let insetRect = rect.insetBy(dx: gap * 0.5, dy: gap * 0.5)
            guard insetRect.width > 8, insetRect.height > 8 else { continue }

            let cell = UIControl(frame: insetRect)
            let baseColor = FundSurfaceTheme.changeColor(for: tile.estProfit)
            cell.backgroundColor = baseColor.withAlphaComponent(isDark ? 0.24 : 0.16)
            cell.layer.cornerRadius = min(8, min(insetRect.width, insetRect.height) * 0.22)
            cell.layer.cornerCurve = .continuous
            cell.layer.borderWidth = 0.6
            cell.layer.borderColor = baseColor.withAlphaComponent(isDark ? 0.36 : 0.22).cgColor
            cell.clipsToBounds = true
            cell.addAction(UIAction { [weak self] _ in
                self?.onTapQuote?(tile.quote)
            }, for: .touchUpInside)

            let w = insetRect.width
            let h = insetRect.height
            let nameFontSize: CGFloat = (w >= 120 && h >= 80) ? 12.5 : ((w >= 70 && h >= 50) ? 11 : 9.5)
            let valFontSize: CGFloat = (w >= 120 && h >= 80) ? 13.5 : ((w >= 70 && h >= 50) ? 11.5 : 10)

            let nameLbl = UILabel()
            nameLbl.text = tile.quote.name
            nameLbl.font = .systemFont(ofSize: nameFontSize, weight: .medium)
            nameLbl.textColor = isDark ? UIColor.white.withAlphaComponent(0.92) : UIColor(white: 0.18, alpha: 1)
            nameLbl.textAlignment = .center
            nameLbl.numberOfLines = h >= 88 ? 3 : (h >= 54 ? 2 : 1)
            nameLbl.lineBreakMode = .byTruncatingTail
            nameLbl.isUserInteractionEnabled = false

            let valLbl = UILabel()
            let sign = tile.estProfit > 0 ? "+" : "-"
            valLbl.text = String(format: "%@%.2f", sign, abs(tile.estProfit))
            valLbl.font = .monospacedDigitSystemFont(ofSize: valFontSize, weight: .bold)
            valLbl.textColor = baseColor
            valLbl.textAlignment = .center
            valLbl.adjustsFontSizeToFitWidth = true
            valLbl.minimumScaleFactor = 0.72
            valLbl.isUserInteractionEnabled = false

            let stack = UIStackView(arrangedSubviews: h >= 36 ? [nameLbl, valLbl] : [valLbl])
            stack.axis = .vertical
            stack.alignment = .fill
            stack.spacing = h >= 65 ? 4 : 2
            stack.isUserInteractionEnabled = false
            stack.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(stack)

            let padH: CGFloat = w >= 80 ? 6 : 3
            NSLayoutConstraint.activate([
                stack.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                stack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: padH),
                stack.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -padH),
                stack.topAnchor.constraint(greaterThanOrEqualTo: cell.topAnchor, constant: 3),
                stack.bottomAnchor.constraint(lessThanOrEqualTo: cell.bottomAnchor, constant: -3),
            ])

            addSubview(cell)
            tileViews.append(cell)
        }
    }

    /// 标准 Squarified Treemap 递归切分（尽量让每个色块接近正方形，避免过细长条）
    private func computeSquarifiedRects(weights: [Double], in bounds: CGRect) -> [CGRect] {
        let totalWeight = weights.reduce(0, +)
        guard totalWeight > 0, bounds.width > 0, bounds.height > 0 else { return [] }
        let totalArea = Double(bounds.width * bounds.height)
        let areas = weights.map { ($0 / totalWeight) * totalArea }

        var results = Array(repeating: CGRect.zero, count: weights.count)
        var indices = Array(0 ..< weights.count)
        var remaining = bounds

        func worstAspect(_ rowAreas: [Double], side: Double) -> Double {
            guard !rowAreas.isEmpty, side > 0 else { return .greatestFiniteMagnitude }
            let s = rowAreas.reduce(0, +)
            guard s > 0, let maxA = rowAreas.max(), let minA = rowAreas.min(), minA > 0 else {
                return .greatestFiniteMagnitude
            }
            let s2 = s * s
            let side2 = side * side
            return max((side2 * maxA) / s2, s2 / (side2 * minA))
        }

        func layoutRow(_ rowIndices: [Int]) {
            let rowArea = rowIndices.reduce(0.0) { $0 + areas[$1] }
            guard rowArea > 0, remaining.width > 0, remaining.height > 0 else { return }
            let horizontalStrip = remaining.width <= remaining.height
            if horizontalStrip {
                let h = CGFloat(rowArea / Double(remaining.width))
                var x = remaining.minX
                for idx in rowIndices {
                    let w = h > 0 ? CGFloat(areas[idx] / Double(h)) : 0
                    results[idx] = CGRect(x: x, y: remaining.minY, width: w, height: h)
                    x += w
                }
                remaining = CGRect(
                    x: remaining.minX,
                    y: remaining.minY + h,
                    width: remaining.width,
                    height: max(0, remaining.height - h)
                )
            } else {
                let w = CGFloat(rowArea / Double(remaining.height))
                var y = remaining.minY
                for idx in rowIndices {
                    let h = w > 0 ? CGFloat(areas[idx] / Double(w)) : 0
                    results[idx] = CGRect(x: remaining.minX, y: y, width: w, height: h)
                    y += h
                }
                remaining = CGRect(
                    x: remaining.minX + w,
                    y: remaining.minY,
                    width: max(0, remaining.width - w),
                    height: remaining.height
                )
            }
        }

        var currentRow: [Int] = []
        while !indices.isEmpty {
            let nextIdx = indices[0]
            let shortSide = Double(min(remaining.width, remaining.height))
            if currentRow.isEmpty {
                currentRow.append(nextIdx)
                indices.removeFirst()
            } else {
                let curAreas = currentRow.map { areas[$0] }
                let candAreas = curAreas + [areas[nextIdx]]
                if worstAspect(candAreas, side: shortSide) <= worstAspect(curAreas, side: shortSide) {
                    currentRow.append(nextIdx)
                    indices.removeFirst()
                } else {
                    layoutRow(currentRow)
                    currentRow.removeAll()
                }
            }
        }
        if !currentRow.isEmpty {
            layoutRow(currentRow)
        }
        return results
    }
}
