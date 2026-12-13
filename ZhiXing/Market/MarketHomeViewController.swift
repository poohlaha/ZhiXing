//
//  MarketHomeViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 「行情」主页面：大盘指数横滑+吸顶、三大频道（股票/基金/黄金·期货·外汇）、可折叠市场概况、板块涨跌、热门列表
final class MarketHomeViewController: UIViewController {
    private var activeIndices: [MarketQuote] = []
    private var stockQuotes: [MarketQuote] = MarketService.shared.hotStocksCatalog
    private var fundQuotes: [MarketQuote] = MarketService.shared.hotFundsCatalog
    private var commodityQuotes: [MarketQuote] = MarketService.shared.hotCommoditiesCatalog

    private var currentChannel: MarketChannel = .stock
    private var isOverviewExpanded = true
    private var lastFetchDate: Date?

    private let stickyIndexBar = UIView()
    private let stickyIndexStack = UIStackView()
    private var stickyIndexHeightConstraint: NSLayoutConstraint?

    private let scrollView = UIScrollView()
    private let refreshControl = UIRefreshControl()
    private let contentStack = UIStackView()

    private let indexScrollView = UIScrollView()
    private let indexStripStack = UIStackView()

    private let channelSegment = UISegmentedControl(items: MarketChannel.allCases.map(\.title))

    private let overviewContainer = UIView()
    private let overviewBodyStack = UIStackView()
    private let overviewToggleButton = UIButton(type: .system)

    private let sectorSectionTitle = UILabel()
    private let sectorGridStack = UIStackView()

    private let listSectionTitle = UILabel()
    private let listCardView = UIView()
    private let listRowsStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        title = "行情"

        setupNavigationBar()
        setupLayout()
        reloadFromStore()
        fetchLiveMarketData()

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
        reloadFromStore()
        // 首次进入或超过 15 秒自动静默刷新实时行情
        if lastFetchDate == nil || Date().timeIntervalSince(lastFetchDate ?? .distantPast) > 15 {
            fetchLiveMarketData()
        }
    }

    // MARK: - 导航栏（右侧：★ 自选 + 🔍 搜索 + ⇄ 红绿切换）

    private func setupNavigationBar() {
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)

        let watchBtn = UIButton(type: .system)
        watchBtn.setTitle("★ 自选", for: .normal)
        watchBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        watchBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        watchBtn.backgroundColor = MarketTheme.primarySoftBackground
        watchBtn.layer.cornerRadius = 13
        watchBtn.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)
        watchBtn.addTarget(self, action: #selector(openWatchlist), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: iconConfig), for: .normal)
        searchBtn.tintColor = .label
        searchBtn.accessibilityLabel = "搜索"
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        searchBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let colorBtn = UIButton(type: .system)
        let colorIconConfig = UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)
        colorBtn.setImage(UIImage(systemName: "arrow.left.arrow.right", withConfiguration: colorIconConfig), for: .normal)
        colorBtn.tintColor = .label
        colorBtn.accessibilityLabel = "切换红涨绿跌"
        colorBtn.translatesAutoresizingMaskIntoConstraints = false
        colorBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        colorBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        colorBtn.addTarget(self, action: #selector(toggleColorScheme), for: .touchUpInside)

        let rightStack = UIStackView(arrangedSubviews: [watchBtn, searchBtn, colorBtn])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 4

        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)
    }

    // MARK: - 布局

    private func setupLayout() {
        // 顶部滚动吸顶 3 大指数缩略栏
        stickyIndexBar.backgroundColor = MarketTheme.cardBackground
        stickyIndexBar.clipsToBounds = true
        stickyIndexBar.alpha = 0
        stickyIndexBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stickyIndexBar)

        let stickyDivider = UIView()
        stickyDivider.backgroundColor = .separator
        stickyDivider.translatesAutoresizingMaskIntoConstraints = false
        stickyIndexBar.addSubview(stickyDivider)

        stickyIndexStack.axis = .horizontal
        stickyIndexStack.distribution = .fillEqually
        stickyIndexStack.spacing = 6
        stickyIndexStack.translatesAutoresizingMaskIntoConstraints = false
        stickyIndexBar.addSubview(stickyIndexStack)

        scrollView.delegate = self
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        scrollView.refreshControl = refreshControl

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        let stickyHeight = stickyIndexBar.heightAnchor.constraint(equalToConstant: 0)
        stickyIndexHeightConstraint = stickyHeight

        NSLayoutConstraint.activate([
            stickyIndexBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stickyIndexBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stickyIndexBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stickyHeight,

            stickyIndexStack.topAnchor.constraint(equalTo: stickyIndexBar.topAnchor),
            stickyIndexStack.leadingAnchor.constraint(equalTo: stickyIndexBar.leadingAnchor, constant: 10),
            stickyIndexStack.trailingAnchor.constraint(equalTo: stickyIndexBar.trailingAnchor, constant: -10),
            stickyIndexStack.bottomAnchor.constraint(equalTo: stickyIndexBar.bottomAnchor),

            stickyDivider.leadingAnchor.constraint(equalTo: stickyIndexBar.leadingAnchor),
            stickyDivider.trailingAnchor.constraint(equalTo: stickyIndexBar.trailingAnchor),
            stickyDivider.bottomAnchor.constraint(equalTo: stickyIndexBar.bottomAnchor),
            stickyDivider.heightAnchor.constraint(equalToConstant: 0.5),

            scrollView.topAnchor.constraint(equalTo: stickyIndexBar.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 8),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 1. 大盘指数横滑区
        indexScrollView.showsHorizontalScrollIndicator = false
        indexScrollView.clipsToBounds = false
        indexScrollView.translatesAutoresizingMaskIntoConstraints = false
        indexScrollView.heightAnchor.constraint(equalToConstant: 96).isActive = true

        indexStripStack.axis = .horizontal
        indexStripStack.spacing = 10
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

        // 2. 三大频道切换（股票 ｜ 基金 ｜ 黄金·期货·外汇）
        channelSegment.selectedSegmentIndex = 0
        channelSegment.addTarget(self, action: #selector(channelChanged), for: .valueChanged)
        contentStack.addArrangedSubview(channelSegment)

        // 3. 市场概况卡片（仅股票频道显示）
        setupOverviewCard()
        contentStack.addArrangedSubview(overviewContainer)

        // 4. 板块涨跌 3×2 网格
        sectorSectionTitle.font = .systemFont(ofSize: 15, weight: .bold)
        sectorSectionTitle.textColor = .label
        contentStack.addArrangedSubview(sectorSectionTitle)

        sectorGridStack.axis = .vertical
        sectorGridStack.spacing = 8
        contentStack.addArrangedSubview(sectorGridStack)

        // 5. 热门标的列表
        listSectionTitle.font = .systemFont(ofSize: 15, weight: .bold)
        listSectionTitle.textColor = .label
        contentStack.addArrangedSubview(listSectionTitle)

        listCardView.backgroundColor = MarketTheme.cardBackground
        listCardView.layer.cornerRadius = 15
        listCardView.clipsToBounds = true
        listRowsStack.axis = .vertical
        listRowsStack.translatesAutoresizingMaskIntoConstraints = false
        listCardView.addSubview(listRowsStack)
        NSLayoutConstraint.activate([
            listRowsStack.topAnchor.constraint(equalTo: listCardView.topAnchor),
            listRowsStack.leadingAnchor.constraint(equalTo: listCardView.leadingAnchor),
            listRowsStack.trailingAnchor.constraint(equalTo: listCardView.trailingAnchor),
            listRowsStack.bottomAnchor.constraint(equalTo: listCardView.bottomAnchor),
        ])
        contentStack.addArrangedSubview(listCardView)
    }

    private func setupOverviewCard() {
        overviewContainer.backgroundColor = MarketTheme.cardBackground
        overviewContainer.layer.cornerRadius = 16

        let header = UIStackView()
        header.axis = .horizontal
        header.alignment = .center
        header.spacing = 8
        header.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "市场概况"
        titleLbl.font = .systemFont(ofSize: 15.5, weight: .bold)

        overviewToggleButton.setTitle("收起", for: .normal)
        overviewToggleButton.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        overviewToggleButton.setTitleColor(.secondaryLabel, for: .normal)
        overviewToggleButton.backgroundColor = MarketTheme.softFill
        overviewToggleButton.layer.cornerRadius = 11
        overviewToggleButton.contentEdgeInsets = UIEdgeInsets(top: 3, left: 10, bottom: 3, right: 10)
        overviewToggleButton.addTarget(self, action: #selector(toggleOverview), for: .touchUpInside)

        let spacer = UIView()
        let subLbl = UILabel()
        subLbl.text = "A股全景"
        subLbl.font = .systemFont(ofSize: 11.5)
        subLbl.textColor = .secondaryLabel

        header.addArrangedSubview(titleLbl)
        header.addArrangedSubview(overviewToggleButton)
        header.addArrangedSubview(spacer)
        header.addArrangedSubview(subLbl)

        overviewBodyStack.axis = .vertical
        overviewBodyStack.spacing = 10
        overviewBodyStack.translatesAutoresizingMaskIntoConstraints = false

        overviewContainer.addSubview(header)
        overviewContainer.addSubview(overviewBodyStack)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: overviewContainer.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: overviewContainer.leadingAnchor, constant: 12),
            header.trailingAnchor.constraint(equalTo: overviewContainer.trailingAnchor, constant: -12),

            overviewBodyStack.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            overviewBodyStack.leadingAnchor.constraint(equalTo: overviewContainer.leadingAnchor, constant: 12),
            overviewBodyStack.trailingAnchor.constraint(equalTo: overviewContainer.trailingAnchor, constant: -12),
            overviewBodyStack.bottomAnchor.constraint(equalTo: overviewContainer.bottomAnchor, constant: -12),
        ])
    }

    // MARK: - 数据与渲染

    @objc private func handleStoreChanged() {
        reloadFromStore()
    }

    private func reloadFromStore() {
        let map = Dictionary(uniqueKeysWithValues: MarketService.shared.allIndicesCatalog.map { ($0.id, $0) })
        let liveMap = Dictionary(uniqueKeysWithValues: activeIndices.map { ($0.id, $0) })
        activeIndices = MarketStore.shared.activeIndexIds.compactMap { liveMap[$0] ?? map[$0] }
        renderIndices()
        renderOverviewBody()
        renderChannelContent()
    }

    @objc private func handlePullRefresh() {
        fetchLiveMarketData()
    }

    private func fetchLiveMarketData() {
        lastFetchDate = Date()

        // 1. 指数 + 个股通过腾讯单次批量请求毫秒级返回，不等待基金接口
        let fastBatch = activeIndices + stockQuotes
        MarketService.shared.fetchLiveQuotes(for: fastBatch) { [weak self] updated in
            guard let self else { return }
            let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
            self.activeIndices = self.activeIndices.map { map[$0.id] ?? $0 }
            self.stockQuotes = self.stockQuotes.map { map[$0.id] ?? $0 }
            MarketStore.shared.updateWatchlistQuotes(updated)
            self.refreshControl.endRefreshing()
            self.renderIndices()
            if self.currentChannel == .stock {
                self.renderChannelContent()
            }
        }

        // 2. 基金估值独立并发拉取，互不阻塞
        MarketService.shared.fetchLiveQuotes(for: fundQuotes) { [weak self] updated in
            guard let self else { return }
            let map = Dictionary(uniqueKeysWithValues: updated.map { ($0.id, $0) })
            self.fundQuotes = self.fundQuotes.map { map[$0.id] ?? $0 }
            MarketStore.shared.updateWatchlistQuotes(updated)
            if self.currentChannel == .fund {
                self.renderChannelContent()
            }
        }
    }

    private func renderIndices() {
        indexStripStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for quote in activeIndices {
            let card = makeIndexCard(quote)
            indexStripStack.addArrangedSubview(card)
        }
        // 末尾「＋ 自定义」卡片
        let customBtn = UIButton(type: .system)
        customBtn.backgroundColor = MarketTheme.cardBackground
        customBtn.layer.cornerRadius = 14
        customBtn.layer.borderWidth = 1
        customBtn.layer.borderColor = MarketTheme.primaryColor.withAlphaComponent(0.38).cgColor
        customBtn.setTitle("＋\n自定义", for: .normal)
        customBtn.titleLabel?.numberOfLines = 2
        customBtn.titleLabel?.textAlignment = .center
        customBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        customBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        customBtn.translatesAutoresizingMaskIntoConstraints = false
        customBtn.widthAnchor.constraint(equalToConstant: 78).isActive = true
        customBtn.addTarget(self, action: #selector(openIndexManager), for: .touchUpInside)
        indexStripStack.addArrangedSubview(customBtn)

        // 吸顶 3 指数
        stickyIndexStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for quote in activeIndices.prefix(3) {
            let btn = UIButton(type: .system)
            let attr = NSMutableAttributedString(
                string: "\(quote.shortName) ",
                attributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: UIColor.label]
            )
            attr.append(NSAttributedString(
                string: "\(Int(quote.price)) \(MarketTheme.formatPercent(quote.changePercent))",
                attributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold),
                    .foregroundColor: MarketTheme.changeColor(for: quote.changePercent),
                ]
            ))
            btn.setAttributedTitle(attr, for: .normal)
            btn.addAction(UIAction { [weak self] _ in
                self?.openStockDetail(quote)
            }, for: .touchUpInside)
            stickyIndexStack.addArrangedSubview(btn)
        }
    }

    private func makeIndexCard(_ quote: MarketQuote) -> UIView {
        let card = UIControl()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.translatesAutoresizingMaskIntoConstraints = false
        card.widthAnchor.constraint(equalToConstant: 122).isActive = true

        let nameLbl = UILabel()
        nameLbl.text = quote.name
        nameLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        nameLbl.textColor = .secondaryLabel

        let priceLbl = UILabel()
        priceLbl.text = quote.formattedPrice
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .bold)
        priceLbl.textColor = MarketTheme.changeColor(for: quote.changePercent)

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(quote.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        pctLbl.textColor = MarketTheme.changeColor(for: quote.changePercent)

        let statusLbl = UILabel()
        statusLbl.text = "• \(quote.statusText)"
        statusLbl.font = .systemFont(ofSize: 10)
        statusLbl.textColor = .tertiaryLabel
        statusLbl.lineBreakMode = .byTruncatingTail

        let stack = UIStackView(arrangedSubviews: [nameLbl, priceLbl, pctLbl, statusLbl])
        stack.axis = .vertical
        stack.spacing = 2.5
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: card.bottomAnchor, constant: -8),
        ])

        card.addAction(UIAction { [weak self] _ in
            self?.openStockDetail(quote)
        }, for: .touchUpInside)
        return card
    }

    private func renderOverviewBody() {
        overviewBodyStack.isHidden = !isOverviewExpanded
        overviewToggleButton.setTitle(isOverviewExpanded ? "收起" : "展开", for: .normal)
        overviewBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard isOverviewExpanded else { return }

        let ov = MarketService.shared.marketOverviewSnapshot()

        // 1. 4个横向入口卡（主力净流入 / 市场情绪 / 昨日涨停表现 / 涨跌停对比）
        let moodScroll = UIScrollView()
        moodScroll.showsHorizontalScrollIndicator = false
        moodScroll.heightAnchor.constraint(equalToConstant: 56).isActive = true
        let moodStack = UIStackView()
        moodStack.axis = .horizontal
        moodStack.spacing = 8
        moodStack.translatesAutoresizingMaskIntoConstraints = false
        moodScroll.addSubview(moodStack)
        NSLayoutConstraint.activate([
            moodStack.topAnchor.constraint(equalTo: moodScroll.contentLayoutGuide.topAnchor),
            moodStack.leadingAnchor.constraint(equalTo: moodScroll.contentLayoutGuide.leadingAnchor),
            moodStack.trailingAnchor.constraint(equalTo: moodScroll.contentLayoutGuide.trailingAnchor),
            moodStack.bottomAnchor.constraint(equalTo: moodScroll.contentLayoutGuide.bottomAnchor),
            moodStack.heightAnchor.constraint(equalTo: moodScroll.frameLayoutGuide.heightAnchor),
        ])

        moodStack.addArrangedSubview(makeMoodChip(
            title: "主力净流入 ›",
            value: String(format: "%.2f亿", ov.mainNetInflowYi),
            color: MarketTheme.changeColor(for: ov.mainNetInflowYi)
        ) { [weak self] in
            self?.pushVC(MarketCapitalFlowViewController())
        })
        moodStack.addArrangedSubview(makeMoodChip(
            title: "市场情绪 ›",
            value: "\(ov.sentimentScore) \(ov.sentimentLabel)",
            color: .systemOrange
        ) { [weak self] in
            self?.pushVC(MarketSentimentViewController())
        })
        moodStack.addArrangedSubview(makeMoodChip(
            title: "昨日涨停表现 ›",
            value: MarketTheme.formatPercent(ov.yesterdayLimitUpPct),
            color: MarketTheme.changeColor(for: ov.yesterdayLimitUpPct)
        ) { [weak self] in
            self?.pushVC(MarketLimitUpViewController())
        })
        moodStack.addArrangedSubview(makeMoodChip(
            title: "涨跌停对比 ›",
            value: "\(ov.limitUpCount) : \(ov.limitDownCount)",
            color: .label
        ) { [weak self] in
            self?.pushVC(MarketLimitRankViewController(initialIsUp: true))
        })
        overviewBodyStack.addArrangedSubview(moodScroll)

        // 2. 9档涨跌分布柱状图
        let histStack = UIStackView()
        histStack.axis = .horizontal
        histStack.distribution = .fillEqually
        histStack.alignment = .bottom
        histStack.spacing = 4
        histStack.heightAnchor.constraint(equalToConstant: 82).isActive = true

        let labels = ["涨停", ">5%", "5-1%", "1-0%", "平盘", "0-1%", "1-5%", ">5%", "跌停"]
        let maxCount = max(1, ov.histogramCounts.max() ?? 1)
        for (idx, count) in ov.histogramCounts.enumerated() {
            let col = UIStackView()
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 3

            let numLbl = UILabel()
            numLbl.text = "\(count)"
            numLbl.font = .monospacedDigitSystemFont(ofSize: 8.5, weight: .bold)

            let barColor: UIColor = idx < 4 ? MarketTheme.upColor : (idx == 4 ? .systemGray : MarketTheme.downColor)
            numLbl.textColor = barColor

            let bar = UIView()
            bar.backgroundColor = barColor
            bar.layer.cornerRadius = 3
            bar.translatesAutoresizingMaskIntoConstraints = false
            let h = max(5, CGFloat(count) / CGFloat(maxCount) * 48)
            bar.widthAnchor.constraint(equalToConstant: 14).isActive = true
            bar.heightAnchor.constraint(equalToConstant: h).isActive = true

            let capLbl = UILabel()
            capLbl.text = labels[idx]
            capLbl.font = .systemFont(ofSize: 8.5)
            capLbl.textColor = .secondaryLabel

            col.addArrangedSubview(numLbl)
            col.addArrangedSubview(bar)
            col.addArrangedSubview(capLbl)
            histStack.addArrangedSubview(col)
        }
        overviewBodyStack.addArrangedSubview(histStack)

        // 3. 涨平跌比例条 + 统计
        let ratioBar = UIStackView()
        ratioBar.axis = .horizontal
        ratioBar.spacing = 2
        ratioBar.layer.cornerRadius = 3
        ratioBar.clipsToBounds = true
        ratioBar.heightAnchor.constraint(equalToConstant: 6).isActive = true

        let upBar = UIView()
        upBar.backgroundColor = MarketTheme.upColor
        let flatBar = UIView()
        flatBar.backgroundColor = .systemGray3
        let downBar = UIView()
        downBar.backgroundColor = MarketTheme.downColor

        ratioBar.addArrangedSubview(upBar)
        ratioBar.addArrangedSubview(flatBar)
        ratioBar.addArrangedSubview(downBar)
        upBar.widthAnchor.constraint(equalTo: downBar.widthAnchor, multiplier: CGFloat(ov.upTotal) / CGFloat(max(1, ov.downTotal))).isActive = true
        flatBar.widthAnchor.constraint(equalToConstant: 10).isActive = true
        overviewBodyStack.addArrangedSubview(ratioBar)

        let ratioText = UIStackView()
        ratioText.axis = .horizontal
        let upLbl = UILabel()
        upLbl.text = "↑ 涨 \(ov.upTotal)家"
        upLbl.font = .systemFont(ofSize: 11.5, weight: .semibold)
        upLbl.textColor = MarketTheme.upColor
        let downLbl = UILabel()
        downLbl.text = "跌 \(ov.downTotal)家 ↓"
        downLbl.font = .systemFont(ofSize: 11.5, weight: .semibold)
        downLbl.textColor = MarketTheme.downColor
        downLbl.textAlignment = .right
        ratioText.addArrangedSubview(upLbl)
        ratioText.addArrangedSubview(downLbl)
        overviewBodyStack.addArrangedSubview(ratioText)

        // 4. 三市成交额
        let volRow = UIStackView()
        volRow.axis = .horizontal
        let volLeft = UILabel()
        volLeft.text = "三市成交额 \(Int(ov.totalVolumeYi))亿"
        volLeft.font = .systemFont(ofSize: 11.5)
        volLeft.textColor = .secondaryLabel
        let volRight = UILabel()
        volRight.text = "较昨日 放量 \(Int(ov.volumeDeltaYi))亿"
        volRight.font = .systemFont(ofSize: 11.5, weight: .semibold)
        volRight.textColor = MarketTheme.upColor
        volRight.textAlignment = .right
        volRow.addArrangedSubview(volLeft)
        volRow.addArrangedSubview(volRight)
        overviewBodyStack.addArrangedSubview(volRow)
    }

    private func makeMoodChip(title: String, value: String, color: UIColor, action: @escaping () -> Void) -> UIView {
        let chip = UIControl()
        chip.backgroundColor = MarketTheme.softFill
        chip.layer.cornerRadius = 10
        chip.translatesAutoresizingMaskIntoConstraints = false
        chip.widthAnchor.constraint(greaterThanOrEqualToConstant: 102).isActive = true

        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 10.5)
        tLbl.textColor = .secondaryLabel

        let vLbl = UILabel()
        vLbl.text = value
        vLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        vLbl.textColor = color

        let stack = UIStackView(arrangedSubviews: [tLbl, vLbl])
        stack.axis = .vertical
        stack.spacing = 4
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        chip.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: chip.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -10),
            stack.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -8),
        ])
        chip.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return chip
    }

    private func renderChannelContent() {
        overviewContainer.isHidden = currentChannel != .stock

        let sectors = MarketService.shared.sectors(for: currentChannel)
        switch currentChannel {
        case .stock:
            sectorSectionTitle.text = "行业板块涨跌"
            listSectionTitle.text = "热门个股（点击看 K 线）"
        case .fund:
            sectorSectionTitle.text = "基金主题板块涨跌"
            listSectionTitle.text = "热门基金（点击看持仓与走势）"
        case .commodity:
            sectorSectionTitle.text = "商品与外汇板块"
            listSectionTitle.text = "黄金 · 期货 · 外汇"
        }

        // 3×2 板块网格
        sectorGridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for rowIdx in stride(from: 0, to: sectors.count, by: 3) {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
            for sector in sectors[rowIdx ..< min(rowIdx + 3, sectors.count)] {
                row.addArrangedSubview(makeSectorTile(sector))
            }
            sectorGridStack.addArrangedSubview(row)
        }

        // 列表明细
        let items: [MarketQuote]
        switch currentChannel {
        case .stock: items = stockQuotes
        case .fund: items = fundQuotes
        case .commodity: items = commodityQuotes
        }

        listRowsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (idx, quote) in items.enumerated() {
            let row = MarketQuoteRowView(quote: quote, showDivider: idx < items.count - 1)
            row.onTap = { [weak self] in
                if quote.kind == .fund {
                    self?.openFundDetail(quote)
                } else {
                    self?.openStockDetail(quote)
                }
            }
            listRowsStack.addArrangedSubview(row)
        }
    }

    private func makeSectorTile(_ sector: MarketSector) -> UIView {
        let tile = UIControl()
        tile.backgroundColor = MarketTheme.changeSoftBackground(for: sector.changePercent)
        tile.layer.cornerRadius = 12

        let nameLbl = UILabel()
        nameLbl.text = sector.name
        nameLbl.font = .systemFont(ofSize: 12.5, weight: .bold)
        nameLbl.textAlignment = .center

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(sector.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .heavy)
        pctLbl.textColor = MarketTheme.changeColor(for: sector.changePercent)
        pctLbl.textAlignment = .center

        let leadLbl = UILabel()
        leadLbl.text = "\(sector.leadStockName) \(MarketTheme.formatPercent(sector.leadStockChange))"
        leadLbl.font = .systemFont(ofSize: 10)
        leadLbl.textColor = .secondaryLabel
        leadLbl.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [nameLbl, pctLbl, leadLbl])
        stack.axis = .vertical
        stack.spacing = 3
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: tile.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
            stack.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -10),
        ])
        tile.addAction(UIAction { [weak self] _ in
            self?.pushVC(MarketSectorDetailViewController(sector: sector))
        }, for: .touchUpInside)
        return tile
    }

    // MARK: - 交互事件

    @objc private func channelChanged() {
        currentChannel = MarketChannel(rawValue: channelSegment.selectedSegmentIndex) ?? .stock
        renderChannelContent()
    }

    @objc private func toggleOverview() {
        isOverviewExpanded.toggle()
        UIView.animate(withDuration: 0.2) {
            self.renderOverviewBody()
            self.view.layoutIfNeeded()
        }
    }

    @objc private func toggleColorScheme() {
        MarketStore.shared.toggleColorScheme()
        let toast = MarketStore.shared.isGreenUp ? "已切换为绿涨红跌（国际）" : "已切换为红涨绿跌（中国）"
        let alert = UIAlertController(title: nil, message: toast, preferredStyle: .alert)
        present(alert, animated: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            alert.dismiss(animated: true)
        }
    }

    @objc private func openWatchlist() {
        pushVC(MarketWatchlistViewController())
    }

    @objc private func openSearch() {
        pushVC(MarketSearchViewController())
    }

    @objc private func openIndexManager() {
        pushVC(MarketIndexManagerViewController())
    }

    private func openStockDetail(_ quote: MarketQuote) {
        pushVC(MarketStockDetailViewController(quote: quote))
    }

    private func openFundDetail(_ quote: MarketQuote) {
        MarketStore.shared.recordRecentFund(id: quote.id)
        pushVC(MarketFundDetailViewController(quote: quote))
    }

    private func pushVC(_ vc: UIViewController) {
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }
}

extension MarketHomeViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let shouldShow = scrollView.contentOffset.y > 76
        let targetHeight: CGFloat = shouldShow ? 34 : 0
        if stickyIndexHeightConstraint?.constant != targetHeight {
            stickyIndexHeightConstraint?.constant = targetHeight
            UIView.animate(withDuration: 0.18) {
                self.stickyIndexBar.alpha = shouldShow ? 1 : 0
                self.view.layoutIfNeeded()
            }
        }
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

        addAction(UIAction { [weak self] _ in
            self?.onTap?()
        }, for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
