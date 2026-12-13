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

        searchBar.placeholder = "搜索全球指数名称或代码（如 科创、日经）"
        searchBar.searchBarStyle = .minimal
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false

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
    private let segment = UISegmentedControl(items: ["股票", "基金"])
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
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadData()
    }

    private func setupLayout() {
        segment.selectedSegmentIndex = 0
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
        portEyeBtn.contentEdgeInsets = UIEdgeInsets(top: 2, left: 8, bottom: 2, right: 8)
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
        addBtn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 22, bottom: 10, right: 22)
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

// MARK: - 3. 搜索股票与基金（一键加自选，无需填持仓）

final class MarketSearchViewController: UIViewController {
    private let searchBar = UISearchBar()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var results: [MarketQuote] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "搜索股票与基金"
        view.backgroundColor = MarketTheme.pageBackground

        searchBar.placeholder = "输入代码、名称或拼音（如 茅台、005827）"
        searchBar.searchBarStyle = .minimal
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false

        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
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

        performSearch("")
    }

    private func performSearch(_ keyword: String) {
        MarketService.shared.search(keyword: keyword) { [weak self] items in
            self?.results = items
            self?.tableView.reloadData()
        }
    }
}

extension MarketSearchViewController: UISearchBarDelegate {
    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        performSearch(searchText)
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }
}

extension MarketSearchViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, titleForHeaderInSection _: Int) -> String? {
        "股票 / 基金（一键加自选，无需填写持仓）"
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
        if item.kind == .fund {
            MarketStore.shared.recordRecentFund(id: item.id)
            navigationController?.pushViewController(MarketFundDetailViewController(quote: item), animated: true)
        } else {
            navigationController?.pushViewController(MarketStockDetailViewController(quote: item), animated: true)
        }
    }
}
