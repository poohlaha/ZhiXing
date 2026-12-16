//
//  SplitScreenSourcePickerViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 分屏窗口内容源选择弹窗
/// 支持搜索自选股票/AI/网址或输入网址直达、自选股票按分组横向切换、今日待办、AI 模型与收藏网址（适配浅色与深色模式）
final class SplitScreenSourcePickerViewController: UIViewController {
    var onSelectSource: ((SplitPaneSource) -> Void)?

    private let sheetTitle: String
    private let currentSource: SplitPaneSource
    private let stockGroups: [StockWatchGroup]
    private var selectedStockGroupId: String
    private let allWatchlistStocks: [MarketQuote]
    private let aiModels: [AIModelItem]
    private let websites: [WebsiteItem]
    private var searchKeyword: String = ""

    private let urlInputContainer = UIView()
    private let urlTextField = UITextField()
    private let urlGoButton = UIButton(type: .system)
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    private var displayedStocks: [MarketQuote] {
        let q = searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            return allWatchlistStocks.filter {
                $0.name.localizedCaseInsensitiveContains(q)
                    || $0.code.localizedCaseInsensitiveContains(q)
                    || $0.shortName.localizedCaseInsensitiveContains(q)
            }
        }
        if let grp = stockGroups.first(where: { $0.id == selectedStockGroupId }) {
            return MarketStore.shared.stocks(inGroup: grp)
        }
        return allWatchlistStocks
    }

    private var displayedAIModels: [AIModelItem] {
        let q = searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return aiModels }
        return aiModels.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)
        }
    }

    private var displayedWebsites: [WebsiteItem] {
        let q = searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return websites }
        return websites.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.url.localizedCaseInsensitiveContains(q)
        }
    }

    private var showsQuickPanel: Bool {
        let q = searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        return q.isEmpty || "今日待办".localizedCaseInsensitiveContains(q)
    }

    init(title: String, currentSource: SplitPaneSource) {
        sheetTitle = title
        self.currentSource = currentSource
        stockGroups = MarketStore.shared.stockGroups
        let savedGroupId = MarketStore.shared.selectedStockGroupId
        selectedStockGroupId = stockGroups.contains(where: { $0.id == savedGroupId })
            ? savedGroupId
            : (stockGroups.first?.id ?? "all")
        allWatchlistStocks = MarketStore.shared.watchlist.filter { $0.kind != .fund }
        aiModels = AIModelDataStore.shared.models
        let allSites = WebsiteDataStore.shared.websiteItems
        let favorites = allSites.filter { $0.isFavorite }
        let others = allSites.filter { !$0.isFavorite }
        websites = favorites + others
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        title = sheetTitle

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "取消",
            style: .plain,
            target: self,
            action: #selector(cancelTapped)
        )
        navigationItem.rightBarButtonItem?.tintColor = .secondaryLabel

        setupURLBar()
        setupTableView()
    }

    private func setupURLBar() {
        urlInputContainer.backgroundColor = SettingsStyle.cardBackgroundColor
        urlInputContainer.layer.cornerRadius = 12
        urlInputContainer.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        icon.tintColor = AppTheme.primaryColor
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        urlTextField.placeholder = "搜索自选股票/网址，或输入网址直达"
        urlTextField.font = .systemFont(ofSize: 13.5)
        urlTextField.textColor = .label
        urlTextField.clearButtonMode = .whileEditing
        urlTextField.keyboardType = .default
        urlTextField.autocapitalizationType = .none
        urlTextField.autocorrectionType = .no
        urlTextField.returnKeyType = .go
        urlTextField.delegate = self
        urlTextField.addTarget(self, action: #selector(searchTextChanged), for: .editingChanged)
        urlTextField.translatesAutoresizingMaskIntoConstraints = false

        urlGoButton.setTitle("打开", for: .normal)
        urlGoButton.setTitleColor(.white, for: .normal)
        urlGoButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        urlGoButton.backgroundColor = AppTheme.primaryColor
        urlGoButton.layer.cornerRadius = 8
        urlGoButton.applyContentInsets(UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
        urlGoButton.addTarget(self, action: #selector(openEnteredURL), for: .touchUpInside)
        urlGoButton.translatesAutoresizingMaskIntoConstraints = false

        urlInputContainer.addSubview(icon)
        urlInputContainer.addSubview(urlTextField)
        urlInputContainer.addSubview(urlGoButton)
        view.addSubview(urlInputContainer)

        NSLayoutConstraint.activate([
            urlInputContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            urlInputContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            urlInputContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            urlInputContainer.heightAnchor.constraint(equalToConstant: 44),

            icon.leadingAnchor.constraint(equalTo: urlInputContainer.leadingAnchor, constant: 12),
            icon.centerYAnchor.constraint(equalTo: urlInputContainer.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 17),
            icon.heightAnchor.constraint(equalToConstant: 17),

            urlTextField.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            urlTextField.trailingAnchor.constraint(equalTo: urlGoButton.leadingAnchor, constant: -8),
            urlTextField.topAnchor.constraint(equalTo: urlInputContainer.topAnchor),
            urlTextField.bottomAnchor.constraint(equalTo: urlInputContainer.bottomAnchor),

            urlGoButton.trailingAnchor.constraint(equalTo: urlInputContainer.trailingAnchor, constant: -6),
            urlGoButton.centerYAnchor.constraint(equalTo: urlInputContainer.centerYAnchor),
            urlGoButton.heightAnchor.constraint(equalToConstant: 32),
        ])
    }

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.separatorColor = SettingsStyle.separatorColor
        tableView.keyboardDismissMode = .onDrag
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: urlInputContainer.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    @objc private func searchTextChanged() {
        searchKeyword = urlTextField.text ?? ""
        tableView.reloadData()
    }

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    @objc private func openEnteredURL() {
        let raw = urlTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !raw.isEmpty else { return }

        // 若搜索词直接唯一命中某只自选股且不是网址，点击打开/回车可直接选中该股票
        let looksLikeURL = raw.contains(".") || raw.hasPrefix("http://") || raw.hasPrefix("https://")
        if !looksLikeURL, let firstStock = displayedStocks.first {
            finishSelection(.stock(quoteId: firstStock.id, code: firstStock.code, name: firstStock.name))
            return
        }

        let normalized: String
        if raw.hasPrefix("http://") || raw.hasPrefix("https://") {
            normalized = raw
        } else {
            normalized = "https://\(raw)"
        }
        let hostTitle = URL(string: normalized)?.host ?? raw
        finishSelection(.web(title: hostTitle, url: normalized))
    }

    private func finishSelection(_ source: SplitPaneSource) {
        dismiss(animated: true) { [weak self] in
            self?.onSelectSource?(source)
        }
    }

    private func makeStockGroupHeaderView() -> UIView {
        let container = UIView()
        container.backgroundColor = .clear

        let titleLbl = UILabel()
        titleLbl.text = "自选股票"
        titleLbl.font = .systemFont(ofSize: 13, weight: .regular)
        titleLbl.textColor = .secondaryLabel
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(titleLbl)

        let showGroups = searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && stockGroups.count > 1
        guard showGroups else {
            NSLayoutConstraint.activate([
                titleLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
                titleLbl.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -6),
                titleLbl.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            ])
            return container
        }

        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(scroll)

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 8
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        for grp in stockGroups {
            let isSelected = grp.id == selectedStockGroupId
            let btn = UIButton(type: .system)
            btn.setTitle(grp.name, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: isSelected ? .semibold : .regular)
            btn.setTitleColor(isSelected ? .white : .secondaryLabel, for: .normal)
            btn.backgroundColor = isSelected ? AppTheme.primaryColor : SettingsStyle.cardBackgroundColor
            btn.layer.cornerRadius = 13
            btn.applyContentInsets(UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12))
            btn.addAction(UIAction { [weak self] _ in
                guard let self, self.selectedStockGroupId != grp.id else { return }
                self.selectedStockGroupId = grp.id
                self.tableView.reloadSections(IndexSet(integer: Section.watchlistStocks.rawValue), with: .none)
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
        }

        NSLayoutConstraint.activate([
            titleLbl.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            titleLbl.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),

            scroll.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scroll.heightAnchor.constraint(equalToConstant: 30),
            scroll.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 2),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -2),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            stack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
        ])
        return container
    }
}

extension SplitScreenSourcePickerViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_: UITextField) -> Bool {
        openEnteredURL()
        return true
    }
}

extension SplitScreenSourcePickerViewController: UITableViewDataSource, UITableViewDelegate {
    private enum Section: Int, CaseIterable {
        case quickPanel = 0
        case watchlistStocks = 1
        case aiModels = 2
        case websites = 3
    }

    func numberOfSections(in _: UITableView) -> Int {
        Section.allCases.count
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .quickPanel:
            return showsQuickPanel ? "快捷面板" : nil
        case .watchlistStocks:
            return nil
        case .aiModels:
            return displayedAIModels.isEmpty ? nil : "AI 助手"
        case .websites:
            return displayedWebsites.isEmpty ? nil : "收藏网址"
        case .none:
            return nil
        }
    }

    func tableView(_: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard Section(rawValue: section) == .watchlistStocks, !allWatchlistStocks.isEmpty else { return nil }
        let isSearching = !searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if isSearching, displayedStocks.isEmpty { return nil }
        return makeStockGroupHeaderView()
    }

    func tableView(_: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        switch Section(rawValue: section) {
        case .quickPanel:
            return showsQuickPanel ? UITableView.automaticDimension : 0.01
        case .watchlistStocks:
            guard !allWatchlistStocks.isEmpty else { return 0.01 }
            let isSearching = !searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if isSearching && displayedStocks.isEmpty { return 0.01 }
            return UITableView.automaticDimension
        case .aiModels:
            return displayedAIModels.isEmpty ? 0.01 : UITableView.automaticDimension
        case .websites:
            return displayedWebsites.isEmpty ? 0.01 : UITableView.automaticDimension
        case .none:
            return 0.01
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .quickPanel:
            return showsQuickPanel ? 1 : 0
        case .watchlistStocks:
            let stocks = displayedStocks
            if !stocks.isEmpty { return stocks.count }
            // 无搜索词但当前分组为空时展示 1 行空提示
            let isSearching = !searchKeyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            return (!isSearching && !allWatchlistStocks.isEmpty) ? 1 : 0
        case .aiModels:
            return displayedAIModels.count
        case .websites:
            return displayedWebsites.count
        case .none:
            return 0
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "SourceCell")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "SourceCell")
        cell.backgroundColor = SettingsStyle.cardBackgroundColor
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.textLabel?.textColor = .label
        cell.detailTextLabel?.font = .systemFont(ofSize: 12)
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.imageView?.tintColor = AppTheme.primaryColor
        cell.tintColor = AppTheme.primaryColor
        cell.selectionStyle = .default

        switch Section(rawValue: indexPath.section) {
        case .quickPanel:
            cell.imageView?.image = UIImage(systemName: "checkmark.circle.fill")
            cell.textLabel?.text = "今日待办"
            cell.detailTextLabel?.text = "边看资料边记今日待办，实时同步"
            cell.accessoryType = (currentSource == .todayTodo) ? .checkmark : .none

        case .watchlistStocks:
            let stocks = displayedStocks
            if stocks.isEmpty {
                cell.imageView?.image = nil
                cell.textLabel?.text = "当前分组暂无自选股票"
                cell.textLabel?.textColor = .tertiaryLabel
                cell.textLabel?.font = .systemFont(ofSize: 13.5, weight: .regular)
                cell.detailTextLabel?.text = nil
                cell.accessoryType = .none
                cell.selectionStyle = .none
            } else {
                let stock = stocks[indexPath.row]
                cell.imageView?.image = UIImage(systemName: "chart.line.uptrend.xyaxis")
                cell.imageView?.tintColor = MarketTheme.changeColor(for: stock.changePercent)
                cell.textLabel?.text = stock.name
                let priceInfo = stock.price > 0
                    ? "\(stock.code)  ·  \(stock.formattedPrice)  \(MarketTheme.formatPercent(stock.changePercent))"
                    : stock.code
                cell.detailTextLabel?.text = priceInfo
                let source = SplitPaneSource.stock(quoteId: stock.id, code: stock.code, name: stock.name)
                cell.accessoryType = (currentSource == source) ? .checkmark : .none
            }

        case .aiModels:
            let model = displayedAIModels[indexPath.row]
            cell.imageView?.image = UIImage(systemName: "sparkles")
            cell.textLabel?.text = model.name
            cell.detailTextLabel?.text = model.url
            let source = SplitPaneSource.aiModel(name: model.name, url: model.url)
            cell.accessoryType = (currentSource == source) ? .checkmark : .none

        case .websites:
            let site = displayedWebsites[indexPath.row]
            cell.imageView?.image = UIImage(systemName: site.isFavorite ? "star.fill" : "globe")
            cell.imageView?.tintColor = site.isFavorite ? .systemOrange : AppTheme.primaryColor
            cell.textLabel?.text = site.name
            cell.detailTextLabel?.text = site.url
            let source = SplitPaneSource.web(title: site.name, url: site.url)
            cell.accessoryType = (currentSource == source) ? .checkmark : .none

        case .none:
            break
        }

        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section) {
        case .quickPanel:
            finishSelection(.todayTodo)
        case .watchlistStocks:
            let stocks = displayedStocks
            guard indexPath.row < stocks.count else { return }
            let stock = stocks[indexPath.row]
            finishSelection(.stock(quoteId: stock.id, code: stock.code, name: stock.name))
        case .aiModels:
            let model = displayedAIModels[indexPath.row]
            finishSelection(.aiModel(name: model.name, url: model.url))
        case .websites:
            let site = displayedWebsites[indexPath.row]
            finishSelection(.web(title: site.name, url: site.url))
        case .none:
            break
        }
    }
}
