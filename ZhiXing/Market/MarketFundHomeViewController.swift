//
//  MarketFundHomeViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 「基金」独立 Tab 主页面（顶部「基金」+ 自选/搜索/红绿切换，含快捷工具、3×2 基金主题板块、热门基金实时净值估值列表，点击直达完整支付宝级基金详情页）
final class MarketFundHomeViewController: UIViewController {
    private let scrollView = UIScrollView()
    private let refreshControl = WaterDropRefreshControl()
    private let contentStack = UIStackView()

    private let colorToggleButton = UIButton(type: .system)
    private let sectorGridStack = UIStackView()
    private let fundListStack = UIStackView()

    private var liveFunds: [MarketQuote] = MarketService.shared.hotFundsCatalog
    private var isFetching = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金"
        view.backgroundColor = MarketTheme.pageBackground

        setupNavigationBar()
        setupLayout()
        renderContent()
        fetchLiveFunds()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChanged), name: MarketStore.didChangeNotification, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        renderContent()
        fetchLiveFunds()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateColorToggleIcon()
            renderContent()
        }
    }

    // MARK: - 导航栏（右侧「★ 自选 + 🔍 + 红绿双色 ↑↓」）

    private func setupNavigationBar() {
        let watchBtn = UIButton(type: .system)
        watchBtn.setTitle("★ 自选", for: .normal)
        watchBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        watchBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        watchBtn.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.12)
        watchBtn.layer.cornerRadius = 13
        watchBtn.applyContentInsets(UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10))
        watchBtn.addTarget(self, action: #selector(openWatchlist), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(
            UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)),
            for: .normal
        )
        searchBtn.tintColor = .label
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            searchBtn.widthAnchor.constraint(equalToConstant: 24),
            searchBtn.heightAnchor.constraint(equalToConstant: 24),
        ])
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        updateColorToggleIcon()
        colorToggleButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            colorToggleButton.widthAnchor.constraint(equalToConstant: 24),
            colorToggleButton.heightAnchor.constraint(equalToConstant: 24),
        ])
        colorToggleButton.addTarget(self, action: #selector(toggleColorScheme), for: .touchUpInside)

        let rightStack = UIStackView(arrangedSubviews: [watchBtn, searchBtn, colorToggleButton])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 6
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)
    }

    private func updateColorToggleIcon() {
        let upCol = MarketTheme.upColor
        let downCol = MarketTheme.downColor
        let size = CGSize(width: 18, height: 18)
        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { _ in
            let upPath = UIBezierPath()
            upPath.move(to: CGPoint(x: 5.5, y: 14.5))
            upPath.addLine(to: CGPoint(x: 5.5, y: 3.5))
            upPath.move(to: CGPoint(x: 2.5, y: 6.5))
            upPath.addLine(to: CGPoint(x: 5.5, y: 3.5))
            upPath.addLine(to: CGPoint(x: 8.5, y: 6.5))
            upPath.lineWidth = 1.65
            upPath.lineCapStyle = .round
            upPath.lineJoinStyle = .round
            upCol.setStroke()
            upPath.stroke()

            let downPath = UIBezierPath()
            downPath.move(to: CGPoint(x: 12.5, y: 3.5))
            downPath.addLine(to: CGPoint(x: 12.5, y: 14.5))
            downPath.move(to: CGPoint(x: 9.5, y: 11.5))
            downPath.addLine(to: CGPoint(x: 12.5, y: 14.5))
            downPath.addLine(to: CGPoint(x: 15.5, y: 11.5))
            downPath.lineWidth = 1.65
            downPath.lineCapStyle = .round
            downPath.lineJoinStyle = .round
            downCol.setStroke()
            downPath.stroke()
        }
        colorToggleButton.setImage(img.withRenderingMode(.alwaysOriginal), for: .normal)
    }

    @objc private func openWatchlist() {
        let vc = MarketFundWatchlistViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openSearch() {
        let vc = MarketFundSearchViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func toggleColorScheme() {
        MarketStore.shared.toggleColorScheme()
        updateColorToggleIcon()
        renderContent()
    }

    @objc private func handleStoreChanged() {
        updateColorToggleIcon()
        renderContent()
    }

    // MARK: - 页面布局

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        scrollView.refreshControl = refreshControl
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 14
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 10),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 1. 快捷工具栏（基金排名 / 热门板块 / 我的持有）
        let toolsCard = UIView()
        toolsCard.backgroundColor = MarketTheme.cardBackground
        toolsCard.layer.cornerRadius = 15

        let toolsRow = UIStackView()
        toolsRow.axis = .horizontal
        toolsRow.distribution = .fillEqually
        toolsRow.translatesAutoresizingMaskIntoConstraints = false
        let tools: [(icon: String, title: String, color: UIColor, action: () -> Void)] = [
            ("chart.bar.xaxis", "基金排名", UIColor(red: 0.90, green: 0.28, blue: 0.24, alpha: 1), { [weak self] in
                let vc = MarketFundRankingViewController()
                vc.hidesBottomBarWhenPushed = true
                self?.navigationController?.pushViewController(vc, animated: true)
            }),
            ("square.grid.2x2.fill", "热门板块", MarketTheme.primaryColor, { [weak self] in
                let vc = MarketFundHotSectorsViewController()
                vc.hidesBottomBarWhenPushed = true
                self?.navigationController?.pushViewController(vc, animated: true)
            }),
            ("briefcase.fill", "我的持有", UIColor(red: 0.10, green: 0.62, blue: 0.48, alpha: 1), { [weak self] in
                let vc = MarketFundWatchlistViewController(initialHoldOnly: true)
                vc.hidesBottomBarWhenPushed = true
                self?.navigationController?.pushViewController(vc, animated: true)
            }),
        ]
        for t in tools {
            let btn = UIControl()
            let iv = UIImageView(image: UIImage(systemName: t.icon))
            iv.tintColor = t.color
            iv.contentMode = .scaleAspectFit
            iv.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                iv.widthAnchor.constraint(equalToConstant: 24),
                iv.heightAnchor.constraint(equalToConstant: 24),
            ])
            let lbl = UILabel()
            lbl.text = t.title
            lbl.font = .systemFont(ofSize: 12, weight: .medium)
            lbl.textAlignment = .center
            let v = UIStackView(arrangedSubviews: [iv, lbl])
            v.axis = .vertical
            v.alignment = .center
            v.spacing = 6
            v.isUserInteractionEnabled = false
            v.translatesAutoresizingMaskIntoConstraints = false
            btn.addSubview(v)
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: btn.topAnchor, constant: 12),
                v.bottomAnchor.constraint(equalTo: btn.bottomAnchor, constant: -12),
                v.centerXAnchor.constraint(equalTo: btn.centerXAnchor),
            ])
            btn.addAction(UIAction { _ in t.action() }, for: .touchUpInside)
            toolsRow.addArrangedSubview(btn)
        }
        toolsCard.addSubview(toolsRow)
        NSLayoutConstraint.activate([
            toolsRow.topAnchor.constraint(equalTo: toolsCard.topAnchor),
            toolsRow.leadingAnchor.constraint(equalTo: toolsCard.leadingAnchor, constant: 6),
            toolsRow.trailingAnchor.constraint(equalTo: toolsCard.trailingAnchor, constant: -6),
            toolsRow.bottomAnchor.constraint(equalTo: toolsCard.bottomAnchor),
        ])
        contentStack.addArrangedSubview(toolsCard)

        // 2. 基金主题板块
        contentStack.addArrangedSubview(makeSectionHeader(title: "基金主题板块", trailing: "实时净值估算"))
        sectorGridStack.axis = .vertical
        sectorGridStack.spacing = 8
        contentStack.addArrangedSubview(sectorGridStack)

        // 3. 热门场外基金列表
        contentStack.addArrangedSubview(makeSectionHeader(title: "热门基金", trailing: "估算净值 / 估算涨跌"))
        let listCard = UIView()
        listCard.backgroundColor = MarketTheme.cardBackground
        listCard.layer.cornerRadius = 15
        listCard.clipsToBounds = true
        fundListStack.axis = .vertical
        fundListStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.addSubview(fundListStack)
        NSLayoutConstraint.activate([
            fundListStack.topAnchor.constraint(equalTo: listCard.topAnchor),
            fundListStack.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            fundListStack.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            fundListStack.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),
        ])
        contentStack.addArrangedSubview(listCard)
    }

    private func makeSectionHeader(title: String, trailing: String) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 16, weight: .bold)
        let r = UILabel()
        r.text = trailing
        r.font = .systemFont(ofSize: 12)
        r.textColor = .secondaryLabel
        row.addArrangedSubview(t)
        row.addArrangedSubview(UIView())
        row.addArrangedSubview(r)
        return row
    }

    private func renderContent() {
        // 渲染 3×2 基金主题板块
        sectorGridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let sectors = MarketService.shared.sectors(for: .fund)
        for rowIndex in 0 ..< 2 {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 8
            for colIndex in 0 ..< 3 {
                let idx = rowIndex * 3 + colIndex
                guard idx < sectors.count else { continue }
                let s = sectors[idx]
                let tile = UIControl()
                tile.backgroundColor = MarketTheme.changeSoftBackground(for: s.changePercent)
                tile.layer.cornerRadius = 12

                let nameLbl = UILabel()
                nameLbl.text = s.name
                nameLbl.font = .systemFont(ofSize: 13, weight: .semibold)
                nameLbl.textAlignment = .center
                nameLbl.lineBreakMode = .byTruncatingTail

                let pctLbl = UILabel()
                pctLbl.text = "\(MarketTheme.formatSigned(s.changePercent))%"
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .bold)
                pctLbl.textColor = MarketTheme.changeColor(for: s.changePercent)
                pctLbl.textAlignment = .center

                let leadLbl = UILabel()
                leadLbl.text = s.leadStockName
                leadLbl.font = .systemFont(ofSize: 11)
                leadLbl.textColor = .secondaryLabel
                leadLbl.textAlignment = .center
                leadLbl.lineBreakMode = .byTruncatingTail

                let v = UIStackView(arrangedSubviews: [nameLbl, pctLbl, leadLbl])
                v.axis = .vertical
                v.spacing = 3
                v.isUserInteractionEnabled = false
                v.translatesAutoresizingMaskIntoConstraints = false
                tile.addSubview(v)
                NSLayoutConstraint.activate([
                    v.topAnchor.constraint(equalTo: tile.topAnchor, constant: 11),
                    v.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
                    v.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
                    v.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -11),
                ])
                tile.addAction(UIAction { [weak self] _ in
                    let vc = MarketSectorDetailViewController(sector: s)
                    vc.hidesBottomBarWhenPushed = true
                    self?.navigationController?.pushViewController(vc, animated: true)
                }, for: .touchUpInside)
                rowStack.addArrangedSubview(tile)
            }
            sectorGridStack.addArrangedSubview(rowStack)
        }

        // 渲染基金列表
        fundListStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (idx, fund) in liveFunds.enumerated() {
            let row = MarketQuoteRowView(
                quote: fund,
                subtitleOverride: "\(fund.code) · \(fund.statusText)",
                showDivider: idx < liveFunds.count - 1
            )
            row.onTap = { [weak self] in
                MarketStore.shared.recordFundBrowse(fund)
                let vc = MarketFundDetailViewController(quote: fund)
                vc.hidesBottomBarWhenPushed = true
                self?.navigationController?.pushViewController(vc, animated: true)
            }
            fundListStack.addArrangedSubview(row)
        }
    }

    @objc private func handlePullRefresh() {
        fetchLiveFunds()
    }

    private func fetchLiveFunds() {
        guard !isFetching else {
            refreshControl.endRefreshing()
            return
        }
        isFetching = true
        MarketService.shared.fetchLiveQuotes(for: liveFunds) { [weak self] updated in
            guard let self else { return }
            self.isFetching = false
            self.refreshControl.endRefreshing()
            if !updated.isEmpty {
                self.liveFunds = updated
                self.renderContent()
            }
        }
    }
}

// MARK: - 基金排名（实时拉取天天基金全市场 / 稳健债基 / 混合偏股排行）

final class MarketFundRankingViewController: UIViewController {
    private let seg = UISegmentedControl(items: ["全市场热榜", "稳健债基", "混合偏股"])
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var rows: [(quote: MarketQuote, metricText: String, metricValue: Double, descText: String)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金排名"
        view.backgroundColor = MarketTheme.pageBackground

        seg.selectedSegmentIndex = 0
        seg.addTarget(self, action: #selector(loadBoard), for: .valueChanged)
        seg.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(seg)

        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            seg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            seg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            seg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            tableView.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        loadBoard()
    }

    @objc private func loadBoard() {
        let kind = seg.selectedSegmentIndex
        MarketService.shared.fetchLiveFundRankingBoard(kind: kind) { [weak self] list in
            self?.rows = list
            self?.tableView.reloadData()
        }
    }
}

extension MarketFundRankingViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { rows.count }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let item = rows[indexPath.row]
        cell.textLabel?.text = "\(indexPath.row + 1). \(item.quote.name)"
        cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: .semibold)
        cell.detailTextLabel?.text = item.descText
        cell.detailTextLabel?.textColor = .secondaryLabel

        let pctLbl = UILabel()
        pctLbl.text = item.metricText
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .bold)
        pctLbl.textColor = MarketTheme.changeColor(for: item.metricValue)
        pctLbl.sizeToFit()
        cell.accessoryView = pctLbl
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let q = rows[indexPath.row].quote
        MarketStore.shared.recordFundBrowse(q)
        navigationController?.pushViewController(MarketFundDetailViewController(quote: q), animated: true)
    }
}

// MARK: - 热门板块（实时行业与基金主题板块）

final class MarketFundHotSectorsViewController: UIViewController {
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private var sectors: [MarketSector] = MarketService.shared.sectors(for: .fund)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "热门板块"
        view.backgroundColor = MarketTheme.pageBackground

        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        MarketService.shared.fetchLiveSectorPerformance(byFlow: false) { [weak self] live in
            guard let self, !live.isEmpty else { return }
            self.sectors = live
            self.tableView.reloadData()
        }
    }
}

extension MarketFundHotSectorsViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { sectors.count }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let s = sectors[indexPath.row]
        cell.textLabel?.text = s.name
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cell.detailTextLabel?.text = "领涨参考：\(s.leadStockName)"
        cell.detailTextLabel?.textColor = .secondaryLabel

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(s.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .bold)
        pctLbl.textColor = MarketTheme.changeColor(for: s.changePercent)
        pctLbl.sizeToFit()
        cell.accessoryView = pctLbl
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let s = sectors[indexPath.row]
        navigationController?.pushViewController(MarketSectorDetailViewController(sector: s), animated: true)
    }
}
