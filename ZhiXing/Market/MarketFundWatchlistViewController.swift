//
//  MarketFundWatchlistViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 1. 基金自选主页面（顶部指数快览/股市行情+债市晴雨下拉 + 基金动态/对比/提醒 + 分组栏 + 可横滑多列净值表）

final class MarketFundWatchlistViewController: UIViewController, UIScrollViewDelegate {
    fileprivate enum FundGroupTab: String, CaseIterable {
        case all = "全部"
        case hold = "持有"
        case equity = "偏股"
        case bond = "偏债"
        case index = "指数"
    }

    fileprivate enum SortColumn: Int, CaseIterable {
        case nav = 0
        case addRet
        case w1
        case m1
        case m3
        case m6
        case ytd
        case y1
        case y2
        case y3
        case y5
        case sinceEstab

        var title: String {
            switch self {
            case .nav: return "净值"
            case .addRet: return "添加后收益"
            case .w1: return "近1周"
            case .m1: return "近1月"
            case .m3: return "近3月"
            case .m6: return "近6月"
            case .ytd: return "今年以来"
            case .y1: return "近1年"
            case .y2: return "近2年"
            case .y3: return "近3年"
            case .y5: return "近5年"
            case .sinceEstab: return "成立以来"
            }
        }

        var width: CGFloat {
            switch self {
            case .nav: return 88
            case .addRet: return 96
            case .ytd, .sinceEstab: return 80
            default: return 74
            }
        }
    }

    fileprivate struct FundWatchPerfData {
        var nav: Double?
        var dayPct: Double?
        var navDateShort: String? // "12-23"
        var periods: [SortColumn: Double] = [:]
    }

    private var activeGroup: FundGroupTab = .all
    private var activeMktTab = 0 // 0=A股, 1=行业板块, 2=全球, 3=风格

    init(initialHoldOnly: Bool = false) {
        super.init(nibName: nil, bundle: nil)
        if initialHoldOnly { activeGroup = .hold }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
    private var sortCol: SortColumn?
    private var sortDir = 0 // -1 降序, 1 升序
    private var perfCache: [String: FundWatchPerfData] = [:]
    private var fetchingPerfCodes: Set<String> = []
    private var syncedHScrolls: [UIScrollView] = []
    private var syncedEdgeShadows: [UIView] = []
    private var savedHScrollX: CGFloat = 0
    private var isSyncingH = false

    // 实时数据缓存
    private var liveAIndices: [MarketQuote] = []
    private var liveGlobalIndices: [MarketQuote] = []
    private var liveSectors: [MarketSector] = MarketService.shared.sectors(for: .stock)
    private var isFetching = false

    // 顶部指数 + 3工具卡片
    private let topCard = UIView()
    private let idxPriceLbl = UILabel()
    private let idxPctLbl = UILabel()
    private let idxArrowIV = UIImageView(image: UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)))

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
        idxArrowIV.tintColor = .secondaryLabel
        idxArrowIV.transform = CGAffineTransform(rotationAngle: .pi)

        let idxLeft = UIStackView(arrangedSubviews: [idxName, idxPriceLbl, idxPctLbl, idxArrowIV])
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
        var sCfg = UIButton.Configuration.plain()
        sCfg.attributedTitle = AttributedString("股票自选", attributes: AttributeContainer([
            .font: UIFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: UIColor.secondaryLabel,
        ]))
        sCfg.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        sCfg.imagePlacement = .trailing
        sCfg.imagePadding = 3
        sCfg.baseForegroundColor = .secondaryLabel
        sCfg.contentInsets = .zero
        stockLinkBtn.configuration = sCfg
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

            listScrollView.topAnchor.constraint(equalTo: groupScrollView.bottomAnchor),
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
        var hlCfg = UIButton.Configuration.plain()
        hlCfg.attributedTitle = AttributedString("股市行情", attributes: AttributeContainer([
            .font: UIFont.systemFont(ofSize: 15, weight: .bold),
            .foregroundColor: UIColor.label,
        ]))
        hlCfg.image = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        hlCfg.imagePlacement = .trailing
        hlCfg.imagePadding = 6
        hlCfg.baseForegroundColor = .secondaryLabel
        hlCfg.contentInsets = .zero
        headLeft.configuration = hlCfg
        headLeft.addTarget(self, action: #selector(closeMktDropdown), for: .touchUpInside)

        let headRight = UIButton(type: .system)
        var hrCfg = UIButton.Configuration.plain()
        hrCfg.attributedTitle = AttributedString("股票自选", attributes: AttributeContainer([
            .font: UIFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: UIColor.secondaryLabel,
        ]))
        hrCfg.image = UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        hrCfg.imagePlacement = .trailing
        hrCfg.imagePadding = 3
        hrCfg.baseForegroundColor = .secondaryLabel
        hrCfg.contentInsets = .zero
        headRight.configuration = hrCfg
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

        // 并发拉取每只自选基金的真实净值、日期与多周期涨幅（近1周~成立以来）
        fetchWatchFundsPerf(watchedFunds)
    }

    private func fetchWatchFundsPerf(_ funds: [MarketQuote]) {
        let session = URLSession.shared
        for f in funds {
            let code = f.code.filter(\.isNumber)
            guard code.count == 6, !fetchingPerfCodes.contains(code) else { continue }
            fetchingPerfCodes.insert(code)

            let group = DispatchGroup()
            var dataItem = perfCache[f.id] ?? FundWatchPerfData()

            // 1. 最新单位净值与日涨跌幅、净值日期
            if let navURL = URL(string: "https://fundmobapi.eastmoney.com/FundMNewApi/FundMNHisNetList?FCODE=\(code)&pageIndex=1&pageSize=1&deviceid=Wap&plat=Wap&product=EFund&version=2.0.0") {
                group.enter()
                var req = URLRequest(url: navURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
                req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
                req.setValue("https://fundf10.eastmoney.com/", forHTTPHeaderField: "Referer")
                session.dataTask(with: req) { data, _, _ in
                    defer { group.leave() }
                    guard let data,
                          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let arr = root["Datas"] as? [[String: Any]],
                          let first = arr.first
                    else { return }
                    if let dwjz = Double("\(first["DWJZ"] ?? "")"), dwjz > 0 {
                        dataItem.nav = dwjz
                    }
                    if let jzzzl = Double("\(first["JZZZL"] ?? "")") {
                        dataItem.dayPct = jzzzl
                    }
                    if let fsrq = first["FSRQ"] as? String, fsrq.count >= 10 {
                        dataItem.navDateShort = String(fsrq.suffix(5))
                    }
                }.resume()
            }

            // 2. 多周期收益率（近1周/近1月/近3月/近6月/今年以来/近1年/近2年/近3年/近5年/成立以来）
            if let incURL = URL(string: "https://fundmobapi.eastmoney.com/FundMNewApi/FundMNPeriodIncrease?FCODE=\(code)&deviceid=Wap&plat=Wap&product=EFund&version=2.0.0") {
                group.enter()
                var req = URLRequest(url: incURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 6)
                req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
                req.setValue("https://fundf10.eastmoney.com/", forHTTPHeaderField: "Referer")
                session.dataTask(with: req) { data, _, _ in
                    defer { group.leave() }
                    guard let data,
                          let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let arr = root["Datas"] as? [[String: Any]]
                    else { return }
                    let keyMap: [String: SortColumn] = [
                        "Z": .w1, "Y": .m1, "3Y": .m3, "6Y": .m6,
                        "JN": .ytd, "1N": .y1, "2N": .y2, "3N": .y3,
                        "5N": .y5, "LN": .sinceEstab,
                    ]
                    for row in arr {
                        guard let title = row["title"] as? String,
                              let col = keyMap[title],
                              let syl = Double("\(row["syl"] ?? "")")
                        else { continue }
                        dataItem.periods[col] = syl
                    }
                }.resume()
            }

            group.notify(queue: .main) { [weak self] in
                guard let self else { return }
                self.fetchingPerfCodes.remove(code)
                self.perfCache[f.id] = dataItem
                self.renderFundTable()
            }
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
            let b = UIButton(type: .system)
            b.setTitle(g.rawValue, for: .normal)
            if g == .hold {
                let baseDesc = UIFont.systemFont(ofSize: 15, weight: .bold).fontDescriptor
                let italicDesc = baseDesc.withSymbolicTraits([.traitBold, .traitItalic]) ?? baseDesc
                b.titleLabel?.font = UIFont(descriptor: italicDesc, size: 15)
            } else {
                b.titleLabel?.font = .systemFont(ofSize: 14.5, weight: on ? .semibold : .regular)
            }
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                self?.activeGroup = g
                self?.renderGroupTabs()
                self?.renderFundTable()
            }, for: .touchUpInside)
            groupStack.addArrangedSubview(b)
        }
    }

    private func filteredFunds() -> [MarketQuote] {
        let all = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        let holdings = MarketStore.shared.holdings
        var list = all.filter { q in
            switch activeGroup {
            case .all: return true
            case .hold: return (holdings[q.id]?.shares ?? 0) > 0
            case .equity: return q.name.contains("混合") || q.name.contains("股票") || q.name.contains("医疗") || q.name.contains("蓝筹")
            case .bond: return q.name.contains("债")
            case .index: return q.name.contains("指数") || q.name.contains("ETF") || q.name.contains("标普") || q.name.contains("纳斯达克")
            }
        }
        if let sortCol, sortDir != 0 {
            let meta = MarketStore.shared.fundWatchMeta
            list.sort { a, b in
                let lhs = sortValue(for: a, col: sortCol, meta: meta[a.id])
                let rhs = sortValue(for: b, col: sortCol, meta: meta[b.id])
                switch (lhs, rhs) {
                case let (l?, r?): return sortDir == -1 ? l > r : l < r
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil): return false
                }
            }
        }
        return list
    }

    private func sortValue(for q: MarketQuote, col: SortColumn, meta: FundWatchMeta?) -> Double? {
        let perf = perfCache[q.id]
        switch col {
        case .nav:
            return perf?.dayPct ?? q.changePercent
        case .addRet:
            return addedReturnPct(for: q, meta: meta)
        default:
            return perf?.periods[col]
        }
    }

    private func addedReturnPct(for q: MarketQuote, meta: FundWatchMeta?) -> Double {
        let liveNav = perfCache[q.id]?.nav ?? q.price
        guard let m = meta, m.addedNav > 0, liveNav > 0 else {
            return perfCache[q.id]?.dayPct ?? q.changePercent
        }
        return (liveNav - m.addedNav) / m.addedNav * 100
    }

    private func addedDaysText(meta: FundWatchMeta?) -> String {
        guard let m = meta else { return "1天" }
        let days = max(1, Calendar.current.dateComponents([.day], from: m.addedAt, to: Date()).day ?? 1)
        return "\(days)天"
    }

    private func renderFundTable() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        syncedHScrolls.removeAll()
        syncedEdgeShadows.removeAll()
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
            btn.applyContentInsets(UIEdgeInsets(top: 10, left: 24, bottom: 10, right: 24))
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

        let leftColW: CGFloat = 156
        let latestDateStr = items.compactMap { perfCache[$0.id]?.navDateShort }.first ?? {
            let df = DateFormatter(); df.dateFormat = "MM-dd"; return df.string(from: Date())
        }()

        // 表头：左固定「基金名称 + 旋转按钮」 + 右横滑 12 列（每列带双实心三角可排序）
        let headWrap = UIView()
        headWrap.translatesAutoresizingMaskIntoConstraints = false
        headWrap.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let hLeft = UIView()
        hLeft.translatesAutoresizingMaskIntoConstraints = false
        let hName = UILabel()
        hName.text = "基金名称"
        hName.font = .systemFont(ofSize: 12.5)
        hName.textColor = .secondaryLabel
        hName.translatesAutoresizingMaskIntoConstraints = false

        let rotateBtn = UIButton(type: .system)
        let rotImg = UIImage(systemName: "rectangle.portrait.rotate", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium))
            ?? UIImage(systemName: "rotate.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium))
        rotateBtn.setImage(rotImg, for: .normal)
        rotateBtn.tintColor = MarketTheme.primaryColor
        rotateBtn.translatesAutoresizingMaskIntoConstraints = false
        rotateBtn.addTarget(self, action: #selector(openLandscapeWatchlist), for: .touchUpInside)

        hLeft.addSubview(hName)
        hLeft.addSubview(rotateBtn)
        NSLayoutConstraint.activate([
            hName.leadingAnchor.constraint(equalTo: hLeft.leadingAnchor, constant: 16),
            hName.centerYAnchor.constraint(equalTo: hLeft.centerYAnchor),
            rotateBtn.leadingAnchor.constraint(equalTo: hName.trailingAnchor, constant: 8),
            rotateBtn.centerYAnchor.constraint(equalTo: hLeft.centerYAnchor),
            rotateBtn.widthAnchor.constraint(equalToConstant: 26),
            rotateBtn.heightAnchor.constraint(equalToConstant: 26),
        ])

        let hRightScroll = UIScrollView()
        hRightScroll.showsHorizontalScrollIndicator = false
        hRightScroll.alwaysBounceHorizontal = true
        hRightScroll.delegate = self
        hRightScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHScrolls.append(hRightScroll)

        let hColsStack = UIStackView()
        hColsStack.axis = .horizontal
        hColsStack.alignment = .center
        hColsStack.spacing = 4
        hColsStack.translatesAutoresizingMaskIntoConstraints = false
        hRightScroll.addSubview(hColsStack)

        for col in SortColumn.allCases {
            let subText: String? = col == .nav ? latestDateStr : (col == .addRet ? "添加时长" : nil)
            let dir = sortCol == col ? sortDir : 0
            let colBtn = makeSortHeaderButton(title: col.title, subtitle: subText, width: col.width, sortDir: dir) { [weak self] in
                self?.toggleSort(col)
            }
            hColsStack.addArrangedSubview(colBtn)
        }

        let headShadow = makeWatchlistLeftShadow()
        headShadow.alpha = savedHScrollX > 2 ? 1.0 : 0.0
        syncedEdgeShadows.append(headShadow)

        headWrap.addSubview(hLeft)
        headWrap.addSubview(hRightScroll)
        headWrap.addSubview(headShadow)
        NSLayoutConstraint.activate([
            hLeft.topAnchor.constraint(equalTo: headWrap.topAnchor),
            hLeft.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor),
            hLeft.leadingAnchor.constraint(equalTo: headWrap.leadingAnchor),
            hLeft.widthAnchor.constraint(equalToConstant: leftColW),

            headShadow.leadingAnchor.constraint(equalTo: hLeft.trailingAnchor),
            headShadow.topAnchor.constraint(equalTo: headWrap.topAnchor),
            headShadow.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor),
            headShadow.widthAnchor.constraint(equalToConstant: 10),

            hRightScroll.topAnchor.constraint(equalTo: headWrap.topAnchor),
            hRightScroll.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor),
            hRightScroll.leadingAnchor.constraint(equalTo: hLeft.trailingAnchor),
            hRightScroll.trailingAnchor.constraint(equalTo: headWrap.trailingAnchor),

            hColsStack.topAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.topAnchor),
            hColsStack.bottomAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.bottomAnchor),
            hColsStack.leadingAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.leadingAnchor),
            hColsStack.trailingAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.trailingAnchor, constant: -14),
            hColsStack.heightAnchor.constraint(equalTo: hRightScroll.frameLayoutGuide.heightAnchor),
        ])
        hRightScroll.contentOffset.x = savedHScrollX
        listStack.addArrangedSubview(headWrap)

        // 数据行：左固定名称列 + 右横滑 12 列（纵向与表头完全联动）
        let metaMap = MarketStore.shared.fundWatchMeta
        let holdings = MarketStore.shared.holdings
        let rowH: CGFloat = 76
        let totalRowsH = CGFloat(items.count) * rowH

        let bodyWrap = UIView()
        bodyWrap.translatesAutoresizingMaskIntoConstraints = false
        bodyWrap.heightAnchor.constraint(equalToConstant: totalRowsH).isActive = true

        let leftRowsStack = UIStackView()
        leftRowsStack.axis = .vertical
        leftRowsStack.translatesAutoresizingMaskIntoConstraints = false

        let rightBodyScroll = UIScrollView()
        rightBodyScroll.showsHorizontalScrollIndicator = false
        rightBodyScroll.alwaysBounceHorizontal = true
        rightBodyScroll.delegate = self
        rightBodyScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHScrolls.append(rightBodyScroll)

        let rightRowsStack = UIStackView()
        rightRowsStack.axis = .vertical
        rightRowsStack.translatesAutoresizingMaskIntoConstraints = false
        rightBodyScroll.addSubview(rightRowsStack)

        for fund in items {
            let perf = perfCache[fund.id]
            let isHeld = (holdings[fund.id]?.shares ?? 0) > 0

            // 左列单元格（基金名称 + 代码 + 持有标签）
            let lCell = UIControl()
            lCell.translatesAutoresizingMaskIntoConstraints = false
            lCell.heightAnchor.constraint(equalToConstant: rowH).isActive = true

            let nLbl = UILabel()
            nLbl.text = fund.name
            nLbl.font = .systemFont(ofSize: 14, weight: .medium)
            nLbl.textColor = .label
            nLbl.numberOfLines = 2
            nLbl.lineBreakMode = .byTruncatingTail

            let codeRow = UIStackView()
            codeRow.axis = .horizontal; codeRow.alignment = .center; codeRow.spacing = 4
            let cLbl = UILabel()
            cLbl.text = fund.code
            cLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            cLbl.textColor = .secondaryLabel
            codeRow.addArrangedSubview(cLbl)
            if isHeld {
                let holdTag = UILabel()
                holdTag.text = " 持有 "
                holdTag.font = .systemFont(ofSize: 10, weight: .medium)
                holdTag.textColor = MarketTheme.primaryColor
                holdTag.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.10)
                holdTag.layer.cornerRadius = 3
                holdTag.clipsToBounds = true
                codeRow.addArrangedSubview(holdTag)
            }
            codeRow.addArrangedSubview(UIView())

            let lStack = UIStackView(arrangedSubviews: [nLbl, codeRow])
            lStack.axis = .vertical; lStack.spacing = 4
            lStack.isUserInteractionEnabled = false
            lStack.translatesAutoresizingMaskIntoConstraints = false
            lCell.addSubview(lStack)

            let lSep = UIView()
            lSep.backgroundColor = .separator.withAlphaComponent(0.22)
            lSep.isUserInteractionEnabled = false
            lSep.translatesAutoresizingMaskIntoConstraints = false
            lCell.addSubview(lSep)

            NSLayoutConstraint.activate([
                lStack.leadingAnchor.constraint(equalTo: lCell.leadingAnchor, constant: 16),
                lStack.trailingAnchor.constraint(equalTo: lCell.trailingAnchor, constant: -8),
                lStack.centerYAnchor.constraint(equalTo: lCell.centerYAnchor),
                lSep.leadingAnchor.constraint(equalTo: lCell.leadingAnchor, constant: 16),
                lSep.trailingAnchor.constraint(equalTo: lCell.trailingAnchor),
                lSep.bottomAnchor.constraint(equalTo: lCell.bottomAnchor),
                lSep.heightAnchor.constraint(equalToConstant: 0.5),
            ])
            lCell.addAction(UIAction { [weak self] _ in
                MarketStore.shared.recordFundBrowse(fund)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: fund), animated: true)
            }, for: .touchUpInside)
            leftRowsStack.addArrangedSubview(lCell)

            // 右侧 12 列数据单元格
            let rRowCtrl = UIControl()
            rRowCtrl.translatesAutoresizingMaskIntoConstraints = false
            rRowCtrl.heightAnchor.constraint(equalToConstant: rowH).isActive = true

            let rCols = UIStackView()
            rCols.axis = .horizontal; rCols.alignment = .center; rCols.spacing = 4
            rCols.isUserInteractionEnabled = false
            rCols.translatesAutoresizingMaskIntoConstraints = false

            // 1. 净值（净值 + 日涨跌幅 + 日期）
            let liveNav = perf?.nav ?? fund.price
            let liveDay = perf?.dayPct ?? fund.changePercent
            let navStack = UIStackView()
            navStack.axis = .vertical; navStack.spacing = 2
            navStack.translatesAutoresizingMaskIntoConstraints = false
            navStack.widthAnchor.constraint(equalToConstant: SortColumn.nav.width).isActive = true

            let navLbl = UILabel()
            navLbl.text = liveNav > 0 ? String(format: "%.4f", liveNav) : "--"
            navLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
            navLbl.textColor = liveNav > 0 ? .label : .tertiaryLabel
            navLbl.textAlignment = .right

            let dayLbl = UILabel()
            dayLbl.text = liveNav > 0 ? MarketTheme.formatPercent(liveDay) : "--"
            dayLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            dayLbl.textColor = liveNav > 0 ? MarketTheme.changeColor(for: liveDay) : .tertiaryLabel
            dayLbl.textAlignment = .right

            let dateLbl = UILabel()
            dateLbl.text = perf?.navDateShort ?? latestDateStr
            dateLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            dateLbl.textColor = .tertiaryLabel
            dateLbl.textAlignment = .right
            [navLbl, dayLbl, dateLbl].forEach { navStack.addArrangedSubview($0) }
            rCols.addArrangedSubview(navStack)

            // 2. 添加后收益 + 添加时长
            let retPct = addedReturnPct(for: fund, meta: metaMap[fund.id])
            let addStack = UIStackView()
            addStack.axis = .vertical; addStack.spacing = 3
            addStack.translatesAutoresizingMaskIntoConstraints = false
            addStack.widthAnchor.constraint(equalToConstant: SortColumn.addRet.width).isActive = true

            let retLbl = UILabel()
            retLbl.text = liveNav > 0 ? MarketTheme.formatPercent(retPct) : "--"
            retLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
            retLbl.textColor = liveNav > 0 ? MarketTheme.changeColor(for: retPct) : .tertiaryLabel
            retLbl.textAlignment = .right

            let daysLbl = UILabel()
            daysLbl.text = addedDaysText(meta: metaMap[fund.id])
            daysLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            daysLbl.textColor = .secondaryLabel
            daysLbl.textAlignment = .right
            [retLbl, daysLbl].forEach { addStack.addArrangedSubview($0) }
            rCols.addArrangedSubview(addStack)

            // 3~12. 近1周 ~ 成立以来
            for col in SortColumn.allCases.dropFirst(2) {
                let vLbl = UILabel()
                vLbl.translatesAutoresizingMaskIntoConstraints = false
                vLbl.widthAnchor.constraint(equalToConstant: col.width).isActive = true
                vLbl.textAlignment = .right
                if let val = perf?.periods[col] {
                    vLbl.text = MarketTheme.formatPercent(val)
                    vLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
                    vLbl.textColor = MarketTheme.changeColor(for: val)
                } else {
                    vLbl.text = "--"
                    vLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
                    vLbl.textColor = .tertiaryLabel
                }
                rCols.addArrangedSubview(vLbl)
            }

            let rSep = UIView()
            rSep.backgroundColor = .separator.withAlphaComponent(0.22)
            rSep.isUserInteractionEnabled = false
            rSep.translatesAutoresizingMaskIntoConstraints = false
            rRowCtrl.addSubview(rCols)
            rRowCtrl.addSubview(rSep)
            NSLayoutConstraint.activate([
                rCols.leadingAnchor.constraint(equalTo: rRowCtrl.leadingAnchor),
                rCols.trailingAnchor.constraint(equalTo: rRowCtrl.trailingAnchor, constant: -14),
                rCols.centerYAnchor.constraint(equalTo: rRowCtrl.centerYAnchor),
                rSep.leadingAnchor.constraint(equalTo: rRowCtrl.leadingAnchor),
                rSep.trailingAnchor.constraint(equalTo: rRowCtrl.trailingAnchor, constant: -14),
                rSep.bottomAnchor.constraint(equalTo: rRowCtrl.bottomAnchor),
                rSep.heightAnchor.constraint(equalToConstant: 0.5),
            ])
            rRowCtrl.addAction(UIAction { [weak self] _ in
                MarketStore.shared.recordFundBrowse(fund)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: fund), animated: true)
            }, for: .touchUpInside)
            rightRowsStack.addArrangedSubview(rRowCtrl)
        }

        let bodyShadow = makeWatchlistLeftShadow()
        bodyShadow.alpha = savedHScrollX > 2 ? 1.0 : 0.0
        syncedEdgeShadows.append(bodyShadow)

        bodyWrap.addSubview(leftRowsStack)
        bodyWrap.addSubview(rightBodyScroll)
        bodyWrap.addSubview(bodyShadow)
        NSLayoutConstraint.activate([
            leftRowsStack.topAnchor.constraint(equalTo: bodyWrap.topAnchor),
            leftRowsStack.bottomAnchor.constraint(equalTo: bodyWrap.bottomAnchor),
            leftRowsStack.leadingAnchor.constraint(equalTo: bodyWrap.leadingAnchor),
            leftRowsStack.widthAnchor.constraint(equalToConstant: leftColW),

            bodyShadow.leadingAnchor.constraint(equalTo: leftRowsStack.trailingAnchor),
            bodyShadow.topAnchor.constraint(equalTo: bodyWrap.topAnchor),
            bodyShadow.bottomAnchor.constraint(equalTo: bodyWrap.bottomAnchor),
            bodyShadow.widthAnchor.constraint(equalToConstant: 10),

            rightBodyScroll.topAnchor.constraint(equalTo: bodyWrap.topAnchor),
            rightBodyScroll.bottomAnchor.constraint(equalTo: bodyWrap.bottomAnchor),
            rightBodyScroll.leadingAnchor.constraint(equalTo: leftRowsStack.trailingAnchor),
            rightBodyScroll.trailingAnchor.constraint(equalTo: bodyWrap.trailingAnchor),

            rightRowsStack.topAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.topAnchor),
            rightRowsStack.bottomAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.bottomAnchor),
            rightRowsStack.leadingAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.leadingAnchor),
            rightRowsStack.trailingAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.trailingAnchor),
            rightRowsStack.heightAnchor.constraint(equalTo: rightBodyScroll.frameLayoutGuide.heightAnchor),
        ])
        rightBodyScroll.contentOffset.x = savedHScrollX
        listStack.addArrangedSubview(bodyWrap)
    }

    private func makeSortHeaderButton(title: String, subtitle: String?, width: CGFloat, sortDir: Int, onTap: @escaping () -> Void) -> UIControl {
        let ctrl = UIControl()
        ctrl.translatesAutoresizingMaskIntoConstraints = false
        ctrl.widthAnchor.constraint(equalToConstant: width).isActive = true

        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 12, weight: sortDir != 0 ? .semibold : .regular)
        tLbl.textColor = sortDir != 0 ? MarketTheme.primaryColor : .secondaryLabel
        tLbl.textAlignment = .right

        let txtStack = UIStackView(arrangedSubviews: [tLbl])
        txtStack.axis = .vertical; txtStack.spacing = 1; txtStack.alignment = .trailing
        if let subtitle {
            let sLbl = UILabel()
            sLbl.text = subtitle
            sLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            sLbl.textColor = .tertiaryLabel
            sLbl.textAlignment = .right
            txtStack.addArrangedSubview(sLbl)
        }

        let tri = FundWatchSortTrianglesView(sortDir: sortDir)
        tri.translatesAutoresizingMaskIntoConstraints = false
        tri.widthAnchor.constraint(equalToConstant: 8).isActive = true
        tri.heightAnchor.constraint(equalToConstant: 12).isActive = true

        let row = UIStackView(arrangedSubviews: [UIView(), txtStack, tri])
        row.axis = .horizontal; row.alignment = .center; row.spacing = 4
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 4),
            row.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -4),
            row.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor),
        ])
        ctrl.addAction(UIAction { _ in onTap() }, for: .touchUpInside)
        return ctrl
    }

    private func makeWatchlistLeftShadow() -> UIView {
        let v = WatchlistLeftEdgeShadowView()
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !isSyncingH, syncedHScrolls.contains(where: { $0 === scrollView }) else { return }
        isSyncingH = true
        let x = scrollView.contentOffset.x
        savedHScrollX = x
        for s in syncedHScrolls where s !== scrollView {
            s.contentOffset.x = x
        }
        let a: CGFloat = x > 2 ? 1.0 : 0.0
        for sh in syncedEdgeShadows where sh.alpha != a {
            sh.alpha = a
        }
        isSyncingH = false
    }

    private func toggleSort(_ col: SortColumn) {
        if sortCol != col { sortCol = col; sortDir = -1 }
        else if sortDir == -1 { sortDir = 1 }
        else { sortCol = nil; sortDir = 0 }
        renderFundTable()
    }

    @objc private func openLandscapeWatchlist() {
        let vc = MarketFundWatchlistLandscapeViewController(
            funds: filteredFunds(),
            perfCache: perfCache,
            sortCol: sortCol,
            sortDir: sortDir
        ) { [weak self] selectedFund in
            guard let self else { return }
            MarketStore.shared.recordFundBrowse(selectedFund)
            self.navigationController?.pushViewController(MarketFundDetailViewController(quote: selectedFund), animated: true)
        }
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func toggleMktDropdown() {
        let willOpen = mktDropdown.isHidden
        dimOverlay.isHidden = !willOpen
        mktDropdown.isHidden = !willOpen
        idxArrowIV.transform = willOpen ? .identity : CGAffineTransform(rotationAngle: .pi)
    }

    @objc private func closeMktDropdown() {
        dimOverlay.isHidden = true
        mktDropdown.isHidden = true
        idxArrowIV.transform = CGAffineTransform(rotationAngle: .pi)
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
        navigationController?.pushViewController(FundCompareSelectViewController(preselectedFunds: []), animated: true)
    }

    @objc private func openReminderHub() {
        closeMktDropdown()
        navigationController?.pushViewController(MarketFundReminderHubViewController(), animated: true)
    }
}

// MARK: - 1.5 基金自选双实心三角排序图标、固定列阴影与横屏全屏自选表

private final class FundWatchSortTrianglesView: UIView {
    private let sortDir: Int // 0=未排序, 1=升序, -1=降序

    init(sortDir: Int) {
        self.sortDir = sortDir
        super.init(frame: .zero)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let inactiveColor = UIColor.tertiaryLabel.withAlphaComponent(0.55)
        let activeColor = MarketTheme.primaryColor
        let cx = rect.midX
        let halfW: CGFloat = 3.2
        let triH: CGFloat = 4.0
        let gap: CGFloat = 2.0
        let midY = rect.midY

        let upPath = UIBezierPath()
        upPath.move(to: CGPoint(x: cx, y: midY - gap * 0.5 - triH))
        upPath.addLine(to: CGPoint(x: cx - halfW, y: midY - gap * 0.5))
        upPath.addLine(to: CGPoint(x: cx + halfW, y: midY - gap * 0.5))
        upPath.close()
        (sortDir == 1 ? activeColor : inactiveColor).setFill()
        upPath.fill()

        let downPath = UIBezierPath()
        downPath.move(to: CGPoint(x: cx, y: midY + gap * 0.5 + triH))
        downPath.addLine(to: CGPoint(x: cx - halfW, y: midY + gap * 0.5))
        downPath.addLine(to: CGPoint(x: cx + halfW, y: midY + gap * 0.5))
        downPath.close()
        (sortDir == -1 ? activeColor : inactiveColor).setFill()
        downPath.fill()
    }
}

private final class WatchlistLeftEdgeShadowView: UIView {
    private let grad = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        grad.colors = [
            MarketTheme.primaryColor.withAlphaComponent(0.11).cgColor,
            MarketTheme.primaryColor.withAlphaComponent(0.03).cgColor,
            UIColor.clear.cgColor,
        ]
        grad.locations = [0, 0.45, 1.0]
        layer.addSublayer(grad)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }
}

/// 基金自选横屏多列展示页（支持 12 列全指标左右联动滚动与点击表头排序）
private final class MarketFundWatchlistLandscapeViewController: UIViewController, UIScrollViewDelegate {
    private var funds: [MarketQuote]
    private let perfCache: [String: MarketFundWatchlistViewController.FundWatchPerfData]
    private var sortCol: MarketFundWatchlistViewController.SortColumn?
    private var sortDir: Int
    private let onSelectFund: (MarketQuote) -> Void

    private let vScroll = UIScrollView()
    private let headWrap = UIView()
    private let bodyContainer = UIView()
    private var syncedHScrolls: [UIScrollView] = []
    private var syncedShadows: [UIView] = []
    private var savedHScrollX: CGFloat = 0
    private var isSyncing = false

    init(
        funds: [MarketQuote],
        perfCache: [String: MarketFundWatchlistViewController.FundWatchPerfData],
        sortCol: MarketFundWatchlistViewController.SortColumn?,
        sortDir: Int,
        onSelectFund: @escaping (MarketQuote) -> Void
    ) {
        self.funds = funds
        self.perfCache = perfCache
        self.sortCol = sortCol
        self.sortDir = sortDir
        self.onSelectFund = onSelectFund
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation { .landscapeRight }
    override var shouldAutorotate: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.cardBackground
        setupUI()
        renderTable()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        requestOrientation(.landscapeRight)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        requestOrientation(.portrait)
    }

    private func requestOrientation(_ mask: UIInterfaceOrientationMask) {
        if #available(iOS 16.0, *) {
            if let ws = view.window?.windowScene ?? (UIApplication.shared.connectedScenes.first as? UIWindowScene) {
                ws.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
            }
            setNeedsUpdateOfSupportedInterfaceOrientations()
        }
    }

    private func setupUI() {
        headWrap.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headWrap)

        vScroll.alwaysBounceVertical = true
        vScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(vScroll)

        bodyContainer.translatesAutoresizingMaskIntoConstraints = false
        vScroll.addSubview(bodyContainer)

        NSLayoutConstraint.activate([
            headWrap.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            headWrap.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            headWrap.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            headWrap.heightAnchor.constraint(equalToConstant: 44),

            vScroll.topAnchor.constraint(equalTo: headWrap.bottomAnchor),
            vScroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            vScroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            vScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            bodyContainer.topAnchor.constraint(equalTo: vScroll.contentLayoutGuide.topAnchor),
            bodyContainer.leadingAnchor.constraint(equalTo: vScroll.frameLayoutGuide.leadingAnchor),
            bodyContainer.trailingAnchor.constraint(equalTo: vScroll.frameLayoutGuide.trailingAnchor),
            bodyContainer.bottomAnchor.constraint(equalTo: vScroll.contentLayoutGuide.bottomAnchor, constant: -16),
        ])
    }

    private func sortedFunds() -> [MarketQuote] {
        var list = funds
        guard let sortCol, sortDir != 0 else { return list }
        let meta = MarketStore.shared.fundWatchMeta
        list.sort { a, b in
            let lhs: Double? = {
                switch sortCol {
                case .nav: return perfCache[a.id]?.dayPct ?? a.changePercent
                case .addRet:
                    let nav = perfCache[a.id]?.nav ?? a.price
                    if let m = meta[a.id], m.addedNav > 0, nav > 0 { return (nav - m.addedNav) / m.addedNav * 100 }
                    return perfCache[a.id]?.dayPct ?? a.changePercent
                default: return perfCache[a.id]?.periods[sortCol]
                }
            }()
            let rhs: Double? = {
                switch sortCol {
                case .nav: return perfCache[b.id]?.dayPct ?? b.changePercent
                case .addRet:
                    let nav = perfCache[b.id]?.nav ?? b.price
                    if let m = meta[b.id], m.addedNav > 0, nav > 0 { return (nav - m.addedNav) / m.addedNav * 100 }
                    return perfCache[b.id]?.dayPct ?? b.changePercent
                default: return perfCache[b.id]?.periods[sortCol]
                }
            }()
            switch (lhs, rhs) {
            case let (l?, r?): return sortDir == -1 ? l > r : l < r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return false
            }
        }
        return list
    }

    private func renderTable() {
        headWrap.subviews.forEach { $0.removeFromSuperview() }
        bodyContainer.subviews.forEach { $0.removeFromSuperview() }
        syncedHScrolls.removeAll()
        syncedShadows.removeAll()

        let items = sortedFunds()
        let leftColW: CGFloat = 190
        let latestDateStr = items.compactMap { perfCache[$0.id]?.navDateShort }.first ?? {
            let df = DateFormatter(); df.dateFormat = "MM-dd"; return df.string(from: Date())
        }()

        // 表头左：「[旋转图标] 退出横屏」（严格对齐图7）
        let hLeft = UIView()
        hLeft.translatesAutoresizingMaskIntoConstraints = false

        let exitBtn = UIButton(type: .system)
        var exitCfg = UIButton.Configuration.plain()
        let rotImg = UIImage(systemName: "rectangle.landscape.rotate", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium))
            ?? UIImage(systemName: "rotate.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium))
        exitCfg.image = rotImg
        exitCfg.imagePadding = 6
        exitCfg.baseForegroundColor = MarketTheme.primaryColor
        exitCfg.attributedTitle = AttributedString("退出横屏", attributes: AttributeContainer([
            .font: UIFont.systemFont(ofSize: 13.5, weight: .medium),
            .foregroundColor: UIColor.label,
        ]))
        exitCfg.contentInsets = .zero
        exitBtn.configuration = exitCfg
        exitBtn.translatesAutoresizingMaskIntoConstraints = false
        exitBtn.addAction(UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        }, for: .touchUpInside)

        hLeft.addSubview(exitBtn)
        NSLayoutConstraint.activate([
            exitBtn.leadingAnchor.constraint(equalTo: hLeft.leadingAnchor, constant: 14),
            exitBtn.centerYAnchor.constraint(equalTo: hLeft.centerYAnchor),
        ])

        let hRightScroll = UIScrollView()
        hRightScroll.showsHorizontalScrollIndicator = false
        hRightScroll.alwaysBounceHorizontal = true
        hRightScroll.delegate = self
        hRightScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHScrolls.append(hRightScroll)

        let hCols = UIStackView()
        hCols.axis = .horizontal; hCols.alignment = .center; hCols.spacing = 6
        hCols.translatesAutoresizingMaskIntoConstraints = false
        hRightScroll.addSubview(hCols)

        enum LandCol {
            case sort(MarketFundWatchlistViewController.SortColumn)
            case maxDrawdown
            case sharpe

            var title: String {
                switch self {
                case let .sort(c): return c.title
                case .maxDrawdown: return "最大回撤"
                case .sharpe: return "夏普比率"
                }
            }

            var width: CGFloat {
                switch self {
                case let .sort(c): return c.width
                case .maxDrawdown, .sharpe: return 92
                }
            }
        }

        let landCols: [LandCol] = [
            .sort(.nav), .maxDrawdown, .sharpe, .sort(.addRet),
            .sort(.w1), .sort(.m1), .sort(.m3), .sort(.m6),
            .sort(.ytd), .sort(.y1), .sort(.y2), .sort(.y3),
            .sort(.y5), .sort(.sinceEstab),
        ]

        for lCol in landCols {
            let subText: String? = {
                switch lCol {
                case .sort(.nav): return latestDateStr
                case .sort(.addRet): return "添加时长"
                case .maxDrawdown, .sharpe: return "ⓘ 同类排名"
                default: return nil
                }
            }()
            let dir: Int = {
                if case let .sort(c) = lCol, sortCol == c { return sortDir }
                return 0
            }()
            let ctrl = UIControl()
            ctrl.translatesAutoresizingMaskIntoConstraints = false
            ctrl.widthAnchor.constraint(equalToConstant: lCol.width).isActive = true

            let tLbl = UILabel()
            tLbl.text = lCol.title
            tLbl.font = .systemFont(ofSize: 12, weight: dir != 0 ? .semibold : .regular)
            tLbl.textColor = dir != 0 ? MarketTheme.primaryColor : .secondaryLabel
            tLbl.textAlignment = .right
            let txtSt = UIStackView(arrangedSubviews: [tLbl])
            txtSt.axis = .vertical; txtSt.spacing = 1; txtSt.alignment = .trailing
            if let subText {
                let sLbl = UILabel(); sLbl.text = subText; sLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular); sLbl.textColor = .tertiaryLabel
                txtSt.addArrangedSubview(sLbl)
            }
            let tri = FundWatchSortTrianglesView(sortDir: dir)
            tri.translatesAutoresizingMaskIntoConstraints = false
            tri.widthAnchor.constraint(equalToConstant: 8).isActive = true
            tri.heightAnchor.constraint(equalToConstant: 12).isActive = true
            let r = UIStackView(arrangedSubviews: [UIView(), txtSt, tri])
            r.axis = .horizontal; r.alignment = .center; r.spacing = 4
            r.isUserInteractionEnabled = false
            r.translatesAutoresizingMaskIntoConstraints = false
            ctrl.addSubview(r)
            NSLayoutConstraint.activate([
                r.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 4),
                r.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -4),
                r.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor),
                r.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor),
            ])
            if case let .sort(c) = lCol {
                ctrl.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    if self.sortCol != c { self.sortCol = c; self.sortDir = -1 }
                    else if self.sortDir == -1 { self.sortDir = 1 }
                    else { self.sortCol = nil; self.sortDir = 0 }
                    self.renderTable()
                }, for: .touchUpInside)
            }
            hCols.addArrangedSubview(ctrl)
        }

        let headShadow = WatchlistLeftEdgeShadowView()
        headShadow.alpha = savedHScrollX > 2 ? 1.0 : 0.0
        headShadow.translatesAutoresizingMaskIntoConstraints = false
        syncedShadows.append(headShadow)

        headWrap.addSubview(hLeft)
        headWrap.addSubview(hRightScroll)
        headWrap.addSubview(headShadow)
        NSLayoutConstraint.activate([
            hLeft.topAnchor.constraint(equalTo: headWrap.topAnchor),
            hLeft.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor),
            hLeft.leadingAnchor.constraint(equalTo: headWrap.leadingAnchor),
            hLeft.widthAnchor.constraint(equalToConstant: leftColW),

            headShadow.leadingAnchor.constraint(equalTo: hLeft.trailingAnchor),
            headShadow.topAnchor.constraint(equalTo: headWrap.topAnchor),
            headShadow.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor),
            headShadow.widthAnchor.constraint(equalToConstant: 10),

            hRightScroll.topAnchor.constraint(equalTo: headWrap.topAnchor),
            hRightScroll.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor),
            hRightScroll.leadingAnchor.constraint(equalTo: hLeft.trailingAnchor),
            hRightScroll.trailingAnchor.constraint(equalTo: headWrap.trailingAnchor),

            hCols.topAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.topAnchor),
            hCols.bottomAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.bottomAnchor),
            hCols.leadingAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.leadingAnchor),
            hCols.trailingAnchor.constraint(equalTo: hRightScroll.contentLayoutGuide.trailingAnchor, constant: -14),
            hCols.heightAnchor.constraint(equalTo: hRightScroll.frameLayoutGuide.heightAnchor),
        ])
        hRightScroll.contentOffset.x = savedHScrollX

        let rowH: CGFloat = 76
        let leftRows = UIStackView()
        leftRows.axis = .vertical
        leftRows.translatesAutoresizingMaskIntoConstraints = false

        let rightBodyScroll = UIScrollView()
        rightBodyScroll.showsHorizontalScrollIndicator = false
        rightBodyScroll.alwaysBounceHorizontal = true
        rightBodyScroll.delegate = self
        rightBodyScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHScrolls.append(rightBodyScroll)

        let rightRows = UIStackView()
        rightRows.axis = .vertical
        rightRows.translatesAutoresizingMaskIntoConstraints = false
        rightBodyScroll.addSubview(rightRows)

        let metaMap = MarketStore.shared.fundWatchMeta
        let holdingsMap = MarketStore.shared.holdings
        for fund in items {
            let perf = perfCache[fund.id]
            let isHeld = (holdingsMap[fund.id]?.shares ?? 0) > 0
            let lCell = UIControl()
            lCell.translatesAutoresizingMaskIntoConstraints = false
            lCell.heightAnchor.constraint(equalToConstant: rowH).isActive = true
            let nLbl = UILabel(); nLbl.text = fund.name; nLbl.font = .systemFont(ofSize: 13.5, weight: .medium); nLbl.numberOfLines = 2; nLbl.lineBreakMode = .byTruncatingTail
            let cRow = UIStackView(); cRow.axis = .horizontal; cRow.alignment = .center; cRow.spacing = 4
            let cLbl = UILabel(); cLbl.text = fund.code; cLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular); cLbl.textColor = .secondaryLabel
            cRow.addArrangedSubview(cLbl)
            if isHeld {
                let hTag = UILabel()
                hTag.text = " 持有 "
                hTag.font = .systemFont(ofSize: 10, weight: .medium)
                hTag.textColor = MarketTheme.primaryColor
                hTag.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.10)
                hTag.layer.cornerRadius = 3
                hTag.clipsToBounds = true
                cRow.addArrangedSubview(hTag)
            }
            cRow.addArrangedSubview(UIView())
            let lSt = UIStackView(arrangedSubviews: [nLbl, cRow])
            lSt.axis = .vertical; lSt.spacing = 3; lSt.isUserInteractionEnabled = false; lSt.translatesAutoresizingMaskIntoConstraints = false
            lCell.addSubview(lSt)
            let sep = UIView(); sep.backgroundColor = .separator.withAlphaComponent(0.2); sep.translatesAutoresizingMaskIntoConstraints = false
            lCell.addSubview(sep)
            NSLayoutConstraint.activate([
                lSt.leadingAnchor.constraint(equalTo: lCell.leadingAnchor, constant: 14),
                lSt.trailingAnchor.constraint(equalTo: lCell.trailingAnchor, constant: -8),
                lSt.centerYAnchor.constraint(equalTo: lCell.centerYAnchor),
                sep.leadingAnchor.constraint(equalTo: lCell.leadingAnchor, constant: 14),
                sep.trailingAnchor.constraint(equalTo: lCell.trailingAnchor),
                sep.bottomAnchor.constraint(equalTo: lCell.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 0.5),
            ])
            lCell.addAction(UIAction { [weak self] _ in
                self?.dismiss(animated: true) { self?.onSelectFund(fund) }
            }, for: .touchUpInside)
            leftRows.addArrangedSubview(lCell)

            let rRow = UIControl()
            rRow.translatesAutoresizingMaskIntoConstraints = false
            rRow.heightAnchor.constraint(equalToConstant: rowH).isActive = true
            let colsSt = UIStackView()
            colsSt.axis = .horizontal; colsSt.alignment = .center; colsSt.spacing = 6
            colsSt.isUserInteractionEnabled = false
            colsSt.translatesAutoresizingMaskIntoConstraints = false

            let liveNav = perf?.nav ?? fund.price
            let liveDay = perf?.dayPct ?? fund.changePercent
            let navSt = UIStackView(); navSt.axis = .vertical; navSt.spacing = 1.5; navSt.translatesAutoresizingMaskIntoConstraints = false
            navSt.widthAnchor.constraint(equalToConstant: MarketFundWatchlistViewController.SortColumn.nav.width).isActive = true
            let nv = UILabel(); nv.text = liveNav > 0 ? String(format: "%.4f", liveNav) : "--"; nv.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold); nv.textAlignment = .right
            let dv = UILabel(); dv.text = liveNav > 0 ? MarketTheme.formatPercent(liveDay) : "--"; dv.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium); dv.textColor = liveNav > 0 ? MarketTheme.changeColor(for: liveDay) : .tertiaryLabel; dv.textAlignment = .right
            let dt = UILabel(); dt.text = perf?.navDateShort ?? latestDateStr; dt.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular); dt.textColor = .tertiaryLabel; dt.textAlignment = .right
            [nv, dv, dt].forEach { navSt.addArrangedSubview($0) }
            colsSt.addArrangedSubview(navSt)

            // 最大回撤 & 夏普比率列（对齐图7）
            for _ in 0 ..< 2 {
                let mSt = UIStackView(); mSt.axis = .vertical; mSt.spacing = 2; mSt.translatesAutoresizingMaskIntoConstraints = false
                mSt.widthAnchor.constraint(equalToConstant: 92).isActive = true
                let mv = UILabel(); mv.text = "--"; mv.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular); mv.textColor = .secondaryLabel; mv.textAlignment = .right
                let mr = UILabel(); mr.text = "--/--"; mr.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular); mr.textColor = .tertiaryLabel; mr.textAlignment = .right
                [mv, mr].forEach { mSt.addArrangedSubview($0) }
                colsSt.addArrangedSubview(mSt)
            }

            let m = metaMap[fund.id]
            let addRet = (m?.addedNav ?? 0) > 0 && liveNav > 0 ? (liveNav - m!.addedNav) / m!.addedNav * 100 : liveDay
            let addDays = max(1, Calendar.current.dateComponents([.day], from: m?.addedAt ?? Date(), to: Date()).day ?? 1)
            let addSt = UIStackView(); addSt.axis = .vertical; addSt.spacing = 1; addSt.translatesAutoresizingMaskIntoConstraints = false
            addSt.widthAnchor.constraint(equalToConstant: MarketFundWatchlistViewController.SortColumn.addRet.width).isActive = true
            let rv = UILabel(); rv.text = liveNav > 0 ? MarketTheme.formatPercent(addRet) : "--"; rv.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold); rv.textColor = liveNav > 0 ? MarketTheme.changeColor(for: addRet) : .tertiaryLabel; rv.textAlignment = .right
            let dsv = UILabel(); dsv.text = "\(addDays)天"; dsv.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular); dsv.textColor = .secondaryLabel; dsv.textAlignment = .right
            [rv, dsv].forEach { addSt.addArrangedSubview($0) }
            colsSt.addArrangedSubview(addSt)

            for col in MarketFundWatchlistViewController.SortColumn.allCases.dropFirst(2) {
                let vl = UILabel()
                vl.translatesAutoresizingMaskIntoConstraints = false
                vl.widthAnchor.constraint(equalToConstant: col.width).isActive = true
                vl.textAlignment = .right
                if let val = perf?.periods[col] {
                    vl.text = MarketTheme.formatPercent(val)
                    vl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
                    vl.textColor = MarketTheme.changeColor(for: val)
                } else {
                    vl.text = "--"
                    vl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
                    vl.textColor = .tertiaryLabel
                }
                colsSt.addArrangedSubview(vl)
            }

            let rSep = UIView(); rSep.backgroundColor = .separator.withAlphaComponent(0.2); rSep.translatesAutoresizingMaskIntoConstraints = false
            rRow.addSubview(colsSt); rRow.addSubview(rSep)
            NSLayoutConstraint.activate([
                colsSt.leadingAnchor.constraint(equalTo: rRow.leadingAnchor),
                colsSt.trailingAnchor.constraint(equalTo: rRow.trailingAnchor, constant: -14),
                colsSt.centerYAnchor.constraint(equalTo: rRow.centerYAnchor),
                rSep.leadingAnchor.constraint(equalTo: rRow.leadingAnchor),
                rSep.trailingAnchor.constraint(equalTo: rRow.trailingAnchor, constant: -14),
                rSep.bottomAnchor.constraint(equalTo: rRow.bottomAnchor),
                rSep.heightAnchor.constraint(equalToConstant: 0.5),
            ])
            rRow.addAction(UIAction { [weak self] _ in
                self?.dismiss(animated: true) { self?.onSelectFund(fund) }
            }, for: .touchUpInside)
            rightRows.addArrangedSubview(rRow)
        }

        let bodyShadow = WatchlistLeftEdgeShadowView()
        bodyShadow.alpha = savedHScrollX > 2 ? 1.0 : 0.0
        bodyShadow.translatesAutoresizingMaskIntoConstraints = false
        syncedShadows.append(bodyShadow)

        bodyContainer.addSubview(leftRows)
        bodyContainer.addSubview(rightBodyScroll)
        bodyContainer.addSubview(bodyShadow)
        NSLayoutConstraint.activate([
            leftRows.topAnchor.constraint(equalTo: bodyContainer.topAnchor),
            leftRows.bottomAnchor.constraint(equalTo: bodyContainer.bottomAnchor),
            leftRows.leadingAnchor.constraint(equalTo: bodyContainer.leadingAnchor),
            leftRows.widthAnchor.constraint(equalToConstant: leftColW),

            bodyShadow.leadingAnchor.constraint(equalTo: leftRows.trailingAnchor),
            bodyShadow.topAnchor.constraint(equalTo: bodyContainer.topAnchor),
            bodyShadow.bottomAnchor.constraint(equalTo: bodyContainer.bottomAnchor),
            bodyShadow.widthAnchor.constraint(equalToConstant: 10),

            rightBodyScroll.topAnchor.constraint(equalTo: bodyContainer.topAnchor),
            rightBodyScroll.bottomAnchor.constraint(equalTo: bodyContainer.bottomAnchor),
            rightBodyScroll.leadingAnchor.constraint(equalTo: leftRows.trailingAnchor),
            rightBodyScroll.trailingAnchor.constraint(equalTo: bodyContainer.trailingAnchor),

            rightRows.topAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.topAnchor),
            rightRows.bottomAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.bottomAnchor),
            rightRows.leadingAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.leadingAnchor),
            rightRows.trailingAnchor.constraint(equalTo: rightBodyScroll.contentLayoutGuide.trailingAnchor),
            rightRows.heightAnchor.constraint(equalTo: rightBodyScroll.frameLayoutGuide.heightAnchor),
        ])
        rightBodyScroll.contentOffset.x = savedHScrollX
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !isSyncing, syncedHScrolls.contains(where: { $0 === scrollView }) else { return }
        isSyncing = true
        let x = scrollView.contentOffset.x
        savedHScrollX = x
        for s in syncedHScrolls where s !== scrollView { s.contentOffset.x = x }
        let a: CGFloat = x > 2 ? 1.0 : 0.0
        for sh in syncedShadows where sh.alpha != a { sh.alpha = a }
        isSyncing = false
    }
}

// MARK: - 2. 基金搜索页（图1~5：搜索历史+5张横滑榜单；图6：点击历史/搜索结果页；图7：实时输入联想）

final class MarketFundSearchViewController: UIViewController {
    private enum DisplayMode {
        case discovery
        case suggestions
        case committedResult
    }

    private let topBar = UIView()
    private let searchField = UITextField()
    private let clearBtn = UIButton(type: .system)
    private let searchSep = UIView()
    private let searchActionBtn = UIButton(type: .system)

    private let discoveryScroll = UIScrollView()
    private let discoveryStack = UIStackView()

    private let quickHotRow = UIStackView()
    private let historySection = UIView()
    private let historyChipsContainer = UIView()
    private var historyExpanded = false
    private var historyHeightConstraint: NSLayoutConstraint?

    private let boardsScroll = UIScrollView()
    private let boardsStack = UIStackView()
    private var liveBoards: [[(quote: MarketQuote, metricText: String, metricValue: Double, descText: String)]] = [[], [], [], []]
    private var briefCache: [String: MarketService.FundSearchBrief] = [:]

    /// 图7：实时输入联想列表
    private let suggestTableView = UITableView(frame: .zero, style: .plain)
    // 图6：点击搜索历史 / 按搜索后的「基金产品 + 相关基金产品」结果页（无 AI 搜索卡片）
    private let resultScroll = UIScrollView()
    private let resultStack = UIStackView()

    private var results: [MarketQuote] = []
    private var currentKeyword = ""
    private var mode: DisplayMode = .discovery
    private var didAutoFocus = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground

        setupLayout()
        rebuildHistory()
        rebuildBoards()
        loadLiveBoards()
        loadRecentBrowseBriefs()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        rebuildBoards()
        if mode == .suggestions { suggestTableView.reloadData() }
        if mode == .committedResult { renderCommittedResults() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !didAutoFocus, mode == .discovery {
            didAutoFocus = true
            searchField.becomeFirstResponder()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if let top = navigationController?.topViewController, !(top is MarketFundDetailViewController) {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutHistoryChips()
    }

    private func setupLayout() {
        // 顶部自定义搜索栏（对齐图1/图6/图7：左返回 + 主题色边框胶囊输入 + 清除/搜索按钮）
        topBar.backgroundColor = .clear
        topBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(topBar)

        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)), for: .normal)
        backBtn.tintColor = .label
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)

        let pill = UIView()
        pill.backgroundColor = MarketTheme.cardBackground
        pill.layer.cornerRadius = 19
        pill.layer.borderWidth = 1.4
        pill.layer.borderColor = MarketTheme.primaryColor.cgColor
        pill.translatesAutoresizingMaskIntoConstraints = false

        let lens = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)))
        lens.tintColor = .secondaryLabel
        lens.translatesAutoresizingMaskIntoConstraints = false

        searchField.placeholder = "搜索"
        searchField.font = .systemFont(ofSize: 15)
        searchField.textColor = .label
        searchField.returnKeyType = .search
        searchField.delegate = self
        searchField.addTarget(self, action: #selector(textFieldDidChange), for: .editingChanged)
        searchField.translatesAutoresizingMaskIntoConstraints = false

        clearBtn.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)), for: .normal)
        clearBtn.tintColor = .tertiaryLabel
        clearBtn.isHidden = true
        clearBtn.translatesAutoresizingMaskIntoConstraints = false
        clearBtn.addTarget(self, action: #selector(clearSearchText), for: .touchUpInside)

        searchSep.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        searchSep.translatesAutoresizingMaskIntoConstraints = false

        searchActionBtn.setTitle("搜索", for: .normal)
        searchActionBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .medium)
        searchActionBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        searchActionBtn.translatesAutoresizingMaskIntoConstraints = false
        searchActionBtn.addTarget(self, action: #selector(searchButtonTapped), for: .touchUpInside)

        let rightCtrlStack = UIStackView(arrangedSubviews: [clearBtn, searchSep, searchActionBtn])
        rightCtrlStack.axis = .horizontal
        rightCtrlStack.alignment = .center
        rightCtrlStack.spacing = 8
        rightCtrlStack.translatesAutoresizingMaskIntoConstraints = false

        pill.addSubview(lens)
        pill.addSubview(searchField)
        pill.addSubview(rightCtrlStack)
        topBar.addSubview(backBtn)
        topBar.addSubview(pill)

        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topBar.heightAnchor.constraint(equalToConstant: 48),

            backBtn.leadingAnchor.constraint(equalTo: topBar.leadingAnchor, constant: 6),
            backBtn.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            backBtn.widthAnchor.constraint(equalToConstant: 36),
            backBtn.heightAnchor.constraint(equalToConstant: 36),

            pill.leadingAnchor.constraint(equalTo: backBtn.trailingAnchor, constant: 2),
            pill.trailingAnchor.constraint(equalTo: topBar.trailingAnchor, constant: -14),
            pill.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),
            pill.heightAnchor.constraint(equalToConstant: 38),

            lens.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 12),
            lens.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
            lens.widthAnchor.constraint(equalToConstant: 17),

            searchField.leadingAnchor.constraint(equalTo: lens.trailingAnchor, constant: 7),
            searchField.trailingAnchor.constraint(equalTo: rightCtrlStack.leadingAnchor, constant: -6),
            searchField.topAnchor.constraint(equalTo: pill.topAnchor),
            searchField.bottomAnchor.constraint(equalTo: pill.bottomAnchor),

            searchSep.widthAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            searchSep.heightAnchor.constraint(equalToConstant: 16),

            rightCtrlStack.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -12),
            rightCtrlStack.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
        ])

        // 发现容器（热词标签 + 搜索历史 + 5 张横向榜单卡片，无「搜索发现」标题）
        discoveryScroll.alwaysBounceVertical = true
        discoveryScroll.keyboardDismissMode = .onDrag
        discoveryScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(discoveryScroll)

        discoveryStack.axis = .vertical
        discoveryStack.spacing = 14
        discoveryStack.translatesAutoresizingMaskIntoConstraints = false
        discoveryScroll.addSubview(discoveryStack)

        // 顶部快捷热词（对齐图1：纳斯达克100 / 标普500）
        quickHotRow.axis = .horizontal
        quickHotRow.spacing = 10
        quickHotRow.alignment = .center
        for kw in ["纳斯达克100", "标普500"] {
            let b = UIButton(type: .system)
            b.setTitle(kw, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .regular)
            b.setTitleColor(.label, for: .normal)
            b.backgroundColor = MarketTheme.cardBackground
            b.layer.cornerRadius = 8
            b.applyContentInsets(UIEdgeInsets(top: 7, left: 12, bottom: 7, right: 12))
            b.addAction(UIAction { [weak self] _ in
                self?.triggerCommittedSearch(kw)
            }, for: .touchUpInside)
            quickHotRow.addArrangedSubview(b)
        }
        quickHotRow.addArrangedSubview(UIView())
        let quickWrap = UIView()
        quickHotRow.translatesAutoresizingMaskIntoConstraints = false
        quickWrap.addSubview(quickHotRow)
        NSLayoutConstraint.activate([
            quickHotRow.topAnchor.constraint(equalTo: quickWrap.topAnchor),
            quickHotRow.bottomAnchor.constraint(equalTo: quickWrap.bottomAnchor),
            quickHotRow.leadingAnchor.constraint(equalTo: quickWrap.leadingAnchor, constant: 14),
            quickHotRow.trailingAnchor.constraint(equalTo: quickWrap.trailingAnchor, constant: -14),
        ])
        discoveryStack.addArrangedSubview(quickWrap)

        // 搜索历史
        let hTitle = UILabel(); hTitle.text = "搜索历史"; hTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)
        let trash = UIButton(type: .system)
        trash.setImage(UIImage(systemName: "trash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular)), for: .normal)
        trash.tintColor = .tertiaryLabel
        trash.addTarget(self, action: #selector(clearHistory), for: .touchUpInside)
        let hRow = UIStackView(arrangedSubviews: [hTitle, UIView(), trash])
        hRow.axis = .horizontal; hRow.alignment = .center; hRow.translatesAutoresizingMaskIntoConstraints = false
        historyChipsContainer.translatesAutoresizingMaskIntoConstraints = false
        let hH = historyChipsContainer.heightAnchor.constraint(equalToConstant: 32)
        historyHeightConstraint = hH
        historySection.addSubview(hRow)
        historySection.addSubview(historyChipsContainer)
        NSLayoutConstraint.activate([
            hRow.topAnchor.constraint(equalTo: historySection.topAnchor),
            hRow.leadingAnchor.constraint(equalTo: historySection.leadingAnchor, constant: 14),
            hRow.trailingAnchor.constraint(equalTo: historySection.trailingAnchor, constant: -14),

            historyChipsContainer.topAnchor.constraint(equalTo: hRow.bottomAnchor, constant: 10),
            historyChipsContainer.leadingAnchor.constraint(equalTo: historySection.leadingAnchor, constant: 14),
            historyChipsContainer.trailingAnchor.constraint(equalTo: historySection.trailingAnchor, constant: -14),
            historyChipsContainer.bottomAnchor.constraint(equalTo: historySection.bottomAnchor),
            hH,
        ])
        discoveryStack.addArrangedSubview(historySection)

        // 可左右滑动的 5 张榜单卡片（最近浏览 / 热搜基金 / 综合收益好品 / 长期优短期牛好品 / 热门定投好品）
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
            boardsStack.leadingAnchor.constraint(equalTo: boardsScroll.contentLayoutGuide.leadingAnchor, constant: 14),
            boardsStack.trailingAnchor.constraint(equalTo: boardsScroll.contentLayoutGuide.trailingAnchor, constant: -14),
            boardsStack.bottomAnchor.constraint(equalTo: boardsScroll.contentLayoutGuide.bottomAnchor),
            boardsStack.heightAnchor.constraint(equalTo: boardsScroll.frameLayoutGuide.heightAnchor),
        ])
        discoveryStack.addArrangedSubview(boardsScroll)

        // 图7：实时输入联想表
        suggestTableView.backgroundColor = MarketTheme.cardBackground
        suggestTableView.separatorInset = UIEdgeInsets(top: 0, left: 40, bottom: 0, right: 14)
        suggestTableView.separatorColor = UIColor.separator.withAlphaComponent(0.18)
        suggestTableView.rowHeight = 68
        suggestTableView.dataSource = self
        suggestTableView.delegate = self
        suggestTableView.keyboardDismissMode = .onDrag
        suggestTableView.isHidden = true
        suggestTableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(suggestTableView)

        // 图6：点击搜索历史 / 提交搜索后的结果页（基金产品主卡 + 相关基金产品卡，无 AI 搜索）
        resultScroll.alwaysBounceVertical = true
        resultScroll.keyboardDismissMode = .onDrag
        resultScroll.isHidden = true
        resultScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(resultScroll)

        resultStack.axis = .vertical
        resultStack.spacing = 12
        resultStack.translatesAutoresizingMaskIntoConstraints = false
        resultScroll.addSubview(resultStack)

        NSLayoutConstraint.activate([
            discoveryScroll.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 4),
            discoveryScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            discoveryScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            discoveryScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            discoveryStack.topAnchor.constraint(equalTo: discoveryScroll.contentLayoutGuide.topAnchor, constant: 6),
            discoveryStack.leadingAnchor.constraint(equalTo: discoveryScroll.frameLayoutGuide.leadingAnchor),
            discoveryStack.trailingAnchor.constraint(equalTo: discoveryScroll.frameLayoutGuide.trailingAnchor),
            discoveryStack.bottomAnchor.constraint(equalTo: discoveryScroll.contentLayoutGuide.bottomAnchor, constant: -24),

            suggestTableView.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 6),
            suggestTableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            suggestTableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            suggestTableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            resultScroll.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 6),
            resultScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            resultScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            resultScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            resultStack.topAnchor.constraint(equalTo: resultScroll.contentLayoutGuide.topAnchor, constant: 4),
            resultStack.leadingAnchor.constraint(equalTo: resultScroll.frameLayoutGuide.leadingAnchor, constant: 12),
            resultStack.trailingAnchor.constraint(equalTo: resultScroll.frameLayoutGuide.trailingAnchor, constant: -12),
            resultStack.bottomAnchor.constraint(equalTo: resultScroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])
    }

    private func setMode(_ newMode: DisplayMode) {
        mode = newMode
        discoveryScroll.isHidden = newMode != .discovery
        suggestTableView.isHidden = newMode != .suggestions
        resultScroll.isHidden = newMode != .committedResult
        let hasText = !(searchField.text ?? "").isEmpty
        clearBtn.isHidden = !hasText
        let showSearchBtn = newMode != .committedResult
        searchSep.isHidden = !showSearchBtn
        searchActionBtn.isHidden = !showSearchBtn
    }

    @objc private func clearSearchText() {
        searchField.text = ""
        currentKeyword = ""
        results = []
        setMode(.discovery)
        rebuildHistory()
    }

    @objc private func textFieldDidChange() {
        let kw = (searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        currentKeyword = kw
        if kw.isEmpty {
            setMode(.discovery)
            rebuildHistory()
            return
        }
        setMode(.suggestions)
        fetchResults(keyword: kw, committed: false)
    }

    @objc private func searchButtonTapped() {
        let kw = (searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !kw.isEmpty else { return }
        triggerCommittedSearch(kw)
    }

    private func triggerCommittedSearch(_ keyword: String) {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        searchField.text = trimmed
        searchField.resignFirstResponder()
        currentKeyword = trimmed
        MarketStore.shared.addFundSearchHistory(trimmed)
        setMode(.committedResult)
        fetchResults(keyword: trimmed, committed: true)
    }

    private func fetchResults(keyword: String, committed: Bool) {
        MarketService.shared.searchFunds(keyword: keyword) { [weak self] items in
            guard let self, self.currentKeyword == keyword else { return }
            self.results = items
            if committed {
                self.renderCommittedResults()
            } else {
                self.suggestTableView.reloadData()
            }
            let codes = items.prefix(12).map(\.code).filter { self.briefCache[$0] == nil }
            if !codes.isEmpty {
                MarketService.shared.fetchFundSearchBriefs(codes: codes) { [weak self] map in
                    guard let self, self.currentKeyword == keyword else { return }
                    for (k, v) in map { self.briefCache[k] = v }
                    if self.mode == .committedResult {
                        self.renderCommittedResults()
                    } else if self.mode == .suggestions {
                        self.suggestTableView.reloadData()
                    }
                }
            }
        }
    }

    private func rebuildHistory() {
        let items = MarketStore.shared.fundSearchHistory
        historySection.isHidden = items.isEmpty
        historyChipsContainer.subviews.forEach { $0.removeFromSuperview() }
        guard !items.isEmpty else { return }

        let visible = historyExpanded ? items : Array(items.prefix(5))
        for w in visible {
            let chip = UIControl()
            chip.backgroundColor = MarketTheme.cardBackground
            chip.layer.cornerRadius = 8
            chip.clipsToBounds = true
            let lbl = UILabel()
            lbl.text = w
            lbl.font = .systemFont(ofSize: 13)
            lbl.textColor = .label
            lbl.numberOfLines = 1
            lbl.lineBreakMode = .byTruncatingTail
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false
            chip.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 11),
                lbl.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -11),
                lbl.centerYAnchor.constraint(equalTo: chip.centerYAnchor),
            ])
            chip.addAction(UIAction { [weak self] _ in
                self?.triggerCommittedSearch(w)
            }, for: .touchUpInside)
            historyChipsContainer.addSubview(chip)
        }
        if items.count > 5 {
            let toggle = UIButton(type: .system)
            toggle.setImage(UIImage(systemName: historyExpanded ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)), for: .normal)
            toggle.tintColor = .secondaryLabel
            toggle.backgroundColor = MarketTheme.cardBackground
            toggle.layer.cornerRadius = 8
            toggle.applyContentInsets(UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10))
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
        let hGap: CGFloat = 8, vGap: CGFloat = 8, rowH: CGFloat = 32
        for sub in historyChipsContainer.subviews {
            let rawW: CGFloat = {
                if let lbl = sub.subviews.compactMap({ $0 as? UILabel }).first {
                    return ceil(lbl.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: rowH)).width) + 22
                }
                return sub.sizeThatFits(CGSize(width: maxW, height: rowH)).width
            }()
            let w = min(min(rawW, 136), maxW)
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
        for kind in 0 ..< 4 {
            MarketService.shared.fetchLiveFundRankingBoard(kind: kind) { [weak self] rows in
                guard let self, !rows.isEmpty else { return }
                self.liveBoards[kind] = rows
                self.rebuildBoards()
            }
        }
    }

    private func loadRecentBrowseBriefs() {
        let records = MarketStore.shared.fundBrowseRecords
        let codes = Array(Set(records.prefix(10).map(\.code)))
        guard !codes.isEmpty else { return }
        MarketService.shared.fetchFundSearchBriefs(codes: codes) { [weak self] map in
            guard let self else { return }
            for (k, v) in map { self.briefCache[k] = v }
            self.rebuildBoards()
        }
    }

    private func rebuildBoards() {
        boardsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        // 第 1 张：最近浏览（30天内浏览过，真实近一年涨跌幅，对齐图1）
        let knownMap = Dictionary(
            (MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var seenRecent = Set<String>()
        var recentQuotes: [MarketQuote] = []
        for rec in MarketStore.shared.fundBrowseRecords {
            if seenRecent.contains(rec.id) { continue }
            if MarketService.isExchangeTradedETF(code: rec.code, name: rec.name) { continue }
            seenRecent.insert(rec.id)
            if let q = knownMap[rec.id] {
                recentQuotes.append(q)
            } else {
                recentQuotes.append(MarketQuote(
                    id: rec.id, code: rec.code, name: rec.name, shortName: String(rec.name.prefix(6)),
                    kind: .fund, region: .fund, price: 1.0, prevClose: 1.0, open: 1.0, high: 1.0, low: 1.0,
                    change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--", customStatusText: "基金"
                ))
            }
        }
        let recentSource = recentQuotes.isEmpty ? MarketService.shared.hotFundsCatalog : recentQuotes
        let recentRows: [(MarketQuote, String, Double, String)] = recentSource.prefix(10).map { q in
            if let b = briefCache[q.code] {
                let y1 = b.oneYearPct ?? b.dayPct
                return (q, MarketTheme.formatPercent(y1), y1, "\(q.code) | \(b.riskLevel) | \(b.fundType)")
            }
            return (q, MarketTheme.formatPercent(q.changePercent), q.changePercent, "\(q.code) | \(q.statusText)")
        }
        boardsStack.addArrangedSubview(makeBoardCard(
            title: "最近浏览",
            showLensIcon: true,
            sub: "30天内浏览过",
            showChevron: false,
            metricLbl: "近一年涨跌幅",
            headerTint: UIColor { $0.userInterfaceStyle == .dark ? UIColor.systemBlue.withAlphaComponent(0.16) : UIColor(red: 0.918, green: 0.945, blue: 1.0, alpha: 1) },
            rows: recentRows
        ))

        // 第 2~5 张：热搜基金 / 综合收益好品 / 长期优短期牛好品 / 热门定投好品（不展示「查看全部 >」）
        let warmTint = UIColor { $0.userInterfaceStyle == .dark ? UIColor.systemOrange.withAlphaComponent(0.14) : UIColor(red: 1.0, green: 0.957, blue: 0.922, alpha: 1) }
        let configs: [(title: String, sub: String, chevron: Bool, metric: String)] = [
            ("热搜基金", "被搜索最多", false, "近一年涨跌幅"),
            ("综合收益好品", "", false, "综合收益率"),
            ("长期优短期牛好品", "", false, "近5年涨跌幅"),
            ("热门定投好品", "", false, "近3年涨跌幅"),
        ]
        for (i, cfg) in configs.enumerated() {
            let rows = liveBoards[i].isEmpty
                ? MarketService.shared.hotFundsCatalog.map { ($0, MarketTheme.formatPercent($0.changePercent), $0.changePercent, "\($0.code) | 热门基金") }
                : liveBoards[i]
            boardsStack.addArrangedSubview(makeBoardCard(
                title: cfg.title,
                showLensIcon: false,
                sub: cfg.sub,
                showChevron: cfg.chevron,
                metricLbl: cfg.metric,
                headerTint: warmTint,
                rows: Array(rows.prefix(10))
            ))
        }
    }

    private func makeWatchSquareButton(quote: MarketQuote, onToggled: @escaping () -> Void) -> UIButton {
        let watched = MarketStore.shared.isWatched(quote.id)
        let btn = UIButton(type: .custom)
        btn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            btn.widthAnchor.constraint(equalToConstant: 24),
            btn.heightAnchor.constraint(equalToConstant: 24),
        ])
        let box = UIView()
        box.isUserInteractionEnabled = false
        box.layer.cornerRadius = 3.5
        box.translatesAutoresizingMaskIntoConstraints = false
        if watched {
            box.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.24) : UIColor(red: 0.78, green: 0.79, blue: 0.81, alpha: 1) }
            box.layer.borderWidth = 0
        } else {
            box.backgroundColor = .clear
            box.layer.borderWidth = 1.2
            box.layer.borderColor = MarketTheme.primaryColor.cgColor
        }
        let icon = UIImageView(image: UIImage(
            systemName: watched ? "checkmark" : "plus",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: watched ? 9.5 : 10, weight: .bold)
        ))
        icon.tintColor = watched ? .white : MarketTheme.primaryColor
        icon.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(icon)
        btn.addSubview(box)
        NSLayoutConstraint.activate([
            box.widthAnchor.constraint(equalToConstant: 16),
            box.heightAnchor.constraint(equalToConstant: 16),
            box.centerXAnchor.constraint(equalTo: btn.centerXAnchor),
            box.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
            icon.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: box.centerYAnchor),
        ])
        btn.addAction(UIAction { _ in
            MarketStore.shared.toggleWatch(quote)
            onToggled()
        }, for: .touchUpInside)
        return btn
    }

    private func makeBoardCard(
        title: String,
        showLensIcon: Bool,
        sub: String,
        showChevron: Bool,
        metricLbl: String,
        headerTint: UIColor,
        rows: [(quote: MarketQuote, metricText: String, metricValue: Double, descText: String)]
    ) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 16
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        card.widthAnchor.constraint(equalToConstant: 306).isActive = true

        let header = UIView()
        header.backgroundColor = headerTint
        header.translatesAutoresizingMaskIntoConstraints = false

        let leftHead = UIStackView()
        leftHead.axis = .horizontal; leftHead.alignment = .center; leftHead.spacing = 6
        if showLensIcon {
            let ic = UIImageView(image: UIImage(systemName: "magnifyingglass.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)))
            ic.tintColor = MarketTheme.primaryColor
            leftHead.addArrangedSubview(ic)
        }
        let tLbl = UILabel(); tLbl.text = title; tLbl.font = .systemFont(ofSize: 16, weight: .semibold); tLbl.textColor = .label
        leftHead.addArrangedSubview(tLbl)

        let rightHead = UIStackView()
        rightHead.axis = .horizontal; rightHead.alignment = .center; rightHead.spacing = 2
        let sLbl = UILabel(); sLbl.text = sub; sLbl.font = .systemFont(ofSize: 12); sLbl.textColor = .secondaryLabel
        rightHead.addArrangedSubview(sLbl)
        if showChevron {
            let ch = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)))
            ch.tintColor = .secondaryLabel
            rightHead.addArrangedSubview(ch)
        }

        let hRow = UIStackView(arrangedSubviews: [leftHead, UIView(), rightHead])
        hRow.axis = .horizontal; hRow.alignment = .center; hRow.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(hRow)

        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false

        let crownColors: [UIColor] = [
            UIColor(red: 0.96, green: 0.72, blue: 0.14, alpha: 1), // 金冠
            UIColor(red: 0.68, green: 0.75, blue: 0.85, alpha: 1), // 银冠
            UIColor(red: 0.86, green: 0.62, blue: 0.44, alpha: 1), // 铜冠
        ]

        for (idx, item) in rows.enumerated() {
            let row = UIControl()

            let nLbl = UILabel()
            nLbl.text = item.quote.name
            nLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
            nLbl.textColor = .label
            nLbl.lineBreakMode = .byTruncatingTail
            nLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            let watchBtn = makeWatchSquareButton(quote: item.quote) { [weak self] in
                self?.rebuildBoards()
            }

            let nameRow = UIStackView(arrangedSubviews: [nLbl, watchBtn, UIView()])
            nameRow.axis = .horizontal
            nameRow.alignment = .center
            nameRow.spacing = 4

            let dLbl = UILabel()
            dLbl.text = item.descText
            dLbl.font = .systemFont(ofSize: 11.5)
            dLbl.textColor = .secondaryLabel
            dLbl.lineBreakMode = .byTruncatingTail

            let leftCol = UIStackView(arrangedSubviews: [nameRow, dLbl])
            leftCol.axis = .vertical
            leftCol.spacing = 4

            let mVal = UILabel()
            mVal.text = item.metricText
            mVal.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold)
            mVal.textColor = MarketTheme.changeColor(for: item.metricValue)
            mVal.textAlignment = .right
            mVal.setContentCompressionResistancePriority(.required, for: .horizontal)
            mVal.setContentHuggingPriority(.required, for: .horizontal)

            let mCap = UILabel()
            mCap.text = metricLbl
            mCap.font = .systemFont(ofSize: 10.5)
            mCap.textColor = .tertiaryLabel
            mCap.textAlignment = .right
            mCap.setContentCompressionResistancePriority(.required, for: .horizontal)

            let rightCol = UIStackView(arrangedSubviews: [mVal, mCap])
            rightCol.axis = .vertical
            rightCol.spacing = 4
            rightCol.isUserInteractionEnabled = false

            let hStack = UIStackView(arrangedSubviews: [leftCol, rightCol])
            hStack.axis = .horizontal
            hStack.alignment = .center
            hStack.spacing = 8
            hStack.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(hStack)

            // 前 3 名左上角叠加金/银/铜皇冠（对齐图1~图5）
            if idx < 3 {
                let crown = UIImageView(image: UIImage(systemName: "crown.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)))
                crown.tintColor = crownColors[idx]
                crown.transform = CGAffineTransform(rotationAngle: -0.22)
                crown.isUserInteractionEnabled = false
                crown.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(crown)
                NSLayoutConstraint.activate([
                    crown.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 6),
                    crown.topAnchor.constraint(equalTo: row.topAnchor, constant: 4),
                ])
            }

            if idx > 0 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.16)
                sep.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                    sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                    sep.topAnchor.constraint(equalTo: row.topAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }

            NSLayoutConstraint.activate([
                hStack.topAnchor.constraint(equalTo: row.topAnchor, constant: idx < 3 ? 13 : 10),
                hStack.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                hStack.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                hStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -10),
            ])

            row.isUserInteractionEnabled = true
            row.addGestureRecognizer(ClosureTapGesture { [weak self] in
                MarketStore.shared.addFundSearchHistory(item.quote.name)
                MarketStore.shared.recordFundBrowse(item.quote)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: item.quote), animated: true)
            })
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
            hRow.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -11),

            listStack.topAnchor.constraint(equalTo: header.bottomAnchor),
            listStack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])
        return card
    }

    // MARK: - 图6：提交搜索 / 点击搜索历史的结果页（基金产品主卡 + 相关基金产品卡，无 AI 搜索）

    private func renderCommittedResults() {
        resultStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let primary = results.first else {
            let empty = UILabel()
            empty.text = "未找到相关基金产品"
            empty.font = .systemFont(ofSize: 14)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            let wrap = UIView()
            empty.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(empty)
            NSLayoutConstraint.activate([
                empty.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 60),
                empty.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -60),
                empty.centerXAnchor.constraint(equalTo: wrap.centerXAnchor),
            ])
            resultStack.addArrangedSubview(wrap)
            return
        }

        // 顶部搜索框同步带上基金代码（对齐图5：名称 + 代码）
        if let cur = searchField.text, !cur.contains(primary.code) {
            searchField.text = "\(primary.name) \(primary.code)"
        }

        // 卡片 1：基金产品主卡
        resultStack.addArrangedSubview(makePrimaryProductCard(for: primary))

        // 卡片 2：相关基金产品
        let related = Array(results.dropFirst().prefix(15))
        if !related.isEmpty {
            resultStack.addArrangedSubview(makeRelatedProductsCard(items: related))
        }
    }

    private func makePrimaryProductCard(for quote: MarketQuote) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.isUserInteractionEnabled = true
        card.addGestureRecognizer(ClosureTapGesture { [weak self] in
            MarketStore.shared.recordFundBrowse(quote)
            self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: quote), animated: true)
        })

        let headTint = FundPrimaryCardGradientView()
        headTint.isUserInteractionEnabled = false
        headTint.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(headTint)

        let cardHead = UILabel()
        cardHead.text = "基金产品"
        cardHead.font = .systemFont(ofSize: 14.5, weight: .medium)
        cardHead.textColor = .label

        let nameLbl = UILabel()
        nameLbl.text = quote.name
        nameLbl.font = .systemFont(ofSize: 17.5, weight: .semibold)
        nameLbl.textColor = MarketTheme.primaryColor
        nameLbl.lineBreakMode = .byTruncatingTail

        let titleLeft = UIStackView(arrangedSubviews: [nameLbl])
        titleLeft.axis = .horizontal; titleLeft.alignment = .center; titleLeft.spacing = 6
        if MarketStore.shared.holding(for: quote.id) != nil {
            let holdBadge = makeSmallBorderTag("持有", accent: false)
            titleLeft.addArrangedSubview(holdBadge)
        }

        let watched = MarketStore.shared.isWatched(quote.id)
        let watchPill = UIButton(type: .system)
        watchPill.setTitle(watched ? "已自选" : "+ 加自选", for: .normal)
        watchPill.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        watchPill.setTitleColor(watched ? .secondaryLabel : MarketTheme.primaryColor, for: .normal)
        watchPill.backgroundColor = watched ? MarketTheme.softFill : MarketTheme.primarySoftBackground
        watchPill.layer.cornerRadius = 13
        watchPill.applyContentInsets(UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12))
        watchPill.setContentCompressionResistancePriority(.required, for: .horizontal)
        watchPill.addAction(UIAction { [weak self] _ in
            MarketStore.shared.toggleWatch(quote)
            self?.renderCommittedResults()
        }, for: .touchUpInside)

        let titleRow = UIStackView(arrangedSubviews: [titleLeft, UIView(), watchPill])
        titleRow.axis = .horizontal; titleRow.alignment = .center; titleRow.spacing = 8

        let brief = briefCache[quote.code]
        let riskStr = brief?.riskLevel ?? "中低风险"
        let typeStr = brief?.fundType ?? quote.statusText
        let subAttr = NSMutableAttributedString(string: quote.code, attributes: [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .regular),
            .foregroundColor: MarketTheme.primaryColor,
        ])
        subAttr.append(NSAttributedString(string: " | \(riskStr) | \(typeStr)", attributes: [
            .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]))
        let subLbl = UILabel(); subLbl.attributedText = subAttr

        let y1 = brief?.oneYearPct ?? quote.changePercent
        let day = brief?.dayPct ?? quote.changePercent
        let navVal = brief?.nav ?? quote.price
        let navDt = brief?.navDate.isEmpty == false ? "净值\(brief!.navDate)" : "最新净值"

        let c1V = UILabel(); c1V.text = MarketTheme.formatPercent(y1); c1V.font = .monospacedDigitSystemFont(ofSize: 23, weight: .bold); c1V.textColor = MarketTheme.changeColor(for: y1)
        let c1K = UILabel(); c1K.text = "近一年涨跌幅"; c1K.font = .systemFont(ofSize: 11.5); c1K.textColor = .secondaryLabel
        let col1 = UIStackView(arrangedSubviews: [c1V, c1K]); col1.axis = .vertical; col1.spacing = 4

        let c2V = UILabel(); c2V.text = MarketTheme.formatPercent(day); c2V.font = .monospacedDigitSystemFont(ofSize: 16.5, weight: .semibold); c2V.textColor = MarketTheme.changeColor(for: day)
        let c2K = UILabel(); c2K.text = "日涨跌幅"; c2K.font = .systemFont(ofSize: 11.5); c2K.textColor = .secondaryLabel
        let col2 = UIStackView(arrangedSubviews: [c2V, c2K]); col2.axis = .vertical; col2.spacing = 4

        let c3V = UILabel(); c3V.text = String(format: "%.4f", navVal); c3V.font = .monospacedDigitSystemFont(ofSize: 16.5, weight: .semibold); c3V.textColor = .label
        let c3K = UILabel(); c3K.text = navDt; c3K.font = .systemFont(ofSize: 11.5); c3K.textColor = .secondaryLabel
        let col3 = UIStackView(arrangedSubviews: [c3V, c3K]); col3.axis = .vertical; col3.spacing = 4

        let metricsRow = UIStackView(arrangedSubviews: [col1, col2, col3])
        metricsRow.axis = .horizontal; metricsRow.alignment = .bottom; metricsRow.distribution = .equalSpacing

        let tagsRow = UIStackView()
        tagsRow.axis = .horizontal; tagsRow.spacing = 6; tagsRow.alignment = .center
        tagsRow.addArrangedSubview(makeSmallBorderTag("本月多人搜索", accent: true))
        if y1 > 0 { tagsRow.addArrangedSubview(makeSmallBorderTag("近1年正收益", accent: false)) }
        if brief?.isZeroFee == true { tagsRow.addArrangedSubview(makeSmallBorderTag("买入0费率", accent: false)) }
        tagsRow.addArrangedSubview(makeSmallBorderTag(riskStr, accent: false))
        tagsRow.addArrangedSubview(UIView())

        let body = UIStackView(arrangedSubviews: [cardHead, titleRow, subLbl, metricsRow, tagsRow])
        body.axis = .vertical
        body.spacing = 10
        body.setCustomSpacing(16, after: cardHead)
        body.setCustomSpacing(4, after: titleRow)
        body.setCustomSpacing(14, after: subLbl)
        body.isUserInteractionEnabled = false
        body.translatesAutoresizingMaskIntoConstraints = false
        // 允许按钮响应点击
        body.isUserInteractionEnabled = true
        card.addSubview(body)

        NSLayoutConstraint.activate([
            headTint.topAnchor.constraint(equalTo: card.topAnchor),
            headTint.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            headTint.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            headTint.heightAnchor.constraint(equalToConstant: 82),

            body.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            body.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            body.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            body.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        return card
    }

    private func makeRelatedProductsCard(items: [MarketQuote]) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true

        let hTitle = UILabel(); hTitle.text = "相关基金产品"; hTitle.font = .systemFont(ofSize: 15, weight: .medium); hTitle.textColor = .label
        let hRow = UIStackView(arrangedSubviews: [hTitle, UIView()])
        hRow.axis = .horizontal; hRow.alignment = .center

        let list = UIStackView(arrangedSubviews: [hRow])
        list.axis = .vertical; list.spacing = 0; list.setCustomSpacing(8, after: hRow)
        list.translatesAutoresizingMaskIntoConstraints = false

        for (idx, q) in items.enumerated() {
            let row = UIControl()
            let brief = briefCache[q.code]
            let y1 = brief?.oneYearPct ?? q.changePercent
            let riskStr = brief?.riskLevel ?? "中低风险"
            let typeStr = brief?.fundType ?? q.statusText

            // 关键词高亮
            let nAttr = NSMutableAttributedString(string: q.name, attributes: [
                .font: UIFont.systemFont(ofSize: 15.5, weight: .medium),
                .foregroundColor: UIColor.label,
            ])
            if !currentKeyword.isEmpty {
                let ns = q.name as NSString
                let r = ns.range(of: currentKeyword, options: .caseInsensitive)
                if r.location != NSNotFound {
                    nAttr.addAttribute(.foregroundColor, value: MarketTheme.primaryColor, range: r)
                }
            }
            let nLbl = UILabel(); nLbl.attributedText = nAttr; nLbl.lineBreakMode = .byTruncatingTail

            let subLbl = UILabel()
            subLbl.text = "\(q.code) | \(riskStr) | \(typeStr)"
            subLbl.font = .systemFont(ofSize: 12)
            subLbl.textColor = .secondaryLabel

            let tagsRow = UIStackView()
            tagsRow.axis = .horizontal; tagsRow.spacing = 5
            if brief?.isZeroFee == true { tagsRow.addArrangedSubview(makeSmallBorderTag("买入0费率", accent: false)) }
            if y1 > 0 { tagsRow.addArrangedSubview(makeSmallBorderTag("近1年正收益", accent: false)) }
            tagsRow.addArrangedSubview(makeSmallBorderTag(riskStr, accent: false))
            tagsRow.addArrangedSubview(UIView())

            let leftCol = UIStackView(arrangedSubviews: [nLbl, subLbl, tagsRow])
            leftCol.axis = .vertical; leftCol.spacing = 5; leftCol.isUserInteractionEnabled = false

            let vLbl = UILabel()
            vLbl.text = MarketTheme.formatPercent(y1)
            vLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
            vLbl.textColor = MarketTheme.changeColor(for: y1)
            vLbl.textAlignment = .right
            let kLbl = UILabel()
            kLbl.text = "近1年"
            kLbl.font = .systemFont(ofSize: 11)
            kLbl.textColor = .secondaryLabel
            kLbl.textAlignment = .right
            let midCol = UIStackView(arrangedSubviews: [vLbl, kLbl])
            midCol.axis = .vertical; midCol.spacing = 3; midCol.isUserInteractionEnabled = false
            midCol.setContentCompressionResistancePriority(.required, for: .horizontal)

            let watchBtn = makeWatchSquareButton(quote: q) { [weak self] in
                self?.renderCommittedResults()
            }

            let hStack = UIStackView(arrangedSubviews: [leftCol, midCol, watchBtn])
            hStack.axis = .horizontal; hStack.alignment = .center; hStack.spacing = 10
            hStack.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(hStack)

            if idx > 0 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.16)
                sep.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.topAnchor.constraint(equalTo: row.topAnchor),
                    sep.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                    sep.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }

            NSLayoutConstraint.activate([
                hStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
                hStack.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                hStack.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                hStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
            ])

            row.isUserInteractionEnabled = true
            row.addGestureRecognizer(ClosureTapGesture { [weak self] in
                MarketStore.shared.addFundSearchHistory(q.name)
                MarketStore.shared.recordFundBrowse(q)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: q), animated: true)
            })
            list.addArrangedSubview(row)
        }

        card.addSubview(list)
        NSLayoutConstraint.activate([
            list.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            list.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            list.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            list.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])
        return card
    }

    private func makeSmallBorderTag(_ text: String, accent: Bool) -> UIView {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 10.5, weight: .regular)
        l.textColor = accent ? UIColor(red: 0.88, green: 0.42, blue: 0.16, alpha: 1) : .secondaryLabel
        let wrap = UIView()
        wrap.layer.cornerRadius = 3
        wrap.layer.borderWidth = 1.0 / UIScreen.main.scale
        wrap.layer.borderColor = (accent ? UIColor(red: 0.90, green: 0.56, blue: 0.36, alpha: 0.55) : UIColor.separator.withAlphaComponent(0.35)).cgColor
        l.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(l)
        NSLayoutConstraint.activate([
            l.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 2.5),
            l.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -2.5),
            l.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 5),
            l.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -5),
        ])
        return wrap
    }
}

extension MarketFundSearchViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        let text = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            triggerCommittedSearch(text)
        }
        return true
    }
}

extension MarketFundSearchViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { results.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = MarketTheme.cardBackground
        cell.selectionStyle = .default
        let item = results[indexPath.row]
        let brief = briefCache[item.code]
        let watched = MarketStore.shared.isWatched(item.id)

        let lens = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)))
        lens.tintColor = .tertiaryLabel
        lens.translatesAutoresizingMaskIntoConstraints = false

        let nameLbl = UILabel()
        nameLbl.text = item.name
        nameLbl.font = .systemFont(ofSize: 15, weight: .regular)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        let subRow = UIStackView()
        subRow.axis = .horizontal; subRow.alignment = .center; subRow.spacing = 5
        subRow.addArrangedSubview(makeMiniTag("基金", bg: UIColor(red: 0.90, green: 0.94, blue: 1.0, alpha: 1), fg: UIColor(red: 0.16, green: 0.44, blue: 0.94, alpha: 1)))
        if watched {
            subRow.addArrangedSubview(makeMiniTag("自选", bg: UIColor(red: 1.0, green: 0.94, blue: 0.89, alpha: 1), fg: UIColor(red: 0.88, green: 0.42, blue: 0.16, alpha: 1)))
        }
        let codeLbl = UILabel()
        let typePart = brief.map { " | \($0.fundType)" } ?? ""
        codeLbl.text = watched ? item.code : "\(item.code)\(typePart)"
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        codeLbl.textColor = .secondaryLabel
        codeLbl.lineBreakMode = .byTruncatingTail
        subRow.addArrangedSubview(codeLbl)
        subRow.addArrangedSubview(UIView())

        let leftCol = UIStackView(arrangedSubviews: [nameLbl, subRow])
        leftCol.axis = .vertical; leftCol.spacing = 5
        leftCol.translatesAutoresizingMaskIntoConstraints = false

        let y1 = brief?.oneYearPct
        let retLbl = UILabel()
        retLbl.text = y1.map { MarketTheme.formatPercent($0) } ?? "--"
        retLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        retLbl.textColor = y1.map { MarketTheme.changeColor(for: $0) } ?? .secondaryLabel
        retLbl.textAlignment = .right
        let retSub = UILabel()
        retSub.text = "近一年涨跌幅"
        retSub.font = .systemFont(ofSize: 10.5)
        retSub.textColor = .tertiaryLabel
        retSub.textAlignment = .right
        let retCol = UIStackView(arrangedSubviews: [retLbl, retSub])
        retCol.axis = .vertical; retCol.spacing = 3
        retCol.setContentCompressionResistancePriority(.required, for: .horizontal)

        let watchBtn = makeWatchSquareButton(quote: item) { [weak tableView] in
            tableView?.reloadRows(at: [indexPath], with: .none)
        }

        let row = UIStackView(arrangedSubviews: [lens, leftCol, retCol, watchBtn])
        row.axis = .horizontal; row.alignment = .center; row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(row)
        NSLayoutConstraint.activate([
            lens.widthAnchor.constraint(equalToConstant: 16),
            row.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -14),
            row.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
        ])
        return cell
    }

    private func makeMiniTag(_ text: String, bg: UIColor, fg: UIColor) -> UIView {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 10.5, weight: .medium)
        l.textColor = fg
        let v = UIView()
        v.backgroundColor = bg
        v.layer.cornerRadius = 3
        l.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(l)
        NSLayoutConstraint.activate([
            l.topAnchor.constraint(equalTo: v.topAnchor, constant: 1.5),
            l.bottomAnchor.constraint(equalTo: v.bottomAnchor, constant: -1.5),
            l.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: 4.5),
            l.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -4.5),
        ])
        return v
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = results[indexPath.row]
        MarketStore.shared.addFundSearchHistory(item.name)
        MarketStore.shared.recordFundBrowse(item)
        navigationController?.pushViewController(MarketFundDetailViewController(quote: item), animated: true)
    }
}

/// 基金搜索结果主卡顶部柔和主题色向下渐变背景（对齐图5）
private final class FundPrimaryCardGradientView: UIView {
    private let grad = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        grad.startPoint = CGPoint(x: 0.5, y: 0)
        grad.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(grad)
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateColors()
    }

    private func updateColors() {
        let topAlpha: CGFloat = traitCollection.userInterfaceStyle == .dark ? 0.16 : 0.11
        grad.colors = [
            MarketTheme.primaryColor.withAlphaComponent(topAlpha).cgColor,
            MarketTheme.primaryColor.withAlphaComponent(0.0).cgColor,
        ]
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
        batchApplyBtn.applyContentInsets(UIEdgeInsets(top: 10, left: 26, bottom: 10, right: 26))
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
