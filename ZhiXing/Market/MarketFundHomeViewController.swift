//
//  MarketFundHomeViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 「基金」独立 Tab 主页面
/// 浅色 / 深色双模式实体分层卡片设计（Hero 估值与温度卡 + 渐变快捷入口 + 3×2 热力板块 Bento + 热门基金 Sparkline 列表）
final class MarketFundHomeViewController: UIViewController, UIScrollViewDelegate {
    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let pinnedHeaderCoverView = MarketFundScrolledHeaderCoverView()
    private let scrollView = UIScrollView()
    private let refreshControl = WaterDropRefreshControl()
    private let contentStack = UIStackView()

    // 导航栏右侧控件（与股票首页完全统一）
    private let watchButton = UIButton(type: .system)
    private let shareButton = UIButton(type: .system)
    private let searchButton = UIButton(type: .system)
    private let colorToggleButton = UIButton(type: .system)
    private let screenshotObserver = MarketScreenshotShareObserver()

    // Hero 估值与温度卡片
    private let heroCard = FundCardContainerView(cornerRadius: 20, showsShadow: true)
    private let heroCaptionLabel = UILabel()
    private let heroValueLabel = UILabel()
    private let heroPctBadge = FundPillBadgeView(style: .soft, minWidth: 56, fontSize: 12, height: 22)
    private let heroStatusLabel = UILabel()
    private let heroTempPill = UIView()
    private let heroTempLabel = UILabel()
    private let heroSparkline = FundSparklineView(lineWidth: 2.2, showsAreaFill: true, showsEndDot: true)
    private let heroHintLabel = UILabel()

    // 主题板块 & 热门基金
    private let sectorGridStack = UIStackView()
    private let fundFilterPills = FundSegmentedPillsView(items: ["热门", "涨幅", "稳健"], selectedIndex: 0, layoutMode: .compact)
    private let fundListCard = FundCardContainerView(cornerRadius: 18, showsShadow: true)
    private let fundListStack = UIStackView()

    private var liveFunds: [MarketQuote] = MarketService.shared.hotFundsCatalog
    private var liveSectors: [MarketSector] = MarketService.shared.sectors(for: .fund)
    private var heroIntradayValues: [Double] = []
    private var heroIntradayPrevClose: Double?
    private var heroIntradayPct: Double = 0
    private var heroIntradayProgress: CGFloat = 1.0
    private var selectedFundTab = 0 // 0=热门, 1=涨幅, 2=稳健
    private var isFetchingFunds = false
    private var isFetchingSectors = false
    private var isFetchingHeroCurve = false
    private var fetchingEstCodes: Set<String> = []
    private var pendingEstRenderWorkItem: DispatchWorkItem?

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = ""
        navigationItem.backButtonTitle = "基金"
        view.backgroundColor = FundSurfaceTheme.pageBackground

        setupNavigationBar()
        setupLayout()
        screenshotObserver.start(in: self) { [weak self] in
            guard let self else { return nil }
            return (self.buildFundHomeSharePayload(), self.renderFundHomeFullPoster())
        }
        renderContent()
        fetchLiveData()

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreOrThemeChanged), name: MarketStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreOrThemeChanged), name: AppTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleGlassThemeChanged), name: AppGlassTheme.didChangeNotification, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        applyNavBarChrome()
        renderContent()
        fetchLiveData()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyNavBarChrome()
            renderContent()
        }
    }

    // MARK: - 导航栏（与股票首页完全统一：透明天蓝渐变 + 左侧「基金」+ 右侧无边框「★ 自选 / 🔍 / 红绿 ↑↓」）

    private func setupNavigationBar() {
        let transparentAppearance = UINavigationBarAppearance()
        transparentAppearance.configureWithTransparentBackground()
        navigationItem.scrollEdgeAppearance = transparentAppearance
        navigationItem.standardAppearance = transparentAppearance

        let titleLbl = UILabel()
        titleLbl.text = "基金"
        titleLbl.font = .systemFont(ofSize: 18, weight: .heavy)
        titleLbl.textColor = .label
        let titleItem = UIBarButtonItem(customView: titleLbl)
        // 保留 MainTabBarController 预先注入的「阅读窗口」图标，避免被覆盖丢失
        var leftItems = navigationItem.leftBarButtonItems ?? []
        if !leftItems.contains(where: { ($0.customView as? UILabel)?.text == "基金" }) {
            leftItems.append(titleItem)
        }
        navigationItem.leftBarButtonItems = leftItems

        let iconConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        watchButton.setTitle("★ 自选", for: .normal)
        watchButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        watchButton.layer.cornerRadius = 13
        watchButton.applyContentInsets(UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9))
        watchButton.addTarget(self, action: #selector(openWatchlist), for: .touchUpInside)

        shareButton.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: iconConfig), for: .normal)
        shareButton.accessibilityLabel = "分享基金首页"
        shareButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            shareButton.widthAnchor.constraint(equalToConstant: 28),
            shareButton.heightAnchor.constraint(equalToConstant: 28),
        ])
        shareButton.transform = CGAffineTransform(translationX: 0, y: -1.5)
        shareButton.addTarget(self, action: #selector(openShareFundHome), for: .touchUpInside)

        searchButton.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: iconConfig), for: .normal)
        searchButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            searchButton.widthAnchor.constraint(equalToConstant: 28),
            searchButton.heightAnchor.constraint(equalToConstant: 28),
        ])
        searchButton.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        colorToggleButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            colorToggleButton.widthAnchor.constraint(equalToConstant: 28),
            colorToggleButton.heightAnchor.constraint(equalToConstant: 28),
        ])
        colorToggleButton.addTarget(self, action: #selector(toggleColorScheme), for: .touchUpInside)

        let rightStack = UIStackView(arrangedSubviews: [watchButton, shareButton, searchButton, colorToggleButton])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 4
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)

        applyNavBarChrome()
    }

    private func applyNavBarChrome() {
        watchButton.backgroundColor = MarketTheme.primarySoftBackground
        watchButton.applyForegroundColor(MarketTheme.primaryColor)
        shareButton.tintColor = .label
        searchButton.tintColor = .label
        updateColorToggleIcon()
    }

    private func updateColorToggleIcon() {
        let upCol = MarketTheme.upColor.resolvedColor(with: traitCollection)
        let downCol = MarketTheme.downColor.resolvedColor(with: traitCollection)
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

    @objc private func openHoldings() {
        let vc = MarketFundHoldingsViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openShareFundHome() {
        MarketShareCardSheetViewController.present(
            from: self,
            payload: buildFundHomeSharePayload(),
            customPosterImage: renderFundHomeFullPoster()
        )
    }

    private func buildFundHomeSharePayload() -> MarketSharePayload {
        let tabNames = ["热门", "涨幅", "稳健"]
        let tabTitle = tabNames[min(max(selectedFundTab, 0), tabNames.count - 1)]
        let pctStr = MarketTheme.formatPercent(heroIntradayPct)
        return .marketHome(
            title: "基金行情 · \(tabTitle)",
            subtitle: "知行 · 基金首页",
            summary: "【知行基金行情】市场今日估算 \(pctStr)，当前筛选：\(tabTitle)基金与主题板块热力图"
        )
    }

    /// 合成与基金首页视觉完全一致的整页高清长图（原样柔和行情背景 + Hero估值卡 + 主题板块 + 当前选中筛选下的热门基金）
    private func renderFundHomeFullPoster() -> UIImage? {
        view.layoutIfNeeded()
        let pageW = max(scrollView.bounds.width, view.bounds.width)
        guard pageW > 40 else { return nil }

        let headerH: CGFloat = 50
        let contentH = contentStack.bounds.height
        let footerH: CGFloat = 44
        let totalH = headerH + 6 + contentH + footerH

        let scale: CGFloat = totalH > 3200 ? 2.0 : 3.0
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let isDark = traitCollection.userInterfaceStyle == .dark

        return UIGraphicsImageRenderer(size: CGSize(width: pageW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext

            // 1. 按 1:1 比例绘制基金首页柔和行情背景，下方自然延续底色
            let fallbackBg = FundSurfaceTheme.pageBackground.resolvedColor(with: traitCollection)
            skyBackdropView.renderForLongPoster(in: cg, width: pageW, totalHeight: totalH, fallbackBottomColor: fallbackBg)

            // 2. 顶部标题
            let titleAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 18, weight: .heavy),
                .foregroundColor: UIColor.label.resolvedColor(with: traitCollection),
            ]
            let titleText = "基金行情" as NSString
            let tSize = titleText.size(withAttributes: titleAttr)
            titleText.draw(at: CGPoint(x: (pageW - tSize.width) * 0.5, y: 15), withAttributes: titleAttr)

            // 3. 页面主体（严格保留当前选中的热门/涨幅/稳健基金与主题板块）
            let insetX = max(0, (pageW - contentStack.bounds.width) * 0.5)
            cg.saveGState()
            cg.translateBy(x: insetX, y: headerH + 6)
            contentStack.layer.render(in: cg)
            cg.restoreGState()

            // 4. 底部品牌水印
            let footY = totalH - 30
            let footCol: UIColor = isDark ? UIColor.white.withAlphaComponent(0.45) : UIColor.black.withAlphaComponent(0.40)
            let leftText = "知行 · 基金行情"
            (leftText as NSString).draw(
                in: CGRect(x: 16, y: footY, width: pageW - 140, height: 18),
                withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: footCol]
            )
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            let nowStr = df.string(from: Date())
            let rAttr: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular), .foregroundColor: footCol]
            let rSize = (nowStr as NSString).size(withAttributes: rAttr)
            (nowStr as NSString).draw(at: CGPoint(x: pageW - 16 - rSize.width, y: footY), withAttributes: rAttr)
        }
    }

    @objc private func openSearch() {
        // 方案 B：仅从基金首页进入搜索时启用新版「基金热搜榜」发现页风格，其他入口保持原样
        let vc = MarketFundSearchViewController(useModernHotBoardStyle: true)
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func toggleColorScheme() {
        MarketStore.shared.toggleColorScheme()
        applyNavBarChrome()
        renderContent()
    }

    @objc private func handleStoreOrThemeChanged() {
        applyNavBarChrome()
        renderContent()
    }

    @objc private func handleGlassThemeChanged() {
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        pinnedHeaderCoverView.refreshAppearance()
        applyNavBarChrome()
        renderContent()
    }

    // MARK: - 页面布局

    private func setupLayout() {
        AppGlassTheme.ensureBackdrop(in: view)

        // 全屏柔和天蓝渐变氛围背景（干净无天气动效，贯通整页）
        skyBackdropView.showsWeatherEffects = false
        skyBackdropView.isFullPageMode = true
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)

        scrollView.delegate = self
        scrollView.backgroundColor = .clear
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        scrollView.refreshControl = refreshControl
        view.addSubview(scrollView)

        // 上滑时平滑淡入的一体浅蓝白渐变底板（消除导航栏下内容穿帮）
        pinnedHeaderCoverView.alpha = 0
        pinnedHeaderCoverView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pinnedHeaderCoverView)

        contentStack.axis = .vertical
        contentStack.spacing = 16
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            pinnedHeaderCoverView.topAnchor.constraint(equalTo: view.topAnchor),
            pinnedHeaderCoverView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pinnedHeaderCoverView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pinnedHeaderCoverView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 10),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
        ])

        // 1. Hero 估值 & 市场温度卡片
        buildHeroCard()
        contentStack.addArrangedSubview(heroCard)

        // 2. 快捷工具栏（渐变圆角图标方块）
        contentStack.addArrangedSubview(buildQuickToolsCard())

        // 3. 基金主题板块（3×2 热力 Bento 网格）
        let sectorHeader = makeSectionHeader(title: "基金主题板块", trailing: "实时净值估算")
        sectorGridStack.axis = .vertical
        sectorGridStack.spacing = 9
        let sectorBlock = UIStackView(arrangedSubviews: [sectorHeader, sectorGridStack])
        sectorBlock.axis = .vertical
        sectorBlock.spacing = 10
        contentStack.addArrangedSubview(sectorBlock)

        // 4. 热门基金列表（含分段胶囊筛选 + 迷你走势曲线）
        let hotHeader = UIStackView()
        hotHeader.axis = .horizontal
        hotHeader.alignment = .center
        let hotTitle = UILabel()
        hotTitle.text = "热门基金"
        hotTitle.font = .systemFont(ofSize: 16.5, weight: .bold)
        hotTitle.textColor = .label
        fundFilterPills.onSelectionChanged = { [weak self] idx in
            self?.selectedFundTab = idx
            self?.renderFundList()
        }
        hotHeader.addArrangedSubview(hotTitle)
        hotHeader.addArrangedSubview(UIView())
        hotHeader.addArrangedSubview(fundFilterPills)

        fundListStack.axis = .vertical
        fundListStack.translatesAutoresizingMaskIntoConstraints = false
        fundListCard.contentContainer.addSubview(fundListStack)
        NSLayoutConstraint.activate([
            fundListStack.topAnchor.constraint(equalTo: fundListCard.contentContainer.topAnchor, constant: 2),
            fundListStack.leadingAnchor.constraint(equalTo: fundListCard.contentContainer.leadingAnchor),
            fundListStack.trailingAnchor.constraint(equalTo: fundListCard.contentContainer.trailingAnchor),
            fundListStack.bottomAnchor.constraint(equalTo: fundListCard.contentContainer.bottomAnchor, constant: -2),
        ])

        let listBlock = UIStackView(arrangedSubviews: [hotHeader, fundListCard])
        listBlock.axis = .vertical
        listBlock.spacing = 10
        contentStack.addArrangedSubview(listBlock)
    }

    private func buildHeroCard() {
        heroCard.setGradientWash(start: CGPoint(x: 0.0, y: 0.0), end: CGPoint(x: 1.0, y: 1.0)) { tc in
            let isDark = tc.userInterfaceStyle == .dark
            let accent = FundSurfaceTheme.accentColor.resolvedColor(with: tc)
            let cardBg = FundSurfaceTheme.cardBackground.resolvedColor(with: tc)
            return [
                accent.withAlphaComponent(isDark ? 0.24 : 0.11),
                cardBg,
                cardBg,
            ]
        }

        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.alignment = .center

        heroCaptionLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        heroCaptionLabel.textColor = .secondaryLabel

        heroTempPill.layer.cornerRadius = 11
        heroTempPill.layer.cornerCurve = .continuous
        heroTempLabel.font = .systemFont(ofSize: 11.5, weight: .semibold)
        heroTempLabel.translatesAutoresizingMaskIntoConstraints = false
        heroTempPill.addSubview(heroTempLabel)
        NSLayoutConstraint.activate([
            heroTempLabel.topAnchor.constraint(equalTo: heroTempPill.topAnchor, constant: 4),
            heroTempLabel.bottomAnchor.constraint(equalTo: heroTempPill.bottomAnchor, constant: -4),
            heroTempLabel.leadingAnchor.constraint(equalTo: heroTempPill.leadingAnchor, constant: 9),
            heroTempLabel.trailingAnchor.constraint(equalTo: heroTempPill.trailingAnchor, constant: -9),
        ])

        topRow.addArrangedSubview(heroCaptionLabel)
        topRow.addArrangedSubview(UIView())
        topRow.addArrangedSubview(heroTempPill)

        heroValueLabel.font = .monospacedDigitSystemFont(ofSize: 28, weight: .heavy)
        heroValueLabel.adjustsFontSizeToFitWidth = true
        heroValueLabel.minimumScaleFactor = 0.72

        let badgeRow = UIStackView(arrangedSubviews: [heroPctBadge, heroHintLabel, UIView()])
        badgeRow.axis = .horizontal
        badgeRow.alignment = .center
        badgeRow.spacing = 7

        heroHintLabel.font = .systemFont(ofSize: 11.5, weight: .medium)
        heroHintLabel.textColor = FundSurfaceTheme.accentColor

        heroStatusLabel.font = .systemFont(ofSize: 11.5, weight: .regular)
        heroStatusLabel.textColor = .secondaryLabel

        let leftCol = UIStackView(arrangedSubviews: [heroValueLabel, badgeRow, heroStatusLabel])
        leftCol.axis = .vertical
        leftCol.spacing = 6
        leftCol.setContentHuggingPriority(.defaultLow, for: .horizontal)

        heroSparkline.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            heroSparkline.widthAnchor.constraint(equalToConstant: 112),
            heroSparkline.heightAnchor.constraint(equalToConstant: 62),
        ])

        let bodyRow = UIStackView(arrangedSubviews: [leftCol, heroSparkline])
        bodyRow.axis = .horizontal
        bodyRow.alignment = .bottom
        bodyRow.spacing = 10

        let stack = UIStackView(arrangedSubviews: [topRow, bodyRow])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        heroCard.contentContainer.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: heroCard.contentContainer.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: heroCard.contentContainer.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: heroCard.contentContainer.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: heroCard.contentContainer.bottomAnchor, constant: -16),
        ])

        heroCard.isUserInteractionEnabled = true
        heroCard.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(openHoldings)))
    }

    private func buildQuickToolsCard() -> UIView {
        let card = FundCardContainerView(cornerRadius: 18, showsShadow: true)
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false

        let items: [(icon: String, title: String, tint: UIColor, action: () -> Void)] = [
            (
                "trophy",
                "基金排名",
                UIColor(red: 0.90, green: 0.45, blue: 0.22, alpha: 1),
                { [weak self] in
                    let vc = MarketFundRankingViewController()
                    vc.hidesBottomBarWhenPushed = true
                    self?.navigationController?.pushViewController(vc, animated: true)
                }
            ),
            (
                "flame",
                "热门板块",
                UIColor(red: 0.45, green: 0.36, blue: 0.88, alpha: 1),
                { [weak self] in
                    let vc = MarketFundHotSectorsViewController()
                    vc.hidesBottomBarWhenPushed = true
                    self?.navigationController?.pushViewController(vc, animated: true)
                }
            ),
            (
                "briefcase",
                "我的持有",
                UIColor(red: 0.12, green: 0.62, blue: 0.50, alpha: 1),
                { [weak self] in
                    self?.openHoldings()
                }
            ),
        ]

        for item in items {
            let btn = UIControl()

            let iconHalo = UIView()
            iconHalo.backgroundColor = item.tint.withAlphaComponent(0.11)
            iconHalo.layer.cornerRadius = 21
            iconHalo.layer.borderWidth = 0.5
            iconHalo.layer.borderColor = item.tint.withAlphaComponent(0.22).cgColor
            iconHalo.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                iconHalo.widthAnchor.constraint(equalToConstant: 42),
                iconHalo.heightAnchor.constraint(equalToConstant: 42),
            ])

            let iv = UIImageView()
            let cfg = UIImage.SymbolConfiguration(pointSize: 19, weight: .medium)
            iv.image = UIImage(systemName: item.icon, withConfiguration: cfg)
            iv.tintColor = item.tint
            iv.contentMode = .scaleAspectFit
            iv.translatesAutoresizingMaskIntoConstraints = false
            iconHalo.addSubview(iv)
            NSLayoutConstraint.activate([
                iv.centerXAnchor.constraint(equalTo: iconHalo.centerXAnchor),
                iv.centerYAnchor.constraint(equalTo: iconHalo.centerYAnchor),
            ])

            let lbl = UILabel()
            lbl.text = item.title
            lbl.font = .systemFont(ofSize: 12.5, weight: .semibold)
            lbl.textColor = .label
            lbl.textAlignment = .center

            let col = UIStackView(arrangedSubviews: [iconHalo, lbl])
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 7
            col.isUserInteractionEnabled = false
            col.translatesAutoresizingMaskIntoConstraints = false
            btn.addSubview(col)
            NSLayoutConstraint.activate([
                col.topAnchor.constraint(equalTo: btn.topAnchor, constant: 15),
                col.bottomAnchor.constraint(equalTo: btn.bottomAnchor, constant: -14),
                col.centerXAnchor.constraint(equalTo: btn.centerXAnchor),
            ])
            btn.addAction(UIAction { _ in item.action() }, for: .touchUpInside)
            row.addArrangedSubview(btn)
        }

        card.contentContainer.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.contentContainer.topAnchor),
            row.leadingAnchor.constraint(equalTo: card.contentContainer.leadingAnchor, constant: 6),
            row.trailingAnchor.constraint(equalTo: card.contentContainer.trailingAnchor, constant: -6),
            row.bottomAnchor.constraint(equalTo: card.contentContainer.bottomAnchor),
        ])
        return card
    }

    private func makeSectionHeader(title: String, trailing: String) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 16.5, weight: .bold)
        t.textColor = .label
        let r = UILabel()
        r.text = trailing
        r.font = .systemFont(ofSize: 12, weight: .medium)
        r.textColor = .secondaryLabel
        row.addArrangedSubview(t)
        row.addArrangedSubview(UIView())
        row.addArrangedSubview(r)
        return row
    }

    // MARK: - 渲染

    private func renderContent() {
        heroCard.refreshChrome()
        fundListCard.refreshChrome()
        renderHero()
        renderSectorsGrid()
        renderFundList()
    }

    private func renderHero() {
        // 市场温度由当前主题板块涨跌面动态推算
        let upSecCount = liveSectors.filter { $0.changePercent > 0.0001 }.count
        let downSecCount = liveSectors.filter { $0.changePercent < -0.0001 }.count
        let avgPct = liveSectors.isEmpty
            ? 0.0
            : liveSectors.map(\.changePercent).reduce(0, +) / Double(liveSectors.count)
        let ratio = liveSectors.isEmpty ? 0.5 : Double(upSecCount) / Double(max(1, liveSectors.count))
        let tempScore = max(18, min(94, Int(round(32 + ratio * 42 + avgPct * 7))))
        let tempWord: String
        switch tempScore {
        case 75...: tempWord = "火热"
        case 60 ..< 75: tempWord = "偏暖"
        case 45 ..< 60: tempWord = "震荡"
        case 30 ..< 45: tempWord = "偏冷"
        default: tempWord = "冰冷"
        }
        heroTempLabel.text = "市场\(tempWord) \(tempScore)℃"
        heroTempLabel.textColor = FundSurfaceTheme.accentColor
        heroTempPill.backgroundColor = FundSurfaceTheme.accentSoftBackground

        // 计算真实基金持仓当日估值（与「我的持有」页完全共用多通道实时估值引擎，确保两边金额与盈亏只数一致）
        let holdings = MarketStore.shared.holdings
        let knownQuotes = Dictionary(
            (MarketStore.shared.watchlist + liveFunds).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var heldCount = 0
        var profitCount = 0
        var lossCount = 0
        var totalDailyProfit = 0.0
        var totalHeldValue = 0.0
        var hasAnyEstimate = false

        for (itemId, h) in holdings where itemId.hasPrefix("fund_") && h.shares > 0 {
            let code = String(itemId.dropFirst(5))
            let q = knownQuotes[itemId]
            let nav = MarketFundWatchlistViewController.cachedFundNav(for: code)
                ?? ((q?.price ?? 0) > 0 ? q!.price : h.costPrice)
            guard nav > 0 else { continue }
            let amount = h.shares * nav
            heldCount += 1
            totalHeldValue += amount
            if let est = MarketFundWatchlistViewController.cachedFundEstimate(for: code) {
                hasAnyEstimate = true
                let estPnl = amount * (est.estPct / 100.0)
                totalDailyProfit += estPnl
                if estPnl > 0.004 { profitCount += 1 }
                else if estPnl < -0.004 { lossCount += 1 }
            }
        }

        if heldCount > 0, totalHeldValue > 0 {
            let pct = hasAnyEstimate ? (totalDailyProfit / totalHeldValue) * 100.0 : 0.0
            let sign = totalDailyProfit > 0.004 ? "+" : (totalDailyProfit < -0.004 ? "-" : "")
            let fmt = NumberFormatter()
            fmt.numberStyle = .decimal
            fmt.minimumFractionDigits = 2
            fmt.maximumFractionDigits = 2
            let numStr = fmt.string(from: NSNumber(value: abs(totalDailyProfit))) ?? String(format: "%.2f", abs(totalDailyProfit))

            heroCaptionLabel.text = "我的持有估值"
            heroValueLabel.text = hasAnyEstimate ? "\(sign)¥\(numStr)" : "--"
            heroValueLabel.textColor = hasAnyEstimate ? FundSurfaceTheme.changeColor(for: totalDailyProfit) : .secondaryLabel
            heroPctBadge.configure(text: hasAnyEstimate ? MarketTheme.formatPercent(pct) : "--", value: pct, style: .soft)
            heroHintLabel.text = ""
            heroHintLabel.isHidden = true
            heroStatusLabel.text = hasAnyEstimate
                ? "\(profitCount)只盈利 · \(lossCount)只回调 · 实时更新"
                : "正在计算 \(heldCount) 只持仓实时估值..."
        } else {
            heroCaptionLabel.text = "热门6板块今日均值"
            heroValueLabel.text = MarketTheme.formatPercent(avgPct)
            heroValueLabel.textColor = FundSurfaceTheme.changeColor(for: avgPct)
            heroPctBadge.configure(text: "\(upSecCount)涨\(downSecCount)跌", value: avgPct, style: .soft)
            heroHintLabel.text = "记录持仓 ›"
            heroHintLabel.textColor = FundSurfaceTheme.accentColor
            heroHintLabel.isHidden = false
            heroStatusLabel.text = "按下方6个板块均值 · 右侧上证实时分时"
        }

        // 右侧曲线使用真实上证指数盘中分时 + 真实开盘时间进度（虚线表示剩余交易时段）
        if heroIntradayValues.count >= 2 {
            heroSparkline.configure(
                values: heroIntradayValues,
                changePercent: heroIntradayPct,
                prevClose: heroIntradayPrevClose,
                progressRatio: heroIntradayProgress
            )
        } else {
            heroSparkline.configure(
                values: [avgPct, avgPct],
                changePercent: avgPct,
                prevClose: 0,
                progressRatio: Self.cnTradingProgressRatio()
            )
        }
    }

    private static func cnTradingProgressRatio(now: Date = Date()) -> CGFloat {
        if MarketRegion.cnSH.isMarketHoliday(now: now) { return 1.0 }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let c = cal.dateComponents([.weekday, .hour, .minute], from: now)
        let wd = c.weekday ?? 2
        guard wd >= 2, wd <= 6 else { return 1.0 }
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if m < 570 || m >= 900 { return 1.0 }
        let elapsed: Int = m < 690 ? max(1, m - 570) : (m < 780 ? 120 : min(240, 120 + (m - 780)))
        return max(0.06, min(1.0, CGFloat(elapsed) / 240.0))
    }

    private func renderSectorsGrid() {
        sectorGridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let displaySectors = Array(liveSectors.prefix(6))
        let maxAbs = max(1.0, displaySectors.map { abs($0.changePercent) }.max() ?? 3.5)

        for rowIndex in 0 ..< 2 {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 9

            for colIndex in 0 ..< 3 {
                let idx = rowIndex * 3 + colIndex
                guard idx < displaySectors.count else {
                    rowStack.addArrangedSubview(UIView())
                    continue
                }
                let s = displaySectors[idx]
                let tile = UIControl()
                tile.backgroundColor = FundSurfaceTheme.sectorTileBackground(for: s.changePercent, maxAbsPercent: maxAbs)
                tile.layer.cornerRadius = 14
                tile.layer.cornerCurve = .continuous
                tile.layer.borderWidth = 1.0
                tile.layer.borderColor = FundSurfaceTheme.sectorTileBorder(for: s.changePercent, maxAbsPercent: maxAbs)
                    .resolvedColor(with: traitCollection).cgColor

                let nameLbl = UILabel()
                nameLbl.text = s.name
                nameLbl.font = .systemFont(ofSize: 13, weight: .semibold)
                nameLbl.textColor = .label
                nameLbl.textAlignment = .left
                nameLbl.lineBreakMode = .byTruncatingTail

                let pctLbl = UILabel()
                pctLbl.text = MarketTheme.formatPercent(s.changePercent)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .bold)
                pctLbl.textColor = FundSurfaceTheme.changeColor(for: s.changePercent)
                pctLbl.textAlignment = .left

                let leadLbl = UILabel()
                leadLbl.text = s.leadStockName
                leadLbl.font = .systemFont(ofSize: 10.5, weight: .medium)
                leadLbl.textColor = .secondaryLabel
                leadLbl.lineBreakMode = .byTruncatingTail

                let bar = FundStrengthBarView(height: 3.5)
                bar.configure(value: s.changePercent, maxAbsValue: maxAbs)

                let v = UIStackView(arrangedSubviews: [nameLbl, pctLbl, leadLbl, bar])
                v.axis = .vertical
                v.spacing = 4
                v.setCustomSpacing(7, after: leadLbl)
                v.isUserInteractionEnabled = false
                v.translatesAutoresizingMaskIntoConstraints = false
                tile.addSubview(v)
                NSLayoutConstraint.activate([
                    v.topAnchor.constraint(equalTo: tile.topAnchor, constant: 11),
                    v.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 10),
                    v.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -10),
                    v.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -10),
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
    }

    private func filteredFunds() -> [MarketQuote] {
        switch selectedFundTab {
        case 1:
            return liveFunds.sorted { $0.changePercent > $1.changePercent }
        case 2:
            return liveFunds.sorted { lhs, rhs in
                let lb = lhs.name.contains("债") || lhs.name.contains("稳")
                let rb = rhs.name.contains("债") || rhs.name.contains("稳")
                if lb != rb { return lb && !rb }
                return abs(lhs.changePercent) < abs(rhs.changePercent)
            }
        default:
            return liveFunds
        }
    }

    private func renderFundList() {
        fundListStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let items = filteredFunds()
        for (idx, fund) in items.enumerated() {
            let navText = fund.price > 0 ? String(format: "%.4f", fund.price) : "--"
            let row = FundModernQuoteRowView(
                title: fund.name,
                subtitle: fund.code,
                seed: fund.id,
                navText: navText,
                changeText: MarketTheme.formatPercent(fund.changePercent),
                changeValue: fund.changePercent,
                badgeStyle: .solid,
                showSparkline: true,
                showDivider: idx < items.count - 1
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

    // MARK: - 网络刷新

    @objc private func handlePullRefresh() {
        fetchLiveData()
    }

    private func fetchLiveData() {
        fetchLiveFunds()
        fetchLiveSectors()
        fetchHeroIntradayCurve()
    }

    private func fetchHeroIntradayCurve() {
        guard !isFetchingHeroCurve else { return }
        isFetchingHeroCurve = true
        let sh = MarketQuote(
            id: "sh000001", code: "000001", name: "上证指数", shortName: "上证",
            kind: .index, region: .cnSH, price: 0, prevClose: 0, open: 0, high: 0, low: 0,
            change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
        )
        StockDetailService.shared.fetchIntradaySeries(for: sh, isFiveDay: false, usSession: .regular) { [weak self] res in
            guard let self else { return }
            self.isFetchingHeroCurve = false
            let closes = res.candles.map(\.close).filter { $0 > 0 }
            guard closes.count >= 2, let last = closes.last else { return }
            let ref = res.prevClose > 0 ? res.prevClose : closes[0]
            self.heroIntradayValues = closes
            self.heroIntradayPrevClose = ref
            self.heroIntradayPct = ref > 0 ? ((last - ref) / ref * 100.0) : 0
            self.heroIntradayProgress = Self.cnTradingProgressRatio()
            self.renderHero()
        }
    }

    private func fetchLiveFunds() {
        guard !isFetchingFunds else {
            refreshControl.endRefreshing()
            return
        }
        isFetchingFunds = true
        MarketService.shared.fetchLiveQuotes(for: liveFunds) { [weak self] updated in
            guard let self else { return }
            self.isFetchingFunds = false
            self.refreshControl.endRefreshing()
            if !updated.isEmpty {
                self.liveFunds = updated
                self.renderHero()
                self.renderFundList()
            }
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let offsetY = scrollView.contentOffset.y
        pinnedHeaderCoverView.alpha = max(0, min(1, offsetY / 44.0))
    }

    private func fetchLiveSectors() {
        refreshHeldFundEstimates()
        guard !isFetchingSectors else { return }
        isFetchingSectors = true
        MarketService.shared.fetchLiveSectorPerformance(byFlow: false) { [weak self] updated in
            guard let self else { return }
            self.isFetchingSectors = false
            if !updated.isEmpty {
                self.liveSectors = Array(updated.prefix(6))
                self.renderHero()
                self.renderSectorsGrid()
            }
        }
    }

    private func refreshHeldFundEstimates() {
        let holdings = MarketStore.shared.holdings
        let knownQuotes = Dictionary(
            (MarketStore.shared.watchlist + liveFunds).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for (itemId, h) in holdings where itemId.hasPrefix("fund_") && h.shares > 0 {
            let code = String(itemId.dropFirst(5))
            if MarketFundWatchlistViewController.cachedFundEstimate(for: code) != nil { continue }
            guard !fetchingEstCodes.contains(code) else { continue }
            fetchingEstCodes.insert(code)
            let q = knownQuotes[itemId]
            let nav = (q?.price ?? 0) > 0 ? q!.price : h.costPrice
            MarketFundWatchlistViewController.fetchRealTimeFundEstimate(
                code: code,
                name: q?.name ?? code,
                nav: nav
            ) { [weak self] _, _, _ in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.fetchingEstCodes.remove(code)
                    self.pendingEstRenderWorkItem?.cancel()
                    let work = DispatchWorkItem { [weak self] in
                        self?.renderHero()
                    }
                    self.pendingEstRenderWorkItem = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
                }
            }
        }
    }
}

// MARK: - 基金首页上滑渐变底板（对齐股票首页 MarketScrolledHeaderCoverView）

private final class MarketFundScrolledHeaderCoverView: UIView {
    private let skyClip = MarketSkyHeaderBackdropView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true

        skyClip.showsWeatherEffects = false
        skyClip.isFullPageMode = true
        skyClip.translatesAutoresizingMaskIntoConstraints = false
        addSubview(skyClip)
        NSLayoutConstraint.activate([
            skyClip.topAnchor.constraint(equalTo: topAnchor),
            skyClip.leadingAnchor.constraint(equalTo: leadingAnchor),
            skyClip.trailingAnchor.constraint(equalTo: trailingAnchor),
            skyClip.heightAnchor.constraint(equalToConstant: UIScreen.main.bounds.height),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc func refreshAppearance() {
        skyClip.setNeedsLayout()
    }
}

// MARK: - 基金排名（胶囊分段切换 + 前三名领奖台 + 排名 Sparkline 列表）

final class MarketFundRankingViewController: UIViewController {
    private let scrollView = UIScrollView()
    private let refreshControl = WaterDropRefreshControl()
    private let contentStack = UIStackView()
    private let segment = FundSegmentedPillsView(items: ["全市场热榜", "稳健债基", "混合偏股"], selectedIndex: 0, layoutMode: .fullWidth)
    private let podiumCard = FundCardContainerView(cornerRadius: 18, showsShadow: true)
    private let podiumStack = UIStackView()
    private let listCard = FundCardContainerView(cornerRadius: 18, showsShadow: true)
    private let listStack = UIStackView()
    private let sortBtn = UIButton(type: .system)

    private var rows: [(quote: MarketQuote, metricText: String, metricValue: Double, descText: String)] = []
    private var sortDescending = true
    private var selectedKind = 0
    private var isLoading = true
    private let skeletonStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金排名"
        view.backgroundColor = FundSurfaceTheme.pageBackground

        sortBtn.setImage(
            UIImage(systemName: "slider.horizontal.3", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)),
            for: .normal
        )
        sortBtn.tintColor = .label
        sortBtn.addTarget(self, action: #selector(toggleSortOrder), for: .touchUpInside)
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: sortBtn)

        setupLayout()
        loadBoard()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            podiumCard.refreshChrome()
            listCard.refreshChrome()
            renderBoard()
        }
    }

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.addTarget(self, action: #selector(loadBoard), for: .valueChanged)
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

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
        ])

        segment.onSelectionChanged = { [weak self] idx in
            self?.selectedKind = idx
            self?.rows = []
            self?.loadBoard()
        }
        contentStack.addArrangedSubview(segment)

        skeletonStack.axis = .vertical
        skeletonStack.spacing = 14
        for sk in SkeletonPresets.fundRankingCards() {
            skeletonStack.addArrangedSubview(sk)
        }
        contentStack.addArrangedSubview(skeletonStack)

        podiumStack.axis = .horizontal
        podiumStack.alignment = .bottom
        podiumStack.distribution = .fillEqually
        podiumStack.spacing = 10
        podiumStack.translatesAutoresizingMaskIntoConstraints = false
        podiumCard.contentContainer.addSubview(podiumStack)
        NSLayoutConstraint.activate([
            podiumStack.topAnchor.constraint(equalTo: podiumCard.contentContainer.topAnchor, constant: 16),
            podiumStack.leadingAnchor.constraint(equalTo: podiumCard.contentContainer.leadingAnchor, constant: 12),
            podiumStack.trailingAnchor.constraint(equalTo: podiumCard.contentContainer.trailingAnchor, constant: -12),
            podiumStack.bottomAnchor.constraint(equalTo: podiumCard.contentContainer.bottomAnchor, constant: -14),
        ])
        contentStack.addArrangedSubview(podiumCard)

        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.contentContainer.addSubview(listStack)
        NSLayoutConstraint.activate([
            listStack.topAnchor.constraint(equalTo: listCard.contentContainer.topAnchor, constant: 2),
            listStack.leadingAnchor.constraint(equalTo: listCard.contentContainer.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listCard.contentContainer.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listCard.contentContainer.bottomAnchor, constant: -2),
        ])
        contentStack.addArrangedSubview(listCard)
    }

    @objc private func toggleSortOrder() {
        sortDescending.toggle()
        sortBtn.tintColor = sortDescending ? .label : FundSurfaceTheme.accentColor
        renderBoard()
    }

    @objc private func loadBoard() {
        let kind = selectedKind
        if rows.isEmpty {
            isLoading = true
            renderBoard()
        }
        MarketService.shared.fetchLiveFundRankingBoard(kind: kind) { [weak self] list in
            guard let self, self.selectedKind == kind else { return }
            self.refreshControl.endRefreshing()
            self.isLoading = false
            self.rows = list
            self.renderBoard()
        }
    }

    private func renderBoard() {
        podiumStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let displayRows = sortDescending
            ? rows.sorted { $0.metricValue > $1.metricValue }
            : rows.sorted { $0.metricValue < $1.metricValue }

        if displayRows.isEmpty {
            podiumCard.isHidden = true
            if isLoading {
                listCard.isHidden = true
                skeletonStack.isHidden = false
                return
            }
            skeletonStack.isHidden = true
            listCard.isHidden = false
            let empty = UILabel()
            empty.text = "暂无实时基金排行数据"
            empty.font = .systemFont(ofSize: 13.5)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            let wrap = UIView()
            empty.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(empty)
            NSLayoutConstraint.activate([
                empty.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 32),
                empty.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -32),
                empty.centerXAnchor.constraint(equalTo: wrap.centerXAnchor),
            ])
            listStack.addArrangedSubview(wrap)
            return
        }
        skeletonStack.isHidden = true

        // 前三名领奖台（排列顺序：2 - 1 - 3）
        podiumCard.isHidden = displayRows.count < 3
        if displayRows.count >= 3 {
            let order = [(rank: 2, idx: 1), (rank: 1, idx: 0), (rank: 3, idx: 2)]
            for entry in order {
                let item = displayRows[entry.idx]
                podiumStack.addArrangedSubview(makePodiumItem(rank: entry.rank, item: item))
            }
        }

        let restStart = displayRows.count >= 3 ? 3 : 0
        let rest = Array(displayRows.dropFirst(restStart))
        listCard.isHidden = rest.isEmpty
        for (offset, item) in rest.enumerated() {
            let rank = restStart + offset + 1
            let shortType = Self.extractTypeTag(from: item.descText)
            let row = FundModernQuoteRowView(
                rank: rank,
                title: item.quote.name,
                subtitle: item.quote.code,
                tagText: shortType,
                seed: item.quote.id,
                navText: nil,
                changeText: item.metricText,
                changeValue: item.metricValue,
                badgeStyle: .solid,
                showSparkline: true,
                showDivider: offset < rest.count - 1
            )
            row.onTap = { [weak self] in
                MarketStore.shared.recordFundBrowse(item.quote)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: item.quote), animated: true)
            }
            listStack.addArrangedSubview(row)
        }
    }

    private func makePodiumItem(
        rank: Int,
        item: (quote: MarketQuote, metricText: String, metricValue: Double, descText: String)
    ) -> UIControl {
        let tile = UIControl()
        let accent = FundSurfaceTheme.rankAccentColor(for: rank)
        tile.backgroundColor = rank == 1
            ? UIColor { tc in accent.withAlphaComponent(tc.userInterfaceStyle == .dark ? 0.14 : 0.08) }
            : FundSurfaceTheme.subtleFill
        tile.layer.cornerRadius = 14
        tile.layer.cornerCurve = .continuous
        tile.layer.borderWidth = 1.0
        tile.layer.borderColor = (rank == 1 ? accent.withAlphaComponent(0.36) : FundSurfaceTheme.cardBorder)
            .resolvedColor(with: traitCollection).cgColor

        let crownIcon = UIImageView(image: UIImage(
            systemName: rank == 1 ? "crown.fill" : "medal.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: rank == 1 ? 18 : 15, weight: .bold)
        ))
        crownIcon.tintColor = accent
        crownIcon.contentMode = .scaleAspectFit

        let rankPill = UILabel()
        rankPill.text = "TOP \(rank)"
        rankPill.font = .monospacedDigitSystemFont(ofSize: 9.5, weight: .bold)
        rankPill.textColor = accent

        let nameLbl = UILabel()
        nameLbl.text = item.quote.name
        nameLbl.font = .systemFont(ofSize: rank == 1 ? 12.5 : 11.5, weight: .semibold)
        nameLbl.textColor = .label
        nameLbl.textAlignment = .center
        nameLbl.numberOfLines = 2

        let pctLbl = UILabel()
        pctLbl.text = item.metricText
        pctLbl.font = .monospacedDigitSystemFont(ofSize: rank == 1 ? 15.5 : 13.5, weight: .bold)
        pctLbl.textColor = FundSurfaceTheme.changeColor(for: item.metricValue)
        pctLbl.textAlignment = .center

        let col = UIStackView(arrangedSubviews: [crownIcon, rankPill, nameLbl, pctLbl])
        col.axis = .vertical
        col.alignment = .center
        col.spacing = 4
        col.setCustomSpacing(7, after: rankPill)
        col.isUserInteractionEnabled = false
        col.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(col)

        let topPad: CGFloat = rank == 1 ? 16 : 12
        let bottomPad: CGFloat = rank == 1 ? 16 : 12
        let minHeight: CGFloat = rank == 1 ? 132 : 112
        NSLayoutConstraint.activate([
            tile.heightAnchor.constraint(greaterThanOrEqualToConstant: minHeight),
            col.topAnchor.constraint(equalTo: tile.topAnchor, constant: topPad),
            col.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
            col.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
            col.bottomAnchor.constraint(lessThanOrEqualTo: tile.bottomAnchor, constant: -bottomPad),
            col.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
        ])

        tile.addAction(UIAction { [weak self] _ in
            MarketStore.shared.recordFundBrowse(item.quote)
            self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: item.quote), animated: true)
        }, for: .touchUpInside)
        return tile
    }

    private static func extractTypeTag(from desc: String) -> String? {
        if desc.contains("债") { return "债基" }
        if desc.contains("QDII") || desc.contains("海外") { return "QDII" }
        if desc.contains("指数") || desc.contains("定投") { return "指数" }
        if desc.contains("混合") || desc.contains("绩优") { return "混合" }
        return nil
    }
}

// MARK: - 热门板块（板块情绪总览 + 双列热门卡 + 热度进度列表）

final class MarketFundHotSectorsViewController: UIViewController {
    private let scrollView = UIScrollView()
    private let refreshControl = WaterDropRefreshControl()
    private let contentStack = UIStackView()

    private let sortButton = UIButton(type: .system)
    private let overviewCard = FundCardContainerView(cornerRadius: 18, showsShadow: true)
    private let leadThemeLabel = UILabel()
    private let inflowPillLabel = UILabel()
    private let inflowPill = UIView()
    private let breadthBar = FundBreadthBarView(height: 8)
    private let breadthTextLabel = UILabel()

    private let featuredRow = UIStackView()
    private let listCard = FundCardContainerView(cornerRadius: 18, showsShadow: true)
    private let listStack = UIStackView()
    private let skeletonStack = UIStackView()

    private var sectors: [MarketSector] = []
    private var sortByFlow = false
    private var isLoading = true

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "热门板块"
        view.backgroundColor = FundSurfaceTheme.pageBackground

        sortButton.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        sortButton.layer.cornerRadius = 13
        sortButton.layer.borderWidth = 1.0
        sortButton.applyContentInsets(UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10))
        sortButton.addTarget(self, action: #selector(toggleSort), for: .touchUpInside)
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: sortButton)
        updateSortButtonStyle()

        setupLayout()
        renderContent()
        loadLiveSectors()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            overviewCard.refreshChrome()
            listCard.refreshChrome()
            updateSortButtonStyle()
            renderContent()
        }
    }

    private func updateSortButtonStyle() {
        sortButton.setTitle(sortByFlow ? "按资金" : "按涨幅", for: .normal)
        sortButton.backgroundColor = FundSurfaceTheme.accentSoftBackground
        sortButton.applyForegroundColor(FundSurfaceTheme.accentColor)
        sortButton.layer.borderColor = FundSurfaceTheme.accentBorderColor.resolvedColor(with: traitCollection).cgColor
    }

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.addTarget(self, action: #selector(loadLiveSectors), for: .valueChanged)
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

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 12),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
        ])

        // 0. 卡片骨架加载态（与股票页面保持一致）
        skeletonStack.axis = .vertical
        skeletonStack.spacing = 14
        for sk in SkeletonPresets.hotSectorsCards() {
            skeletonStack.addArrangedSubview(sk)
        }
        contentStack.addArrangedSubview(skeletonStack)

        // 1. 板块情绪总览卡
        leadThemeLabel.font = .systemFont(ofSize: 14, weight: .bold)
        leadThemeLabel.textColor = .label

        inflowPill.layer.cornerRadius = 10
        inflowPillLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        inflowPillLabel.translatesAutoresizingMaskIntoConstraints = false
        inflowPill.addSubview(inflowPillLabel)
        NSLayoutConstraint.activate([
            inflowPillLabel.topAnchor.constraint(equalTo: inflowPill.topAnchor, constant: 4),
            inflowPillLabel.bottomAnchor.constraint(equalTo: inflowPill.bottomAnchor, constant: -4),
            inflowPillLabel.leadingAnchor.constraint(equalTo: inflowPill.leadingAnchor, constant: 9),
            inflowPillLabel.trailingAnchor.constraint(equalTo: inflowPill.trailingAnchor, constant: -9),
        ])

        let topRow = UIStackView(arrangedSubviews: [leadThemeLabel, UIView(), inflowPill])
        topRow.axis = .horizontal
        topRow.alignment = .center

        breadthTextLabel.font = .systemFont(ofSize: 12, weight: .medium)
        breadthTextLabel.textColor = .secondaryLabel

        let ovStack = UIStackView(arrangedSubviews: [topRow, breadthBar, breadthTextLabel])
        ovStack.axis = .vertical
        ovStack.spacing = 10
        ovStack.translatesAutoresizingMaskIntoConstraints = false
        overviewCard.contentContainer.addSubview(ovStack)
        NSLayoutConstraint.activate([
            ovStack.topAnchor.constraint(equalTo: overviewCard.contentContainer.topAnchor, constant: 14),
            ovStack.leadingAnchor.constraint(equalTo: overviewCard.contentContainer.leadingAnchor, constant: 14),
            ovStack.trailingAnchor.constraint(equalTo: overviewCard.contentContainer.trailingAnchor, constant: -14),
            ovStack.bottomAnchor.constraint(equalTo: overviewCard.contentContainer.bottomAnchor, constant: -14),
        ])
        contentStack.addArrangedSubview(overviewCard)

        // 2. 双列精选热门板块卡片
        featuredRow.axis = .horizontal
        featuredRow.distribution = .fillEqually
        featuredRow.spacing = 10
        contentStack.addArrangedSubview(featuredRow)

        // 3. 其余板块热度列表
        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.contentContainer.addSubview(listStack)
        NSLayoutConstraint.activate([
            listStack.topAnchor.constraint(equalTo: listCard.contentContainer.topAnchor, constant: 2),
            listStack.leadingAnchor.constraint(equalTo: listCard.contentContainer.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listCard.contentContainer.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listCard.contentContainer.bottomAnchor, constant: -2),
        ])
        contentStack.addArrangedSubview(listCard)
    }

    @objc private func toggleSort() {
        sortByFlow.toggle()
        updateSortButtonStyle()
        loadLiveSectors()
    }

    @objc private func loadLiveSectors() {
        let byFlow = sortByFlow
        if sectors.isEmpty {
            isLoading = true
            renderContent()
        }
        MarketService.shared.fetchLiveSectorPerformance(byFlow: byFlow) { [weak self] live in
            guard let self, self.sortByFlow == byFlow else { return }
            self.refreshControl.endRefreshing()
            self.isLoading = false
            if !live.isEmpty {
                self.sectors = live
            } else if self.sectors.isEmpty {
                self.sectors = MarketService.shared.sectors(for: .fund)
            }
            self.renderContent()
        }
    }

    private func renderContent() {
        if sectors.isEmpty, isLoading {
            skeletonStack.isHidden = false
            overviewCard.isHidden = true
            featuredRow.isHidden = true
            listCard.isHidden = true
            return
        }
        skeletonStack.isHidden = true
        overviewCard.isHidden = false
        featuredRow.isHidden = false

        let sorted = sortByFlow
            ? sectors.sorted { $0.mainNetInflowYi > $1.mainNetInflowYi }
            : sectors.sorted { $0.changePercent > $1.changePercent }
        guard let top = sorted.first else { return }

        let upCount = sorted.filter { $0.changePercent > 0.0001 }.count
        let downCount = sorted.filter { $0.changePercent < -0.0001 }.count
        let totalInflow = sorted.map(\.mainNetInflowYi).reduce(0, +)
        let inflowColor = FundSurfaceTheme.changeColor(for: totalInflow)

        leadThemeLabel.text = "领涨主线：\(top.name)"
        inflowPillLabel.text = "主力净流入 \(MarketTheme.formatSigned(totalInflow, decimals: 1))亿"
        inflowPillLabel.textColor = inflowColor
        inflowPill.backgroundColor = inflowColor.withAlphaComponent(traitCollection.userInterfaceStyle == .dark ? 0.20 : 0.11)
        breadthBar.configure(upCount: upCount, downCount: downCount)
        breadthTextLabel.text = "\(upCount)板块上涨 · \(downCount)板块下跌"

        let maxAbs = max(1.0, sorted.map { abs($0.changePercent) }.max() ?? 3.5)

        // 双列精选前 2 名板块
        featuredRow.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for sector in sorted.prefix(2) {
            featuredRow.addArrangedSubview(makeFeaturedSectorCard(sector, maxAbs: maxAbs))
        }

        // 列表渲染其余板块
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let rest = Array(sorted.dropFirst(2))
        listCard.isHidden = rest.isEmpty
        for (idx, s) in rest.enumerated() {
            listStack.addArrangedSubview(makeSectorListRow(s, maxAbs: maxAbs, showDivider: idx < rest.count - 1))
        }
    }

    private func makeFeaturedSectorCard(_ sector: MarketSector, maxAbs: Double) -> UIControl {
        let tile = UIControl()
        tile.backgroundColor = FundSurfaceTheme.sectorTileBackground(for: sector.changePercent, maxAbsPercent: maxAbs)
        tile.layer.cornerRadius = 16
        tile.layer.cornerCurve = .continuous
        tile.layer.borderWidth = 1.0
        tile.layer.borderColor = FundSurfaceTheme.sectorTileBorder(for: sector.changePercent, maxAbsPercent: maxAbs)
            .resolvedColor(with: traitCollection).cgColor

        let nameLbl = UILabel()
        nameLbl.text = sector.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .bold)
        nameLbl.textColor = .label

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(sector.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 22, weight: .heavy)
        pctLbl.textColor = FundSurfaceTheme.changeColor(for: sector.changePercent)

        let leadPill = UILabel()
        leadPill.text = " 领涨 \(sector.leadStockName) "
        leadPill.font = .systemFont(ofSize: 11, weight: .medium)
        leadPill.textColor = .secondaryLabel
        leadPill.backgroundColor = FundSurfaceTheme.cardBackground.withAlphaComponent(traitCollection.userInterfaceStyle == .dark ? 0.55 : 0.72)
        leadPill.layer.cornerRadius = 6
        leadPill.clipsToBounds = true
        leadPill.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let leadRow = UIStackView(arrangedSubviews: [leadPill, UIView()])
        leadRow.axis = .horizontal

        let bar = FundStrengthBarView(height: 4)
        bar.configure(value: sector.changePercent, maxAbsValue: maxAbs)

        let col = UIStackView(arrangedSubviews: [nameLbl, pctLbl, leadRow, bar])
        col.axis = .vertical
        col.spacing = 6
        col.setCustomSpacing(10, after: leadRow)
        col.isUserInteractionEnabled = false
        col.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(col)
        NSLayoutConstraint.activate([
            col.topAnchor.constraint(equalTo: tile.topAnchor, constant: 14),
            col.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 14),
            col.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -14),
            col.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -13),
        ])

        tile.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketSectorDetailViewController(sector: sector), animated: true)
        }, for: .touchUpInside)
        return tile
    }

    private func makeSectorListRow(_ sector: MarketSector, maxAbs: Double, showDivider: Bool) -> UIControl {
        let row = UIControl()
        row.backgroundColor = .clear

        // 严格固定列布局：右起涨跌胶囊 74×27 -> 间距 12 -> 热度条 72 -> 间距 10 -> 左侧名称自动截断
        let badge = FundPillBadgeView(style: .solid, fixedWidth: 74, fontSize: 13, height: 27)
        badge.configure(text: MarketTheme.formatPercent(sector.changePercent), value: sector.changePercent, style: .solid)
        badge.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(badge)

        let bar = FundStrengthBarView(height: 6)
        bar.configure(value: sector.changePercent, maxAbsValue: maxAbs)
        bar.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(bar)

        let nameLbl = UILabel()
        nameLbl.text = sector.name
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .semibold)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        let leadLbl = UILabel()
        leadLbl.text = sector.leadStockName
        leadLbl.font = .systemFont(ofSize: 11.5, weight: .medium)
        leadLbl.textColor = .secondaryLabel
        leadLbl.lineBreakMode = .byTruncatingTail
        let leftCol = UIStackView(arrangedSubviews: [nameLbl, leadLbl])
        leftCol.axis = .vertical
        leftCol.spacing = 3
        leftCol.isUserInteractionEnabled = false
        leftCol.setContentHuggingPriority(.defaultLow, for: .horizontal)
        leftCol.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        leftCol.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(leftCol)

        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 56),
            badge.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            badge.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            bar.trailingAnchor.constraint(equalTo: badge.leadingAnchor, constant: -12),
            bar.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            bar.widthAnchor.constraint(equalToConstant: 72),

            leftCol.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            leftCol.trailingAnchor.constraint(lessThanOrEqualTo: bar.leadingAnchor, constant: -10),
            leftCol.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            leftCol.topAnchor.constraint(greaterThanOrEqualTo: row.topAnchor, constant: 10),
            leftCol.bottomAnchor.constraint(lessThanOrEqualTo: row.bottomAnchor, constant: -10),
        ])

        if showDivider {
            let sep = UIView()
            sep.backgroundColor = FundSurfaceTheme.divider
            sep.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(sep)
            NSLayoutConstraint.activate([
                sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            ])
        }

        row.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketSectorDetailViewController(sector: sector), animated: true)
        }, for: .touchUpInside)
        return row
    }
}
