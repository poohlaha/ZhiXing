//
//  FundHoldingAddViewControllers.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/29.
//

import UIKit

// MARK: - 支付宝基金持仓直达助手

enum FundAlipayJumpHelper {
    /// 记录最近一次从知行跳去支付宝的时间，便于切回知行时检测最新截屏
    static var lastJumpDate: Date?

    /// 一键跳转到支付宝基金页面（优先尝试直达持有页，自动降级至支付宝基金首页）
    static func openAlipayFundHoldings(from hostVC: UIViewController, onDidOpen: (() -> Void)? = nil) {
        let candidates = [
            "alipays://platformapi/startapp?appId=20000793&page=pages%2Fholding%2Findex",
            "alipays://platformapi/startapp?appId=20000793",
            "alipay://platformapi/startapp?appId=20000793",
            "alipays://",
        ]
        openNextCandidate(candidates, index: 0, hostVC: hostVC, onDidOpen: onDidOpen)
    }

    /// 复制 6 位基金代码到剪贴板并直接跳转到支付宝基金页面（供讨论区右上角「支付宝」按钮使用）
    static func copyCodeAndOpenAlipay(code: String, from hostVC: UIViewController) {
        let clean = code.filter(\.isNumber)
        if !clean.isEmpty {
            UIPasteboard.general.string = clean
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        let candidates = [
            "alipays://platformapi/startapp?appId=20000793",
            "alipay://platformapi/startapp?appId=20000793",
            "alipays://",
        ]
        openNextCandidate(candidates, index: 0, hostVC: hostVC, onDidOpen: nil)
    }

    /// 复制 6 位股票/ETF 代码到剪贴板并直接跳转到支付宝「股票/自选股」页面（appId=20000134）
    static func copyCodeAndOpenAlipayStocks(code: String, from hostVC: UIViewController) {
        let clean = code.filter(\.isNumber)
        if !clean.isEmpty {
            UIPasteboard.general.string = clean
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        let candidates = [
            "alipays://platformapi/startapp?appId=20000134",
            "alipay://platformapi/startapp?appId=20000134",
            "alipays://",
        ]
        openNextCandidate(candidates, index: 0, hostVC: hostVC, onDidOpen: nil)
    }

    private static func openNextCandidate(
        _ urls: [String],
        index: Int,
        hostVC: UIViewController,
        onDidOpen: (() -> Void)?
    ) {
        guard index < urls.count, let url = URL(string: urls[index]) else {
            let alert = UIAlertController(
                title: "未检测到支付宝",
                message: "请确认当前设备已安装支付宝 App 后再跳转查看基金持仓。",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "知道了", style: .default))
            hostVC.present(alert, animated: true)
            return
        }

        guard UIApplication.shared.canOpenURL(url) else {
            openNextCandidate(urls, index: index + 1, hostVC: hostVC, onDidOpen: onDidOpen)
            return
        }

        UIApplication.shared.open(url, options: [:]) { success in
            if success {
                lastJumpDate = Date()
                onDidOpen?()
            } else {
                openNextCandidate(urls, index: index + 1, hostVC: hostVC, onDidOpen: onDidOpen)
            }
        }
    }
}

// MARK: - 1. 添加持仓基金选基页（对齐「添加基金」交互：搜索 + 支付宝截图导入 + 自选 / 最近浏览）

final class FundHoldingAddPickerViewController: UIViewController, UITextFieldDelegate, UITableViewDataSource, UITableViewDelegate {
    private let searchBox = UIView()
    private let searchField = UITextField()
    private let cancelSearchBtn = UIButton(type: .system)

    private let ocrBannerCard = UIControl()

    private let listCard = UIView()
    private let tabBar = UIView()
    private var tabButtons: [UIButton] = []
    private let tabIndicator = UIView()
    private var tabIndicatorCenterX: NSLayoutConstraint?
    private var selectedTabIndex = 0 // 默认选中「自选」

    private let tableView = UITableView(frame: .zero, style: .plain)
    private var tableTopToTabBar: NSLayoutConstraint?
    private var tableTopToCard: NSLayoutConstraint?
    private let searchHistoryView = UIView()
    private let searchHistoryChipsContainer = UIView()
    private var searchHistoryHeightConstraint: NSLayoutConstraint?

    private var cachedWatchlist: [MarketQuote] = []
    private var cachedRecentList: [MarketQuote] = []
    private var displayedFunds: [MarketQuote] = []
    private var searchResults: [MarketQuote] = []
    private var briefCache: [String: MarketService.FundSearchBrief] = [:]
    private var keyword = ""
    private var isSearchActive = false

    /// 供截图 OCR 修正某一行时复用为纯选基回调；nil 表示正常流程（点选进入填写持仓明细页）
    var onPickFundOverride: ((MarketQuote, MarketService.FundSearchBrief?) -> Void)?

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view)

        setupCustomNavigationBar(
            title: onPickFundOverride == nil ? "添加持仓基金" : "选择对应基金",
            showsBackButton: true
        )

        loadInitialSources()
        setupUI()
        reloadList()
        fetchBriefsForVisible()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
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
            selector: #selector(handleStoreChanged),
            name: MarketStore.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        tableView.reloadData()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutSearchHistoryChips()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshChrome()
        }
    }

    @objc private func handleAppearanceChanged() {
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        refreshChrome()
        tableView.reloadData()
    }

    @objc private func handleStoreChanged() {
        loadInitialSources()
        reloadList()
    }

    private func loadInitialSources() {
        let watchedFunds = MarketStore.shared.watchlist.filter {
            $0.kind == .fund && !MarketService.isExchangeTradedETF(code: $0.code, name: $0.name)
        }
        cachedWatchlist = watchedFunds

        let knownMap = Dictionary(
            (MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var seen = Set<String>()
        var recent: [MarketQuote] = []
        for rec in MarketStore.shared.fundBrowseRecords {
            if seen.contains(rec.id) || MarketService.isExchangeTradedETF(code: rec.code, name: rec.name) { continue }
            seen.insert(rec.id)
            if let q = knownMap[rec.id] {
                recent.append(q)
            } else {
                recent.append(MarketQuote(
                    id: rec.id, code: rec.code, name: rec.name, shortName: String(rec.name.prefix(6)),
                    kind: .fund, region: .fund, price: 1.0, prevClose: 1.0, open: 1.0, high: 1.0, low: 1.0,
                    change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--", customStatusText: "基金"
                ))
            }
        }
        for f in MarketService.shared.hotFundsCatalog where !seen.contains(f.id) {
            seen.insert(f.id)
            recent.append(f)
        }
        cachedRecentList = recent
    }

    private func setupUI() {
        // 1. 顶部圆角搜索条
        searchBox.layer.cornerRadius = 21
        searchBox.layer.cornerCurve = .continuous
        searchBox.clipsToBounds = true
        searchBox.translatesAutoresizingMaskIntoConstraints = false
        searchBox.zx_configureGlassSurface(
            cornerRadius: 21,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )

        let lens = UIImageView(image: UIImage(
            systemName: "magnifyingglass",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15.5, weight: .regular)
        ))
        lens.tintColor = .secondaryLabel
        lens.translatesAutoresizingMaskIntoConstraints = false

        searchField.placeholder = "搜索基金名称或 6 位代码"
        searchField.font = .systemFont(ofSize: 14.5)
        searchField.textColor = .label
        searchField.returnKeyType = .search
        searchField.clearButtonMode = .whileEditing
        searchField.delegate = self
        searchField.addTarget(self, action: #selector(searchTextChanged), for: .editingChanged)
        searchField.translatesAutoresizingMaskIntoConstraints = false

        cancelSearchBtn.setTitle("取消", for: .normal)
        cancelSearchBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .semibold)
        cancelSearchBtn.setTitleColor(AppTheme.primaryColor, for: .normal)
        cancelSearchBtn.isHidden = true
        cancelSearchBtn.translatesAutoresizingMaskIntoConstraints = false
        cancelSearchBtn.addTarget(self, action: #selector(cancelSearchTapped), for: .touchUpInside)

        searchBox.addSubview(lens)
        searchBox.addSubview(searchField)
        searchBox.addSubview(cancelSearchBtn)
        view.addSubview(searchBox)

        // 2. 支付宝截图一键导入快捷卡（纯选基修正模式下隐藏）
        setupOCRBannerCard()
        ocrBannerCard.isHidden = onPickFundOverride != nil
        view.addSubview(ocrBannerCard)

        // 3. 中部列表卡片（自选 / 最近浏览 + 实时搜索结果）
        listCard.layer.cornerRadius = 16
        listCard.layer.cornerCurve = .continuous
        listCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        listCard.clipsToBounds = true
        listCard.translatesAutoresizingMaskIntoConstraints = false
        listCard.zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        view.addSubview(listCard)

        tabBar.translatesAutoresizingMaskIntoConstraints = false
        let tabRow = UIStackView()
        tabRow.axis = .horizontal
        tabRow.spacing = 24
        tabRow.alignment = .center
        tabRow.translatesAutoresizingMaskIntoConstraints = false
        for (idx, t) in ["自选", "最近浏览"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.tag = idx
            b.addTarget(self, action: #selector(tabTapped(_:)), for: .touchUpInside)
            tabButtons.append(b)
            tabRow.addArrangedSubview(b)
        }
        tabRow.addArrangedSubview(UIView())

        tabIndicator.backgroundColor = AppTheme.primaryColor
        tabIndicator.layer.cornerRadius = 1.5
        tabIndicator.translatesAutoresizingMaskIntoConstraints = false

        let tabBottomLine = UIView()
        tabBottomLine.backgroundColor = FundSurfaceTheme.divider
        tabBottomLine.translatesAutoresizingMaskIntoConstraints = false

        tabBar.addSubview(tabRow)
        tabBar.addSubview(tabIndicator)
        tabBar.addSubview(tabBottomLine)

        tableView.backgroundColor = .clear
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        tableView.separatorColor = FundSurfaceTheme.divider
        tableView.rowHeight = 68
        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
        tableView.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 24))
        tableView.translatesAutoresizingMaskIntoConstraints = false

        setupSearchHistoryView()

        listCard.addSubview(tabBar)
        listCard.addSubview(tableView)
        listCard.addSubview(searchHistoryView)

        let initCenter = tabIndicator.centerXAnchor.constraint(equalTo: tabButtons[selectedTabIndex].centerXAnchor)
        tabIndicatorCenterX = initCenter

        let tToTab = tableView.topAnchor.constraint(equalTo: tabBar.bottomAnchor)
        let tToCard = tableView.topAnchor.constraint(equalTo: listCard.topAnchor, constant: 4)
        tableTopToTabBar = tToTab
        tableTopToCard = tToCard
        tToTab.isActive = true

        let listTopAnchor: NSLayoutYAxisAnchor = onPickFundOverride == nil ? ocrBannerCard.bottomAnchor : searchBox.bottomAnchor

        NSLayoutConstraint.activate([
            searchBox.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            searchBox.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            searchBox.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            searchBox.heightAnchor.constraint(equalToConstant: 42),

            lens.leadingAnchor.constraint(equalTo: searchBox.leadingAnchor, constant: 14),
            lens.centerYAnchor.constraint(equalTo: searchBox.centerYAnchor),
            lens.widthAnchor.constraint(equalToConstant: 18),

            searchField.leadingAnchor.constraint(equalTo: lens.trailingAnchor, constant: 8),
            searchField.trailingAnchor.constraint(equalTo: cancelSearchBtn.leadingAnchor, constant: -6),
            searchField.topAnchor.constraint(equalTo: searchBox.topAnchor),
            searchField.bottomAnchor.constraint(equalTo: searchBox.bottomAnchor),

            cancelSearchBtn.trailingAnchor.constraint(equalTo: searchBox.trailingAnchor, constant: -14),
            cancelSearchBtn.centerYAnchor.constraint(equalTo: searchBox.centerYAnchor),
            cancelSearchBtn.widthAnchor.constraint(equalToConstant: 36),

            ocrBannerCard.topAnchor.constraint(equalTo: searchBox.bottomAnchor, constant: 10),
            ocrBannerCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            ocrBannerCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),

            listCard.topAnchor.constraint(equalTo: listTopAnchor, constant: 10),
            listCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            listCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            listCard.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            tabBar.topAnchor.constraint(equalTo: listCard.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 46),

            tabRow.topAnchor.constraint(equalTo: tabBar.topAnchor),
            tabRow.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor, constant: 16),
            tabRow.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor, constant: -16),
            tabRow.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),

            tabIndicator.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: -1),
            tabIndicator.widthAnchor.constraint(equalToConstant: 24),
            tabIndicator.heightAnchor.constraint(equalToConstant: 2.5),
            initCenter,

            tabBottomLine.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabBottomLine.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabBottomLine.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            tabBottomLine.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            tableView.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),

            searchHistoryView.topAnchor.constraint(equalTo: listCard.topAnchor),
            searchHistoryView.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            searchHistoryView.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            searchHistoryView.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),
        ])

        updateTabStyles()
    }

    private func setupOCRBannerCard() {
        ocrBannerCard.layer.cornerRadius = 14
        ocrBannerCard.layer.cornerCurve = .continuous
        ocrBannerCard.clipsToBounds = true
        ocrBannerCard.translatesAutoresizingMaskIntoConstraints = false
        ocrBannerCard.zx_configureGlassSurface(
            cornerRadius: 14,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )

        let badge = UILabel()
        badge.text = "支"
        badge.font = .systemFont(ofSize: 16, weight: .heavy)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = UIColor(red: 0.086, green: 0.467, blue: 1.0, alpha: 1)
        badge.layer.cornerRadius = 10
        badge.layer.cornerCurve = .continuous
        badge.clipsToBounds = true
        badge.isUserInteractionEnabled = false
        badge.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "从支付宝截图一键导入"
        titleLbl.font = .systemFont(ofSize: 14, weight: .bold)
        titleLbl.textColor = .label

        let tagPill = UILabel()
        tagPill.text = "  本地识别  "
        tagPill.font = .systemFont(ofSize: 10, weight: .semibold)
        tagPill.textColor = AppTheme.primaryColor
        tagPill.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        tagPill.layer.cornerRadius = 8
        tagPill.clipsToBounds = true
        tagPill.heightAnchor.constraint(equalToConstant: 17).isActive = true

        let titleRow = UIStackView(arrangedSubviews: [titleLbl, tagPill, UIView()])
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 6

        let subLbl = UILabel()
        subLbl.text = "支持同时识别总资产 5 项与持仓列表，自动匹配代码"
        subLbl.font = .systemFont(ofSize: 11.5)
        subLbl.textColor = .secondaryLabel

        let textCol = UIStackView(arrangedSubviews: [titleRow, subLbl])
        textCol.axis = .vertical
        textCol.spacing = 3
        textCol.isUserInteractionEnabled = false
        textCol.translatesAutoresizingMaskIntoConstraints = false

        let chevron = UIImageView(image: UIImage(
            systemName: "chevron.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .semibold)
        ))
        chevron.tintColor = .tertiaryLabel
        chevron.isUserInteractionEnabled = false
        chevron.translatesAutoresizingMaskIntoConstraints = false

        ocrBannerCard.addSubview(badge)
        ocrBannerCard.addSubview(textCol)
        ocrBannerCard.addSubview(chevron)

        NSLayoutConstraint.activate([
            badge.leadingAnchor.constraint(equalTo: ocrBannerCard.leadingAnchor, constant: 13),
            badge.centerYAnchor.constraint(equalTo: ocrBannerCard.centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 36),
            badge.heightAnchor.constraint(equalToConstant: 36),

            chevron.trailingAnchor.constraint(equalTo: ocrBannerCard.trailingAnchor, constant: -13),
            chevron.centerYAnchor.constraint(equalTo: ocrBannerCard.centerYAnchor),

            textCol.topAnchor.constraint(equalTo: ocrBannerCard.topAnchor, constant: 12),
            textCol.bottomAnchor.constraint(equalTo: ocrBannerCard.bottomAnchor, constant: -12),
            textCol.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 11),
            textCol.trailingAnchor.constraint(lessThanOrEqualTo: chevron.leadingAnchor, constant: -8),
        ])

        ocrBannerCard.addAction(UIAction { [weak self] _ in
            let vc = FundAlipayScreenshotImportViewController()
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)
    }

    private func setupSearchHistoryView() {
        searchHistoryView.backgroundColor = .clear
        searchHistoryView.isHidden = true
        searchHistoryView.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "搜索历史"
        titleLbl.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLbl.textColor = .label

        let trashBtn = UIButton(type: .system)
        trashBtn.setImage(UIImage(
            systemName: "trash",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)
        ), for: .normal)
        trashBtn.tintColor = .secondaryLabel
        trashBtn.addAction(UIAction { [weak self] _ in
            MarketStore.shared.clearFundSearchHistory()
            self?.rebuildSearchHistoryChips()
        }, for: .touchUpInside)

        let headerRow = UIStackView(arrangedSubviews: [titleLbl, UIView(), trashBtn])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        searchHistoryChipsContainer.translatesAutoresizingMaskIntoConstraints = false
        let hC = searchHistoryChipsContainer.heightAnchor.constraint(equalToConstant: 36)
        searchHistoryHeightConstraint = hC

        searchHistoryView.addSubview(headerRow)
        searchHistoryView.addSubview(searchHistoryChipsContainer)
        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: searchHistoryView.topAnchor, constant: 14),
            headerRow.leadingAnchor.constraint(equalTo: searchHistoryView.leadingAnchor, constant: 16),
            headerRow.trailingAnchor.constraint(equalTo: searchHistoryView.trailingAnchor, constant: -16),

            searchHistoryChipsContainer.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 12),
            searchHistoryChipsContainer.leadingAnchor.constraint(equalTo: searchHistoryView.leadingAnchor, constant: 16),
            searchHistoryChipsContainer.trailingAnchor.constraint(equalTo: searchHistoryView.trailingAnchor, constant: -16),
            hC,
        ])
    }

    private func rebuildSearchHistoryChips() {
        searchHistoryChipsContainer.subviews.forEach { $0.removeFromSuperview() }
        let items = Array(MarketStore.shared.fundSearchHistory.prefix(12))
        if items.isEmpty {
            let empty = UILabel()
            empty.text = "暂无搜索历史"
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .tertiaryLabel
            searchHistoryChipsContainer.addSubview(empty)
        } else {
            for kw in items {
                let chip = UIButton(type: .system)
                chip.setTitle(kw, for: .normal)
                chip.titleLabel?.font = .systemFont(ofSize: 13)
                chip.setTitleColor(.label, for: .normal)
                chip.backgroundColor = FundSurfaceTheme.subtleFill
                chip.layer.cornerRadius = 15
                chip.applyContentInsets(UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12))
                chip.addAction(UIAction { [weak self] _ in
                    self?.searchField.text = kw
                    self?.searchTextChanged()
                }, for: .touchUpInside)
                searchHistoryChipsContainer.addSubview(chip)
            }
        }
        view.setNeedsLayout()
        view.layoutIfNeeded()
        layoutSearchHistoryChips()
    }

    private func layoutSearchHistoryChips() {
        let maxW = searchHistoryChipsContainer.bounds.width
        guard maxW > 0, !searchHistoryChipsContainer.subviews.isEmpty else { return }
        var x: CGFloat = 0, y: CGFloat = 0
        let hGap: CGFloat = 8, vGap: CGFloat = 8, rowH: CGFloat = 31
        for sub in searchHistoryChipsContainer.subviews {
            let w = min(ceil(sub.sizeThatFits(CGSize(width: maxW, height: rowH)).width), maxW)
            if x > 0, x + w > maxW { x = 0; y += rowH + vGap }
            sub.frame = CGRect(x: x, y: y, width: w, height: rowH)
            x += w + hGap
        }
        searchHistoryHeightConstraint?.constant = y + rowH
    }

    private func refreshChrome() {
        searchBox.zx_refreshGlassSurfaceIfNeeded()
        ocrBannerCard.zx_refreshGlassSurfaceIfNeeded()
        listCard.zx_refreshGlassSurfaceIfNeeded()
        cancelSearchBtn.setTitleColor(AppTheme.primaryColor, for: .normal)
        tabIndicator.backgroundColor = AppTheme.primaryColor
        tableView.separatorColor = FundSurfaceTheme.divider
        updateTabStyles()
    }

    private func updateTabStyles() {
        for (idx, b) in tabButtons.enumerated() {
            let on = idx == selectedTabIndex
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
        }
    }

    private func updateSearchModeUI() {
        cancelSearchBtn.isHidden = !isSearchActive && keyword.isEmpty
        let showHistory = isSearchActive && keyword.isEmpty
        let showSearchList = !keyword.isEmpty
        searchHistoryView.isHidden = !showHistory
        tabBar.isHidden = showHistory || showSearchList
        tableView.isHidden = showHistory

        tableTopToTabBar?.isActive = !showSearchList
        tableTopToCard?.isActive = showSearchList

        if showHistory { rebuildSearchHistoryChips() }
    }

    @objc private func tabTapped(_ sender: UIButton) {
        guard sender.tag != selectedTabIndex else { return }
        let fromFrame = tabIndicator.frame
        selectedTabIndex = sender.tag
        updateTabStyles()
        tabIndicatorCenterX?.isActive = false
        let next = tabIndicator.centerXAnchor.constraint(equalTo: sender.centerXAnchor)
        tabIndicatorCenterX = next
        next.isActive = true
        view.layoutIfNeeded()
        TopNavMotion.animateElasticUnderline(tabIndicator, from: fromFrame, to: tabIndicator.frame)
        reloadList()
        fetchBriefsForVisible()
    }

    @objc private func cancelSearchTapped() {
        keyword = ""
        searchField.text = ""
        searchField.resignFirstResponder()
        isSearchActive = false
        searchResults = []
        updateSearchModeUI()
        reloadList()
    }

    @objc private func searchTextChanged() {
        keyword = (searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        updateSearchModeUI()
        if keyword.isEmpty {
            searchResults = []
            reloadList()
            return
        }
        let target = keyword
        MarketService.shared.searchFunds(keyword: target) { [weak self] items in
            guard let self, self.keyword == target else { return }
            self.searchResults = items
            self.reloadList()
            self.fetchBriefsForVisible()
        }
    }

    private func reloadList() {
        if !keyword.isEmpty {
            displayedFunds = searchResults
        } else if selectedTabIndex == 0 {
            displayedFunds = cachedWatchlist
        } else {
            displayedFunds = cachedRecentList
        }
        tableView.reloadData()
        if !keyword.isEmpty, displayedFunds.isEmpty {
            tableView.backgroundView = MarketSearchEmptyCardView.makeTableBackgroundContainer()
        } else if keyword.isEmpty, selectedTabIndex == 0, displayedFunds.isEmpty {
            let lbl = UILabel()
            lbl.text = "暂无自选基金，可在上方搜索代码/名称或切换「最近浏览」"
            lbl.font = .systemFont(ofSize: 13.5)
            lbl.textColor = .tertiaryLabel
            lbl.textAlignment = .center
            lbl.numberOfLines = 0
            tableView.backgroundView = lbl
        } else {
            tableView.backgroundView = nil
        }
    }

    private func fetchBriefsForVisible() {
        let codes = displayedFunds.prefix(15).map(\.code).filter { briefCache[$0] == nil }
        guard !codes.isEmpty else { return }
        MarketService.shared.fetchFundSearchBriefs(codes: codes, maxCount: 20) { [weak self] map in
            guard let self else { return }
            for (k, v) in map { self.briefCache[k] = v }
            self.tableView.reloadData()
        }
    }

    // MARK: - UITextFieldDelegate

    func textFieldDidBeginEditing(_: UITextField) {
        isSearchActive = true
        updateSearchModeUI()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        let kw = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !kw.isEmpty {
            MarketStore.shared.addFundSearchHistory(kw)
        }
        textField.resignFirstResponder()
        return true
    }

    // MARK: - UITableViewDataSource & Delegate

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        displayedFunds.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let reuseId = "FundHoldingPickCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: reuseId) as? FundHoldingPickRowCell
            ?? FundHoldingPickRowCell(style: .default, reuseIdentifier: reuseId)
        let q = displayedFunds[indexPath.row]
        let brief = briefCache[q.code]
        let isHeld = (MarketStore.shared.holding(for: q.id)?.shares ?? 0) > 0
            || (MarketStore.shared.holding(for: q.id)?.pendingBuyAmount ?? 0) > 0
        cell.configure(quote: q, brief: brief, isHeld: isHeld, isOverridePick: onPickFundOverride != nil)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let q = displayedFunds[indexPath.row]
        if !keyword.isEmpty {
            MarketStore.shared.addFundSearchHistory(q.name)
        }
        let brief = briefCache[q.code]
        if let override = onPickFundOverride {
            override(q, brief)
            navigationController?.popViewController(animated: true)
            return
        }
        let editVC = FundHoldingEditViewController(quote: q, brief: brief)
        editVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(editVC, animated: true)
    }
}

private final class FundHoldingPickRowCell: UITableViewCell {
    private let nameLabel = UILabel()
    private let metaLabel = UILabel()
    private let retValueLabel = UILabel()
    private let retCaptionLabel = UILabel()
    private let actionPill = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        nameLabel.font = .systemFont(ofSize: 14.5, weight: .semibold)
        nameLabel.textColor = .label
        nameLabel.lineBreakMode = .byTruncatingTail

        metaLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        metaLabel.textColor = .tertiaryLabel

        let leftStack = UIStackView(arrangedSubviews: [nameLabel, metaLabel])
        leftStack.axis = .vertical
        leftStack.spacing = 4
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        retValueLabel.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        retValueLabel.textAlignment = .right

        retCaptionLabel.text = "近1年"
        retCaptionLabel.font = .systemFont(ofSize: 10.5)
        retCaptionLabel.textColor = .tertiaryLabel
        retCaptionLabel.textAlignment = .right

        let retStack = UIStackView(arrangedSubviews: [retValueLabel, retCaptionLabel])
        retStack.axis = .vertical
        retStack.spacing = 2
        retStack.translatesAutoresizingMaskIntoConstraints = false

        actionPill.font = .systemFont(ofSize: 12, weight: .semibold)
        actionPill.textAlignment = .center
        actionPill.layer.cornerRadius = 13
        actionPill.layer.cornerCurve = .continuous
        actionPill.clipsToBounds = true
        actionPill.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(leftStack)
        contentView.addSubview(retStack)
        contentView.addSubview(actionPill)

        NSLayoutConstraint.activate([
            actionPill.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            actionPill.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            actionPill.widthAnchor.constraint(equalToConstant: 66),
            actionPill.heightAnchor.constraint(equalToConstant: 26),

            retStack.trailingAnchor.constraint(equalTo: actionPill.leadingAnchor, constant: -10),
            retStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            retStack.widthAnchor.constraint(equalToConstant: 66),

            leftStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: retStack.leadingAnchor, constant: -8),
            leftStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    func configure(quote: MarketQuote, brief: MarketService.FundSearchBrief?, isHeld: Bool, isOverridePick: Bool) {
        nameLabel.text = quote.name
        var metaParts = [quote.code]
        if let comp = brief?.fundCompany, !comp.isEmpty { metaParts.append(comp) }
        let nav = brief?.nav ?? quote.price
        if nav > 0 { metaParts.append(String(format: "净值 %.4f", nav)) }
        metaLabel.text = metaParts.joined(separator: " · ")

        if let y1 = brief?.oneYearPct {
            retValueLabel.text = MarketTheme.formatPercent(y1)
            retValueLabel.textColor = FundSurfaceTheme.changeColor(for: y1)
        } else {
            retValueLabel.text = "--"
            retValueLabel.textColor = .tertiaryLabel
        }

        if isOverridePick {
            actionPill.text = "选择"
            actionPill.textColor = AppTheme.primaryColor
            actionPill.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
            actionPill.layer.borderWidth = 0.8
            actionPill.layer.borderColor = AppTheme.primaryColor.cgColor
        } else if isHeld {
            actionPill.text = "已持仓"
            actionPill.textColor = .secondaryLabel
            actionPill.backgroundColor = FundSurfaceTheme.subtleFill
            actionPill.layer.borderWidth = 0
        } else {
            actionPill.text = "+ 记持仓"
            actionPill.textColor = AppTheme.primaryColor
            actionPill.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
            actionPill.layer.borderWidth = 0.8
            actionPill.layer.borderColor = AppTheme.primaryColor.cgColor
        }
    }
}

// MARK: - 2. 填写持仓明细页（支持「按金额与收益」/「按份额与成本净值」双模式实时反算）

final class FundHoldingEditViewController: UIViewController {
    private enum InputMode: Int {
        case amountAndProfit = 0
        case sharesAndCost = 1
    }

    private let quote: MarketQuote
    private var brief: MarketService.FundSearchBrief?
    private let existingHolding: MarketHolding?

    private var mode: InputMode = .amountAndProfit
    private var isProfitNegative = false

    private let scrollView = UIScrollView()
    private let stackView = UIStackView()

    private let fundCard = UIView()
    private let navValueLabel = UILabel()
    private let fundMetaLabel = UILabel()

    private let inputCard = UIView()
    private let modeAmountBtn = UIButton(type: .system)
    private let modeSharesBtn = UIButton(type: .system)

    private let amountGroupView = UIStackView()
    private let sharesGroupView = UIStackView()

    private let amountField = UITextField()
    private let profitSignBtn = UIButton(type: .system)
    private let profitField = UITextField()

    private let sharesField = UITextField()
    private let costField = UITextField()

    private let previewBox = UIView()
    private let preview1Label = UILabel()
    private let preview1Value = UILabel()
    private let preview2Label = UILabel()
    private let preview2Value = UILabel()

    private let extraCard = UIView()
    private let pendingField = UITextField()
    private let aipSwitch = UISwitch()

    private let saveButton = UIButton(type: .system)

    init(quote: MarketQuote, brief: MarketService.FundSearchBrief? = nil) {
        self.quote = quote
        self.brief = brief
        existingHolding = MarketStore.shared.holding(for: quote.id)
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

        setupCustomNavigationBar(
            title: existingHolding == nil ? "填写持仓明细" : "编辑持仓明细",
            showsBackButton: true
        )

        setupLayout()
        prefillExistingValues()
        updateModeUI()
        recalculatePreview()

        if brief == nil {
            MarketService.shared.fetchFundSearchBriefs(codes: [quote.code], maxCount: 1) { [weak self] map in
                guard let self, let b = map[self.quote.code] else { return }
                self.brief = b
                self.refreshFundHeader()
                self.recalculatePreview()
            }
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func handleAppearanceChanged() {
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        [fundCard, inputCard, extraCard].forEach { $0.zx_refreshGlassSurfaceIfNeeded() }
        saveButton.backgroundColor = AppTheme.primaryColor
        aipSwitch.onTintColor = AppTheme.primaryColor
        updateModeUI()
    }

    private var effectiveNav: Double {
        if let n = brief?.nav, n > 0 { return n }
        if quote.price > 0 { return quote.price }
        if let c = existingHolding?.costPrice, c > 0 { return c }
        return 1.0
    }

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.spacing = 12
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            stackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            stackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -32),
        ])

        buildFundSummaryCard()
        buildInputCard()
        buildExtraCard()
        buildBottomActions()
    }

    private func configureCard(_ card: UIView) {
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        card.zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
    }

    private func buildFundSummaryCard() {
        configureCard(fundCard)

        let nameLbl = UILabel()
        nameLbl.text = quote.name
        nameLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 2

        fundMetaLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        fundMetaLabel.textColor = .secondaryLabel

        let left = UIStackView(arrangedSubviews: [nameLbl, fundMetaLabel])
        left.axis = .vertical
        left.spacing = 4

        navValueLabel.font = .monospacedDigitSystemFont(ofSize: 17, weight: .heavy)
        navValueLabel.textColor = AppTheme.primaryColor
        navValueLabel.textAlignment = .right

        let navSub = UILabel()
        navSub.text = "最新净值"
        navSub.font = .systemFont(ofSize: 11)
        navSub.textColor = .tertiaryLabel
        navSub.textAlignment = .right

        let right = UIStackView(arrangedSubviews: [navValueLabel, navSub])
        right.axis = .vertical
        right.spacing = 2
        right.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [left, right])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        fundCard.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: fundCard.topAnchor, constant: 15),
            row.bottomAnchor.constraint(equalTo: fundCard.bottomAnchor, constant: -15),
            row.leadingAnchor.constraint(equalTo: fundCard.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: fundCard.trailingAnchor, constant: -16),
        ])

        refreshFundHeader()
        stackView.addArrangedSubview(fundCard)
    }

    private func refreshFundHeader() {
        var parts = [quote.code]
        if let t = brief?.fundType, !t.isEmpty { parts.append(t) }
        if let c = brief?.fundCompany, !c.isEmpty { parts.append(c) }
        fundMetaLabel.text = parts.joined(separator: " · ")
        navValueLabel.text = String(format: "%.4f", effectiveNav)
        navValueLabel.textColor = AppTheme.primaryColor
    }

    private func buildInputCard() {
        configureCard(inputCard)

        let segWrap = UIView()
        segWrap.backgroundColor = FundSurfaceTheme.subtleFill
        segWrap.layer.cornerRadius = 11
        segWrap.layer.cornerCurve = .continuous

        modeAmountBtn.setTitle("按金额与收益（推荐）", for: .normal)
        modeAmountBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        modeAmountBtn.layer.cornerRadius = 8.5
        modeAmountBtn.layer.cornerCurve = .continuous
        modeAmountBtn.addAction(UIAction { [weak self] _ in
            self?.mode = .amountAndProfit
            self?.updateModeUI()
            self?.recalculatePreview()
        }, for: .touchUpInside)

        modeSharesBtn.setTitle("按份额与成本净值", for: .normal)
        modeSharesBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        modeSharesBtn.layer.cornerRadius = 8.5
        modeSharesBtn.layer.cornerCurve = .continuous
        modeSharesBtn.addAction(UIAction { [weak self] _ in
            self?.mode = .sharesAndCost
            self?.updateModeUI()
            self?.recalculatePreview()
        }, for: .touchUpInside)

        let segRow = UIStackView(arrangedSubviews: [modeAmountBtn, modeSharesBtn])
        segRow.axis = .horizontal
        segRow.distribution = .fillEqually
        segRow.spacing = 4
        segRow.translatesAutoresizingMaskIntoConstraints = false
        segWrap.addSubview(segRow)
        NSLayoutConstraint.activate([
            segRow.topAnchor.constraint(equalTo: segWrap.topAnchor, constant: 3),
            segRow.bottomAnchor.constraint(equalTo: segWrap.bottomAnchor, constant: -3),
            segRow.leadingAnchor.constraint(equalTo: segWrap.leadingAnchor, constant: 3),
            segRow.trailingAnchor.constraint(equalTo: segWrap.trailingAnchor, constant: -3),
            segWrap.heightAnchor.constraint(equalToConstant: 38),
        ])

        // 模式 1：按金额 + 持有收益
        amountField.placeholder = "例如 40735.54"
        amountField.keyboardType = .decimalPad
        amountField.addTarget(self, action: #selector(fieldChanged), for: .editingChanged)

        profitSignBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        profitSignBtn.layer.cornerRadius = 7
        profitSignBtn.applyContentInsets(UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9))
        profitSignBtn.addTarget(self, action: #selector(toggleProfitSign), for: .touchUpInside)

        profitField.placeholder = "例如 1377.06（可留空按 0 计）"
        profitField.keyboardType = .decimalPad
        profitField.addTarget(self, action: #selector(fieldChanged), for: .editingChanged)

        amountGroupView.axis = .vertical
        amountGroupView.spacing = 14
        amountGroupView.addArrangedSubview(makeFieldBlock(title: "持有金额（对照支付宝填写）", field: amountField, leadingAccessory: nil, unit: "元"))
        amountGroupView.addArrangedSubview(makeFieldBlock(title: "持有收益（点击左侧切换盈/亏）", field: profitField, leadingAccessory: profitSignBtn, unit: "元"))

        // 模式 2：按份额 + 成本净值
        sharesField.placeholder = "例如 10000"
        sharesField.keyboardType = .decimalPad
        sharesField.addTarget(self, action: #selector(fieldChanged), for: .editingChanged)

        costField.placeholder = String(format: "参考最新净值 %.4f", effectiveNav)
        costField.keyboardType = .decimalPad
        costField.addTarget(self, action: #selector(fieldChanged), for: .editingChanged)

        sharesGroupView.axis = .vertical
        sharesGroupView.spacing = 14
        sharesGroupView.addArrangedSubview(makeFieldBlock(title: "持有份额", field: sharesField, leadingAccessory: nil, unit: "份"))
        sharesGroupView.addArrangedSubview(makeFieldBlock(title: "持仓成本净值", field: costField, leadingAccessory: nil, unit: "元/份"))

        // 实时换算预览区
        previewBox.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.10)
        previewBox.layer.cornerRadius = 11
        previewBox.layer.cornerCurve = .continuous

        for item in [preview1Label, preview2Label] {
            item.font = .systemFont(ofSize: 11)
            item.textColor = .secondaryLabel
        }
        for item in [preview1Value, preview2Value] {
            item.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
            item.textColor = .label
        }

        let pCol1 = UIStackView(arrangedSubviews: [preview1Label, preview1Value])
        pCol1.axis = .vertical; pCol1.spacing = 3
        let pCol2 = UIStackView(arrangedSubviews: [preview2Label, preview2Value])
        pCol2.axis = .vertical; pCol2.spacing = 3

        let pRow = UIStackView(arrangedSubviews: [pCol1, pCol2])
        pRow.axis = .horizontal
        pRow.distribution = .fillEqually
        pRow.spacing = 8
        pRow.translatesAutoresizingMaskIntoConstraints = false
        previewBox.addSubview(pRow)
        NSLayoutConstraint.activate([
            pRow.topAnchor.constraint(equalTo: previewBox.topAnchor, constant: 11),
            pRow.bottomAnchor.constraint(equalTo: previewBox.bottomAnchor, constant: -11),
            pRow.leadingAnchor.constraint(equalTo: previewBox.leadingAnchor, constant: 12),
            pRow.trailingAnchor.constraint(equalTo: previewBox.trailingAnchor, constant: -12),
        ])

        let cardStack = UIStackView(arrangedSubviews: [segWrap, amountGroupView, sharesGroupView, previewBox])
        cardStack.axis = .vertical
        cardStack.spacing = 14
        cardStack.translatesAutoresizingMaskIntoConstraints = false
        inputCard.addSubview(cardStack)
        NSLayoutConstraint.activate([
            cardStack.topAnchor.constraint(equalTo: inputCard.topAnchor, constant: 15),
            cardStack.bottomAnchor.constraint(equalTo: inputCard.bottomAnchor, constant: -15),
            cardStack.leadingAnchor.constraint(equalTo: inputCard.leadingAnchor, constant: 16),
            cardStack.trailingAnchor.constraint(equalTo: inputCard.trailingAnchor, constant: -16),
        ])

        stackView.addArrangedSubview(inputCard)
    }

    private func makeFieldBlock(title: String, field: UITextField, leadingAccessory: UIView?, unit: String) -> UIView {
        let lbl = UILabel()
        lbl.text = title
        lbl.font = .systemFont(ofSize: 12.5, weight: .semibold)
        lbl.textColor = .secondaryLabel

        let box = UIView()
        box.backgroundColor = FundSurfaceTheme.subtleFill
        box.layer.cornerRadius = 11
        box.layer.cornerCurve = .continuous

        field.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        field.textColor = .label
        field.borderStyle = .none

        let unitLbl = UILabel()
        unitLbl.text = unit
        unitLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
        unitLbl.textColor = .tertiaryLabel
        unitLbl.setContentHuggingPriority(.required, for: .horizontal)

        var arranged: [UIView] = []
        if let leadingAccessory {
            leadingAccessory.setContentHuggingPriority(.required, for: .horizontal)
            arranged.append(leadingAccessory)
        }
        arranged.append(field)
        arranged.append(unitLbl)

        let row = UIStackView(arrangedSubviews: arranged)
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(row)
        NSLayoutConstraint.activate([
            box.heightAnchor.constraint(equalToConstant: 44),
            row.topAnchor.constraint(equalTo: box.topAnchor),
            row.bottomAnchor.constraint(equalTo: box.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
        ])

        let wrap = UIStackView(arrangedSubviews: [lbl, box])
        wrap.axis = .vertical
        wrap.spacing = 6
        return wrap
    }

    private func buildExtraCard() {
        configureCard(extraCard)

        pendingField.placeholder = "0.00（有在途申购时填写）"
        pendingField.keyboardType = .decimalPad
        let pendingBlock = makeFieldBlock(title: "买入待确认金额（选填）", field: pendingField, leadingAccessory: nil, unit: "元")

        let sep = UIView()
        sep.backgroundColor = FundSurfaceTheme.divider
        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        let tLbl = UILabel()
        tLbl.text = "标记为定投基金"
        tLbl.font = .systemFont(ofSize: 14, weight: .semibold)
        tLbl.textColor = .label

        let sLbl = UILabel()
        sLbl.text = "开启后在持仓列表展示「定投」标签"
        sLbl.font = .systemFont(ofSize: 11.5)
        sLbl.textColor = .tertiaryLabel

        let textCol = UIStackView(arrangedSubviews: [tLbl, sLbl])
        textCol.axis = .vertical
        textCol.spacing = 2

        aipSwitch.onTintColor = AppTheme.primaryColor

        let toggleRow = UIStackView(arrangedSubviews: [textCol, aipSwitch])
        toggleRow.axis = .horizontal
        toggleRow.alignment = .center
        toggleRow.spacing = 12

        let col = UIStackView(arrangedSubviews: [pendingBlock, sep, toggleRow])
        col.axis = .vertical
        col.spacing = 14
        col.translatesAutoresizingMaskIntoConstraints = false
        extraCard.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: extraCard.topAnchor, constant: 15),
            col.bottomAnchor.constraint(equalTo: extraCard.bottomAnchor, constant: -15),
            col.leadingAnchor.constraint(equalTo: extraCard.leadingAnchor, constant: 16),
            col.trailingAnchor.constraint(equalTo: extraCard.trailingAnchor, constant: -16),
        ])

        stackView.addArrangedSubview(extraCard)
    }

    private func buildBottomActions() {
        saveButton.setTitle("保存持仓", for: .normal)
        saveButton.setTitleColor(.white, for: .normal)
        saveButton.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .bold)
        saveButton.backgroundColor = AppTheme.primaryColor
        saveButton.layer.cornerRadius = 24
        saveButton.layer.cornerCurve = .continuous
        saveButton.heightAnchor.constraint(equalToConstant: 48).isActive = true
        saveButton.addTarget(self, action: #selector(saveTapped), for: .touchUpInside)
        stackView.setCustomSpacing(18, after: extraCard)
        stackView.addArrangedSubview(saveButton)

        if existingHolding != nil {
            let delBtn = UIButton(type: .system)
            delBtn.setTitle("清空该基金持仓", for: .normal)
            delBtn.setTitleColor(.systemRed, for: .normal)
            delBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
            delBtn.heightAnchor.constraint(equalToConstant: 40).isActive = true
            delBtn.addTarget(self, action: #selector(confirmDeleteTapped), for: .touchUpInside)
            stackView.addArrangedSubview(delBtn)
        }
    }

    private func prefillExistingValues() {
        guard let h = existingHolding else {
            isProfitNegative = false
            updateProfitSignUI()
            return
        }
        let nav = effectiveNav
        let amt = h.shares * nav
        let profit = amt - h.shares * h.costPrice

        if amt > 0 {
            amountField.text = String(format: "%.2f", amt)
        }
        isProfitNegative = profit < 0
        if abs(profit) > 0.004 {
            profitField.text = String(format: "%.2f", abs(profit))
        }
        if h.shares > 0 {
            sharesField.text = String(format: "%.2f", h.shares)
        }
        if h.costPrice > 0 {
            costField.text = String(format: "%.4f", h.costPrice)
        }
        if h.pendingBuyAmount > 0 {
            pendingField.text = String(format: "%.2f", h.pendingBuyAmount)
        }
        aipSwitch.isOn = h.isAIP
        updateProfitSignUI()
    }

    private func updateModeUI() {
        let isAmt = mode == .amountAndProfit
        amountGroupView.isHidden = !isAmt
        sharesGroupView.isHidden = isAmt

        modeAmountBtn.backgroundColor = isAmt ? FundSurfaceTheme.cardBackground : .clear
        modeAmountBtn.setTitleColor(isAmt ? AppTheme.primaryColor : .secondaryLabel, for: .normal)

        modeSharesBtn.backgroundColor = !isAmt ? FundSurfaceTheme.cardBackground : .clear
        modeSharesBtn.setTitleColor(!isAmt ? AppTheme.primaryColor : .secondaryLabel, for: .normal)

        previewBox.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.10)
        updateProfitSignUI()
    }

    private func updateProfitSignUI() {
        let col = isProfitNegative ? FundSurfaceTheme.changeColor(for: -1) : FundSurfaceTheme.changeColor(for: 1)
        profitSignBtn.setTitle(isProfitNegative ? "亏损 -" : "盈利 +", for: .normal)
        profitSignBtn.setTitleColor(col, for: .normal)
        profitSignBtn.backgroundColor = col.withAlphaComponent(0.14)
    }

    @objc private func toggleProfitSign() {
        isProfitNegative.toggle()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        updateProfitSignUI()
        recalculatePreview()
    }

    @objc private func fieldChanged() {
        recalculatePreview()
    }

    private func recalculatePreview() {
        let nav = effectiveNav
        if mode == .amountAndProfit {
            let amt = max(0, Double(amountField.text ?? "") ?? 0)
            let rawP = abs(Double(profitField.text ?? "") ?? 0)
            let profit = isProfitNegative ? -rawP : rawP
            let shares = nav > 0 ? (amt / nav) : 0
            let costTotal = max(0.01, amt - profit)
            let costNav = shares > 0 ? (costTotal / shares) : nav

            preview1Label.text = "自动推算持有份额"
            preview1Value.text = String(format: "%.2f 份", shares)
            preview2Label.text = "自动推算成本净值"
            preview2Value.text = String(format: "%.4f", costNav)
        } else {
            let sh = max(0, Double(sharesField.text ?? "") ?? 0)
            let cost = max(0.0001, Double(costField.text ?? "") ?? nav)
            let amt = sh * nav
            let profit = amt - sh * cost
            let rate = (sh * cost) > 0 ? (profit / (sh * cost)) * 100 : 0

            preview1Label.text = "自动推算持有金额"
            preview1Value.text = String(format: "%.2f 元", amt)
            preview2Label.text = "自动推算持有收益 / 率"
            let sign = profit >= 0 ? "+" : ""
            preview2Value.text = String(format: "%@%.2f (%@%.2f%%)", sign, profit, sign, rate)
        }
    }

    @objc private func saveTapped() {
        let nav = effectiveNav
        let pending = max(0, Double(pendingField.text ?? "") ?? 0)

        let finalShares: Double
        let finalCost: Double
        if mode == .amountAndProfit {
            let amt = max(0, Double(amountField.text ?? "") ?? 0)
            guard amt > 0 || pending > 0 else {
                showSimpleAlert("请输入持有金额或买入待确认金额")
                return
            }
            let rawP = abs(Double(profitField.text ?? "") ?? 0)
            let profit = isProfitNegative ? -rawP : rawP
            finalShares = nav > 0 ? (amt / nav) : 0
            let costTotal = max(0.01, amt - profit)
            finalCost = finalShares > 0 ? (costTotal / finalShares) : nav
        } else {
            let sh = max(0, Double(sharesField.text ?? "") ?? 0)
            guard sh > 0 || pending > 0 else {
                showSimpleAlert("请输入持有份额或买入待确认金额")
                return
            }
            finalShares = sh
            finalCost = max(0.0001, Double(costField.text ?? "") ?? nav)
        }

        let holding = MarketHolding(
            itemId: quote.id,
            shares: finalShares,
            costPrice: finalCost,
            pendingBuyAmount: pending,
            realizedProfit: existingHolding?.realizedProfit ?? 0,
            isAIP: aipSwitch.isOn,
            featureBadge: existingHolding?.featureBadge,
            updatedAt: Date()
        )
        MarketStore.shared.saveHolding(holding, autoAddQuote: quote)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        // 返回至基金持仓主页
        if let holdingsVC = navigationController?.viewControllers.first(where: { $0 is MarketFundHoldingsViewController }) {
            navigationController?.popToViewController(holdingsVC, animated: true)
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    @objc private func confirmDeleteTapped() {
        let alert = UIAlertController(
            title: "清空持仓",
            message: "确定要移除「\(quote.name)」的持仓记录吗？",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "清空", style: .destructive) { [weak self] _ in
            guard let self else { return }
            MarketStore.shared.removeHolding(for: self.quote.id)
            if let holdingsVC = self.navigationController?.viewControllers.first(where: { $0 is MarketFundHoldingsViewController }) {
                self.navigationController?.popToViewController(holdingsVC, animated: true)
            } else {
                self.navigationController?.popViewController(animated: true)
            }
        })
        present(alert, animated: true)
    }

    private func showSimpleAlert(_ msg: String) {
        let a = UIAlertController(title: nil, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "好的", style: .default))
        present(a, animated: true)
    }
}
