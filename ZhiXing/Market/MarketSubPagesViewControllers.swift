//
//  MarketSubPagesViewControllers.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 1. 自定义大盘指数（搜索 + 上方拖动排序 + 下方点击添加 + 重置）

final class MarketIndexManagerViewController: UIViewController {
    private let searchBar = UISearchBar()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    private var activeList: [MarketQuote] = []
    private var availableList: [MarketQuote] = []
    private var keyword = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "自定义大盘指数"
        view.backgroundColor = MarketTheme.pageBackground

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "重置",
            style: .plain,
            target: self,
            action: #selector(resetTapped)
        )
        navigationItem.rightBarButtonItem?.tintColor = MarketTheme.primaryColor

        MarketTheme.styleStockSearchBar(searchBar, placeholder: "搜索全球指数名称或代码（如 科创、日经）")
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(searchBar)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        reloadLists()
    }

    private func reloadLists() {
        let catalog = MarketService.shared.allIndicesCatalog
        let map = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
        let activeIds = MarketStore.shared.activeIndexIds
        activeList = activeIds.compactMap { map[$0] }

        let activeSet = Set(activeIds)
        availableList = catalog.filter { item in
            guard !activeSet.contains(item.id) else { return false }
            guard !keyword.isEmpty else { return true }
            return item.name.localizedCaseInsensitiveContains(keyword)
                || item.code.localizedCaseInsensitiveContains(keyword)
        }
        tableView.reloadData()
    }

    @objc private func resetTapped() {
        MarketStore.shared.resetActiveIndices()
        reloadLists()
    }
}

extension MarketIndexManagerViewController: UISearchBarDelegate {
    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        reloadLists()
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}

extension MarketIndexManagerViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int { 2 }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "已展示指数（按住右侧 ≡ 拖动排序，前 3 项吸顶）" : "添加更多指数（点击即可加入）"
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? activeList.count : availableList.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let item = indexPath.section == 0 ? activeList[indexPath.row] : availableList[indexPath.row]
        let prefix = (indexPath.section == 0 && indexPath.row < 3) ? "📌 " : ""
        cell.textLabel?.text = "\(prefix)\(item.name)"
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cell.detailTextLabel?.text = "\(item.code) · \(item.statusText)"
        cell.detailTextLabel?.textColor = .secondaryLabel
        return cell
    }

    func tableView(_: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        indexPath.section == 0 ? (activeList.count > 1 ? .delete : .none) : .insert
    }

    func tableView(_: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == 0
    }

    func tableView(_: UITableView, targetIndexPathForMoveFromRowAt _: IndexPath, toProposedIndexPath proposed: IndexPath) -> IndexPath {
        proposed.section == 0 ? proposed : IndexPath(row: max(0, activeList.count - 1), section: 0)
    }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        var ids = activeList.map(\.id)
        let moved = ids.remove(at: sourceIndexPath.row)
        ids.insert(moved, at: destinationIndexPath.row)
        MarketStore.shared.activeIndexIds = ids
        reloadLists()
    }

    func tableView(_: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        if editingStyle == .delete, indexPath.section == 0, activeList.count > 1 {
            var ids = activeList.map(\.id)
            ids.remove(at: indexPath.row)
            MarketStore.shared.activeIndexIds = ids
            reloadLists()
        } else if editingStyle == .insert, indexPath.section == 1 {
            var ids = activeList.map(\.id)
            ids.append(availableList[indexPath.row].id)
            MarketStore.shared.activeIndexIds = ids
            reloadLists()
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1 {
            var ids = activeList.map(\.id)
            ids.append(availableList[indexPath.row].id)
            MarketStore.shared.activeIndexIds = ids
            reloadLists()
        }
    }
}

// MARK: - 2. 独立「我的自选」页面（仅 股票 / 基金 两栏，默认空态，有持仓才显示市值卡）

final class MarketWatchlistViewController: UIViewController {
    private let segment = ZXCapsuleTabBar(items: ["股票", "基金"])
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private let portfolioCard = UIView()
    private let portEyeBtn = UIButton(type: .system)
    private let portTotalLabel = UILabel()
    private let portTodayLabel = UILabel()
    private let portCumLabel = UILabel()

    private let listCard = UIView()
    private let listStack = UIStackView()
    private let emptyCard = UIView()

    private var hideAmounts = false
    private var liveTimer: Timer?
    private var isRefreshing = false

    init(initialTab: Int = 0) {
        super.init(nibName: nil, bundle: nil)
        segment.selectedSegmentIndex = max(0, min(1, initialTab))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "我的自选"
        view.backgroundColor = MarketTheme.pageBackground

        let addBtn = UIBarButtonItem(
            image: UIImage(systemName: "plus"),
            style: .plain,
            target: self,
            action: #selector(openSearch)
        )
        addBtn.tintColor = .label
        navigationItem.rightBarButtonItem = addBtn

        setupLayout()
        reloadData()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(reloadData),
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
        reloadData()
        refreshWatchlistQuotes()
        liveTimer?.invalidate()
        let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self, self.view.window != nil else { return }
            let items = MarketStore.shared.watchlist
            guard items.contains(where: { $0.region.isTradingNow() }) else { return }
            self.refreshWatchlistQuotes()
        }
        RunLoop.main.add(timer, forMode: .common)
        liveTimer = timer
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        liveTimer?.invalidate()
        liveTimer = nil
    }

    private func refreshWatchlistQuotes() {
        let items = MarketStore.shared.watchlist
        guard !items.isEmpty, !isRefreshing else { return }
        isRefreshing = true
        MarketService.shared.fetchLiveQuotes(for: items) { [weak self] updated in
            guard let self else { return }
            self.isRefreshing = false
            MarketStore.shared.updateWatchlistQuotes(updated)
            self.reloadData()
        }
    }

    private func setupLayout() {
        segment.addTarget(self, action: #selector(reloadData), for: .valueChanged)
        segment.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(segment)

        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            segment.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            segment.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segment.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            scrollView.topAnchor.constraint(equalTo: segment.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 4),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        setupPortfolioCard()
        contentStack.addArrangedSubview(portfolioCard)

        listCard.backgroundColor = MarketTheme.cardBackground
        listCard.layer.cornerRadius = 15
        listCard.clipsToBounds = true
        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.addSubview(listStack)
        NSLayoutConstraint.activate([
            listStack.topAnchor.constraint(equalTo: listCard.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),
        ])
        contentStack.addArrangedSubview(listCard)

        setupEmptyCard()
        contentStack.addArrangedSubview(emptyCard)
    }

    private func setupPortfolioCard() {
        portfolioCard.backgroundColor = MarketTheme.primaryColor
        portfolioCard.layer.cornerRadius = 16

        let topRow = UIStackView()
        topRow.axis = .horizontal
        let cap = UILabel()
        cap.text = "我的持仓总市值（参考）"
        cap.font = .systemFont(ofSize: 12, weight: .medium)
        cap.textColor = UIColor.white.withAlphaComponent(0.88)

        portEyeBtn.setTitle("隐藏", for: .normal)
        portEyeBtn.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        portEyeBtn.setTitleColor(.white, for: .normal)
        portEyeBtn.backgroundColor = UIColor.white.withAlphaComponent(0.2)
        portEyeBtn.layer.cornerRadius = 10
        portEyeBtn.applyContentInsets(UIEdgeInsets(top: 2, left: 8, bottom: 2, right: 8))
        portEyeBtn.addTarget(self, action: #selector(toggleHideAmounts), for: .touchUpInside)

        topRow.addArrangedSubview(cap)
        topRow.addArrangedSubview(UIView())
        topRow.addArrangedSubview(portEyeBtn)

        portTotalLabel.font = .monospacedDigitSystemFont(ofSize: 24, weight: .bold)
        portTotalLabel.textColor = .white

        let subRow = UIStackView()
        subRow.axis = .horizontal
        subRow.distribution = .fillEqually
        subRow.spacing = 12

        let todayBox = makePortSubColumn(title: "今日参考盈亏", valueLabel: portTodayLabel)
        let cumBox = makePortSubColumn(title: "累计持仓盈亏", valueLabel: portCumLabel)
        subRow.addArrangedSubview(todayBox)
        subRow.addArrangedSubview(cumBox)

        let stack = UIStackView(arrangedSubviews: [topRow, portTotalLabel, subRow])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        portfolioCard.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: portfolioCard.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: portfolioCard.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: portfolioCard.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: portfolioCard.bottomAnchor, constant: -14),
        ])
    }

    private func makePortSubColumn(title: String, valueLabel: UILabel) -> UIView {
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11)
        t.textColor = UIColor.white.withAlphaComponent(0.78)
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .bold)
        valueLabel.textColor = .white
        let s = UIStackView(arrangedSubviews: [t, valueLabel])
        s.axis = .vertical
        s.spacing = 3
        return s
    }

    private func setupEmptyCard() {
        emptyCard.backgroundColor = MarketTheme.cardBackground
        emptyCard.layer.cornerRadius = 16

        let icon = UIImageView(image: UIImage(systemName: "star.circle"))
        icon.tintColor = .tertiaryLabel
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let titleLbl = UILabel()
        titleLbl.text = "暂无自选"
        titleLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        titleLbl.textAlignment = .center

        let subLbl = UILabel()
        subLbl.text = "点击右上角「＋」搜索添加股票或基金，无需填写持仓。"
        subLbl.font = .systemFont(ofSize: 12.5)
        subLbl.textColor = .secondaryLabel
        subLbl.numberOfLines = 0
        subLbl.textAlignment = .center

        let addBtn = UIButton(type: .system)
        addBtn.setTitle("+ 去搜索添加", for: .normal)
        addBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        addBtn.setTitleColor(.white, for: .normal)
        addBtn.backgroundColor = MarketTheme.primaryColor
        addBtn.layer.cornerRadius = 20
        addBtn.applyContentInsets(UIEdgeInsets(top: 10, left: 22, bottom: 10, right: 22))
        addBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [icon, titleLbl, subLbl, addBtn])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        emptyCard.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: emptyCard.topAnchor, constant: 38),
            stack.leadingAnchor.constraint(equalTo: emptyCard.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: emptyCard.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: emptyCard.bottomAnchor, constant: -38),
        ])
    }

    @objc private func toggleHideAmounts() {
        hideAmounts.toggle()
        portEyeBtn.setTitle(hideAmounts ? "显示" : "隐藏", for: .normal)
        reloadData()
    }

    @objc private func openSearch() {
        navigationController?.pushViewController(MarketSearchViewController(), animated: true)
    }

    @objc private func reloadData() {
        let isFundTab = segment.selectedSegmentIndex == 1
        let items = MarketStore.shared.watchlist.filter {
            isFundTab ? $0.kind == .fund : $0.kind != .fund
        }

        // 计算持仓总市值（仅当存在持仓时显示市值卡）
        let holdings = MarketStore.shared.holdings
        var totalMV = 0.0
        var totalToday = 0.0
        var totalCum = 0.0
        var hasHolding = false
        for item in items {
            if let h = holdings[item.id], h.shares > 0 {
                hasHolding = true
                totalMV += item.price * h.shares
                totalToday += item.change * h.shares
                totalCum += (item.price - h.costPrice) * h.shares
            }
        }
        portfolioCard.isHidden = !hasHolding
        if hasHolding {
            portTotalLabel.text = hideAmounts ? "****" : String(format: "¥ %.2f", totalMV)
            portTodayLabel.text = hideAmounts ? "****" : MarketTheme.formatSigned(totalToday)
            portCumLabel.text = hideAmounts ? "****" : MarketTheme.formatSigned(totalCum)
        }

        emptyCard.isHidden = !items.isEmpty
        listCard.isHidden = items.isEmpty
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        for (idx, quote) in items.enumerated() {
            var sub = quote.code
            if let h = holdings[quote.id], h.shares > 0 {
                let unit = quote.kind == .fund ? "份" : "股"
                sub = "\(quote.code) · 持仓 \(Int(h.shares))\(unit)"
            }
            let row = MarketQuoteRowView(quote: quote, subtitleOverride: sub, showDivider: idx < items.count - 1)
            row.onTap = { [weak self] in
                if quote.kind == .fund {
                    MarketStore.shared.recordRecentFund(id: quote.id)
                    self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: quote), animated: true)
                } else {
                    self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: quote), animated: true)
                }
            }
            listStack.addArrangedSubview(row)
        }
    }
}

// MARK: - 3. 搜索股票与基金（搜索历史展开收起 + 搜索发现横滑热榜直达详情 + 实时搜索）

final class MarketSearchViewController: UIViewController {
    private let searchBar = UISearchBar()
    private let discoveryScrollView = UIScrollView()
    private let discoveryStack = UIStackView()

    // 大家都在搜区
    private let hotSearchSection = UIView()
    private let hotChipsContainer = UIView()
    private var hotChipsHeightConstraint: NSLayoutConstraint?

    // 搜索历史区
    private let historySection = UIView()
    private let historyChipsContainer = UIView()
    private var historyExpanded = false
    private var historyHeightConstraint: NSLayoutConstraint?

    // 榜单横滑区（人气ETF / 个股主力净流入 / ETF主力净流入）
    private let boardsScrollView = UIScrollView()
    private let boardsStack = UIStackView()
    private var boardQuotes: [[MarketQuote]] = [[], [], []]

    // 搜索结果表
    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let searchSpinner = UIActivityIndicatorView(style: .medium)
    private var results: [MarketQuote] = []
    private var currentKeyword = ""
    private var isSearching = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "搜索股票"
        view.backgroundColor = MarketTheme.pageBackground

        skyBackdropView.showsWeatherEffects = false
        skyBackdropView.isFullPageMode = true
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        setupSearchBar()
        setupDiscoveryView()
        setupResultsTable()
        rebuildHistorySection()
        rebuildDiscoveryBoards()
        loadLiveDiscoveryBoards()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        let navApp = UINavigationBarAppearance()
        navApp.configureWithTransparentBackground()
        navApp.titleTextAttributes = [.foregroundColor: UIColor.label]
        navigationItem.standardAppearance = navApp
        navigationItem.scrollEdgeAppearance = navApp
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutHotChips()
        layoutHistoryChips()
    }

    private func setupSearchBar() {
        MarketTheme.styleStockSearchBar(searchBar, placeholder: "输入代码、名称或拼音（如 茅台、NVDA、KS11）")
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
        ])
    }

    private func setupDiscoveryView() {
        discoveryScrollView.alwaysBounceVertical = true
        discoveryScrollView.keyboardDismissMode = .onDrag
        discoveryScrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(discoveryScrollView)

        discoveryStack.axis = .vertical
        discoveryStack.spacing = 18
        discoveryStack.translatesAutoresizingMaskIntoConstraints = false
        discoveryScrollView.addSubview(discoveryStack)

        NSLayoutConstraint.activate([
            discoveryScrollView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            discoveryScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            discoveryScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            discoveryScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            discoveryStack.topAnchor.constraint(equalTo: discoveryScrollView.contentLayoutGuide.topAnchor, constant: 8),
            discoveryStack.leadingAnchor.constraint(equalTo: discoveryScrollView.frameLayoutGuide.leadingAnchor),
            discoveryStack.trailingAnchor.constraint(equalTo: discoveryScrollView.frameLayoutGuide.trailingAnchor),
            discoveryStack.bottomAnchor.constraint(equalTo: discoveryScrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 0. 大家都在搜
        setupHotSearchSection()
        discoveryStack.addArrangedSubview(hotSearchSection)

        // 1. 搜索历史
        setupHistorySection()
        discoveryStack.addArrangedSubview(historySection)

        // 2. 横滑实时榜单卡片（无「搜索发现」标题行）
        boardsScrollView.showsHorizontalScrollIndicator = false
        boardsScrollView.alwaysBounceHorizontal = true
        boardsScrollView.translatesAutoresizingMaskIntoConstraints = false
        boardsStack.axis = .horizontal
        boardsStack.spacing = 12
        boardsStack.alignment = .top
        boardsStack.translatesAutoresizingMaskIntoConstraints = false
        boardsScrollView.addSubview(boardsStack)

        NSLayoutConstraint.activate([
            boardsStack.topAnchor.constraint(equalTo: boardsScrollView.contentLayoutGuide.topAnchor),
            boardsStack.leadingAnchor.constraint(equalTo: boardsScrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            boardsStack.trailingAnchor.constraint(equalTo: boardsScrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            boardsStack.bottomAnchor.constraint(equalTo: boardsScrollView.contentLayoutGuide.bottomAnchor),
            boardsStack.heightAnchor.constraint(equalTo: boardsScrollView.frameLayoutGuide.heightAnchor),
        ])
        discoveryStack.addArrangedSubview(boardsScrollView)
    }

    private func setupHotSearchSection() {
        let titleLbl = UILabel()
        titleLbl.text = "大家都在搜"
        titleLbl.font = .systemFont(ofSize: 16, weight: .bold)
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        hotChipsContainer.translatesAutoresizingMaskIntoConstraints = false
        let hConstraint = hotChipsContainer.heightAnchor.constraint(equalToConstant: 32)
        hotChipsHeightConstraint = hConstraint

        hotSearchSection.addSubview(titleLbl)
        hotSearchSection.addSubview(hotChipsContainer)
        NSLayoutConstraint.activate([
            titleLbl.topAnchor.constraint(equalTo: hotSearchSection.topAnchor),
            titleLbl.leadingAnchor.constraint(equalTo: hotSearchSection.leadingAnchor, constant: 16),
            titleLbl.trailingAnchor.constraint(equalTo: hotSearchSection.trailingAnchor, constant: -16),

            hotChipsContainer.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 10),
            hotChipsContainer.leadingAnchor.constraint(equalTo: hotSearchSection.leadingAnchor, constant: 16),
            hotChipsContainer.trailingAnchor.constraint(equalTo: hotSearchSection.trailingAnchor, constant: -16),
            hotChipsContainer.bottomAnchor.constraint(equalTo: hotSearchSection.bottomAnchor),
            hConstraint,
        ])
        rebuildHotSearchChips()
    }

    private func rebuildHotSearchChips() {
        hotChipsContainer.subviews.forEach { $0.removeFromSuperview() }
        let items: [(title: String, isHot: Bool)] = [
            ("英伟达", true),
            ("纳指100", true),
            ("台积电", false),
            ("贵州茅台", false),
            ("SK海力士", false),
            ("黄金ETF", false),
        ]
        for item in items {
            let chip = UIControl()
            chip.backgroundColor = StockDetailUI.translucentCardBg
            chip.layer.cornerRadius = 15
            chip.layer.borderWidth = 0.5
            chip.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor

            let stack = UIStackView()
            stack.axis = .horizontal
            stack.alignment = .center
            stack.spacing = 4
            stack.isUserInteractionEnabled = false
            stack.translatesAutoresizingMaskIntoConstraints = false
            if item.isHot {
                let flame = UIImageView(image: UIImage(
                    systemName: "flame.fill",
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)
                ))
                flame.tintColor = UIColor(red: 0.96, green: 0.42, blue: 0.28, alpha: 1)
                stack.addArrangedSubview(flame)
            }
            let lbl = UILabel()
            lbl.text = item.title
            lbl.font = .systemFont(ofSize: 12.5, weight: .medium)
            lbl.textColor = .label
            stack.addArrangedSubview(lbl)
            chip.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 12),
                stack.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -12),
                stack.centerYAnchor.constraint(equalTo: chip.centerYAnchor),
            ])
            chip.addAction(UIAction { [weak self] _ in
                self?.searchBar.text = item.title
                self?.performSearch(item.title)
            }, for: .touchUpInside)
            hotChipsContainer.addSubview(chip)
        }
        view.setNeedsLayout()
        view.layoutIfNeeded()
        layoutHotChips()
    }

    private func layoutHotChips() {
        let maxWidth = hotChipsContainer.bounds.width
        guard maxWidth > 0, !hotChipsContainer.subviews.isEmpty else { return }
        var x: CGFloat = 0
        var y: CGFloat = 0
        let hGap: CGFloat = 8
        let vGap: CGFloat = 8
        let rowHeight: CGFloat = 30
        for sub in hotChipsContainer.subviews {
            let size = sub.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
            let w = min(ceil(size.width), maxWidth)
            if x > 0, x + w > maxWidth {
                x = 0
                y += rowHeight + vGap
            }
            sub.frame = CGRect(x: x, y: y, width: w, height: rowHeight)
            x += w + hGap
        }
        hotChipsHeightConstraint?.constant = y + rowHeight
    }

    private func setupHistorySection() {
        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "搜索历史"
        titleLbl.font = .systemFont(ofSize: 16, weight: .bold)

        let trashBtn = UIButton(type: .system)
        trashBtn.setImage(
            UIImage(systemName: "trash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)),
            for: .normal
        )
        trashBtn.tintColor = .secondaryLabel
        trashBtn.addTarget(self, action: #selector(clearHistoryTapped), for: .touchUpInside)

        headerRow.addArrangedSubview(titleLbl)
        headerRow.addArrangedSubview(UIView())
        headerRow.addArrangedSubview(trashBtn)

        historyChipsContainer.translatesAutoresizingMaskIntoConstraints = false
        let hConstraint = historyChipsContainer.heightAnchor.constraint(equalToConstant: 32)
        historyHeightConstraint = hConstraint

        historySection.addSubview(headerRow)
        historySection.addSubview(historyChipsContainer)
        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: historySection.topAnchor),
            headerRow.leadingAnchor.constraint(equalTo: historySection.leadingAnchor, constant: 16),
            headerRow.trailingAnchor.constraint(equalTo: historySection.trailingAnchor, constant: -16),

            historyChipsContainer.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 10),
            historyChipsContainer.leadingAnchor.constraint(equalTo: historySection.leadingAnchor, constant: 16),
            historyChipsContainer.trailingAnchor.constraint(equalTo: historySection.trailingAnchor, constant: -16),
            historyChipsContainer.bottomAnchor.constraint(equalTo: historySection.bottomAnchor),
            hConstraint,
        ])
    }

    private func setupResultsTable() {
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        tableView.isHidden = true
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        searchSpinner.color = MarketTheme.primaryColor
        searchSpinner.hidesWhenStopped = true
        searchSpinner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchSpinner)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            searchSpinner.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            searchSpinner.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
        ])
    }

    // MARK: - 搜索历史渲染与流式排版（>6 条显示 ⌄ 展开 / ⌃ 收起）

    private func rebuildHistorySection() {
        let items = MarketStore.shared.searchHistory
        historySection.isHidden = items.isEmpty
        historyChipsContainer.subviews.forEach { $0.removeFromSuperview() }
        guard !items.isEmpty else { return }

        let visibleItems = historyExpanded ? items : Array(items.prefix(6))
        for word in visibleItems {
            let btn = UIButton(type: .system)
            btn.setTitle(word, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .regular)
            btn.titleLabel?.lineBreakMode = .byTruncatingTail
            btn.setTitleColor(.label, for: .normal)
            btn.backgroundColor = StockDetailUI.translucentCardBg
            btn.layer.borderWidth = 0.5
            btn.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
            btn.layer.cornerRadius = 15
            btn.applyContentInsets(UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12))
            btn.addAction(UIAction { [weak self] _ in
                self?.searchBar.text = word
                self?.performSearch(word)
            }, for: .touchUpInside)
            historyChipsContainer.addSubview(btn)
        }

        if items.count > 6 {
            let toggleBtn = UIButton(type: .system)
            let symbol = historyExpanded ? "chevron.up" : "chevron.down"
            toggleBtn.setImage(
                UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)),
                for: .normal
            )
            toggleBtn.tintColor = .secondaryLabel
            toggleBtn.backgroundColor = StockDetailUI.translucentCardBg
            toggleBtn.layer.borderWidth = 0.5
            toggleBtn.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
            toggleBtn.layer.cornerRadius = 15
            toggleBtn.applyContentInsets(UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10))
            toggleBtn.addTarget(self, action: #selector(toggleHistoryExpand), for: .touchUpInside)
            historyChipsContainer.addSubview(toggleBtn)
        }

        view.setNeedsLayout()
        view.layoutIfNeeded()
        layoutHistoryChips()
    }

    private func layoutHistoryChips() {
        let maxWidth = historyChipsContainer.bounds.width
        guard maxWidth > 0, !historyChipsContainer.subviews.isEmpty else { return }

        var x: CGFloat = 0
        var y: CGFloat = 0
        let hGap: CGFloat = 8
        let vGap: CGFloat = 8
        let rowHeight: CGFloat = 30

        for sub in historyChipsContainer.subviews {
            let fit = sub.sizeThatFits(CGSize(width: maxWidth, height: rowHeight))
            let w = min(fit.width, maxWidth)
            if x > 0, x + w > maxWidth {
                x = 0
                y += rowHeight + vGap
            }
            sub.frame = CGRect(x: x, y: y, width: w, height: rowHeight)
            x += w + hGap
        }
        historyHeightConstraint?.constant = y + rowHeight
    }

    @objc private func toggleHistoryExpand() {
        historyExpanded.toggle()
        rebuildHistorySection()
    }

    @objc private func clearHistoryTapped() {
        MarketStore.shared.clearSearchHistory()
        historyExpanded = false
        rebuildHistorySection()
    }

    // MARK: - 实时热榜 3 张横滑卡片（点击个股/ETF 直达详情）

    private func loadLiveDiscoveryBoards() {
        boardQuotes = [[], [], []]
        rebuildDiscoveryBoards()

        for kind in 0 ..< 3 {
            MarketService.shared.fetchLiveDiscoveryBoard(kind: kind) { [weak self] list in
                guard let self, !list.isEmpty else { return }
                self.boardQuotes[kind] = list
                self.rebuildDiscoveryBoards()
            }
        }
    }

    private func rebuildDiscoveryBoards() {
        boardsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let quoteBoards: [(title: String, icon: String, quotes: [MarketQuote])] = [
            ("人气ETF", "magnifyingglass.circle.fill", boardQuotes[0]),
            ("个股主力净流入", "chart.bar.fill", boardQuotes[1]),
            ("ETF主力净流入", "chart.line.uptrend.xyaxis", boardQuotes[2]),
        ]

        for board in quoteBoards {
            boardsStack.addArrangedSubview(
                makeQuoteBoardCard(title: board.title, icon: board.icon, quotes: Array(board.quotes.prefix(10)))
            )
        }
    }

    private func makeBoardCardShell(title: String, icon: String) -> (UIView, UIStackView) {
        let card = UIView()
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.layer.cornerRadius = 15
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        card.widthAnchor.constraint(equalToConstant: 248).isActive = true

        // 顶部柔和橙红半透条（自然融入背景）
        let headerBg = UIView()
        headerBg.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.94, green: 0.36, blue: 0.18, alpha: 0.14)
                : UIColor(red: 0.98, green: 0.48, blue: 0.32, alpha: 0.09)
        }
        headerBg.translatesAutoresizingMaskIntoConstraints = false

        let iv = UIImageView(image: UIImage(systemName: icon))
        iv.tintColor = UIColor(red: 0.88, green: 0.32, blue: 0.12, alpha: 1)
        iv.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iv.widthAnchor.constraint(equalToConstant: 15),
            iv.heightAnchor.constraint(equalToConstant: 15),
        ])

        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 15, weight: .bold)
        titleLbl.textColor = UIColor(red: 0.88, green: 0.32, blue: 0.12, alpha: 1)

        let headerRow = UIStackView(arrangedSubviews: [iv, titleLbl, UIView()])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 6
        headerRow.translatesAutoresizingMaskIntoConstraints = false
        headerBg.addSubview(headerRow)

        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.spacing = 2
        listStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(headerBg)
        card.addSubview(listStack)
        NSLayoutConstraint.activate([
            headerBg.topAnchor.constraint(equalTo: card.topAnchor),
            headerBg.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            headerBg.trailingAnchor.constraint(equalTo: card.trailingAnchor),

            headerRow.topAnchor.constraint(equalTo: headerBg.topAnchor, constant: 12),
            headerRow.leadingAnchor.constraint(equalTo: headerBg.leadingAnchor, constant: 13),
            headerRow.trailingAnchor.constraint(equalTo: headerBg.trailingAnchor, constant: -13),
            headerRow.bottomAnchor.constraint(equalTo: headerBg.bottomAnchor, constant: -10),

            listStack.topAnchor.constraint(equalTo: headerBg.bottomAnchor, constant: 6),
            listStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            listStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            listStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])
        return (card, listStack)
    }

    private func makeRankBadge(rank: Int) -> UILabel {
        let lbl = UILabel()
        lbl.text = "\(rank)"
        lbl.textAlignment = .center
        lbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        lbl.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            lbl.widthAnchor.constraint(equalToConstant: 18),
            lbl.heightAnchor.constraint(equalToConstant: 18),
        ])
        if rank <= 3 {
            lbl.textColor = .white
            lbl.layer.cornerRadius = 4
            lbl.clipsToBounds = true
            switch rank {
            case 1: lbl.backgroundColor = UIColor(red: 0.92, green: 0.22, blue: 0.22, alpha: 1)
            case 2: lbl.backgroundColor = UIColor(red: 0.95, green: 0.45, blue: 0.16, alpha: 1)
            default: lbl.backgroundColor = UIColor(red: 0.95, green: 0.65, blue: 0.12, alpha: 1)
            }
        } else {
            lbl.textColor = UIColor(red: 0.88, green: 0.42, blue: 0.16, alpha: 1)
        }
        return lbl
    }

    private func makeQuoteBoardCard(title: String, icon: String, quotes: [MarketQuote]) -> UIView {
        let (card, listStack) = makeBoardCardShell(title: title, icon: icon)
        if quotes.isEmpty {
            let emptyLbl = UILabel()
            emptyLbl.text = "加载实时数据中..."
            emptyLbl.font = .systemFont(ofSize: 12.5)
            emptyLbl.textColor = .tertiaryLabel
            emptyLbl.textAlignment = .center
            emptyLbl.heightAnchor.constraint(equalToConstant: 120).isActive = true
            listStack.addArrangedSubview(emptyLbl)
            return card
        }
        for (idx, quote) in quotes.enumerated() {
            let row = UIControl()
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: 34).isActive = true

            let badge = makeRankBadge(rank: idx + 1)
            let nameLbl = UILabel()
            nameLbl.text = quote.name
            nameLbl.font = .systemFont(ofSize: 13.5, weight: .medium)
            nameLbl.lineBreakMode = .byTruncatingTail
            nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let pctLbl = UILabel()
            pctLbl.text = "\(MarketTheme.formatSigned(quote.changePercent))%"
            pctLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
            pctLbl.textColor = MarketTheme.changeColor(for: quote.changePercent)
            pctLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

            let hStack = UIStackView(arrangedSubviews: [badge, nameLbl, UIView(), pctLbl])
            hStack.axis = .horizontal
            hStack.alignment = .center
            hStack.spacing = 8
            hStack.isUserInteractionEnabled = false
            hStack.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(hStack)
            NSLayoutConstraint.activate([
                hStack.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                hStack.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                hStack.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])

            row.addAction(UIAction { [weak self] _ in
                MarketStore.shared.addSearchHistory("\(quote.name) \(quote.code)")
                self?.rebuildHistorySection()
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: quote), animated: true)
            }, for: .touchUpInside)

            listStack.addArrangedSubview(row)
        }
        return card
    }

    // MARK: - 实时搜索

    private func performSearch(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        currentKeyword = trimmed

        if trimmed.isEmpty {
            isSearching = false
            searchSpinner.stopAnimating()
            tableView.isHidden = true
            discoveryScrollView.isHidden = false
            results = []
            rebuildHistorySection()
            return
        }

        discoveryScrollView.isHidden = true
        tableView.isHidden = false
        tableView.backgroundView = nil
        isSearching = true
        results = []
        tableView.reloadData()
        searchSpinner.startAnimating()
        MarketService.shared.search(keyword: trimmed) { [weak self] items in
            guard let self, self.currentKeyword == trimmed else { return }
            self.isSearching = false
            self.searchSpinner.stopAnimating()
            // 股票搜索页仅展示股票 / ETF / 指数 / 期货，场外基金在基金搜索页独立搜索
            self.results = items.filter { $0.kind != .fund }
            self.tableView.backgroundView = self.results.isEmpty
                ? MarketSearchEmptyCardView.makeTableBackgroundContainer()
                : nil
            self.tableView.reloadData()
        }
    }
}

extension MarketSearchViewController: UISearchBarDelegate {
    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        performSearch(searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
        let text = (searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            MarketStore.shared.addSearchHistory(text)
            performSearch(text)
        }
    }
}

extension MarketSearchViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, titleForHeaderInSection _: Int) -> String? {
        if isSearching || results.isEmpty { return nil }
        return "股票 / ETF / 指数（一键加自选）"
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        results.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let item = results[indexPath.row]
        cell.textLabel?.text = item.name
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cell.detailTextLabel?.text = "\(item.region.badgeText) · \(item.code)"
        cell.detailTextLabel?.textColor = .secondaryLabel

        let watched = MarketStore.shared.isWatched(item.id)
        let btn = UIButton(type: .system)
        btn.setTitle(watched ? "✓ 已自选" : "+ 加自选", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        btn.setTitleColor(watched ? .secondaryLabel : .white, for: .normal)
        btn.backgroundColor = watched ? MarketTheme.softFill : MarketTheme.primaryColor
        btn.layer.cornerRadius = 14
        btn.applyContentInsets(UIEdgeInsets(top: 5, left: 11, bottom: 5, right: 11))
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
        MarketStore.shared.addSearchHistory("\(item.name) \(item.code)")
        if item.kind == .fund {
            MarketStore.shared.recordRecentFund(id: item.id)
            navigationController?.pushViewController(MarketFundDetailViewController(quote: item), animated: true)
        } else {
            navigationController?.pushViewController(MarketStockDetailViewController(quote: item), animated: true)
        }
    }
}
