//
//  MarketFundWatchlistViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 1. 基金自选主页面（顶部指数快览/股市行情+债市晴雨下拉 + 基金动态/对比/提醒 + 分组栏 + 可横滑多列净值表）

final class MarketFundWatchlistViewController: UIViewController {
    private enum FundGroupTab: String, CaseIterable {
        case all = "全部"
        case hold = "持有"
        case cleared = "已清仓"
        case equity = "偏股"
        case bond = "偏债"
        case index = "指数"
    }

    private enum SortKey { case dayPct, addRet }

    private var activeGroup: FundGroupTab = .all
    private var activeMktTab = 0 // 0=A股, 1=行业板块, 2=全球, 3=风格

    init(initialHoldOnly: Bool = false) {
        super.init(nibName: nil, bundle: nil)
        if initialHoldOnly { activeGroup = .hold }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
    private var sortKey: SortKey?
    private var sortDir = 0 // -1 降序, 1 升序

    // 实时数据缓存
    private var liveAIndices: [MarketQuote] = []
    private var liveGlobalIndices: [MarketQuote] = []
    private var liveSectors: [MarketSector] = MarketService.shared.sectors(for: .stock)
    private var isFetching = false

    // 顶部指数 + 3工具卡片
    private let topCard = UIView()
    private let idxPriceLbl = UILabel()
    private let idxPctLbl = UILabel()
    private let idxArrowLbl = UILabel()

    // 主列表
    private let groupScrollView = UIScrollView()
    private let groupStack = UIStackView()
    private let listScrollView = UIScrollView()
    private let refreshControl = UIRefreshControl()
    private let listStack = UIStackView()

    // 遮罩 + 股市行情/债市晴雨下拉面板
    private let dimOverlay = UIControl()
    private let mktDropdown = UIView()
    private let mktTabsStack = UIStackView()
    private let mktTilesStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金自选"
        view.backgroundColor = MarketTheme.pageBackground

        seedIndices()
        setupNavBar()
        setupLayout()
        setupMktDropdown()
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
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        renderAll()
        refreshLiveData()
    }

    private func seedIndices() {
        let map = Dictionary(uniqueKeysWithValues: MarketService.shared.allIndicesCatalog.map { ($0.id, $0) })
        liveAIndices = ["sh000001", "sz399001", "sz399006", "sh000300", "sh000688", "sh000680", "sh000016"].compactMap { map[$0] }
        liveGlobalIndices = ["usDJI", "usIXIC", "usINX", "hkHSI", "hkHSTECH", "jpN225", "hkHSCEI"].compactMap { map[$0] }
    }

    private func setupNavBar() {
        let searchBtn = UIBarButtonItem(
            image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)),
            style: .plain,
            target: self,
            action: #selector(openFundSearch)
        )
        searchBtn.tintColor = .label
        navigationItem.rightBarButtonItem = searchBtn
    }

    private func setupLayout() {
        // 1. 顶部卡片（指数快览 + 3 快捷工具）
        topCard.backgroundColor = MarketTheme.cardBackground
        topCard.layer.cornerRadius = 14
        topCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topCard)

        let idxCtrl = UIControl()
        let idxName = UILabel()
        idxName.text = "上证指数"
        idxName.font = .systemFont(ofSize: 13.5, weight: .semibold)
        idxPriceLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        idxPctLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        idxPctLbl.layer.cornerRadius = 4
        idxPctLbl.clipsToBounds = true
        idxPctLbl.textAlignment = .center
        idxArrowLbl.text = "⌄"
        idxArrowLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        idxArrowLbl.textColor = .secondaryLabel

        let idxLeft = UIStackView(arrangedSubviews: [idxName, idxPriceLbl, idxPctLbl, idxArrowLbl])
        idxLeft.axis = .horizontal
        idxLeft.alignment = .center
        idxLeft.spacing = 6
        idxLeft.isUserInteractionEnabled = false
        idxLeft.translatesAutoresizingMaskIntoConstraints = false
        idxCtrl.addSubview(idxLeft)
        NSLayoutConstraint.activate([
            idxLeft.topAnchor.constraint(equalTo: idxCtrl.topAnchor),
            idxLeft.leadingAnchor.constraint(equalTo: idxCtrl.leadingAnchor),
            idxLeft.trailingAnchor.constraint(equalTo: idxCtrl.trailingAnchor),
            idxLeft.bottomAnchor.constraint(equalTo: idxCtrl.bottomAnchor),
            idxPctLbl.widthAnchor.constraint(greaterThanOrEqualToConstant: 54),
            idxPctLbl.heightAnchor.constraint(equalToConstant: 20),
        ])
        idxCtrl.addTarget(self, action: #selector(toggleMktDropdown), for: .touchUpInside)

        let stockLinkBtn = UIButton(type: .system)
        stockLinkBtn.setTitle("股票自选 ›", for: .normal)
        stockLinkBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        stockLinkBtn.setTitleColor(.secondaryLabel, for: .normal)
        stockLinkBtn.addTarget(self, action: #selector(openStockWatchlist), for: .touchUpInside)

        let idxRow = UIStackView(arrangedSubviews: [idxCtrl, UIView(), stockLinkBtn])
        idxRow.axis = .horizontal
        idxRow.alignment = .center

        let sep = UIView()
        sep.backgroundColor = .separator.withAlphaComponent(0.35)
        sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true

        let toolsRow = UIStackView(arrangedSubviews: [
            makeQuickToolBtn(icon: "doc.text", title: "基金动态", action: #selector(openDynamics)),
            makeQuickToolBtn(icon: "arrow.left.arrow.right.square", title: "基金对比", action: #selector(openCompare)),
            makeQuickToolBtn(icon: "bell", title: "提醒服务", action: #selector(openReminderHub)),
        ])
        toolsRow.axis = .horizontal
        toolsRow.distribution = .fillEqually

        let topStack = UIStackView(arrangedSubviews: [idxRow, sep, toolsRow])
        topStack.axis = .vertical
        topStack.spacing = 10
        topStack.translatesAutoresizingMaskIntoConstraints = false
        topCard.addSubview(topStack)

        // 2. 白色主自选卡片
        let mainCard = UIView()
        mainCard.backgroundColor = MarketTheme.cardBackground
        mainCard.layer.cornerRadius = 18
        mainCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        mainCard.clipsToBounds = true
        mainCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mainCard)

        groupScrollView.showsHorizontalScrollIndicator = false
        groupScrollView.alwaysBounceHorizontal = true
        groupScrollView.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(groupScrollView)

        groupStack.axis = .horizontal
        groupStack.spacing = 18
        groupStack.alignment = .fill
        groupStack.translatesAutoresizingMaskIntoConstraints = false
        groupScrollView.addSubview(groupStack)

        let groupSep = UIView()
        groupSep.backgroundColor = .separator.withAlphaComponent(0.35)
        groupSep.translatesAutoresizingMaskIntoConstraints = false
        mainCard.addSubview(groupSep)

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
            topCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            topCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            topCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            topStack.topAnchor.constraint(equalTo: topCard.topAnchor, constant: 10),
            topStack.leadingAnchor.constraint(equalTo: topCard.leadingAnchor, constant: 14),
            topStack.trailingAnchor.constraint(equalTo: topCard.trailingAnchor, constant: -14),
            topStack.bottomAnchor.constraint(equalTo: topCard.bottomAnchor, constant: -10),

            mainCard.topAnchor.constraint(equalTo: topCard.bottomAnchor, constant: 10),
            mainCard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mainCard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mainCard.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            groupScrollView.topAnchor.constraint(equalTo: mainCard.topAnchor),
            groupScrollView.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            groupScrollView.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            groupScrollView.heightAnchor.constraint(equalToConstant: 42),

            groupStack.topAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.topAnchor),
            groupStack.leadingAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            groupStack.trailingAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            groupStack.bottomAnchor.constraint(equalTo: groupScrollView.contentLayoutGuide.bottomAnchor),
            groupStack.heightAnchor.constraint(equalTo: groupScrollView.frameLayoutGuide.heightAnchor),

            groupSep.topAnchor.constraint(equalTo: groupScrollView.bottomAnchor),
            groupSep.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            groupSep.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            groupSep.heightAnchor.constraint(equalToConstant: 0.5),

            listScrollView.topAnchor.constraint(equalTo: groupSep.bottomAnchor),
            listScrollView.leadingAnchor.constraint(equalTo: mainCard.leadingAnchor),
            listScrollView.trailingAnchor.constraint(equalTo: mainCard.trailingAnchor),
            listScrollView.bottomAnchor.constraint(equalTo: mainCard.bottomAnchor),

            listStack.topAnchor.constraint(equalTo: listScrollView.contentLayoutGuide.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listScrollView.frameLayoutGuide.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listScrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])
    }

    private func makeQuickToolBtn(icon: String, title: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)), for: .normal)
        b.setTitle(" \(title)", for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        b.tintColor = MarketTheme.primaryColor
        b.setTitleColor(.label, for: .normal)
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    // MARK: - 股市行情 + 债市晴雨下拉面板

    private func setupMktDropdown() {
        dimOverlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        dimOverlay.isHidden = true
        dimOverlay.addTarget(self, action: #selector(closeMktDropdown), for: .touchUpInside)
        dimOverlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(dimOverlay)

        mktDropdown.backgroundColor = MarketTheme.cardBackground
        mktDropdown.layer.cornerRadius = 18
        mktDropdown.isHidden = true
        mktDropdown.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(mktDropdown)

        let headLeft = UIButton(type: .system)
        headLeft.setTitle("股市行情  ⌃", for: .normal)
        headLeft.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        headLeft.setTitleColor(.label, for: .normal)
        headLeft.addTarget(self, action: #selector(closeMktDropdown), for: .touchUpInside)

        let headRight = UIButton(type: .system)
        headRight.setTitle("股票自选 ›", for: .normal)
        headRight.titleLabel?.font = .systemFont(ofSize: 12.5)
        headRight.setTitleColor(.secondaryLabel, for: .normal)
        headRight.addTarget(self, action: #selector(openStockWatchlist), for: .touchUpInside)

        let headRow = UIStackView(arrangedSubviews: [headLeft, UIView(), headRight])
        headRow.axis = .horizontal
        headRow.alignment = .center

        mktTabsStack.axis = .horizontal
        mktTabsStack.spacing = 20
        mktTabsStack.alignment = .center

        mktTilesStack.axis = .vertical
        mktTilesStack.spacing = 6

        // 债市晴雨 7 天天气条
        let bondTitle = UILabel()
        bondTitle.text = "债市晴雨（近7个交易日）"
        bondTitle.font = .systemFont(ofSize: 13.5, weight: .bold)

        let bondRow = UIStackView()
        bondRow.axis = .horizontal
        bondRow.distribution = .fillEqually
        let days = [("☀️", "3日"), ("☀️", "4日"), ("☀️", "7日"), ("☀️", "8日"), ("⛅️", "9日"), ("☀️", "10日"), ("☀️", "11日")]
        for (icon, d) in days {
            let iLbl = UILabel(); iLbl.text = icon; iLbl.font = .systemFont(ofSize: 18); iLbl.textAlignment = .center
            let dLbl = UILabel(); dLbl.text = d; dLbl.font = .systemFont(ofSize: 11); dLbl.textColor = .secondaryLabel; dLbl.textAlignment = .center
            let col = UIStackView(arrangedSubviews: [iLbl, dLbl])
            col.axis = .vertical
            col.spacing = 3
            bondRow.addArrangedSubview(col)
        }

        let stack = UIStackView(arrangedSubviews: [headRow, mktTabsStack, mktTilesStack, bondTitle, bondRow])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        mktDropdown.addSubview(stack)

        NSLayoutConstraint.activate([
            dimOverlay.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            dimOverlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimOverlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimOverlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            mktDropdown.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            mktDropdown.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            mktDropdown.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            stack.topAnchor.constraint(equalTo: mktDropdown.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: mktDropdown.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: mktDropdown.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: mktDropdown.bottomAnchor, constant: -14),
        ])
    }

    // MARK: - 实时数据拉取

    @objc private func handlePullRefresh() { refreshLiveData() }

    @objc private func handleStoreChanged() { renderAll() }

    private func refreshLiveData() {
        guard !isFetching else {
            refreshControl.endRefreshing()
            return
        }
        isFetching = true

        let watchedFunds = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        let combined = liveAIndices + liveGlobalIndices + watchedFunds

        MarketService.shared.fetchLiveQuotes(for: combined) { [weak self] updated in
            guard let self else { return }
            self.isFetching = false
            self.refreshControl.endRefreshing()

            let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
            self.liveAIndices = self.liveAIndices.map { map[$0.id] ?? $0 }
            self.liveGlobalIndices = self.liveGlobalIndices.map { map[$0.id] ?? $0 }

            let updatedFunds = watchedFunds.compactMap { map[$0.id] }
            if !updatedFunds.isEmpty {
                MarketStore.shared.updateWatchlistQuotes(updatedFunds)
            }
            self.renderAll()
        }

        MarketService.shared.fetchLiveSectorPerformance(byFlow: false) { [weak self] secs in
            self?.liveSectors = secs
            self?.renderMktDropdownContent()
        }
    }

    // MARK: - 渲染

    private func renderAll() {
        if let sh = liveAIndices.first {
            let col = MarketTheme.changeColor(for: sh.changePercent)
            idxPriceLbl.text = sh.formattedPrice
            idxPriceLbl.textColor = col
            idxPctLbl.text = " \(MarketTheme.formatPercent(sh.changePercent)) "
            idxPctLbl.textColor = col
            idxPctLbl.backgroundColor = MarketTheme.changeSoftBackground(for: sh.changePercent)
        }
        renderGroupTabs()
        renderFundTable()
        renderMktDropdownContent()
    }

    private func renderMktDropdownContent() {
        let titles = ["A股", "行业板块", "全球", "风格"]
        mktTabsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, t) in titles.enumerated() {
            let on = i == activeMktTab
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                self?.activeMktTab = i
                self?.renderMktDropdownContent()
            }, for: .touchUpInside)
            mktTabsStack.addArrangedSubview(b)
        }
        mktTabsStack.addArrangedSubview(UIView())

        mktTilesStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let tileData: [(name: String, pct: Double, sub: String, quote: MarketQuote?)]
        switch activeMktTab {
        case 1:
            tileData = liveSectors.prefix(7).map { ($0.name, $0.changePercent, $0.leadStockName, nil) }
        case 2:
            tileData = liveGlobalIndices.prefix(7).map { ($0.name, $0.changePercent, $0.formattedPrice, $0) }
        case 3:
            tileData = [
                ("大盘价值", liveAIndices.count > 3 ? liveAIndices[3].changePercent : -0.68, "沪深300", liveAIndices.count > 3 ? liveAIndices[3] : nil),
                ("科技创新", liveAIndices.count > 4 ? liveAIndices[4].changePercent : -2.82, "科创50", liveAIndices.count > 4 ? liveAIndices[4] : nil),
                ("创业成长", liveAIndices.count > 2 ? liveAIndices[2].changePercent : -0.96, "创业板指", liveAIndices.count > 2 ? liveAIndices[2] : nil),
                ("龙头蓝筹", liveAIndices.count > 6 ? liveAIndices[6].changePercent : -0.83, "上证50", liveAIndices.count > 6 ? liveAIndices[6] : nil),
            ]
        default:
            tileData = liveAIndices.prefix(7).map { ($0.name, $0.changePercent, $0.formattedPrice, $0) }
        }

        let row1 = UIStackView()
        row1.axis = .horizontal
        row1.distribution = .fillEqually
        row1.spacing = 6
        for item in tileData.prefix(3) {
            row1.addArrangedSubview(makeSolidTile(item.name, item.pct, item.sub, quote: item.quote))
        }
        mktTilesStack.addArrangedSubview(row1)

        if tileData.count > 3 {
            let row2 = UIStackView()
            row2.axis = .horizontal
            row2.distribution = .fillEqually
            row2.spacing = 6
            for item in tileData.dropFirst(3).prefix(4) {
                row2.addArrangedSubview(makeSolidTile(item.name, item.pct, item.sub, quote: item.quote))
            }
            mktTilesStack.addArrangedSubview(row2)
        }
    }

    private func makeSolidTile(_ name: String, _ pct: Double, _ sub: String, quote: MarketQuote?) -> UIView {
        let ctrl = UIControl()
        ctrl.backgroundColor = MarketTheme.changeColor(for: pct)
        ctrl.layer.cornerRadius = 8

        let n = UILabel(); n.text = name; n.font = .systemFont(ofSize: 11, weight: .semibold); n.textColor = .white; n.lineBreakMode = .byTruncatingTail
        let p = UILabel(); p.text = MarketTheme.formatPercent(pct); p.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy); p.textColor = .white; p.adjustsFontSizeToFitWidth = true
        let s = UILabel(); s.text = sub; s.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular); s.textColor = UIColor.white.withAlphaComponent(0.88); s.lineBreakMode = .byTruncatingTail

        let st = UIStackView(arrangedSubviews: [n, p, s])
        st.axis = .vertical
        st.spacing = 2
        st.isUserInteractionEnabled = false
        st.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 8),
            st.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 7),
            st.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -7),
            st.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -8),
        ])
        if let quote {
            ctrl.addAction(UIAction { [weak self] _ in
                self?.closeMktDropdown()
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: quote), animated: true)
            }, for: .touchUpInside)
        }
        return ctrl
    }

    private func renderGroupTabs() {
        groupStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for g in FundGroupTab.allCases {
            let on = g == activeGroup
            let wrap = UIView()
            let b = UIButton(type: .system)
            b.setTitle(g.rawValue, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: on ? .bold : .medium)
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
            b.translatesAutoresizingMaskIntoConstraints = false
            b.addAction(UIAction { [weak self] _ in
                self?.activeGroup = g
                self?.renderGroupTabs()
                self?.renderFundTable()
            }, for: .touchUpInside)
            wrap.addSubview(b)
            NSLayoutConstraint.activate([
                b.topAnchor.constraint(equalTo: wrap.topAnchor),
                b.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
                b.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
                b.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            ])
            if on {
                let bar = UIView()
                bar.backgroundColor = MarketTheme.primaryColor
                bar.layer.cornerRadius = 1.5
                bar.translatesAutoresizingMaskIntoConstraints = false
                wrap.addSubview(bar)
                NSLayoutConstraint.activate([
                    bar.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
                    bar.centerXAnchor.constraint(equalTo: wrap.centerXAnchor),
                    bar.widthAnchor.constraint(equalToConstant: 22),
                    bar.heightAnchor.constraint(equalToConstant: 2.5),
                ])
            }
            groupStack.addArrangedSubview(wrap)
        }
    }

    private func filteredFunds() -> [MarketQuote] {
        let all = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        let holdings = MarketStore.shared.holdings
        var list = all.filter { q in
            switch activeGroup {
            case .all: return true
            case .hold: return (holdings[q.id]?.shares ?? 0) > 0
            case .cleared: return false
            case .equity: return q.name.contains("混合") || q.name.contains("股票") || q.name.contains("医疗") || q.name.contains("蓝筹")
            case .bond: return q.name.contains("债")
            case .index: return q.name.contains("指数") || q.name.contains("ETF") || q.name.contains("标普") || q.name.contains("纳斯达克")
            }
        }
        if let sortKey, sortDir != 0 {
            let meta = MarketStore.shared.fundWatchMeta
            list.sort { a, b in
                let lhs: Double
                let rhs: Double
                if sortKey == .dayPct {
                    lhs = a.changePercent; rhs = b.changePercent
                } else {
                    lhs = addedReturnPct(for: a, meta: meta[a.id])
                    rhs = addedReturnPct(for: b, meta: meta[b.id])
                }
                return sortDir == -1 ? lhs > rhs : lhs < rhs
            }
        }
        return list
    }

    private func addedReturnPct(for q: MarketQuote, meta: FundWatchMeta?) -> Double {
        guard let m = meta, m.addedNav > 0 else { return q.changePercent }
        return (q.price - m.addedNav) / m.addedNav * 100
    }

    private func addedDaysText(meta: FundWatchMeta?) -> String {
        guard let m = meta else { return "1天" }
        let days = max(1, Calendar.current.dateComponents([.day], from: m.addedAt, to: Date()).day ?? 1)
        return "\(days)天"
    }

    private func renderFundTable() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let items = filteredFunds()

        if items.isEmpty {
            let box = UIView()
            let icon = UIImageView(image: UIImage(systemName: "star.circle"))
            icon.tintColor = .tertiaryLabel
            icon.contentMode = .scaleAspectFit
            icon.heightAnchor.constraint(equalToConstant: 44).isActive = true

            let t = UILabel(); t.text = "当前分组暂无自选基金"; t.font = .systemFont(ofSize: 15, weight: .bold); t.textAlignment = .center
            let sub = UILabel(); sub.text = "点击右上角搜索添加基金，支持净值追踪、基金对比与涨跌提醒。"; sub.font = .systemFont(ofSize: 12.5); sub.textColor = .secondaryLabel; sub.numberOfLines = 0; sub.textAlignment = .center
            let btn = UIButton(type: .system)
            btn.setTitle("＋ 去搜索添加", for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
            btn.setTitleColor(.white, for: .normal)
            btn.backgroundColor = MarketTheme.primaryColor
            btn.layer.cornerRadius = 20
            btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 24, bottom: 10, right: 24)
            btn.addTarget(self, action: #selector(openFundSearch), for: .touchUpInside)

            let s = UIStackView(arrangedSubviews: [icon, t, sub, btn])
            s.axis = .vertical; s.alignment = .center; s.spacing = 10; s.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(s)
            NSLayoutConstraint.activate([
                s.topAnchor.constraint(equalTo: box.topAnchor, constant: 48),
                s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 28),
                s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -28),
                s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -48),
            ])
            listStack.addArrangedSubview(box)
            return
        }

        // 表头
        let head = UIView()
        let hName = UILabel(); hName.text = "基金名称"; hName.font = .systemFont(ofSize: 12); hName.textColor = .secondaryLabel
        let pArrow = sortKey == .dayPct ? (sortDir == -1 ? "↓" : "↑") : "⇅"
        let rArrow = sortKey == .addRet ? (sortDir == -1 ? "↓" : "↑") : "⇅"

        let hNavBtn = UIButton(type: .system)
        hNavBtn.setTitle("净值 \(pArrow)", for: .normal)
        hNavBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: sortKey == .dayPct ? .bold : .regular)
        hNavBtn.setTitleColor(sortKey == .dayPct ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        hNavBtn.addAction(UIAction { [weak self] _ in self?.toggleSort(.dayPct) }, for: .touchUpInside)

        let hAddBtn = UIButton(type: .system)
        hAddBtn.setTitle("添加后收益 \(rArrow)", for: .normal)
        hAddBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: sortKey == .addRet ? .bold : .regular)
        hAddBtn.setTitleColor(sortKey == .addRet ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        hAddBtn.addAction(UIAction { [weak self] _ in self?.toggleSort(.addRet) }, for: .touchUpInside)

        let hRow = UIStackView(arrangedSubviews: [hName, UIView(), hNavBtn, hAddBtn])
        hRow.axis = .horizontal
        hRow.alignment = .center
        hRow.spacing = 18
        hRow.translatesAutoresizingMaskIntoConstraints = false
        head.addSubview(hRow)
        NSLayoutConstraint.activate([
            hRow.topAnchor.constraint(equalTo: head.topAnchor, constant: 10),
            hRow.leadingAnchor.constraint(equalTo: head.leadingAnchor, constant: 16),
            hRow.trailingAnchor.constraint(equalTo: head.trailingAnchor, constant: -16),
            hRow.bottomAnchor.constraint(equalTo: head.bottomAnchor, constant: -8),
        ])
        listStack.addArrangedSubview(head)

        let metaMap = MarketStore.shared.fundWatchMeta
        let holdings = MarketStore.shared.holdings

        for fund in items {
            let ctrl = UIControl()

            let nLbl = UILabel()
            nLbl.text = fund.name
            nLbl.font = .systemFont(ofSize: 14, weight: .semibold)
            nLbl.numberOfLines = 2

            let isHeld = (holdings[fund.id]?.shares ?? 0) > 0
            let cLbl = UILabel()
            cLbl.text = isHeld ? "\(fund.code) · 持有" : fund.code
            cLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            cLbl.textColor = isHeld ? MarketTheme.primaryColor : .secondaryLabel

            let leftCol = UIStackView(arrangedSubviews: [nLbl, cLbl])
            leftCol.axis = .vertical
            leftCol.spacing = 3
            leftCol.isUserInteractionEnabled = false

            let navVal = UILabel()
            navVal.text = String(format: "%.4f", fund.price)
            navVal.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
            navVal.textAlignment = .right

            let dayVal = UILabel()
            dayVal.text = MarketTheme.formatPercent(fund.changePercent)
            dayVal.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
            dayVal.textColor = MarketTheme.changeColor(for: fund.changePercent)
            dayVal.textAlignment = .right

            let navCol = UIStackView(arrangedSubviews: [navVal, dayVal])
            navCol.axis = .vertical
            navCol.spacing = 2
            navCol.isUserInteractionEnabled = false
            navCol.translatesAutoresizingMaskIntoConstraints = false
            navCol.widthAnchor.constraint(equalToConstant: 74).isActive = true

            let retPct = addedReturnPct(for: fund, meta: metaMap[fund.id])
            let retVal = UILabel()
            retVal.text = MarketTheme.formatPercent(retPct)
            retVal.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
            retVal.textColor = MarketTheme.changeColor(for: retPct)
            retVal.textAlignment = .right

            let daysVal = UILabel()
            daysVal.text = addedDaysText(meta: metaMap[fund.id])
            daysVal.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            daysVal.textColor = .secondaryLabel
            daysVal.textAlignment = .right

            let addCol = UIStackView(arrangedSubviews: [retVal, daysVal])
            addCol.axis = .vertical
            addCol.spacing = 2
            addCol.isUserInteractionEnabled = false
            addCol.translatesAutoresizingMaskIntoConstraints = false
            addCol.widthAnchor.constraint(equalToConstant: 76).isActive = true

            let row = UIStackView(arrangedSubviews: [leftCol, navCol, addCol])
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 10
            row.isUserInteractionEnabled = false
            row.translatesAutoresizingMaskIntoConstraints = false
            ctrl.addSubview(row)

            let sep = UIView()
            sep.backgroundColor = .separator.withAlphaComponent(0.3)
            sep.isUserInteractionEnabled = false
            sep.translatesAutoresizingMaskIntoConstraints = false
            ctrl.addSubview(sep)

            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 12),
                row.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 16),
                row.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -16),
                row.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -12),

                sep.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 16),
                sep.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -16),
                sep.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 0.5),
            ])

            ctrl.addAction(UIAction { [weak self] _ in
                MarketStore.shared.recordFundBrowse(fund)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: fund), animated: true)
            }, for: .touchUpInside)
            listStack.addArrangedSubview(ctrl)
        }
    }

    private func toggleSort(_ key: SortKey) {
        if sortKey != key { sortKey = key; sortDir = -1 }
        else if sortDir == -1 { sortDir = 1 }
        else { sortKey = nil; sortDir = 0 }
        renderFundTable()
    }

    @objc private func toggleMktDropdown() {
        let willOpen = mktDropdown.isHidden
        dimOverlay.isHidden = !willOpen
        mktDropdown.isHidden = !willOpen
        idxArrowLbl.text = willOpen ? "⌃" : "⌄"
    }

    @objc private func closeMktDropdown() {
        dimOverlay.isHidden = true
        mktDropdown.isHidden = true
        idxArrowLbl.text = "⌄"
    }

    @objc private func openFundSearch() {
        closeMktDropdown()
        navigationController?.pushViewController(MarketFundSearchViewController(), animated: true)
    }

    @objc private func openStockWatchlist() {
        closeMktDropdown()
        navigationController?.pushViewController(MarketStockWatchlistViewController(), animated: true)
    }

    @objc private func openDynamics() {
        closeMktDropdown()
        navigationController?.pushViewController(MarketFundDynamicsViewController(), animated: true)
    }

    @objc private func openCompare() {
        closeMktDropdown()
        let first = MarketStore.shared.watchlist.first(where: { $0.kind == .fund }) ?? MarketService.shared.hotFundsCatalog[0]
        navigationController?.pushViewController(FundCompareSelectViewController(preselectedFund: first), animated: true)
    }

    @objc private func openReminderHub() {
        closeMktDropdown()
        navigationController?.pushViewController(MarketFundReminderHubViewController(), animated: true)
    }
}

// MARK: - 2. 基金搜索页（仅搜索历史 + 下方可左右滑动的 4 张真实榜单卡片）

final class MarketFundSearchViewController: UIViewController {
    private let searchBar = UISearchBar()
    private let discoveryScroll = UIScrollView()
    private let discoveryStack = UIStackView()

    private let historySection = UIView()
    private let historyChipsContainer = UIView()
    private var historyExpanded = false
    private var historyHeightConstraint: NSLayoutConstraint?

    private let boardsScroll = UIScrollView()
    private let boardsStack = UIStackView()
    private var liveBoards: [[(quote: MarketQuote, metricText: String, metricValue: Double, descText: String)]] = [[], [], []]

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var results: [MarketQuote] = []
    private var currentKeyword = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "搜索基金"
        view.backgroundColor = MarketTheme.pageBackground

        setupLayout()
        rebuildHistory()
        rebuildBoards()
        loadLiveBoards()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutHistoryChips()
    }

    private func setupLayout() {
        searchBar.placeholder = "搜索基金名称、代码或拼音"
        searchBar.searchBarStyle = .minimal
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)

        discoveryScroll.alwaysBounceVertical = true
        discoveryScroll.keyboardDismissMode = .onDrag
        discoveryScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(discoveryScroll)

        discoveryStack.axis = .vertical
        discoveryStack.spacing = 14
        discoveryStack.translatesAutoresizingMaskIntoConstraints = false
        discoveryScroll.addSubview(discoveryStack)

        // 搜索历史
        let hTitle = UILabel(); hTitle.text = "搜索历史"; hTitle.font = .systemFont(ofSize: 15.5, weight: .bold)
        let trash = UIButton(type: .system)
        trash.setImage(UIImage(systemName: "trash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)), for: .normal)
        trash.tintColor = .secondaryLabel
        trash.addTarget(self, action: #selector(clearHistory), for: .touchUpInside)
        let hRow = UIStackView(arrangedSubviews: [hTitle, UIView(), trash])
        hRow.axis = .horizontal; hRow.alignment = .center; hRow.translatesAutoresizingMaskIntoConstraints = false
        historyChipsContainer.translatesAutoresizingMaskIntoConstraints = false
        let hH = historyChipsContainer.heightAnchor.constraint(equalToConstant: 30)
        historyHeightConstraint = hH
        historySection.addSubview(hRow)
        historySection.addSubview(historyChipsContainer)
        NSLayoutConstraint.activate([
            hRow.topAnchor.constraint(equalTo: historySection.topAnchor),
            hRow.leadingAnchor.constraint(equalTo: historySection.leadingAnchor, constant: 16),
            hRow.trailingAnchor.constraint(equalTo: historySection.trailingAnchor, constant: -16),

            historyChipsContainer.topAnchor.constraint(equalTo: hRow.bottomAnchor, constant: 10),
            historyChipsContainer.leadingAnchor.constraint(equalTo: historySection.leadingAnchor, constant: 16),
            historyChipsContainer.trailingAnchor.constraint(equalTo: historySection.trailingAnchor, constant: -16),
            historyChipsContainer.bottomAnchor.constraint(equalTo: historySection.bottomAnchor),
            hH,
        ])
        discoveryStack.addArrangedSubview(historySection)

        // 可左右滑动的 4 张大榜单卡片
        boardsScroll.showsHorizontalScrollIndicator = false
        boardsScroll.alwaysBounceHorizontal = true
        boardsScroll.translatesAutoresizingMaskIntoConstraints = false
        boardsStack.axis = .horizontal
        boardsStack.spacing = 12
        boardsStack.alignment = .top
        boardsStack.translatesAutoresizingMaskIntoConstraints = false
        boardsScroll.addSubview(boardsStack)
        NSLayoutConstraint.activate([
            boardsStack.topAnchor.constraint(equalTo: boardsScroll.contentLayoutGuide.topAnchor),
            boardsStack.leadingAnchor.constraint(equalTo: boardsScroll.contentLayoutGuide.leadingAnchor, constant: 16),
            boardsStack.trailingAnchor.constraint(equalTo: boardsScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            boardsStack.bottomAnchor.constraint(equalTo: boardsScroll.contentLayoutGuide.bottomAnchor),
            boardsStack.heightAnchor.constraint(equalTo: boardsScroll.frameLayoutGuide.heightAnchor),
        ])
        discoveryStack.addArrangedSubview(boardsScroll)

        // 搜索结果表
        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
        tableView.isHidden = true
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

            discoveryScroll.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            discoveryScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            discoveryScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            discoveryScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            discoveryStack.topAnchor.constraint(equalTo: discoveryScroll.contentLayoutGuide.topAnchor, constant: 8),
            discoveryStack.leadingAnchor.constraint(equalTo: discoveryScroll.frameLayoutGuide.leadingAnchor),
            discoveryStack.trailingAnchor.constraint(equalTo: discoveryScroll.frameLayoutGuide.trailingAnchor),
            discoveryStack.bottomAnchor.constraint(equalTo: discoveryScroll.contentLayoutGuide.bottomAnchor, constant: -24),

            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func rebuildHistory() {
        let items = MarketStore.shared.fundSearchHistory
        historySection.isHidden = items.isEmpty
        historyChipsContainer.subviews.forEach { $0.removeFromSuperview() }
        guard !items.isEmpty else { return }

        let visible = historyExpanded ? items : Array(items.prefix(5))
        for w in visible {
            let b = UIButton(type: .system)
            b.setTitle(w, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13)
            b.titleLabel?.lineBreakMode = .byTruncatingTail
            b.setTitleColor(.label, for: .normal)
            b.backgroundColor = MarketTheme.cardBackground
            b.layer.cornerRadius = 14
            b.contentEdgeInsets = UIEdgeInsets(top: 6, left: 11, bottom: 6, right: 11)
            b.addAction(UIAction { [weak self] _ in
                self?.searchBar.text = w
                self?.performSearch(w)
            }, for: .touchUpInside)
            historyChipsContainer.addSubview(b)
        }
        if items.count > 5 {
            let toggle = UIButton(type: .system)
            toggle.setImage(UIImage(systemName: historyExpanded ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)), for: .normal)
            toggle.tintColor = .secondaryLabel
            toggle.backgroundColor = MarketTheme.cardBackground
            toggle.layer.cornerRadius = 14
            toggle.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
            toggle.addAction(UIAction { [weak self] _ in
                self?.historyExpanded.toggle()
                self?.rebuildHistory()
            }, for: .touchUpInside)
            historyChipsContainer.addSubview(toggle)
        }
        view.setNeedsLayout()
        view.layoutIfNeeded()
        layoutHistoryChips()
    }

    private func layoutHistoryChips() {
        let maxW = historyChipsContainer.bounds.width
        guard maxW > 0, !historyChipsContainer.subviews.isEmpty else { return }
        var x: CGFloat = 0, y: CGFloat = 0
        let hGap: CGFloat = 8, vGap: CGFloat = 8, rowH: CGFloat = 30
        for sub in historyChipsContainer.subviews {
            let w = min(sub.sizeThatFits(CGSize(width: maxW, height: rowH)).width, maxW)
            if x > 0, x + w > maxW { x = 0; y += rowH + vGap }
            sub.frame = CGRect(x: x, y: y, width: w, height: rowH)
            x += w + hGap
        }
        historyHeightConstraint?.constant = y + rowH
    }

    @objc private func clearHistory() {
        MarketStore.shared.clearFundSearchHistory()
        historyExpanded = false
        rebuildHistory()
    }

    private func loadLiveBoards() {
        for kind in 0 ..< 3 {
            MarketService.shared.fetchLiveFundRankingBoard(kind: kind) { [weak self] rows in
                guard let self, !rows.isEmpty else { return }
                self.liveBoards[kind] = rows
                self.rebuildBoards()
            }
        }
    }

    private func rebuildBoards() {
        boardsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        // 第 1 张：最近浏览
        let recentIds = MarketStore.shared.recentFundIds
        let allKnown = Dictionary(uniqueKeysWithValues: (MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog).map { ($0.id, $0) })
        let recentQuotes = recentIds.compactMap { allKnown[$0] }
        let recentRows: [(MarketQuote, String, Double, String)] = (recentQuotes.isEmpty ? MarketService.shared.hotFundsCatalog : recentQuotes).prefix(8).map {
            ($0, MarketTheme.formatPercent($0.changePercent), $0.changePercent, "\($0.code) | \($0.statusText)")
        }
        boardsStack.addArrangedSubview(makeBoardCard(
            title: "最近浏览", sub: "30天内浏览过", metricLbl: "日涨跌幅",
            tint: UIColor.systemBlue.withAlphaComponent(0.10), rows: recentRows
        ))

        let configs: [(String, String, String, UIColor)] = [
            ("热搜基金", "被搜索最多", "近一年涨跌幅", UIColor.systemOrange.withAlphaComponent(0.12)),
            ("定投热基好品", "稳健债基", "近一年涨跌幅", UIColor.systemPink.withAlphaComponent(0.10)),
            ("连续跑赢大盘", "业绩稳健", "近三年涨跌幅", MarketTheme.primaryColor.withAlphaComponent(0.14)),
        ]
        for (i, cfg) in configs.enumerated() {
            let rows = liveBoards[i].isEmpty
                ? MarketService.shared.hotFundsCatalog.map { ($0, MarketTheme.formatPercent($0.changePercent), $0.changePercent, "\($0.code) | 热门基金") }
                : liveBoards[i]
            boardsStack.addArrangedSubview(makeBoardCard(
                title: cfg.0, sub: cfg.1, metricLbl: cfg.2, tint: cfg.3, rows: Array(rows.prefix(8))
            ))
        }
    }

    private func makeBoardCard(
        title: String,
        sub: String,
        metricLbl: String,
        tint: UIColor,
        rows: [(quote: MarketQuote, metricText: String, metricValue: Double, descText: String)]
    ) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 16
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        card.widthAnchor.constraint(equalToConstant: 290).isActive = true

        let header = UIView()
        header.backgroundColor = tint
        header.translatesAutoresizingMaskIntoConstraints = false
        let tLbl = UILabel(); tLbl.text = title; tLbl.font = .systemFont(ofSize: 15, weight: .bold)
        let sLbl = UILabel(); sLbl.text = sub; sLbl.font = .systemFont(ofSize: 11.5); sLbl.textColor = .secondaryLabel
        let hRow = UIStackView(arrangedSubviews: [tLbl, UIView(), sLbl])
        hRow.axis = .horizontal; hRow.alignment = .center; hRow.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(hRow)

        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false

        let crowns = ["👑", "🥈", "🥉"]
        for (idx, item) in rows.enumerated() {
            let row = UIControl()
            let crownPrefix = idx < 3 ? "\(crowns[idx]) " : ""
            let nLbl = UILabel()
            nLbl.text = "\(crownPrefix)\(item.quote.name)"
            nLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
            nLbl.lineBreakMode = .byTruncatingTail

            let watched = MarketStore.shared.isWatched(item.quote.id)
            let watchBtn = UIButton(type: .system)
            watchBtn.setTitle(watched ? "✓" : "+", for: .normal)
            watchBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
            watchBtn.setTitleColor(watched ? .white : .systemBlue, for: .normal)
            watchBtn.backgroundColor = watched ? UIColor.systemGray3 : .clear
            watchBtn.layer.borderColor = watched ? UIColor.clear.cgColor : UIColor.systemBlue.cgColor
            watchBtn.layer.borderWidth = 1
            watchBtn.layer.cornerRadius = 4
            watchBtn.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                watchBtn.widthAnchor.constraint(equalToConstant: 18),
                watchBtn.heightAnchor.constraint(equalToConstant: 18),
            ])
            watchBtn.addAction(UIAction { [weak self] _ in
                MarketStore.shared.toggleWatch(item.quote)
                self?.rebuildBoards()
            }, for: .touchUpInside)

            let nameRow = UIStackView(arrangedSubviews: [nLbl, watchBtn])
            nameRow.axis = .horizontal
            nameRow.alignment = .center
            nameRow.spacing = 5

            let dLbl = UILabel()
            dLbl.text = item.descText
            dLbl.font = .systemFont(ofSize: 11)
            dLbl.textColor = .secondaryLabel
            dLbl.lineBreakMode = .byTruncatingTail

            let leftCol = UIStackView(arrangedSubviews: [nameRow, dLbl])
            leftCol.axis = .vertical
            leftCol.spacing = 3

            let mVal = UILabel()
            mVal.text = item.metricText
            mVal.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
            mVal.textColor = MarketTheme.changeColor(for: item.metricValue)
            mVal.textAlignment = .right
            mVal.setContentCompressionResistancePriority(.required, for: .horizontal)

            let mCap = UILabel()
            mCap.text = metricLbl
            mCap.font = .systemFont(ofSize: 10)
            mCap.textColor = .secondaryLabel
            mCap.textAlignment = .right

            let rightCol = UIStackView(arrangedSubviews: [mVal, mCap])
            rightCol.axis = .vertical
            rightCol.spacing = 2
            rightCol.isUserInteractionEnabled = false

            let hStack = UIStackView(arrangedSubviews: [leftCol, rightCol])
            hStack.axis = .horizontal
            hStack.alignment = .center
            hStack.spacing = 8
            hStack.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(hStack)

            let sep = UIView()
            sep.backgroundColor = .separator.withAlphaComponent(0.3)
            sep.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(sep)

            NSLayoutConstraint.activate([
                hStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 9),
                hStack.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
                hStack.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
                hStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -9),

                sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
                sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
                sep.topAnchor.constraint(equalTo: row.topAnchor),
                sep.heightAnchor.constraint(equalToConstant: 0.5),
            ])

            row.addAction(UIAction { [weak self] _ in
                MarketStore.shared.addFundSearchHistory(item.quote.name)
                MarketStore.shared.recordFundBrowse(item.quote)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: item.quote), animated: true)
            }, for: .touchUpInside)
            listStack.addArrangedSubview(row)
        }

        card.addSubview(header)
        card.addSubview(listStack)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: card.topAnchor),
            header.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: card.trailingAnchor),

            hRow.topAnchor.constraint(equalTo: header.topAnchor, constant: 12),
            hRow.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 14),
            hRow.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -14),
            hRow.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -10),

            listStack.topAnchor.constraint(equalTo: header.bottomAnchor),
            listStack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])
        return card
    }

    private func performSearch(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        currentKeyword = trimmed
        if trimmed.isEmpty {
            tableView.isHidden = true
            discoveryScroll.isHidden = false
            rebuildHistory()
            return
        }
        discoveryScroll.isHidden = true
        tableView.isHidden = false
        MarketService.shared.searchFunds(keyword: trimmed) { [weak self] items in
            guard let self, self.currentKeyword == trimmed else { return }
            self.results = items
            self.tableView.reloadData()
        }
    }
}

extension MarketFundSearchViewController: UISearchBarDelegate {
    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        performSearch(searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        let text = (searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            MarketStore.shared.addFundSearchHistory(text)
            performSearch(text)
        }
    }
}

extension MarketFundSearchViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { results.count }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let item = results[indexPath.row]
        cell.textLabel?.text = item.name
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cell.detailTextLabel?.text = "\(item.code) · \(item.statusText)"
        cell.detailTextLabel?.textColor = .secondaryLabel

        let watched = MarketStore.shared.isWatched(item.id)
        let btn = UIButton(type: .system)
        btn.setTitle(watched ? "✓ 已自选" : "+ 加自选", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        btn.setTitleColor(watched ? .secondaryLabel : .white, for: .normal)
        btn.backgroundColor = watched ? MarketTheme.softFill : MarketTheme.primaryColor
        btn.layer.cornerRadius = 14
        btn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 11, bottom: 5, right: 11)
        btn.sizeToFit()
        btn.addAction(UIAction { [weak self] _ in
            MarketStore.shared.toggleWatch(item)
            self?.tableView.reloadRows(at: [indexPath], with: .none)
        }, for: .touchUpInside)
        cell.accessoryView = btn
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = results[indexPath.row]
        MarketStore.shared.addFundSearchHistory(item.name)
        MarketStore.shared.recordFundBrowse(item)
        navigationController?.pushViewController(MarketFundDetailViewController(quote: item), animated: true)
    }
}

// MARK: - 3. 我的基金动态（全部[仅重大事项, 点击进基金档案→公告] + 浏览）

final class MarketFundDynamicsViewController: UIViewController {
    private let tabSeg = UISegmentedControl(items: ["全部", "浏览"])
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private var majorNotices: [(dateGroup: String, timeText: String, title: String, quote: MarketQuote)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "我的基金动态"
        view.backgroundColor = MarketTheme.pageBackground

        let bell = UIBarButtonItem(
            image: UIImage(systemName: "bell", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)),
            style: .plain,
            target: self,
            action: #selector(openReminderHub)
        )
        bell.tintColor = .label
        navigationItem.rightBarButtonItem = bell

        tabSeg.selectedSegmentIndex = 0
        tabSeg.addTarget(self, action: #selector(renderContent), for: .valueChanged)
        tabSeg.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabSeg)

        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            tabSeg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            tabSeg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            tabSeg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            scrollView.topAnchor.constraint(equalTo: tabSeg.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        renderContent()
        loadLiveNotices()
    }

    private func loadLiveNotices() {
        let watched = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        MarketService.shared.fetchFundMajorNotices(for: watched) { [weak self] rows in
            self?.majorNotices = rows
            self?.renderContent()
        }
    }

    @objc private func renderContent() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if tabSeg.selectedSegmentIndex == 0 {
            renderMajorNoticesTab()
        } else {
            renderBrowseTab()
        }
    }

    private func renderMajorNoticesTab() {
        // 仅保留「重大事项 ✓」单标签
        let pill = UILabel()
        pill.text = "  重大事项 ✓  "
        pill.font = .systemFont(ofSize: 12.5, weight: .semibold)
        pill.textColor = .systemBlue
        pill.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.12)
        pill.layer.cornerRadius = 8
        pill.clipsToBounds = true
        pill.heightAnchor.constraint(equalToConstant: 30).isActive = true
        let pillRow = UIStackView(arrangedSubviews: [pill, UIView()])
        pillRow.axis = .horizontal
        contentStack.addArrangedSubview(pillRow)

        if majorNotices.isEmpty {
            let empty = UILabel()
            empty.text = "正在拉取最新基金公告..."
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            contentStack.addArrangedSubview(empty)
            return
        }

        // 按日期分组
        var orderedDates: [String] = []
        var grouped: [String: [(timeText: String, title: String, quote: MarketQuote)]] = [:]
        for item in majorNotices {
            if grouped[item.dateGroup] == nil { orderedDates.append(item.dateGroup) }
            grouped[item.dateGroup, default: []].append((item.timeText, item.title, item.quote))
        }

        for dateKey in orderedDates {
            guard let rows = grouped[dateKey] else { continue }
            let card = UIView()
            card.backgroundColor = MarketTheme.cardBackground
            card.layer.cornerRadius = 14
            card.clipsToBounds = true

            let stack = UIStackView()
            stack.axis = .vertical
            stack.translatesAutoresizingMaskIntoConstraints = false

            let dLbl = UILabel()
            dLbl.text = dateKey
            dLbl.font = .systemFont(ofSize: 12, weight: .medium)
            dLbl.textColor = .secondaryLabel
            let dWrap = UIView()
            dLbl.translatesAutoresizingMaskIntoConstraints = false
            dWrap.addSubview(dLbl)
            NSLayoutConstraint.activate([
                dLbl.topAnchor.constraint(equalTo: dWrap.topAnchor, constant: 10),
                dLbl.leadingAnchor.constraint(equalTo: dWrap.leadingAnchor, constant: 14),
                dLbl.bottomAnchor.constraint(equalTo: dWrap.bottomAnchor, constant: -4),
            ])
            stack.addArrangedSubview(dWrap)

            for (idx, r) in rows.enumerated() {
                let ctrl = UIControl()
                let tLbl = UILabel()
                tLbl.text = r.title
                tLbl.font = .systemFont(ofSize: 14, weight: .medium)
                tLbl.numberOfLines = 2

                let fLbl = UILabel()
                fLbl.text = "\(r.quote.name)  [自选]"
                fLbl.font = .systemFont(ofSize: 11.5)
                fLbl.textColor = .secondaryLabel

                let left = UIStackView(arrangedSubviews: [tLbl, fLbl])
                left.axis = .vertical; left.spacing = 4; left.isUserInteractionEnabled = false

                let timeLbl = UILabel()
                timeLbl.text = "\(r.timeText) ›"
                timeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                timeLbl.textColor = .secondaryLabel
                timeLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

                let hRow = UIStackView(arrangedSubviews: [left, timeLbl])
                hRow.axis = .horizontal; hRow.alignment = .center; hRow.spacing = 8; hRow.isUserInteractionEnabled = false; hRow.translatesAutoresizingMaskIntoConstraints = false
                ctrl.addSubview(hRow)
                NSLayoutConstraint.activate([
                    hRow.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 10),
                    hRow.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14),
                    hRow.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14),
                    hRow.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -10),
                ])

                if idx > 0 {
                    let sep = UIView(); sep.backgroundColor = .separator.withAlphaComponent(0.3); sep.translatesAutoresizingMaskIntoConstraints = false
                    ctrl.addSubview(sep)
                    NSLayoutConstraint.activate([sep.topAnchor.constraint(equalTo: ctrl.topAnchor), sep.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14), sep.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14), sep.heightAnchor.constraint(equalToConstant: 0.5)])
                }

                ctrl.addAction(UIAction { [weak self] _ in
                    let bundle = MarketService.shared.fundDetailBundle(for: r.quote)
                    self?.navigationController?.pushViewController(FundProfileFullViewController(bundle: bundle, initialTab: 1), animated: true)
                }, for: .touchUpInside)
                stack.addArrangedSubview(ctrl)
            }

            card.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: card.topAnchor),
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -4),
            ])
            contentStack.addArrangedSubview(card)
        }
    }

    private func renderBrowseTab() {
        let headLbl = UILabel(); headLbl.text = "基金"; headLbl.font = .systemFont(ofSize: 15, weight: .bold)
        let pkBtn = UIButton(type: .system)
        pkBtn.setTitle("🆚 基金对比", for: .normal)
        pkBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        pkBtn.setTitleColor(.systemBlue, for: .normal)
        pkBtn.addTarget(self, action: #selector(openCompare), for: .touchUpInside)
        let topRow = UIStackView(arrangedSubviews: [headLbl, UIView(), pkBtn])
        topRow.axis = .horizontal; topRow.alignment = .center
        contentStack.addArrangedSubview(topRow)

        let records = MarketStore.shared.fundBrowseRecords
        if records.isEmpty {
            let empty = UILabel()
            empty.text = "暂无基金浏览记录，点开任意基金详情后将自动记录。"
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .secondaryLabel
            empty.numberOfLines = 0
            empty.textAlignment = .center
            contentStack.addArrangedSubview(empty)
            return
        }

        let catalogMap = Dictionary(uniqueKeysWithValues: (MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog).map { ($0.id, $0) })
        var orderedDates: [String] = []
        var grouped: [String: [FundBrowseRecord]] = [:]
        for r in records {
            if grouped[r.dateString] == nil { orderedDates.append(r.dateString) }
            grouped[r.dateString, default: []].append(r)
        }

        for dateKey in orderedDates {
            guard let rows = grouped[dateKey] else { continue }
            let card = UIView()
            card.backgroundColor = MarketTheme.cardBackground
            card.layer.cornerRadius = 14
            card.clipsToBounds = true
            let stack = UIStackView(); stack.axis = .vertical; stack.translatesAutoresizingMaskIntoConstraints = false

            let dLbl = UILabel(); dLbl.text = dateKey; dLbl.font = .systemFont(ofSize: 12, weight: .medium); dLbl.textColor = .secondaryLabel
            let dWrap = UIView(); dLbl.translatesAutoresizingMaskIntoConstraints = false; dWrap.addSubview(dLbl)
            NSLayoutConstraint.activate([dLbl.topAnchor.constraint(equalTo: dWrap.topAnchor, constant: 10), dLbl.leadingAnchor.constraint(equalTo: dWrap.leadingAnchor, constant: 14), dLbl.bottomAnchor.constraint(equalTo: dWrap.bottomAnchor, constant: -4)])
            stack.addArrangedSubview(dWrap)

            for r in rows {
                let quote = catalogMap[r.id] ?? MarketQuote(
                    id: r.id, code: r.code, name: r.name, shortName: String(r.name.prefix(6)),
                    kind: .fund, region: .fund, price: 1.0, prevClose: 1.0, open: 1.0, high: 1.0, low: 1.0,
                    change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
                )
                let ctrl = UIControl()
                let nLbl = UILabel(); nLbl.text = r.name; nLbl.font = .systemFont(ofSize: 14, weight: .medium); nLbl.lineBreakMode = .byTruncatingTail
                let cLbl = UILabel(); cLbl.text = r.code; cLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular); cLbl.textColor = .secondaryLabel
                let left = UIStackView(arrangedSubviews: [nLbl, cLbl]); left.axis = .vertical; left.spacing = 2; left.isUserInteractionEnabled = false

                let chev = UILabel(); chev.text = "›"; chev.textColor = .tertiaryLabel; chev.font = .systemFont(ofSize: 16)
                let watched = MarketStore.shared.isWatched(r.id)
                let wBtn = UIButton(type: .system)
                wBtn.setTitle(watched ? "✓" : "+", for: .normal)
                wBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
                wBtn.setTitleColor(watched ? .white : .secondaryLabel, for: .normal)
                wBtn.backgroundColor = watched ? .systemBlue : .clear
                wBtn.layer.borderColor = (watched ? UIColor.systemBlue : UIColor.systemGray3).cgColor
                wBtn.layer.borderWidth = 1
                wBtn.layer.cornerRadius = 4
                wBtn.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([wBtn.widthAnchor.constraint(equalToConstant: 20), wBtn.heightAnchor.constraint(equalToConstant: 20)])
                wBtn.addAction(UIAction { [weak self] _ in
                    MarketStore.shared.toggleWatch(quote)
                    self?.renderContent()
                }, for: .touchUpInside)

                let hRow = UIStackView(arrangedSubviews: [left, chev, wBtn])
                hRow.axis = .horizontal; hRow.alignment = .center; hRow.spacing = 10; hRow.translatesAutoresizingMaskIntoConstraints = false
                ctrl.addSubview(hRow)
                NSLayoutConstraint.activate([
                    hRow.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 10),
                    hRow.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14),
                    hRow.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14),
                    hRow.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -10),
                ])
                ctrl.addAction(UIAction { [weak self] _ in
                    self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: quote), animated: true)
                }, for: .touchUpInside)
                stack.addArrangedSubview(ctrl)
            }

            card.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.topAnchor.constraint(equalTo: card.topAnchor),
                stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
                stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -4),
            ])
            contentStack.addArrangedSubview(card)
        }
    }

    @objc private func openReminderHub() {
        navigationController?.pushViewController(MarketFundReminderHubViewController(), animated: true)
    }

    @objc private func openCompare() {
        let first = MarketStore.shared.watchlist.first(where: { $0.kind == .fund }) ?? MarketService.shared.hotFundsCatalog[0]
        navigationController?.pushViewController(FundCompareSelectViewController(preselectedFund: first), animated: true)
    }
}

// MARK: - 4. 提醒服务独立入口页（3项通用开关 + 自定义提醒：持仓涨跌提醒 / 自选异动提醒）

final class MarketFundReminderHubViewController: UIViewController {
    private let scrollView = UIScrollView()
    private let stack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "提醒服务"
        view.backgroundColor = MarketTheme.pageBackground

        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        renderHub()
    }

    private func renderHub() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let s = MarketStore.shared.fundReminderSettings

        stack.addArrangedSubview(makeSwitchCard(
            title: "重大事项提醒",
            subtitle: "基金经理变更、基金暂停申赎等重大事项提醒",
            isOn: s.majorNoticeOn
        ) { on in
            var cur = MarketStore.shared.fundReminderSettings
            cur.majorNoticeOn = on
            MarketStore.shared.fundReminderSettings = cur
        })

        stack.addArrangedSubview(makeSwitchCard(
            title: "投资机会提醒",
            subtitle: "产品或行业有重大利好发生时提醒",
            isOn: s.opportunityOn
        ) { on in
            var cur = MarketStore.shared.fundReminderSettings
            cur.opportunityOn = on
            MarketStore.shared.fundReminderSettings = cur
        })

        stack.addArrangedSubview(makeSwitchCard(
            title: "稳健产品连涨提醒",
            subtitle: "你关注的稳健基金发生连续上涨提醒",
            isOn: s.steadyRiseOn
        ) { on in
            var cur = MarketStore.shared.fundReminderSettings
            cur.steadyRiseOn = on
            MarketStore.shared.fundReminderSettings = cur
        })

        let div = UILabel()
        div.text = "————  自定义提醒  ————"
        div.font = .systemFont(ofSize: 12)
        div.textColor = .secondaryLabel
        div.textAlignment = .center
        stack.addArrangedSubview(div)

        stack.addArrangedSubview(makeCustomAlertCard(
            title: "持仓涨跌提醒",
            subtitle: "你的持仓基金收益率涨、跌到设置数值时发出提醒",
            isOn: s.holdingAlertOn,
            onToggle: { on in
                var cur = MarketStore.shared.fundReminderSettings
                cur.holdingAlertOn = on
                MarketStore.shared.fundReminderSettings = cur
            },
            onOpenDetail: { [weak self] in
                self?.navigationController?.pushViewController(MarketFundHoldingAlertViewController(), animated: true)
            }
        ))

        stack.addArrangedSubview(makeCustomAlertCard(
            title: "自选异动提醒",
            subtitle: "基金净值涨跌、跟踪行业涨跌等",
            isOn: s.watchlistAlertOn,
            onToggle: { on in
                var cur = MarketStore.shared.fundReminderSettings
                cur.watchlistAlertOn = on
                MarketStore.shared.fundReminderSettings = cur
            },
            onOpenDetail: { [weak self] in
                self?.navigationController?.pushViewController(MarketFundWatchlistAlertViewController(), animated: true)
            }
        ))
    }

    private func makeSwitchCard(title: String, subtitle: String, isOn: Bool, onToggle: @escaping (Bool) -> Void) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14

        let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 15.5, weight: .bold)
        let sub = UILabel(); sub.text = subtitle; sub.font = .systemFont(ofSize: 12); sub.textColor = .secondaryLabel; sub.numberOfLines = 0
        let left = UIStackView(arrangedSubviews: [t, sub]); left.axis = .vertical; left.spacing = 4

        let sw = UISwitch()
        sw.isOn = isOn
        sw.onTintColor = .systemBlue
        sw.addAction(UIAction { _ in onToggle(sw.isOn) }, for: .valueChanged)

        let row = UIStackView(arrangedSubviews: [left, sw])
        row.axis = .horizontal; row.alignment = .center; row.spacing = 12; row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        return card
    }

    private func makeCustomAlertCard(
        title: String,
        subtitle: String,
        isOn: Bool,
        onToggle: @escaping (Bool) -> Void,
        onOpenDetail: @escaping () -> Void
    ) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true

        let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 15.5, weight: .bold)
        let sub = UILabel(); sub.text = subtitle; sub.font = .systemFont(ofSize: 12); sub.textColor = .secondaryLabel; sub.numberOfLines = 0
        let left = UIStackView(arrangedSubviews: [t, sub]); left.axis = .vertical; left.spacing = 4

        let sw = UISwitch()
        sw.isOn = isOn
        sw.onTintColor = .systemBlue
        sw.addAction(UIAction { _ in onToggle(sw.isOn) }, for: .valueChanged)

        let topRow = UIStackView(arrangedSubviews: [left, sw])
        topRow.axis = .horizontal; topRow.alignment = .center; topRow.spacing = 12

        let sep = UIView(); sep.backgroundColor = .separator.withAlphaComponent(0.35); sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true

        let detailCtrl = UIControl()
        let dLbl = UILabel(); dLbl.text = "具体数值设置"; dLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
        let chev = UILabel(); chev.text = "›"; chev.font = .systemFont(ofSize: 16); chev.textColor = .secondaryLabel
        let dRow = UIStackView(arrangedSubviews: [dLbl, UIView(), chev]); dRow.axis = .horizontal; dRow.alignment = .center; dRow.isUserInteractionEnabled = false; dRow.translatesAutoresizingMaskIntoConstraints = false
        detailCtrl.addSubview(dRow)
        NSLayoutConstraint.activate([
            dRow.topAnchor.constraint(equalTo: detailCtrl.topAnchor, constant: 10),
            dRow.leadingAnchor.constraint(equalTo: detailCtrl.leadingAnchor),
            dRow.trailingAnchor.constraint(equalTo: detailCtrl.trailingAnchor),
            dRow.bottomAnchor.constraint(equalTo: detailCtrl.bottomAnchor, constant: -4),
        ])
        detailCtrl.addAction(UIAction { _ in onOpenDetail() }, for: .touchUpInside)

        let v = UIStackView(arrangedSubviews: [topRow, sep, detailCtrl])
        v.axis = .vertical; v.spacing = 10; v.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            v.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            v.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            v.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
        ])
        return card
    }
}

// MARK: - 5. 持仓涨跌设置（独立页面：收益率涨到 / 收益率跌到，两 Tab 结构一致）

final class MarketFundHoldingAlertViewController: UIViewController {
    private let tabSeg = UISegmentedControl(items: ["收益率涨到", "收益率跌到"])
    private let scrollView = UIScrollView()
    private let listStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "持仓涨跌设置"
        view.backgroundColor = MarketTheme.pageBackground

        tabSeg.selectedSegmentIndex = 0
        tabSeg.addTarget(self, action: #selector(renderList), for: .valueChanged)
        tabSeg.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabSeg)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let hL = UILabel(); hL.text = "基金名称 & 代码"; hL.font = .systemFont(ofSize: 12); hL.textColor = .secondaryLabel
        let hR = UILabel(); hR.text = "提醒收益率"; hR.font = .systemFont(ofSize: 12); hR.textColor = .secondaryLabel
        let head = UIStackView(arrangedSubviews: [hL, UIView(), hR])
        head.axis = .horizontal; head.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(head)

        let sep = UIView(); sep.backgroundColor = .separator.withAlphaComponent(0.35); sep.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(sep)

        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(scrollView)

        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(listStack)

        NSLayoutConstraint.activate([
            tabSeg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            tabSeg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            tabSeg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            card.topAnchor.constraint(equalTo: tabSeg.bottomAnchor, constant: 10),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            card.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),

            head.topAnchor.constraint(equalTo: card.topAnchor, constant: 11),
            head.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            head.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -68),

            sep.topAnchor.constraint(equalTo: head.bottomAnchor, constant: 10),
            sep.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5),

            scrollView.topAnchor.constraint(equalTo: sep.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            listStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
        ])

        renderList()
    }

    @objc private func renderList() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let tab = tabSeg.selectedSegmentIndex
        let holdings = MarketStore.shared.holdings
        let watchedFunds = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        let heldFunds = watchedFunds.filter { (holdings[$0.id]?.shares ?? 0) > 0 }
        let displayFunds = heldFunds.isEmpty ? watchedFunds : heldFunds

        if displayFunds.isEmpty {
            let lbl = UILabel()
            lbl.text = "暂无自选或持仓基金，请先在基金自选中添加。"
            lbl.font = .systemFont(ofSize: 13)
            lbl.textColor = .secondaryLabel
            lbl.textAlignment = .center
            lbl.numberOfLines = 0
            let wrap = UIView()
            lbl.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 40),
                lbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 20),
                lbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -20),
                lbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -40),
            ])
            listStack.addArrangedSubview(wrap)
            return
        }

        let settings = MarketStore.shared.fundReminderSettings
        for fund in displayFunds {
            let key = "\(fund.id)_\(tab)"
            let rule = settings.holdingRules[key] ?? FundAlertRule(thresholdPct: 0, isEnabled: false)

            let holdPct: String
            if let h = holdings[fund.id], h.costPrice > 0 {
                let p = (fund.price - h.costPrice) / h.costPrice * 100
                holdPct = String(format: "%.2f%%", p)
            } else {
                holdPct = MarketTheme.formatPercent(fund.changePercent)
            }

            let row = UIView()
            let nLbl = UILabel(); nLbl.text = fund.name; nLbl.font = .systemFont(ofSize: 14, weight: .semibold); nLbl.numberOfLines = 2
            let sLbl = UILabel(); sLbl.text = "\(fund.code) | 持仓收益率: \(holdPct)"; sLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular); sLbl.textColor = .secondaryLabel
            let left = UIStackView(arrangedSubviews: [nLbl, sLbl]); left.axis = .vertical; left.spacing = 3

            let tf = UITextField()
            tf.text = rule.thresholdPct == 0 ? "0" : String(format: "%.1f", rule.thresholdPct)
            tf.keyboardType = .decimalPad
            tf.textAlignment = .center
            tf.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
            tf.backgroundColor = MarketTheme.softFill
            tf.layer.cornerRadius = 6
            tf.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([tf.widthAnchor.constraint(equalToConstant: 52), tf.heightAnchor.constraint(equalToConstant: 30)])
            tf.addAction(UIAction { _ in
                var cur = MarketStore.shared.fundReminderSettings
                var r = cur.holdingRules[key] ?? FundAlertRule(thresholdPct: 0, isEnabled: false)
                r.thresholdPct = Double(tf.text ?? "") ?? 0
                cur.holdingRules[key] = r
                MarketStore.shared.fundReminderSettings = cur
            }, for: .editingDidEnd)

            let pctLbl = UILabel(); pctLbl.text = "%"; pctLbl.font = .systemFont(ofSize: 13, weight: .bold); pctLbl.textColor = MarketTheme.upColor

            let sw = UISwitch()
            sw.isOn = rule.isEnabled
            sw.onTintColor = .systemBlue
            sw.addAction(UIAction { _ in
                var cur = MarketStore.shared.fundReminderSettings
                var r = cur.holdingRules[key] ?? FundAlertRule(thresholdPct: Double(tf.text ?? "") ?? 0, isEnabled: false)
                r.isEnabled = sw.isOn
                cur.holdingRules[key] = r
                MarketStore.shared.fundReminderSettings = cur
            }, for: .valueChanged)

            let h = UIStackView(arrangedSubviews: [left, tf, pctLbl, sw])
            h.axis = .horizontal; h.alignment = .center; h.spacing = 8; h.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(h)

            let sep = UIView(); sep.backgroundColor = .separator.withAlphaComponent(0.3); sep.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(sep)

            NSLayoutConstraint.activate([
                h.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
                h.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                h.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                h.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),

                sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 0.5),
            ])
            listStack.addArrangedSubview(row)
        }
    }
}

// MARK: - 6. 自选异动设置（独立页面：4 Tab 结构一致 + 单个设置 / 批量设置自由切换）

final class MarketFundWatchlistAlertViewController: UIViewController {
    private let tabTitles = ["净值日涨幅", "净值日跌幅", "跟踪指数涨幅", "跟踪指数跌幅"]
    private var selectedTab = 0
    private var isBatchMode = false
    private var selectedIds: Set<String> = []

    private let tabsScroll = UIScrollView()
    private let tabsStack = UIStackView()
    private let colRightLbl = UILabel()
    private let scrollView = UIScrollView()
    private let listStack = UIStackView()

    private let batchFooter = UIView()
    private var batchFooterHeightConstraint: NSLayoutConstraint?
    private let selectAllBtn = UIButton(type: .system)
    private let batchApplyBtn = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "自选异动设置"
        view.backgroundColor = MarketTheme.pageBackground

        updateRightBarButton()
        setupLayout()
        renderTabs()
        renderList()
    }

    private func updateRightBarButton() {
        let btn = UIBarButtonItem(
            title: isBatchMode ? "完成" : "批量设置",
            style: isBatchMode ? .done : .plain,
            target: self,
            action: #selector(toggleBatchMode)
        )
        btn.tintColor = isBatchMode ? .systemBlue : .label
        navigationItem.rightBarButtonItem = btn
    }

    private func setupLayout() {
        tabsScroll.showsHorizontalScrollIndicator = false
        tabsScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabsScroll)

        tabsStack.axis = .horizontal
        tabsStack.spacing = 18
        tabsStack.alignment = .fill
        tabsStack.translatesAutoresizingMaskIntoConstraints = false
        tabsScroll.addSubview(tabsStack)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let hL = UILabel(); hL.text = "基金名称 & 代码"; hL.font = .systemFont(ofSize: 12); hL.textColor = .secondaryLabel
        colRightLbl.font = .systemFont(ofSize: 12); colRightLbl.textColor = .secondaryLabel
        let head = UIStackView(arrangedSubviews: [hL, UIView(), colRightLbl])
        head.axis = .horizontal; head.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(head)

        let sep = UIView(); sep.backgroundColor = .separator.withAlphaComponent(0.35); sep.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(sep)

        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(scrollView)

        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(listStack)

        // 底部批量操作栏
        batchFooter.backgroundColor = MarketTheme.cardBackground
        batchFooter.clipsToBounds = true
        batchFooter.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(batchFooter)
        let bfH = batchFooter.heightAnchor.constraint(equalToConstant: 0)
        batchFooterHeightConstraint = bfH

        selectAllBtn.setTitle("○ 全选", for: .normal)
        selectAllBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        selectAllBtn.setTitleColor(.label, for: .normal)
        selectAllBtn.addTarget(self, action: #selector(toggleSelectAll), for: .touchUpInside)

        batchApplyBtn.setTitle("设置涨跌幅度", for: .normal)
        batchApplyBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .semibold)
        batchApplyBtn.setTitleColor(.white, for: .normal)
        batchApplyBtn.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.35)
        batchApplyBtn.layer.cornerRadius = 21
        batchApplyBtn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 26, bottom: 10, right: 26)
        batchApplyBtn.addTarget(self, action: #selector(applyBatchTapped), for: .touchUpInside)

        let bfRow = UIStackView(arrangedSubviews: [selectAllBtn, UIView(), batchApplyBtn])
        bfRow.axis = .horizontal; bfRow.alignment = .center; bfRow.translatesAutoresizingMaskIntoConstraints = false
        batchFooter.addSubview(bfRow)

        NSLayoutConstraint.activate([
            tabsScroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            tabsScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabsScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabsScroll.heightAnchor.constraint(equalToConstant: 40),

            tabsStack.topAnchor.constraint(equalTo: tabsScroll.contentLayoutGuide.topAnchor),
            tabsStack.leadingAnchor.constraint(equalTo: tabsScroll.contentLayoutGuide.leadingAnchor, constant: 16),
            tabsStack.trailingAnchor.constraint(equalTo: tabsScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            tabsStack.bottomAnchor.constraint(equalTo: tabsScroll.contentLayoutGuide.bottomAnchor),
            tabsStack.heightAnchor.constraint(equalTo: tabsScroll.frameLayoutGuide.heightAnchor),

            batchFooter.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            batchFooter.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            batchFooter.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            bfH,

            bfRow.leadingAnchor.constraint(equalTo: batchFooter.leadingAnchor, constant: 16),
            bfRow.trailingAnchor.constraint(equalTo: batchFooter.trailingAnchor, constant: -16),
            bfRow.centerYAnchor.constraint(equalTo: batchFooter.centerYAnchor),

            card.topAnchor.constraint(equalTo: tabsScroll.bottomAnchor, constant: 8),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            card.bottomAnchor.constraint(equalTo: batchFooter.topAnchor, constant: -8),

            head.topAnchor.constraint(equalTo: card.topAnchor, constant: 11),
            head.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            head.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -68),

            sep.topAnchor.constraint(equalTo: head.bottomAnchor, constant: 10),
            sep.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5),

            scrollView.topAnchor.constraint(equalTo: sep.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            listStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
        ])
    }

    private func renderTabs() {
        tabsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (i, t) in tabTitles.enumerated() {
            let on = i == selectedTab
            let wrap = UIView()
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .systemBlue : .secondaryLabel, for: .normal)
            b.translatesAutoresizingMaskIntoConstraints = false
            b.addAction(UIAction { [weak self] _ in
                self?.selectedTab = i
                self?.renderTabs()
                self?.renderList()
            }, for: .touchUpInside)
            wrap.addSubview(b)
            NSLayoutConstraint.activate([
                b.topAnchor.constraint(equalTo: wrap.topAnchor),
                b.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
                b.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
                b.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            ])
            if on {
                let bar = UIView()
                bar.backgroundColor = .systemBlue
                bar.layer.cornerRadius = 1.5
                bar.translatesAutoresizingMaskIntoConstraints = false
                wrap.addSubview(bar)
                NSLayoutConstraint.activate([
                    bar.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
                    bar.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
                    bar.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
                    bar.heightAnchor.constraint(equalToConstant: 2.5),
                ])
            }
            tabsStack.addArrangedSubview(wrap)
        }
    }

    private func renderList() {
        colRightLbl.text = selectedTab % 2 == 0 ? "日涨幅值" : "日跌幅值"
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let funds = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        if funds.isEmpty {
            let lbl = UILabel()
            lbl.text = "暂无自选基金，请先添加基金到自选。"
            lbl.font = .systemFont(ofSize: 13); lbl.textColor = .secondaryLabel; lbl.textAlignment = .center
            let wrap = UIView(); lbl.translatesAutoresizingMaskIntoConstraints = false; wrap.addSubview(lbl)
            NSLayoutConstraint.activate([lbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 40), lbl.centerXAnchor.constraint(equalTo: wrap.centerXAnchor), lbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -40)])
            listStack.addArrangedSubview(wrap)
            return
        }

        let settings = MarketStore.shared.fundReminderSettings
        for fund in funds {
            let key = "\(fund.id)_\(selectedTab)"
            let rule = settings.watchlistRules[key] ?? FundAlertRule(thresholdPct: 0, isEnabled: false)

            let row = UIControl()
            let nLbl = UILabel(); nLbl.text = fund.name; nLbl.font = .systemFont(ofSize: 14, weight: .semibold); nLbl.numberOfLines = 2
            let sLbl = UILabel(); sLbl.text = "\(fund.code) | 最新净值: \(String(format: "%.4f", fund.price))"; sLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular); sLbl.textColor = .secondaryLabel
            let left = UIStackView(arrangedSubviews: [nLbl, sLbl]); left.axis = .vertical; left.spacing = 3; left.isUserInteractionEnabled = false

            var arranged: [UIView] = []
            if isBatchMode {
                let checked = selectedIds.contains(fund.id)
                let chk = UIImageView(image: UIImage(systemName: checked ? "checkmark.circle.fill" : "circle"))
                chk.tintColor = checked ? .systemBlue : .tertiaryLabel
                chk.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([chk.widthAnchor.constraint(equalToConstant: 22), chk.heightAnchor.constraint(equalToConstant: 22)])
                arranged.append(chk)
            }
            arranged.append(left)

            if isBatchMode {
                let vLbl = UILabel()
                vLbl.text = rule.thresholdPct == 0 ? "0" : String(format: "%.1f", rule.thresholdPct)
                vLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
                vLbl.textColor = .secondaryLabel
                let pLbl = UILabel(); pLbl.text = "%"; pLbl.font = .systemFont(ofSize: 13, weight: .bold); pLbl.textColor = MarketTheme.upColor
                arranged.append(vLbl)
                arranged.append(pLbl)
                row.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    if self.selectedIds.contains(fund.id) { self.selectedIds.remove(fund.id) }
                    else { self.selectedIds.insert(fund.id) }
                    self.renderList()
                }, for: .touchUpInside)
            } else {
                let tf = UITextField()
                tf.text = rule.thresholdPct == 0 ? "0" : String(format: "%.1f", rule.thresholdPct)
                tf.keyboardType = .decimalPad
                tf.textAlignment = .center
                tf.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
                tf.backgroundColor = MarketTheme.softFill
                tf.layer.cornerRadius = 6
                tf.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([tf.widthAnchor.constraint(equalToConstant: 52), tf.heightAnchor.constraint(equalToConstant: 30)])
                tf.addAction(UIAction { _ in
                    var cur = MarketStore.shared.fundReminderSettings
                    var r = cur.watchlistRules[key] ?? FundAlertRule(thresholdPct: 0, isEnabled: false)
                    r.thresholdPct = Double(tf.text ?? "") ?? 0
                    cur.watchlistRules[key] = r
                    MarketStore.shared.fundReminderSettings = cur
                }, for: .editingDidEnd)

                let pLbl = UILabel(); pLbl.text = "%"; pLbl.font = .systemFont(ofSize: 13, weight: .bold); pLbl.textColor = MarketTheme.upColor

                let sw = UISwitch()
                sw.isOn = rule.isEnabled
                sw.onTintColor = .systemBlue
                sw.addAction(UIAction { _ in
                    var cur = MarketStore.shared.fundReminderSettings
                    var r = cur.watchlistRules[key] ?? FundAlertRule(thresholdPct: Double(tf.text ?? "") ?? 0, isEnabled: false)
                    r.isEnabled = sw.isOn
                    cur.watchlistRules[key] = r
                    MarketStore.shared.fundReminderSettings = cur
                }, for: .valueChanged)

                arranged.append(tf)
                arranged.append(pLbl)
                arranged.append(sw)
            }

            let h = UIStackView(arrangedSubviews: arranged)
            h.axis = .horizontal; h.alignment = .center; h.spacing = 8
            h.isUserInteractionEnabled = !isBatchMode
            h.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(h)

            let sep = UIView(); sep.backgroundColor = .separator.withAlphaComponent(0.3); sep.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(sep)

            NSLayoutConstraint.activate([
                h.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
                h.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                h.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                h.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),

                sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 0.5),
            ])
            listStack.addArrangedSubview(row)
        }

        let allSelected = !funds.isEmpty && selectedIds.count == funds.count
        selectAllBtn.setTitle(allSelected ? "● 全选" : "○ 全选", for: .normal)
        selectAllBtn.setTitleColor(allSelected ? .systemBlue : .label, for: .normal)
        batchApplyBtn.backgroundColor = selectedIds.isEmpty ? UIColor.systemBlue.withAlphaComponent(0.35) : .systemBlue
    }

    @objc private func toggleBatchMode() {
        isBatchMode.toggle()
        selectedIds.removeAll()
        updateRightBarButton()
        batchFooterHeightConstraint?.constant = isBatchMode ? 62 : 0
        renderList()
        UIView.animate(withDuration: 0.2) { self.view.layoutIfNeeded() }
    }

    @objc private func toggleSelectAll() {
        let funds = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        if selectedIds.count == funds.count {
            selectedIds.removeAll()
        } else {
            selectedIds = Set(funds.map(\.id))
        }
        renderList()
    }

    @objc private func applyBatchTapped() {
        guard !selectedIds.isEmpty else { return }
        let alert = UIAlertController(title: "批量设置\(tabTitles[selectedTab])", message: "已选择 \(selectedIds.count) 只基金，请输入提醒阈值（%）", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "例如 3 或 5"
            tf.keyboardType = .decimalPad
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "确定", style: .default) { [weak self] _ in
            guard let self, let val = Double(alert.textFields?.first?.text ?? ""), val > 0 else { return }
            var cur = MarketStore.shared.fundReminderSettings
            for fid in self.selectedIds {
                cur.watchlistRules["\(fid)_\(self.selectedTab)"] = FundAlertRule(thresholdPct: val, isEnabled: true)
            }
            MarketStore.shared.fundReminderSettings = cur
            self.renderList()
        })
        present(alert, animated: true)
    }
}
