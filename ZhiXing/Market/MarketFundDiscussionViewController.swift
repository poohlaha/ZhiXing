//
//  MarketFundDiscussionViewController.swift
//  ZhiXing
//
//  基金讨论区（列表页 + 帖子详情 & 评论区 + 全屏多图缩放浏览器）
//  全面兼容浅色、深色、液态玻璃与 5 套行情背景预设
//

import UIKit

// MARK: - 轻量图片异步加载与内存缓存

private final class DiscussionImageLoader {
    static let shared = DiscussionImageLoader()
    private let cache = NSCache<NSString, UIImage>()

    func cachedImage(for urlString: String) -> UIImage? {
        cache.object(forKey: urlString as NSString)
    }

    func load(urlString: String, completion: @escaping (UIImage?) -> Void) {
        if let hit = cache.object(forKey: urlString as NSString) {
            completion(hit)
            return
        }
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            let img = data.flatMap(UIImage.init(data:))
            if let img { self?.cache.setObject(img, forKey: urlString as NSString) }
            DispatchQueue.main.async { completion(img) }
        }.resume()
    }
}

private enum DiscussionUI {
    /// 与设计稿一致的层次感通透卡片底色（浅色半白 66% / 深色 8% / 玻璃态 40%）
    static var cardBg: UIColor {
        UIColor { trait in
            if AppGlassTheme.isEnabled {
                return trait.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.09)
                    : UIColor.white.withAlphaComponent(0.42)
            }
            return trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.white.withAlphaComponent(0.68)
        }
    }

    static var cardBorder: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.14)
                : UIColor.white.withAlphaComponent(0.86)
        }
    }

    static func styleCard(_ v: UIView, radius: CGFloat = 18) {
        v.backgroundColor = cardBg
        v.layer.cornerRadius = radius
        v.layer.cornerCurve = .continuous
        v.layer.borderWidth = 0.5
        v.layer.borderColor = cardBorder.cgColor
        v.layer.shadowColor = UIColor.black.cgColor
        v.layer.shadowOpacity = 0.045
        v.layer.shadowRadius = 12
        v.layer.shadowOffset = CGSize(width: 0, height: 4)
    }

    static var hairlineColor: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.black.withAlphaComponent(0.06)
        }
    }

    static var subtleFill: UIColor {
        UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.06)
                : UIColor.black.withAlphaComponent(0.04)
        }
    }

    static func makeAlipayNavPill(target: Any?, action: Selector) -> UIControl {
        let btn = UIControl()
        btn.backgroundColor = StockDetailUI.translucentCardBg
        btn.layer.cornerRadius = 14
        btn.layer.cornerCurve = .continuous
        btn.layer.borderWidth = 0.5
        btn.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.addTarget(target, action: action, for: .touchUpInside)

        let badge = UILabel()
        badge.text = "支"
        badge.font = .systemFont(ofSize: 10, weight: .heavy)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = UIColor(red: 0.086, green: 0.467, blue: 1.0, alpha: 1)
        badge.layer.cornerRadius = 4.5
        badge.clipsToBounds = true
        badge.isUserInteractionEnabled = false
        badge.translatesAutoresizingMaskIntoConstraints = false

        let text = UILabel()
        text.text = "支付宝"
        text.font = .systemFont(ofSize: 11.5, weight: .semibold)
        text.textColor = .label
        text.isUserInteractionEnabled = false
        text.translatesAutoresizingMaskIntoConstraints = false

        btn.addSubview(badge)
        btn.addSubview(text)
        NSLayoutConstraint.activate([
            btn.heightAnchor.constraint(equalToConstant: 28),
            badge.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 6),
            badge.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
            badge.widthAnchor.constraint(equalToConstant: 16),
            badge.heightAnchor.constraint(equalToConstant: 16),
            text.leadingAnchor.constraint(equalTo: badge.trailingAnchor, constant: 4),
            text.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -9),
            text.centerYAnchor.constraint(equalTo: btn.centerYAnchor),
        ])
        return btn
    }

    static func makeAvatar(name: String, urlString: String?, size: CGFloat) -> UIView {
        let palette: [UIColor] = [
            UIColor(red: 0.94, green: 0.45, blue: 0.25, alpha: 1),
            UIColor(red: 0.42, green: 0.36, blue: 0.88, alpha: 1),
            UIColor(red: 0.14, green: 0.65, blue: 0.56, alpha: 1),
            UIColor(red: 0.88, green: 0.32, blue: 0.52, alpha: 1),
            UIColor(red: 0.22, green: 0.52, blue: 0.92, alpha: 1),
        ]
        let color = palette[abs(name.hashValue) % palette.count]

        let box = UIView()
        box.backgroundColor = color
        box.layer.cornerRadius = size / 2
        box.clipsToBounds = true
        box.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            box.widthAnchor.constraint(equalToConstant: size),
            box.heightAnchor.constraint(equalToConstant: size),
        ])

        let lbl = UILabel()
        lbl.text = String(name.prefix(1))
        lbl.font = .systemFont(ofSize: size * 0.42, weight: .bold)
        lbl.textColor = .white
        lbl.textAlignment = .center
        lbl.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            lbl.centerYAnchor.constraint(equalTo: box.centerYAnchor),
        ])

        if let urlString, !urlString.isEmpty {
            let iv = UIImageView()
            iv.contentMode = .scaleAspectFill
            iv.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(iv)
            NSLayoutConstraint.activate([
                iv.topAnchor.constraint(equalTo: box.topAnchor),
                iv.leadingAnchor.constraint(equalTo: box.leadingAnchor),
                iv.trailingAnchor.constraint(equalTo: box.trailingAnchor),
                iv.bottomAnchor.constraint(equalTo: box.bottomAnchor),
            ])
            DiscussionImageLoader.shared.load(urlString: urlString) { [weak iv, weak lbl] img in
                guard let img else { return }
                iv?.image = img
                lbl?.isHidden = true
            }
        }
        return box
    }

    static func makeDisabledBottomBar(placeholder: String) -> UIView {
        let bar = UIView()
        bar.backgroundColor = .clear
        bar.translatesAutoresizingMaskIntoConstraints = false

        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
        blur.contentView.backgroundColor = StockDetailUI.translucentCardBg
        blur.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(blur)

        let topLine = UIView()
        topLine.backgroundColor = hairlineColor
        topLine.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(topLine)

        let pill = UIView()
        pill.backgroundColor = subtleFill
        pill.layer.cornerRadius = 19
        pill.layer.cornerCurve = .continuous
        pill.alpha = 0.72
        pill.isUserInteractionEnabled = false
        pill.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(
            systemName: "ellipsis.bubble",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        ))
        icon.tintColor = .tertiaryLabel
        icon.translatesAutoresizingMaskIntoConstraints = false

        let lbl = UILabel()
        lbl.text = placeholder
        lbl.font = .systemFont(ofSize: 13.5, weight: .regular)
        lbl.textColor = .tertiaryLabel
        lbl.translatesAutoresizingMaskIntoConstraints = false

        pill.addSubview(icon)
        pill.addSubview(lbl)
        bar.addSubview(pill)

        NSLayoutConstraint.activate([
            blur.topAnchor.constraint(equalTo: bar.topAnchor),
            blur.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            blur.bottomAnchor.constraint(equalTo: bar.bottomAnchor),

            topLine.topAnchor.constraint(equalTo: bar.topAnchor),
            topLine.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            topLine.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            topLine.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            pill.topAnchor.constraint(equalTo: bar.topAnchor, constant: 10),
            pill.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 14),
            pill.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -14),
            pill.heightAnchor.constraint(equalToConstant: 38),
            pill.bottomAnchor.constraint(equalTo: bar.safeAreaLayoutGuide.bottomAnchor, constant: -8),

            icon.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 14),
            icon.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
            lbl.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            lbl.centerYAnchor.constraint(equalTo: pill.centerYAnchor),
        ])
        return bar
    }
}

// MARK: - 页面 1：基金讨论区列表页

final class MarketFundDiscussionViewController: UIViewController, UIScrollViewDelegate {
    private let bundle: FundDetailBundle
    private let liveEstPct: Double?

    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let scrollView = UIScrollView()
    private let refreshControl = WaterDropRefreshControl()
    private let contentStack = UIStackView()
    private let tabBar = ZXCapsuleTabBar(items: FundDiscussionTab.allCases.map(\.title))
    private let feedStack = UIStackView()
    private let loadingSpinner = UIActivityIndicatorView(style: .medium)
    private let scrollTopBtn = UIControl()
    private var isScrollTopVisible = false

    private let heroPctLbl = UILabel()
    private let heroMetaLbl = UILabel()
    private let heroTrendIcon = UIImageView()
    private var heroGlowView: HeroTrendGlowView?

    private var activeTab: FundDiscussionTab = .recommended
    private var postsByTab: [FundDiscussionTab: [FundDiscussionPost]] = [:]
    private var isFetching = false

    init(bundle: FundDetailBundle, liveEstPct: Double? = nil) {
        self.bundle = bundle
        self.liveEstPct = liveEstPct
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "讨论区"
        view.backgroundColor = FundSurfaceTheme.pageBackground

        // 全屏柔和行情背景（跟随「我的 → 行情背景」）
        skyBackdropView.showsWeatherEffects = false
        skyBackdropView.isFullPageMode = true
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(skyBackdropView, at: 0)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        let navApp = UINavigationBarAppearance()
        navApp.configureWithTransparentBackground()
        navigationItem.standardAppearance = navApp
        navigationItem.scrollEdgeAppearance = navApp

        let alipayPill = DiscussionUI.makeAlipayNavPill(target: self, action: #selector(jumpToAlipayTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: alipayPill)

        setupLayout()
        fetchLatestNavForHero()
        fetchTabData(for: activeTab)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupLayout() {
        let bottomBar = DiscussionUI.makeDisabledBottomBar(placeholder: "和持有人一起聊聊~")
        view.addSubview(bottomBar)

        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.delegate = self
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshControl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        scrollView.refreshControl = refreshControl
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 6),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 1. 顶部精简基金讨论区信息卡（不含「相关讨论区」）
        contentStack.addArrangedSubview(buildHeroCard())

        // 2. 推荐 / 最新 / 基金经理 胶囊 Tab 栏
        tabBar.onSelectionChanged = { [weak self] idx in
            guard let self, let tab = FundDiscussionTab(rawValue: idx) else { return }
            self.activeTab = tab
            if self.postsByTab[tab] != nil {
                self.renderFeed()
            } else {
                self.fetchTabData(for: tab)
            }
        }
        contentStack.addArrangedSubview(tabBar)

        // 3. 帖子列表容器
        feedStack.axis = .vertical
        feedStack.spacing = 10
        contentStack.addArrangedSubview(feedStack)

        loadingSpinner.hidesWhenStopped = true
        loadingSpinner.color = AppTheme.primaryColor
        loadingSpinner.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingSpinner)
        NSLayoutConstraint.activate([
            loadingSpinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            loadingSpinner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 40),
        ])

        setupScrollTopButton(above: bottomBar)
    }

    private func setupScrollTopButton(above bottomBar: UIView) {
        scrollTopBtn.alpha = 0
        scrollTopBtn.isHidden = true
        scrollTopBtn.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.88)
        scrollTopBtn.layer.cornerRadius = 21
        scrollTopBtn.layer.borderWidth = 0.5
        scrollTopBtn.layer.borderColor = UIColor.white.withAlphaComponent(0.32).cgColor
        scrollTopBtn.layer.shadowColor = AppTheme.primaryColor.cgColor
        scrollTopBtn.layer.shadowOpacity = 0.28
        scrollTopBtn.layer.shadowRadius = 10
        scrollTopBtn.layer.shadowOffset = CGSize(width: 0, height: 4)
        scrollTopBtn.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(
            systemName: "arrow.up",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
        ))
        icon.tintColor = .white
        icon.isUserInteractionEnabled = false
        icon.translatesAutoresizingMaskIntoConstraints = false
        scrollTopBtn.addSubview(icon)
        scrollTopBtn.addTarget(self, action: #selector(scrollBackToTabs), for: .touchUpInside)
        view.addSubview(scrollTopBtn)

        NSLayoutConstraint.activate([
            scrollTopBtn.widthAnchor.constraint(equalToConstant: 42),
            scrollTopBtn.heightAnchor.constraint(equalToConstant: 42),
            scrollTopBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            scrollTopBtn.bottomAnchor.constraint(equalTo: bottomBar.topAnchor, constant: -16),
            icon.centerXAnchor.constraint(equalTo: scrollTopBtn.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: scrollTopBtn.centerYAnchor),
        ])
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === self.scrollView else { return }
        let shouldShow = scrollView.contentOffset.y > 260
        guard shouldShow != isScrollTopVisible else { return }
        isScrollTopVisible = shouldShow
        if shouldShow {
            scrollTopBtn.isHidden = false
            scrollTopBtn.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut]) {
                self.scrollTopBtn.alpha = 1
                self.scrollTopBtn.transform = .identity
            }
        } else {
            UIView.animate(withDuration: 0.18, animations: {
                self.scrollTopBtn.alpha = 0
                self.scrollTopBtn.transform = CGAffineTransform(scaleX: 0.85, y: 0.85)
            }) { _ in
                if !self.isScrollTopVisible { self.scrollTopBtn.isHidden = true }
            }
        }
    }

    @objc private func scrollBackToTabs() {
        let tabFrameInScroll = tabBar.convert(tabBar.bounds, to: scrollView)
        let targetY = max(0, tabFrameInScroll.minY - 8)
        scrollView.setContentOffset(CGPoint(x: 0, y: targetY), animated: true)
    }

    private func buildHeroCard() -> UIView {
        let card = UIView()
        DiscussionUI.styleCard(card, radius: 18)

        let innerClip = UIView()
        innerClip.layer.cornerRadius = 18
        innerClip.layer.cornerCurve = .continuous
        innerClip.clipsToBounds = true
        innerClip.isUserInteractionEnabled = false
        innerClip.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(innerClip)
        NSLayoutConstraint.activate([
            innerClip.topAnchor.constraint(equalTo: card.topAnchor),
            innerClip.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            innerClip.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            innerClip.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        let initialPct: Double = {
            if abs(bundle.quote.changePercent) > 0.0001 { return bundle.quote.changePercent }
            if let first = bundle.navRows.first {
                if abs(first.dayChangePct) > 0.0001 { return first.dayChangePct }
                if bundle.navRows.count >= 2, bundle.navRows[1].unitNav > 0 {
                    return (first.unitNav - bundle.navRows[1].unitNav) / bundle.navRows[1].unitNav * 100.0
                }
            }
            return bundle.quote.changePercent
        }()
        let initialDate: String = {
            if let d = bundle.navRows.first?.date, d.count >= 10 {
                return String(d.dropFirst(5).prefix(5))
            }
            return bundle.navDateText
        }()
        let pctColor = MarketTheme.changeColor(for: initialPct)

        // 顶部支付宝风格柔和趋势渐变背景 + 立体渐变趋势箭头与星芒装饰
        let glowView = HeroTrendGlowView(tintColor: pctColor, isUp: initialPct >= 0)
        glowView.translatesAutoresizingMaskIntoConstraints = false
        innerClip.addSubview(glowView)
        heroGlowView = glowView

        NSLayoutConstraint.activate([
            glowView.topAnchor.constraint(equalTo: innerClip.topAnchor),
            glowView.leadingAnchor.constraint(equalTo: innerClip.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: innerClip.trailingAnchor),
            glowView.bottomAnchor.constraint(equalTo: innerClip.bottomAnchor),
        ])

        let titleLbl = UILabel()
        titleLbl.text = "\(bundle.quote.name) 讨论区"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.numberOfLines = 2

        heroPctLbl.font = .monospacedDigitSystemFont(ofSize: 21, weight: .heavy)
        heroMetaLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        heroMetaLbl.textColor = .secondaryLabel
        updateHeroDisplay(pct: initialPct, dateShort: initialDate)

        let metricRow = UIStackView(arrangedSubviews: [heroPctLbl, heroMetaLbl])
        metricRow.axis = .horizontal
        metricRow.alignment = .lastBaseline
        metricRow.spacing = 8

        if let est = liveEstPct {
            let estPill = UILabel()
            estPill.text = "  估值 \(MarketTheme.formatPercent(est))  "
            estPill.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
            let ec = MarketTheme.changeColor(for: est)
            estPill.textColor = ec
            estPill.backgroundColor = ec.withAlphaComponent(0.10)
            estPill.layer.cornerRadius = 8
            estPill.clipsToBounds = true
            estPill.heightAnchor.constraint(equalToConstant: 20).isActive = true
            metricRow.addArrangedSubview(estPill)
        }
        metricRow.addArrangedSubview(UIView())

        let stack = UIStackView(arrangedSubviews: [titleLbl, metricRow])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(greaterThanOrEqualToConstant: 106),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -90),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])
        return card
    }

    private func updateHeroDisplay(pct: Double, dateShort: String) {
        let pctColor = MarketTheme.changeColor(for: pct)
        heroPctLbl.text = MarketTheme.formatPercent(pct)
        heroPctLbl.textColor = pctColor
        let dateStr = dateShort.isEmpty ? "" : "\(dateShort)更新 · "
        heroMetaLbl.text = "\(dateStr)\(bundle.quote.code)"
        heroGlowView?.updateTrend(tintColor: pctColor, isUp: pct >= 0)
    }

    /// 实时拉取该基金最新净值与昨日真实日涨跌幅，避免从缓存/快速点击进入时顶部显示 0.00% 或过期日期
    private func fetchLatestNavForHero() {
        MarketService.shared.fetchFundNavHistoryPage(code: bundle.quote.code, page: 1, pageSize: 2) { [weak self] rows, _ in
            guard let self, let first = rows.first else { return }
            var pct = first.dayChangePct
            if abs(pct) < 0.0001, rows.count >= 2, rows[1].unitNav > 0 {
                pct = (first.unitNav - rows[1].unitNav) / rows[1].unitNav * 100.0
            }
            let shortDate = first.date.count >= 10 ? String(first.date.dropFirst(5).prefix(5)) : first.date
            self.updateHeroDisplay(pct: pct, dateShort: shortDate)
        }
    }

    @objc private func handlePullRefresh() {
        fetchLatestNavForHero()
        fetchTabData(for: activeTab)
    }

    private func fetchTabData(for tab: FundDiscussionTab) {
        guard !isFetching else { return }
        isFetching = true
        if postsByTab[tab] == nil {
            loadingSpinner.startAnimating()
        }
        let mgrNames = bundle.currentManagers.map(\.name)
        FundDiscussionService.shared.fetchPosts(
            fundCode: bundle.quote.code,
            fundName: bundle.quote.name,
            tab: tab,
            managerNames: mgrNames
        ) { [weak self] posts in
            guard let self else { return }
            self.isFetching = false
            self.loadingSpinner.stopAnimating()
            self.refreshControl.endRefreshing()
            self.postsByTab[tab] = posts
            if let firstNormal = posts.first(where: { !$0.isPinned }) ?? posts.first {
                FundDiscussionReadStore.shared.markSeen(fundCode: self.bundle.quote.code, latestPostId: firstNormal.id)
            }
            if self.activeTab == tab {
                self.renderFeed()
            }
        }
    }

    private func renderFeed() {
        feedStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let posts = postsByTab[activeTab] ?? []

        // 「基金经理」Tab 顶部：可点击的现任基金经理入口卡（直达 FundManagerDetailViewController）
        if activeTab == .manager, let mgr = bundle.currentManagers.first {
            feedStack.addArrangedSubview(buildManagerEntryBanner(mgr))
        }

        // 「推荐」Tab 顶部：若有置顶帖则先展示置顶条
        if activeTab == .recommended, let pinned = posts.first(where: \.isPinned) {
            feedStack.addArrangedSubview(buildPinnedStrip(post: pinned, allPosts: posts))
        }

        let normalPosts = activeTab == .recommended ? posts.filter { !$0.isPinned } : posts
        if normalPosts.isEmpty {
            feedStack.addArrangedSubview(buildEmptyCard())
            return
        }

        for post in normalPosts {
            feedStack.addArrangedSubview(buildPostCard(post, allPosts: posts))
        }
    }

    private func buildManagerEntryBanner(_ mgr: FundManagerProfile) -> UIView {
        let card = UIControl()
        DiscussionUI.styleCard(card, radius: 14)

        let tag = UILabel()
        tag.text = " 现任经理 "
        tag.font = .systemFont(ofSize: 10.5, weight: .bold)
        tag.textColor = AppTheme.primaryColor
        tag.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        tag.layer.cornerRadius = 5
        tag.clipsToBounds = true
        tag.setContentHuggingPriority(.required, for: .horizontal)

        let info = UILabel()
        info.text = "\(mgr.name) · 任职 \(mgr.currentFundTenureText) · 管理规模 \(mgr.totalScaleText)"
        info.font = .systemFont(ofSize: 13, weight: .medium)
        info.textColor = .label
        info.lineBreakMode = .byTruncatingTail

        let chev = UIImageView(image: UIImage(
            systemName: "chevron.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        ))
        chev.tintColor = .tertiaryLabel
        chev.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [tag, info, chev])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 11),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -11),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 13),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -13),
        ])
        card.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(FundManagerDetailViewController(manager: mgr), animated: true)
        }, for: .touchUpInside)
        return card
    }

    private func buildPinnedStrip(post: FundDiscussionPost, allPosts: [FundDiscussionPost]) -> UIView {
        let card = UIControl()
        DiscussionUI.styleCard(card, radius: 14)

        let tag = UILabel()
        tag.text = " 置顶 "
        tag.font = .systemFont(ofSize: 10.5, weight: .bold)
        tag.textColor = AppTheme.primaryColor
        tag.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        tag.layer.cornerRadius = 5
        tag.clipsToBounds = true
        tag.setContentHuggingPriority(.required, for: .horizontal)

        let lbl = UILabel()
        lbl.text = post.title
        lbl.font = .systemFont(ofSize: 13, weight: .medium)
        lbl.textColor = .label
        lbl.lineBreakMode = .byTruncatingTail

        let chev = UIImageView(image: UIImage(
            systemName: "chevron.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        ))
        chev.tintColor = .tertiaryLabel
        chev.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [tag, lbl, chev])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 13),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -13),
        ])
        card.addAction(UIAction { [weak self] _ in
            self?.openPostDetail(post, related: allPosts)
        }, for: .touchUpInside)
        return card
    }

    private func buildPostCard(_ post: FundDiscussionPost, allPosts: [FundDiscussionPost]) -> UIView {
        let card = UIView()
        DiscussionUI.styleCard(card, radius: 18)
        card.isUserInteractionEnabled = true
        card.addGestureRecognizer(ClosureTapGesture { [weak self] in
            self?.openPostDetail(post, related: allPosts)
        })

        // 作者行（更大尺寸真实头像 44pt，对齐图2）
        let avatar = DiscussionUI.makeAvatar(name: post.authorName, urlString: post.authorAvatarURL, size: 44)
        let nameLbl = UILabel()
        nameLbl.text = post.authorName
        nameLbl.font = .systemFont(ofSize: 14, weight: .semibold)
        nameLbl.textColor = .label

        let nameRow = UIStackView(arrangedSubviews: [nameLbl])
        nameRow.axis = .horizontal
        nameRow.alignment = .center
        nameRow.spacing = 6
        if let tagText = post.authorTag {
            let t = UILabel()
            t.text = " \(tagText) "
            t.font = .systemFont(ofSize: 10, weight: .semibold)
            t.textColor = AppTheme.primaryColor
            t.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
            t.layer.cornerRadius = 5
            t.clipsToBounds = true
            nameRow.addArrangedSubview(t)
        }
        nameRow.addArrangedSubview(UIView())

        let timeLbl = UILabel()
        timeLbl.text = [post.publishTimeText, post.locationText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        timeLbl.font = .systemFont(ofSize: 11.5)
        timeLbl.textColor = .tertiaryLabel

        let authorMeta = UIStackView(arrangedSubviews: [nameRow, timeLbl])
        authorMeta.axis = .vertical
        authorMeta.spacing = 2

        let authorRow = UIStackView(arrangedSubviews: [avatar, authorMeta])
        authorRow.axis = .horizontal
        authorRow.alignment = .center
        authorRow.spacing = 10

        // 标题 & 摘要（对齐设计稿行距与层级）
        let titleLbl = UILabel()
        titleLbl.numberOfLines = 2
        let titlePara = NSMutableParagraphStyle()
        titlePara.lineSpacing = 3.5
        titleLbl.attributedText = NSAttributedString(
            string: post.title,
            attributes: [
                .font: UIFont.systemFont(ofSize: 17, weight: .bold),
                .foregroundColor: UIColor.label,
                .paragraphStyle: titlePara,
            ]
        )

        let stack = UIStackView(arrangedSubviews: [authorRow, titleLbl])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        let cleanExcerpt = post.excerpt.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTitle = post.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanExcerpt.isEmpty && cleanExcerpt != cleanTitle {
            let excerptLbl = UILabel()
            excerptLbl.numberOfLines = 3
            excerptLbl.lineBreakMode = .byTruncatingTail
            let exPara = NSMutableParagraphStyle()
            exPara.lineSpacing = 4
            exPara.lineBreakMode = .byTruncatingTail
            excerptLbl.attributedText = NSAttributedString(
                string: cleanExcerpt,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 13.5, weight: .regular),
                    .foregroundColor: UIColor.secondaryLabel,
                    .paragraphStyle: exPara,
                ]
            )
            stack.addArrangedSubview(excerptLbl)
        }

        // 配图缩略九宫格（最多显示 3 张，点击直接全屏放大预览）
        if !post.imageURLs.isEmpty {
            let grid = UIStackView()
            grid.axis = .horizontal
            grid.distribution = .fillEqually
            grid.spacing = 6
            let shownCount = min(3, post.imageURLs.count)
            for idx in 0 ..< shownCount {
                let thumb = UIImageView()
                thumb.contentMode = .scaleAspectFill
                thumb.backgroundColor = DiscussionUI.subtleFill
                thumb.layer.cornerRadius = 10
                thumb.clipsToBounds = true
                thumb.isUserInteractionEnabled = true
                thumb.heightAnchor.constraint(equalToConstant: 82).isActive = true
                DiscussionImageLoader.shared.load(urlString: post.imageURLs[idx]) { [weak thumb] img in
                    thumb?.image = img
                }
                if idx == 2 && post.imageURLs.count > 3 {
                    let more = UILabel()
                    more.text = "+\(post.imageURLs.count - 3)"
                    more.font = .systemFont(ofSize: 15, weight: .bold)
                    more.textColor = .white
                    more.textAlignment = .center
                    more.backgroundColor = UIColor.black.withAlphaComponent(0.45)
                    more.translatesAutoresizingMaskIntoConstraints = false
                    thumb.addSubview(more)
                    NSLayoutConstraint.activate([
                        more.topAnchor.constraint(equalTo: thumb.topAnchor),
                        more.leadingAnchor.constraint(equalTo: thumb.leadingAnchor),
                        more.trailingAnchor.constraint(equalTo: thumb.trailingAnchor),
                        more.bottomAnchor.constraint(equalTo: thumb.bottomAnchor),
                    ])
                }
                thumb.addGestureRecognizer(ClosureTapGesture { [weak self] in
                    self?.presentImageBrowser(urls: post.imageURLs, startIndex: idx)
                })
                grid.addArrangedSubview(thumb)
            }
            stack.addArrangedSubview(grid)
        }

        if let tag = post.hashtag {
            let hashWrap = UIView()
            let hashLbl = UILabel()
            hashLbl.text = "  \(tag)  "
            hashLbl.font = .systemFont(ofSize: 11.5, weight: .medium)
            hashLbl.textColor = AppTheme.primaryColor
            hashLbl.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.11)
            hashLbl.layer.cornerRadius = 10
            hashLbl.clipsToBounds = true
            hashLbl.translatesAutoresizingMaskIntoConstraints = false
            hashWrap.addSubview(hashLbl)
            NSLayoutConstraint.activate([
                hashLbl.topAnchor.constraint(equalTo: hashWrap.topAnchor),
                hashLbl.bottomAnchor.constraint(equalTo: hashWrap.bottomAnchor),
                hashLbl.leadingAnchor.constraint(equalTo: hashWrap.leadingAnchor),
                hashLbl.heightAnchor.constraint(equalToConstant: 22),
            ])
            stack.addArrangedSubview(hashWrap)
        }

        // 极细分隔线 + 底部操作栏（仅「分享」可点；评论数与点赞数只读不可点击）
        let hairline = UIView()
        hairline.backgroundColor = DiscussionUI.hairlineColor
        hairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        stack.addArrangedSubview(hairline)

        let shareBtn = UIButton(type: .system)
        var sCfg = UIButton.Configuration.plain()
        sCfg.image = UIImage(systemName: "arrowshape.turn.up.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium))
        sCfg.title = "分享"
        sCfg.imagePadding = 4
        sCfg.contentInsets = .zero
        sCfg.baseForegroundColor = .secondaryLabel
        sCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
            var out = $0; out.font = .systemFont(ofSize: 12, weight: .medium); return out
        }
        shareBtn.configuration = sCfg
        shareBtn.addAction(UIAction { [weak self] _ in
            self?.sharePost(post)
        }, for: .touchUpInside)

        let cStat = makeReadonlyMetric(icon: "bubble.right", text: "\(post.commentCount)")
        let thirdStat: UIView = post.likeCount > 0
            ? makeReadonlyMetric(icon: "hand.thumbsup", text: "\(post.likeCount)")
            : makeReadonlyMetric(icon: "eye", text: formatReadCount(post.readCount))

        let footerRow = UIStackView(arrangedSubviews: [shareBtn, cStat, thirdStat])
        footerRow.axis = .horizontal
        footerRow.distribution = .equalSpacing
        footerRow.alignment = .center
        stack.addArrangedSubview(footerRow)

        // 热评预览块（对齐设计稿 hot-reply-box：有评论时显示前 2 条热评 + 「查看N条评论 ›」）
        if !post.hotReplies.isEmpty {
            let replyBox = UIView()
            replyBox.backgroundColor = DiscussionUI.subtleFill
            replyBox.layer.cornerRadius = 10
            replyBox.layer.cornerCurve = .continuous

            let replyStack = UIStackView()
            replyStack.axis = .vertical
            replyStack.spacing = 6
            replyStack.translatesAutoresizingMaskIntoConstraints = false
            replyBox.addSubview(replyStack)

            for r in post.hotReplies.prefix(2) {
                let line = UILabel()
                line.numberOfLines = 2
                let para = NSMutableParagraphStyle()
                para.lineSpacing = 3
                para.lineBreakMode = .byTruncatingTail
                let attr = NSMutableAttributedString(
                    string: "\(r.author)：",
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold),
                        .foregroundColor: UIColor.label,
                        .paragraphStyle: para,
                    ]
                )
                attr.append(NSAttributedString(
                    string: r.content,
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                        .foregroundColor: UIColor.secondaryLabel,
                        .paragraphStyle: para,
                    ]
                ))
                line.attributedText = attr
                replyStack.addArrangedSubview(line)
            }

            let totalComments = max(post.commentCount, post.hotReplies.count)
            let moreLbl = UILabel()
            moreLbl.text = "查看\(totalComments)条评论 ›"
            moreLbl.font = .systemFont(ofSize: 12, weight: .semibold)
            moreLbl.textColor = AppTheme.primaryColor
            replyStack.addArrangedSubview(moreLbl)

            NSLayoutConstraint.activate([
                replyStack.topAnchor.constraint(equalTo: replyBox.topAnchor, constant: 9),
                replyStack.bottomAnchor.constraint(equalTo: replyBox.bottomAnchor, constant: -9),
                replyStack.leadingAnchor.constraint(equalTo: replyBox.leadingAnchor, constant: 11),
                replyStack.trailingAnchor.constraint(equalTo: replyBox.trailingAnchor, constant: -11),
            ])
            stack.addArrangedSubview(replyBox)
        }

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 15),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -15),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])
        return card
    }

    private func formatReadCount(_ count: Int) -> String {
        if count >= 10000 { return String(format: "%.1f万", Double(count) / 10000.0) }
        return "\(count)"
    }

    private func makeReadonlyMetric(icon: String, text: String) -> UIView {
        let iv = UIImageView(image: UIImage(
            systemName: icon,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)
        ))
        iv.tintColor = .secondaryLabel
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        lbl.textColor = .secondaryLabel
        let row = UIStackView(arrangedSubviews: [iv, lbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 4
        row.isUserInteractionEnabled = false
        return row
    }

    private func buildEmptyCard() -> UIView {
        let card = UIView()
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 18
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor

        let lbl = UILabel()
        lbl.text = "暂无更多讨论帖，下拉刷新试试"
        lbl.font = .systemFont(ofSize: 13.5)
        lbl.textColor = .secondaryLabel
        lbl.textAlignment = .center
        lbl.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 48),
            lbl.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -48),
            lbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            lbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
        ])
        return card
    }

    private func openPostDetail(_ post: FundDiscussionPost, related: [FundDiscussionPost]) {
        let rec = related.filter { $0.id != post.id }.prefix(4)
        let vc = MarketFundDiscussionDetailViewController(
            bundle: bundle,
            post: post,
            recommendedPosts: Array(rec)
        )
        navigationController?.pushViewController(vc, animated: true)
    }

    private func sharePost(_ post: FundDiscussionPost) {
        MarketShareCardSheetViewController.present(
            from: self,
            payload: .discussionPost(
                fundName: bundle.quote.name,
                fundCode: bundle.quote.code,
                fundPct: bundle.quote.changePercent,
                author: post.authorName,
                title: post.title,
                excerpt: post.excerpt,
                commentCount: post.commentCount,
                likeCount: post.likeCount,
                postURL: post.webURL
            )
        )
    }

    private func presentImageBrowser(urls: [String], startIndex: Int) {
        let browser = FundDiscussionImageBrowserViewController(imageURLs: urls, initialIndex: startIndex)
        browser.modalPresentationStyle = .fullScreen
        present(browser, animated: true)
    }

    @objc private func jumpToAlipayTapped() {
        FundAlipayJumpHelper.copyCodeAndOpenAlipay(code: bundle.quote.code, from: self)
    }
}

// MARK: - 页面 2：帖子详情 & 评论区

final class MarketFundDiscussionDetailViewController: UIViewController {
    private let bundle: FundDetailBundle
    private let post: FundDiscussionPost
    private let recommendedPosts: [FundDiscussionPost]

    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    private var authorCardView: UIView?
    private var bodyCardView: UIView?
    private let authorMetaLbl = UILabel()
    private let quoteContainer = UIView()
    private let quoteLabel = UILabel()
    private let mediaSectionStack = UIStackView()
    private let bodyLabel = UILabel()
    private let hashtagWrap = UIView()
    private let hashtagLbl = UILabel()

    private let commentsCountLbl = UILabel()
    private let sortRecBtn = UIButton(type: .system)
    private let sortNewBtn = UIButton(type: .system)
    private let commentsListStack = UIStackView()
    private let toggleCommentsBtn = UIButton(type: .system)
    private let toggleCommentsLabel = UILabel()
    private let toggleCommentsChevron = UIImageView()

    private var comments: [FundDiscussionComment] = []
    private var sortByLatest = false
    private var commentsExpanded = false
    private var resolvedImages: [String] = []
    private var resolvedBody: String = ""
    private var resolvedHashtag: String?

    init(bundle: FundDetailBundle, post: FundDiscussionPost, recommendedPosts: [FundDiscussionPost]) {
        self.bundle = bundle
        self.post = post
        self.recommendedPosts = recommendedPosts
        resolvedImages = post.imageURLs
        resolvedBody = post.fullBody.isEmpty ? post.excerpt : post.fullBody
        resolvedHashtag = post.hashtag
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "讨论详情"
        view.backgroundColor = FundSurfaceTheme.pageBackground

        skyBackdropView.showsWeatherEffects = false
        skyBackdropView.isFullPageMode = true
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(skyBackdropView, at: 0)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        let navApp = UINavigationBarAppearance()
        navApp.configureWithTransparentBackground()
        navigationItem.standardAppearance = navApp
        navigationItem.scrollEdgeAppearance = navApp

        // 导航栏右侧：先「支付宝」胶囊，再紧凑精巧的「分享」按钮（高度与支付宝胶囊对齐）
        let alipayPill = DiscussionUI.makeAlipayNavPill(target: self, action: #selector(jumpToAlipayTapped))
        let shareBtn = UIButton(type: .system)
        shareBtn.setImage(
            UIImage(systemName: "square.and.arrow.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)),
            for: .normal
        )
        shareBtn.tintColor = .label
        shareBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            shareBtn.widthAnchor.constraint(equalToConstant: 28),
            shareBtn.heightAnchor.constraint(equalToConstant: 28),
        ])
        shareBtn.addTarget(self, action: #selector(shareTapped), for: .touchUpInside)
        let rightStack = UIStackView(arrangedSubviews: [alipayPill, shareBtn])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 8
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)

        setupLayout()
        loadDetail()
    }

    private func setupLayout() {
        // 底部整条置灰只读输入框（无点赞/评论/重复分享）
        let bottomBar = DiscussionUI.makeDisabledBottomBar(placeholder: "说说你的想法~")
        view.addSubview(bottomBar)

        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 6),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 1. 顶部作者卡（淡主题色渐变，无「原帖 ›」）
        let aCard = buildAuthorGradientCard()
        authorCardView = aCard
        contentStack.addArrangedSubview(aCard)

        // 2. 帖子正文与配图卡
        let bCard = buildBodyCard()
        bodyCardView = bCard
        contentStack.addArrangedSubview(bCard)

        // 3. 评论区卡（支持 更多评论 / 收起评论 180° 翻转箭头）
        contentStack.addArrangedSubview(buildCommentsCard())

        // 4. 评论区下方推荐话题 / 相关热帖
        if !recommendedPosts.isEmpty {
            let recTitle = UILabel()
            recTitle.text = "推荐话题 · 相关讨论"
            recTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
            recTitle.textColor = .secondaryLabel
            contentStack.addArrangedSubview(recTitle)

            for rec in recommendedPosts {
                contentStack.addArrangedSubview(buildRecommendedCard(rec))
            }
        }
    }

    private func buildAuthorGradientCard() -> UIView {
        let card = ThemeSoftGradientCardView()
        let avatar = DiscussionUI.makeAvatar(name: post.authorName, urlString: post.authorAvatarURL, size: 44)

        let nameLbl = UILabel()
        nameLbl.text = post.authorName
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .bold)
        nameLbl.textColor = .label

        let nameRow = UIStackView(arrangedSubviews: [nameLbl])
        nameRow.axis = .horizontal
        nameRow.alignment = .center
        nameRow.spacing = 6
        if let tag = post.authorTag {
            let t = UILabel()
            t.text = " \(tag) "
            t.font = .systemFont(ofSize: 10, weight: .semibold)
            t.textColor = AppTheme.primaryColor
            t.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.14)
            t.layer.cornerRadius = 5
            t.clipsToBounds = true
            nameRow.addArrangedSubview(t)
        }
        nameRow.addArrangedSubview(UIView())

        authorMetaLbl.text = formatAuthorMeta(reads: post.readCount, loc: post.locationText)
        authorMetaLbl.font = .systemFont(ofSize: 11.5)
        authorMetaLbl.textColor = .secondaryLabel

        let textCol = UIStackView(arrangedSubviews: [nameRow, authorMetaLbl])
        textCol.axis = .vertical
        textCol.spacing = 3

        let row = UIStackView(arrangedSubviews: [avatar, textCol])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 13),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -13),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 15),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -15),
        ])
        return card
    }

    private func buildBodyCard() -> UIView {
        let card = UIView()
        DiscussionUI.styleCard(card, radius: 18)

        let titleLbl = UILabel()
        titleLbl.numberOfLines = 0
        let tPara = NSMutableParagraphStyle()
        tPara.lineSpacing = 4
        titleLbl.attributedText = NSAttributedString(
            string: post.title,
            attributes: [
                .font: UIFont.systemFont(ofSize: 17.5, weight: .bold),
                .foregroundColor: UIColor.label,
                .paragraphStyle: tPara,
            ]
        )

        // 1. 左侧主题色竖条引用导语块（对齐设计稿 detail-quote）
        quoteContainer.backgroundColor = DiscussionUI.subtleFill
        quoteContainer.layer.cornerRadius = 10
        quoteContainer.layer.cornerCurve = .continuous
        quoteContainer.clipsToBounds = true

        let accentBar = UIView()
        accentBar.backgroundColor = AppTheme.primaryColor
        accentBar.translatesAutoresizingMaskIntoConstraints = false
        quoteContainer.addSubview(accentBar)

        quoteLabel.numberOfLines = 0
        quoteLabel.translatesAutoresizingMaskIntoConstraints = false
        quoteContainer.addSubview(quoteLabel)
        NSLayoutConstraint.activate([
            accentBar.topAnchor.constraint(equalTo: quoteContainer.topAnchor),
            accentBar.bottomAnchor.constraint(equalTo: quoteContainer.bottomAnchor),
            accentBar.leadingAnchor.constraint(equalTo: quoteContainer.leadingAnchor),
            accentBar.widthAnchor.constraint(equalToConstant: 3),

            quoteLabel.topAnchor.constraint(equalTo: quoteContainer.topAnchor, constant: 10),
            quoteLabel.bottomAnchor.constraint(equalTo: quoteContainer.bottomAnchor, constant: -10),
            quoteLabel.leadingAnchor.constraint(equalTo: accentBar.trailingAnchor, constant: 10),
            quoteLabel.trailingAnchor.constraint(equalTo: quoteContainer.trailingAnchor, constant: -12),
        ])

        // 2. 配图 / 关联基金实时快照区（对齐设计稿中部暗色圆角卡片 & 点击放大截图区）
        mediaSectionStack.axis = .vertical
        mediaSectionStack.spacing = 8

        // 3. 正文（柔和字体 + 舒适行高，不与标题重复）
        bodyLabel.numberOfLines = 0

        // 4. 底部 #话题 胶囊标签（对齐设计稿图6右侧）
        hashtagLbl.font = .systemFont(ofSize: 11.5, weight: .medium)
        hashtagLbl.textColor = AppTheme.primaryColor
        hashtagLbl.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.11)
        hashtagLbl.layer.cornerRadius = 11
        hashtagLbl.clipsToBounds = true
        hashtagLbl.translatesAutoresizingMaskIntoConstraints = false
        hashtagWrap.addSubview(hashtagLbl)
        NSLayoutConstraint.activate([
            hashtagLbl.topAnchor.constraint(equalTo: hashtagWrap.topAnchor),
            hashtagLbl.bottomAnchor.constraint(equalTo: hashtagWrap.bottomAnchor),
            hashtagLbl.leadingAnchor.constraint(equalTo: hashtagWrap.leadingAnchor),
            hashtagLbl.heightAnchor.constraint(equalToConstant: 24),
        ])

        let stack = UIStackView(arrangedSubviews: [titleLbl, quoteContainer, mediaSectionStack, bodyLabel, hashtagWrap])
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])

        applyBodyContent()
        renderDetailMedia()
        applyHashtag()
        return card
    }

    private func applyBodyContent() {
        let cleanTitle = post.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBody = resolvedBody.trimmingCharacters(in: .whitespacesAndNewlines)
        let paragraphs = cleanBody
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let quoteText: String
        let mainBodyText: String
        if paragraphs.count >= 2, paragraphs[0].count <= 72, paragraphs[0] != cleanTitle {
            quoteText = paragraphs[0]
            mainBodyText = paragraphs.dropFirst().joined(separator: "\n\n")
        } else {
            let pctStr = MarketTheme.formatPercent(bundle.quote.changePercent)
            quoteText = "相关基金：\(bundle.quote.name)（\(bundle.quote.code)）· 日涨跌 \(pctStr)，理性看待波动，注意仓位节奏。"
            mainBodyText = (cleanBody == cleanTitle) ? "" : cleanBody
        }

        let qPara = NSMutableParagraphStyle()
        qPara.lineSpacing = 4
        quoteLabel.attributedText = NSAttributedString(
            string: quoteText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
                .paragraphStyle: qPara,
            ]
        )

        if mainBodyText.isEmpty {
            bodyLabel.isHidden = true
        } else {
            bodyLabel.isHidden = false
            let bPara = NSMutableParagraphStyle()
            bPara.lineSpacing = 6.5
            bPara.paragraphSpacing = 8
            let bodyColor = UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.88)
                    : UIColor(red: 0.14, green: 0.17, blue: 0.22, alpha: 1)
            }
            bodyLabel.attributedText = NSAttributedString(
                string: mainBodyText,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 14.5, weight: .regular),
                    .foregroundColor: bodyColor,
                    .paragraphStyle: bPara,
                ]
            )
        }
    }

    private func applyHashtag() {
        if let tag = resolvedHashtag, !tag.isEmpty {
            hashtagWrap.isHidden = false
            hashtagLbl.text = "  \(tag)  "
        } else {
            hashtagWrap.isHidden = true
        }
    }

    private func renderDetailMedia() {
        mediaSectionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        if !resolvedImages.isEmpty {
            let hint = UILabel()
            hint.text = "相关配图（点击图片可放大并左右滑动查看）："
            hint.font = .systemFont(ofSize: 13, weight: .semibold)
            hint.textColor = .label
            mediaSectionStack.addArrangedSubview(hint)

            for (idx, urlStr) in resolvedImages.enumerated() {
                let wrap = UIView()
                wrap.layer.cornerRadius = 12
                wrap.layer.cornerCurve = .continuous
                wrap.clipsToBounds = true
                wrap.backgroundColor = DiscussionUI.subtleFill
                wrap.isUserInteractionEnabled = true
                wrap.heightAnchor.constraint(equalToConstant: 196).isActive = true

                let iv = UIImageView()
                iv.contentMode = .scaleAspectFill
                iv.translatesAutoresizingMaskIntoConstraints = false
                wrap.addSubview(iv)
                NSLayoutConstraint.activate([
                    iv.topAnchor.constraint(equalTo: wrap.topAnchor),
                    iv.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
                    iv.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
                    iv.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
                ])
                DiscussionImageLoader.shared.load(urlString: urlStr) { [weak iv] img in
                    iv?.image = img
                }

                if idx == 0 {
                    let badge = UILabel()
                    badge.text = "  共 \(resolvedImages.count) 张截图 · 点击放大 ⤢  "
                    badge.font = .systemFont(ofSize: 10.5, weight: .medium)
                    badge.textColor = .white
                    badge.backgroundColor = UIColor.black.withAlphaComponent(0.55)
                    badge.layer.cornerRadius = 9
                    badge.clipsToBounds = true
                    badge.translatesAutoresizingMaskIntoConstraints = false
                    wrap.addSubview(badge)
                    NSLayoutConstraint.activate([
                        badge.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -10),
                        badge.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -10),
                        badge.heightAnchor.constraint(equalToConstant: 20),
                    ])
                }

                wrap.addGestureRecognizer(ClosureTapGesture { [weak self] in
                    guard let self else { return }
                    let browser = FundDiscussionImageBrowserViewController(imageURLs: self.resolvedImages, initialIndex: idx)
                    browser.modalPresentationStyle = .fullScreen
                    self.present(browser, animated: true)
                })
                mediaSectionStack.addArrangedSubview(wrap)
            }
        } else {
            // 无配图时展示精炼的暗色圆角基金行情快照卡（对齐设计稿图5中部卡片）
            mediaSectionStack.addArrangedSubview(buildEmbeddedFundSnapshotCard())
        }
    }

    private func buildEmbeddedFundSnapshotCard() -> UIView {
        let box = UIView()
        box.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.09, green: 0.11, blue: 0.16, alpha: 0.92)
                : UIColor(red: 0.10, green: 0.13, blue: 0.18, alpha: 0.94)
        }
        box.layer.cornerRadius = 12
        box.layer.cornerCurve = .continuous
        box.clipsToBounds = true

        let rowsStack = UIStackView()
        rowsStack.axis = .vertical
        rowsStack.spacing = 0
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(rowsStack)

        let navStr = bundle.quote.price > 0 ? String(format: "%.4f", bundle.quote.price) : "--"
        let dayPct = bundle.quote.changePercent
        let yearPct: Double? = bundle.oneYearPct != 0 ? bundle.oneYearPct : bundle.perfSeries.last?.fundReturn

        var metrics: [(String, String, UIColor)] = [
            ("\(bundle.quote.name) · \(bundle.quote.code)", MarketTheme.formatPercent(dayPct), MarketTheme.changeColor(for: dayPct)),
            ("最新单位净值\(bundle.navDateText.isEmpty ? "" : "（\(bundle.navDateText)）")", navStr, UIColor(white: 0.90, alpha: 1)),
        ]
        if let yp = yearPct {
            metrics.append(("近1年涨跌幅", MarketTheme.formatPercent(yp), MarketTheme.changeColor(for: yp)))
        }

        for (i, m) in metrics.enumerated() {
            let row = UIView()
            let left = UILabel()
            left.text = m.0
            left.font = .systemFont(ofSize: 12.5, weight: .medium)
            left.textColor = UIColor(white: 0.92, alpha: 1)
            left.lineBreakMode = .byTruncatingTail

            let pill = UILabel()
            pill.text = "  \(m.1)  "
            pill.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
            pill.textColor = .white
            pill.backgroundColor = (i == 1) ? UIColor.white.withAlphaComponent(0.14) : m.2
            pill.layer.cornerRadius = 5
            pill.clipsToBounds = true
            pill.setContentHuggingPriority(.required, for: .horizontal)
            pill.setContentCompressionResistancePriority(.required, for: .horizontal)

            let h = UIStackView(arrangedSubviews: [left, pill])
            h.axis = .horizontal
            h.alignment = .center
            h.spacing = 10
            h.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(h)
            NSLayoutConstraint.activate([
                h.topAnchor.constraint(equalTo: row.topAnchor, constant: 9),
                h.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -9),
                h.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 13),
                h.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -13),
                pill.heightAnchor.constraint(equalToConstant: 21),
            ])
            if i < metrics.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.white.withAlphaComponent(0.08)
                sep.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 13),
                    sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -13),
                    sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }
            rowsStack.addArrangedSubview(row)
        }

        NSLayoutConstraint.activate([
            rowsStack.topAnchor.constraint(equalTo: box.topAnchor, constant: 4),
            rowsStack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -4),
            rowsStack.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            rowsStack.trailingAnchor.constraint(equalTo: box.trailingAnchor),
        ])
        return box
    }

    private func setCommentsCountText(_ count: Int) {
        let attr = NSMutableAttributedString(
            string: "评论 ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 15, weight: .bold),
                .foregroundColor: UIColor.label,
            ]
        )
        attr.append(NSAttributedString(
            string: "\(count)",
            attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .semibold),
                .foregroundColor: UIColor.secondaryLabel,
            ]
        ))
        commentsCountLbl.attributedText = attr
    }

    private func buildCommentsCard() -> UIView {
        let card = UIView()
        DiscussionUI.styleCard(card, radius: 18)

        setCommentsCountText(max(post.commentCount, comments.count))

        sortRecBtn.setTitle("推荐", for: .normal)
        sortRecBtn.addTarget(self, action: #selector(selectSortRec), for: .touchUpInside)
        sortNewBtn.setTitle("最新", for: .normal)
        sortNewBtn.addTarget(self, action: #selector(selectSortNew), for: .touchUpInside)
        updateCommentSortButtons()

        let headerRow = UIStackView(arrangedSubviews: [commentsCountLbl, UIView(), sortRecBtn, sortNewBtn])
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.spacing = 12

        let sep = UIView()
        sep.backgroundColor = DiscussionUI.hairlineColor
        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        commentsListStack.axis = .vertical
        commentsListStack.spacing = 0

        // 「更多评论 / 收起评论」按钮：同一个 chevron.down 图标，展开旋转 180°
        toggleCommentsLabel.text = "更多评论"
        toggleCommentsLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        toggleCommentsLabel.textColor = .secondaryLabel

        toggleCommentsChevron.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
        )
        toggleCommentsChevron.tintColor = .secondaryLabel
        toggleCommentsChevron.contentMode = .scaleAspectFit

        let toggleRow = UIStackView(arrangedSubviews: [toggleCommentsLabel, toggleCommentsChevron])
        toggleRow.axis = .horizontal
        toggleRow.alignment = .center
        toggleRow.spacing = 4
        toggleRow.isUserInteractionEnabled = false
        toggleRow.translatesAutoresizingMaskIntoConstraints = false
        toggleCommentsBtn.addSubview(toggleRow)
        toggleCommentsBtn.heightAnchor.constraint(equalToConstant: 36).isActive = true
        toggleCommentsBtn.addTarget(self, action: #selector(toggleCommentsExpand), for: .touchUpInside)
        toggleCommentsBtn.isHidden = true
        NSLayoutConstraint.activate([
            toggleRow.centerXAnchor.constraint(equalTo: toggleCommentsBtn.centerXAnchor),
            toggleRow.centerYAnchor.constraint(equalTo: toggleCommentsBtn.centerYAnchor),
        ])

        let stack = UIStackView(arrangedSubviews: [headerRow, sep, commentsListStack, toggleCommentsBtn])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 15),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -15),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
        ])
        renderComments()
        return card
    }

    private func buildRecommendedCard(_ rec: FundDiscussionPost) -> UIView {
        let card = UIView()
        DiscussionUI.styleCard(card, radius: 18)
        card.isUserInteractionEnabled = true
        card.addGestureRecognizer(ClosureTapGesture { [weak self] in
            guard let self else { return }
            let next = MarketFundDiscussionDetailViewController(
                bundle: self.bundle,
                post: rec,
                recommendedPosts: self.recommendedPosts.filter { $0.id != rec.id }
            )
            self.navigationController?.pushViewController(next, animated: true)
        })

        // 作者行（与讨论区列表页一致）
        let avatar = DiscussionUI.makeAvatar(name: rec.authorName, urlString: rec.authorAvatarURL, size: 42)
        let nameLbl = UILabel()
        nameLbl.text = rec.authorName
        nameLbl.font = .systemFont(ofSize: 14, weight: .semibold)
        nameLbl.textColor = .label

        let nameRow = UIStackView(arrangedSubviews: [nameLbl])
        nameRow.axis = .horizontal
        nameRow.alignment = .center
        nameRow.spacing = 6
        if let tagText = rec.authorTag {
            let t = UILabel()
            t.text = " \(tagText) "
            t.font = .systemFont(ofSize: 10, weight: .semibold)
            t.textColor = AppTheme.primaryColor
            t.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
            t.layer.cornerRadius = 5
            t.clipsToBounds = true
            nameRow.addArrangedSubview(t)
        }
        nameRow.addArrangedSubview(UIView())

        let timeLbl = UILabel()
        timeLbl.text = [rec.publishTimeText, rec.locationText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
        timeLbl.font = .systemFont(ofSize: 11.5)
        timeLbl.textColor = .tertiaryLabel

        let authorMeta = UIStackView(arrangedSubviews: [nameRow, timeLbl])
        authorMeta.axis = .vertical
        authorMeta.spacing = 2

        let authorRow = UIStackView(arrangedSubviews: [avatar, authorMeta])
        authorRow.axis = .horizontal
        authorRow.alignment = .center
        authorRow.spacing = 10

        // 标题
        let titleLbl = UILabel()
        titleLbl.numberOfLines = 2
        let tPara = NSMutableParagraphStyle()
        tPara.lineSpacing = 3.5
        titleLbl.attributedText = NSAttributedString(
            string: rec.title,
            attributes: [
                .font: UIFont.systemFont(ofSize: 16.5, weight: .bold),
                .foregroundColor: UIColor.label,
                .paragraphStyle: tPara,
            ]
        )

        let stack = UIStackView(arrangedSubviews: [authorRow, titleLbl])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        // 摘要
        let cleanEx = rec.excerpt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanEx.isEmpty && cleanEx != rec.title.trimmingCharacters(in: .whitespacesAndNewlines) {
            let bodyLbl = UILabel()
            bodyLbl.numberOfLines = 3
            let bPara = NSMutableParagraphStyle()
            bPara.lineSpacing = 4
            bPara.lineBreakMode = .byTruncatingTail
            bodyLbl.attributedText = NSAttributedString(
                string: cleanEx,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 13.5, weight: .regular),
                    .foregroundColor: UIColor.secondaryLabel,
                    .paragraphStyle: bPara,
                ]
            )
            stack.addArrangedSubview(bodyLbl)
        }

        // 配图缩略图（若有）
        if !rec.imageURLs.isEmpty {
            let grid = UIStackView()
            grid.axis = .horizontal
            grid.distribution = .fillEqually
            grid.spacing = 6
            let shownCount = min(3, rec.imageURLs.count)
            for idx in 0 ..< shownCount {
                let thumb = UIImageView()
                thumb.contentMode = .scaleAspectFill
                thumb.backgroundColor = DiscussionUI.subtleFill
                thumb.layer.cornerRadius = 9
                thumb.clipsToBounds = true
                thumb.heightAnchor.constraint(equalToConstant: 74).isActive = true
                DiscussionImageLoader.shared.load(urlString: rec.imageURLs[idx]) { [weak thumb] img in
                    thumb?.image = img
                }
                grid.addArrangedSubview(thumb)
            }
            stack.addArrangedSubview(grid)
        }

        // 所属「xxx 讨论区」胶囊（对齐设计稿图4）
        let zoneWrap = UIView()
        let zonePill = UIView()
        zonePill.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.10)
        zonePill.layer.cornerRadius = 9
        zonePill.layer.cornerCurve = .continuous
        zonePill.translatesAutoresizingMaskIntoConstraints = false

        let zoneIcon = UIImageView(image: UIImage(
            systemName: "ellipsis.bubble.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .medium)
        ))
        zoneIcon.tintColor = AppTheme.primaryColor
        zoneIcon.translatesAutoresizingMaskIntoConstraints = false

        let zoneLbl = UILabel()
        zoneLbl.text = "\(bundle.quote.name) 讨论区"
        zoneLbl.font = .systemFont(ofSize: 12, weight: .semibold)
        zoneLbl.textColor = AppTheme.primaryColor
        zoneLbl.lineBreakMode = .byTruncatingTail
        zoneLbl.translatesAutoresizingMaskIntoConstraints = false

        zonePill.addSubview(zoneIcon)
        zonePill.addSubview(zoneLbl)
        zoneWrap.addSubview(zonePill)
        NSLayoutConstraint.activate([
            zonePill.topAnchor.constraint(equalTo: zoneWrap.topAnchor, constant: 2),
            zonePill.bottomAnchor.constraint(equalTo: zoneWrap.bottomAnchor),
            zonePill.leadingAnchor.constraint(equalTo: zoneWrap.leadingAnchor),
            zonePill.trailingAnchor.constraint(lessThanOrEqualTo: zoneWrap.trailingAnchor),
            zonePill.heightAnchor.constraint(equalToConstant: 26),

            zoneIcon.leadingAnchor.constraint(equalTo: zonePill.leadingAnchor, constant: 9),
            zoneIcon.centerYAnchor.constraint(equalTo: zonePill.centerYAnchor),
            zoneLbl.leadingAnchor.constraint(equalTo: zoneIcon.trailingAnchor, constant: 5),
            zoneLbl.trailingAnchor.constraint(equalTo: zonePill.trailingAnchor, constant: -10),
            zoneLbl.centerYAnchor.constraint(equalTo: zonePill.centerYAnchor),
        ])
        stack.addArrangedSubview(zoneWrap)

        // 极细分隔线 + 底部操作栏（与讨论区列表页一致）
        let hairline = UIView()
        hairline.backgroundColor = DiscussionUI.hairlineColor
        hairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        stack.addArrangedSubview(hairline)

        let shareBtn = UIButton(type: .system)
        var sCfg = UIButton.Configuration.plain()
        sCfg.image = UIImage(systemName: "arrowshape.turn.up.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium))
        sCfg.title = "分享"
        sCfg.imagePadding = 4
        sCfg.contentInsets = .zero
        sCfg.baseForegroundColor = .secondaryLabel
        sCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
            var out = $0; out.font = .systemFont(ofSize: 12, weight: .medium); return out
        }
        shareBtn.configuration = sCfg
        shareBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            MarketShareCardSheetViewController.present(
                from: self,
                payload: .discussionPost(
                    fundName: self.bundle.quote.name,
                    fundCode: self.bundle.quote.code,
                    fundPct: self.bundle.quote.changePercent,
                    author: rec.authorName,
                    title: rec.title,
                    excerpt: rec.excerpt,
                    commentCount: rec.commentCount,
                    likeCount: rec.likeCount,
                    postURL: rec.webURL
                )
            )
        }, for: .touchUpInside)

        func makeRecStat(icon: String, text: String) -> UIView {
            let iv = UIImageView(image: UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)))
            iv.tintColor = .secondaryLabel
            let l = UILabel()
            l.text = text
            l.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            l.textColor = .secondaryLabel
            let r = UIStackView(arrangedSubviews: [iv, l])
            r.axis = .horizontal
            r.alignment = .center
            r.spacing = 4
            r.isUserInteractionEnabled = false
            return r
        }

        let cStat = makeRecStat(icon: "bubble.right", text: "\(rec.commentCount)")
        let thirdStat: UIView = rec.likeCount > 0
            ? makeRecStat(icon: "hand.thumbsup", text: "\(rec.likeCount)")
            : makeRecStat(icon: "eye", text: rec.readCount >= 10000 ? String(format: "%.1f万", Double(rec.readCount) / 10000.0) : "\(rec.readCount)")

        let footerRow = UIStackView(arrangedSubviews: [shareBtn, cStat, thirdStat])
        footerRow.axis = .horizontal
        footerRow.distribution = .equalSpacing
        footerRow.alignment = .center
        stack.addArrangedSubview(footerRow)

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 15),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -15),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])
        return card
    }

    private func loadDetail() {
        FundDiscussionService.shared.fetchPostDetail(
            post: post,
            fundCode: bundle.quote.code,
            fundName: bundle.quote.name
        ) { [weak self] detail in
            guard let self else { return }
            self.resolvedBody = detail.fullBody
            self.resolvedImages = detail.imageURLs
            if let tag = detail.hashtag, !tag.isEmpty {
                self.resolvedHashtag = tag
            }
            self.applyBodyContent()
            self.renderDetailMedia()
            self.applyHashtag()
            self.authorMetaLbl.text = self.formatAuthorMeta(reads: detail.readCount, loc: detail.locationText)
            self.comments = detail.comments
            self.setCommentsCountText(max(self.post.commentCount, detail.comments.count))
            self.renderComments()
        }
    }

    private func formatAuthorMeta(reads: Int, loc: String?) -> String {
        var parts = [post.publishTimeText]
        if reads > 0 { parts.append("\(reads)阅读") }
        if let loc, !loc.isEmpty { parts.append(loc) }
        return parts.joined(separator: " · ")
    }

    private func renderComments() {
        commentsListStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let ordered = sortByLatest ? comments : comments.sorted { $0.likeCount > $1.likeCount }

        if ordered.isEmpty {
            let emptyBox = UIView()
            emptyBox.heightAnchor.constraint(equalToConstant: 108).isActive = true

            let icon = UIImageView(image: UIImage(
                systemName: "bubble.left.and.bubble.right",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
            ))
            icon.tintColor = .quaternaryLabel

            let empty = UILabel()
            empty.text = "暂无评论"
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .tertiaryLabel
            empty.textAlignment = .center

            let col = UIStackView(arrangedSubviews: [icon, empty])
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 6
            col.translatesAutoresizingMaskIntoConstraints = false
            emptyBox.addSubview(col)
            NSLayoutConstraint.activate([
                col.centerXAnchor.constraint(equalTo: emptyBox.centerXAnchor),
                col.centerYAnchor.constraint(equalTo: emptyBox.centerYAnchor),
            ])
            commentsListStack.addArrangedSubview(emptyBox)
            toggleCommentsBtn.isHidden = true
            return
        }

        let visible = commentsExpanded ? ordered : Array(ordered.prefix(3))
        for (i, c) in visible.enumerated() {
            let row = UIView()
            let avatar = DiscussionUI.makeAvatar(name: c.authorName, urlString: c.authorAvatarURL, size: 34)

            let nameLbl = UILabel()
            nameLbl.text = c.authorName
            nameLbl.font = .systemFont(ofSize: 13, weight: .semibold)
            nameLbl.textColor = .label

            let nameRow = UIStackView(arrangedSubviews: [nameLbl])
            nameRow.axis = .horizontal
            nameRow.alignment = .center
            nameRow.spacing = 6
            if c.isPostAuthor {
                let badge = UILabel()
                badge.text = " 作者 "
                badge.font = .systemFont(ofSize: 10, weight: .semibold)
                badge.textColor = AppTheme.primaryColor
                badge.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
                badge.layer.cornerRadius = 4
                badge.clipsToBounds = true
                nameRow.addArrangedSubview(badge)
            }
            nameRow.addArrangedSubview(UIView())

            let textLbl = UILabel()
            textLbl.text = c.content
            textLbl.font = .systemFont(ofSize: 13.5)
            textLbl.textColor = .label
            textLbl.numberOfLines = 0

            let metaLbl = UILabel()
            metaLbl.text = [c.timeText, c.locationText].compactMap { $0 }.joined(separator: " · ")
            metaLbl.font = .systemFont(ofSize: 11.5)
            metaLbl.textColor = .tertiaryLabel

            // 评论点赞仅只读展示，不可点击
            let likeLbl = UILabel()
            likeLbl.text = c.likeCount > 0 ? "👍 \(c.likeCount)" : ""
            likeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            likeLbl.textColor = .tertiaryLabel

            let footRow = UIStackView(arrangedSubviews: [metaLbl, UIView(), likeLbl])
            footRow.axis = .horizontal
            footRow.alignment = .center

            let rightCol = UIStackView(arrangedSubviews: [nameRow, textLbl, footRow])
            rightCol.axis = .vertical
            rightCol.spacing = 4

            let hStack = UIStackView(arrangedSubviews: [avatar, rightCol])
            hStack.axis = .horizontal
            hStack.alignment = .top
            hStack.spacing = 10
            hStack.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(hStack)
            NSLayoutConstraint.activate([
                hStack.topAnchor.constraint(equalTo: row.topAnchor, constant: 10),
                hStack.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                hStack.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                hStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -10),
            ])

            if i < visible.count - 1 {
                let sep = UIView()
                sep.backgroundColor = DiscussionUI.hairlineColor
                sep.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 40),
                    sep.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                    sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }
            commentsListStack.addArrangedSubview(row)
        }

        let hasMore = ordered.count > 3
        toggleCommentsBtn.isHidden = !hasMore
        toggleCommentsLabel.text = commentsExpanded ? "收起评论" : "更多评论"
        UIView.animate(withDuration: 0.2) {
            self.toggleCommentsChevron.transform = self.commentsExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        }
    }

    private func updateCommentSortButtons() {
        sortRecBtn.setTitleColor(sortByLatest ? .tertiaryLabel : .label, for: .normal)
        sortRecBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: sortByLatest ? .regular : .bold)
        sortNewBtn.setTitleColor(sortByLatest ? .label : .tertiaryLabel, for: .normal)
        sortNewBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: sortByLatest ? .bold : .regular)
    }

    @objc private func selectSortRec() {
        sortByLatest = false
        updateCommentSortButtons()
        renderComments()
    }

    @objc private func selectSortNew() {
        sortByLatest = true
        updateCommentSortButtons()
        renderComments()
    }

    @objc private func toggleCommentsExpand() {
        commentsExpanded.toggle()
        renderComments()
    }

    @objc private func jumpToAlipayTapped() {
        FundAlipayJumpHelper.copyCodeAndOpenAlipay(code: bundle.quote.code, from: self)
    }

    @objc private func shareTapped() {
        let longPoster = renderDetailLongPoster()
        MarketShareCardSheetViewController.present(
            from: self,
            payload: .discussionPost(
                fundName: bundle.quote.name,
                fundCode: bundle.quote.code,
                fundPct: bundle.quote.changePercent,
                author: post.authorName,
                title: post.title,
                excerpt: resolvedBody,
                commentCount: max(post.commentCount, comments.count),
                likeCount: post.likeCount,
                postURL: post.webURL
            ),
            customPosterImage: longPoster
        )
    }

    /// 使用 Core Graphics + Core Text 纯矢量 3x 高清绘制详情页评论前全部内容（头像作者卡 + 完整帖子正文/导语/配图/标签）为超清长图海报
    private func renderDetailLongPoster() -> UIImage? {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let style = MarketBackdropStyleStore.shared.currentStyle
        let gradCols = style.gradientColors(isDark: isDark, alphaScale: 1.0)
        let accent = AppTheme.primaryColor.resolvedColor(with: traitCollection)

        let textPrimary: UIColor = isDark ? UIColor(white: 0.96, alpha: 1) : UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1)
        let textBody: UIColor = isDark ? UIColor(white: 0.88, alpha: 1) : UIColor(red: 0.14, green: 0.17, blue: 0.22, alpha: 1)
        let textSecondary: UIColor = isDark ? UIColor(white: 0.65, alpha: 1) : UIColor(red: 0.40, green: 0.44, blue: 0.50, alpha: 1)
        let cardFill: UIColor = isDark ? UIColor(red: 0.13, green: 0.15, blue: 0.20, alpha: 0.92) : UIColor.white.withAlphaComponent(0.92)
        let cardStroke: UIColor = isDark ? UIColor.white.withAlphaComponent(0.14) : UIColor.white.withAlphaComponent(0.92)
        let subtleFill: UIColor = isDark ? UIColor.white.withAlphaComponent(0.07) : UIColor.black.withAlphaComponent(0.045)

        let totalW: CGFloat = 390
        let outerPad: CGFloat = 14
        let cardW = totalW - outerPad * 2
        let innerPad: CGFloat = 16
        let contentW = cardW - innerPad * 2

        // 准备文本属性（纯矢量绘制，放大依然锐利）
        let titlePara = NSMutableParagraphStyle()
        titlePara.lineSpacing = 4.5
        let titleAttr = NSAttributedString(
            string: post.title,
            attributes: [
                .font: UIFont.systemFont(ofSize: 18, weight: .bold),
                .foregroundColor: textPrimary,
                .paragraphStyle: titlePara,
            ]
        )
        let titleH = ceil(titleAttr.boundingRect(with: CGSize(width: contentW, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)

        let quoteText = quoteLabel.attributedText?.string ?? ""
        let qPara = NSMutableParagraphStyle()
        qPara.lineSpacing = 4
        let quoteAttr = NSAttributedString(
            string: quoteText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: textSecondary,
                .paragraphStyle: qPara,
            ]
        )
        let quoteTextH = quoteText.isEmpty ? 0 : ceil(quoteAttr.boundingRect(with: CGSize(width: contentW - 25, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
        let quoteBoxH: CGFloat = quoteText.isEmpty ? 0 : (quoteTextH + 20)

        // 收集已加载的高清配图（按原图比例自适应高度）
        let loadedImages: [UIImage] = resolvedImages.compactMap { DiscussionImageLoader.shared.cachedImage(for: $0) }
        var imageHeights: [CGFloat] = []
        for img in loadedImages {
            let ratio = img.size.width > 0 ? (img.size.height / img.size.width) : 0.65
            let h = min(max(contentW * ratio, 120), 420)
            imageHeights.append(ceil(h))
        }
        let imagesTotalH: CGFloat = imageHeights.isEmpty
            ? 0
            : imageHeights.reduce(0, +) + CGFloat(max(0, imageHeights.count - 1)) * 10

        let mainBodyText = bodyLabel.isHidden ? "" : (bodyLabel.attributedText?.string ?? "")
        let bPara = NSMutableParagraphStyle()
        bPara.lineSpacing = 6.5
        bPara.paragraphSpacing = 8
        let bodyAttr = NSAttributedString(
            string: mainBodyText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 14.5, weight: .regular),
                .foregroundColor: textBody,
                .paragraphStyle: bPara,
            ]
        )
        let bodyTextH = mainBodyText.isEmpty ? 0 : ceil(bodyAttr.boundingRect(with: CGSize(width: contentW, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)

        let tagText = resolvedHashtag ?? ""
        let tagH: CGFloat = tagText.isEmpty ? 0 : 26

        // 计算整体高度
        let authorCardH: CGFloat = 68
        var bodyCardH: CGFloat = innerPad + titleH
        if quoteBoxH > 0 { bodyCardH += 12 + quoteBoxH }
        if imagesTotalH > 0 { bodyCardH += 12 + imagesTotalH }
        if bodyTextH > 0 { bodyCardH += 14 + bodyTextH }
        if tagH > 0 { bodyCardH += 14 + tagH }
        bodyCardH += innerPad

        let cardGap: CGFloat = 12
        let footerH: CGFloat = 46
        let totalH = outerPad + authorCardH + cardGap + bodyCardH + footerH

        let format = UIGraphicsImageRendererFormat()
        format.scale = 3.0
        format.opaque = true

        return UIGraphicsImageRenderer(size: CGSize(width: totalW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext
            let colorSpace = CGColorSpaceCreateDeviceRGB()

            // 1. 背景柔和渐变（先铺底色并开启前后延伸，彻底消除长图右下角斜切白边）
            gradCols.bottom.withAlphaComponent(1.0).setFill()
            cg.fill(CGRect(x: 0, y: 0, width: totalW, height: totalH))
            let bgColors = [
                gradCols.top.withAlphaComponent(1.0).cgColor,
                gradCols.mid.withAlphaComponent(1.0).cgColor,
                gradCols.bottom.withAlphaComponent(1.0).cgColor,
            ] as CFArray
            if let g = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0, 0.45, 1.0]) {
                cg.drawLinearGradient(
                    g,
                    start: .zero,
                    end: CGPoint(x: totalW * 0.5, y: totalH),
                    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
                )
            }

            // 2. 顶部淡主题色渐变作者卡
            let authorRect = CGRect(x: outerPad, y: outerPad, width: cardW, height: authorCardH)
            let authorPath = UIBezierPath(roundedRect: authorRect, cornerRadius: 18)
            cg.saveGState()
            authorPath.addClip()
            let aCols = [
                accent.withAlphaComponent(isDark ? 0.24 : 0.14).cgColor,
                accent.withAlphaComponent(isDark ? 0.08 : 0.05).cgColor,
            ] as CFArray
            if let g = CGGradient(colorsSpace: colorSpace, colors: aCols, locations: [0, 1]) {
                cg.drawLinearGradient(g, start: authorRect.origin, end: CGPoint(x: authorRect.maxX, y: authorRect.maxY), options: [])
            }
            cg.restoreGState()
            accent.withAlphaComponent(isDark ? 0.28 : 0.18).setStroke()
            authorPath.lineWidth = 0.75
            authorPath.stroke()

            // 作者头像（支持网络头像或彩色首字圆）
            let avatarRect = CGRect(x: authorRect.minX + 15, y: authorRect.midY - 20, width: 40, height: 40)
            let avatarPath = UIBezierPath(ovalIn: avatarRect)
            cg.saveGState()
            avatarPath.addClip()
            if let avatarURL = post.authorAvatarURL, let avImg = DiscussionImageLoader.shared.cachedImage(for: avatarURL) {
                avImg.draw(in: avatarRect)
            } else {
                let palette: [UIColor] = [
                    UIColor(red: 0.94, green: 0.45, blue: 0.25, alpha: 1),
                    UIColor(red: 0.42, green: 0.36, blue: 0.88, alpha: 1),
                    UIColor(red: 0.14, green: 0.65, blue: 0.56, alpha: 1),
                    UIColor(red: 0.88, green: 0.32, blue: 0.52, alpha: 1),
                    UIColor(red: 0.22, green: 0.52, blue: 0.92, alpha: 1),
                ]
                palette[abs(post.authorName.hashValue) % palette.count].setFill()
                cg.fill(avatarRect)
                let initial = String(post.authorName.prefix(1)) as NSString
                let iAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 17, weight: .bold),
                    .foregroundColor: UIColor.white,
                ]
                let iSize = initial.size(withAttributes: iAttr)
                initial.draw(at: CGPoint(x: avatarRect.midX - iSize.width / 2, y: avatarRect.midY - iSize.height / 2), withAttributes: iAttr)
            }
            cg.restoreGState()

            let nameX = avatarRect.maxX + 11
            let nameAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 15, weight: .bold),
                .foregroundColor: textPrimary,
            ]
            let nameStr = post.authorName as NSString
            let nameSize = nameStr.size(withAttributes: nameAttr)
            nameStr.draw(at: CGPoint(x: nameX, y: authorRect.minY + 15), withAttributes: nameAttr)

            if let aTag = post.authorTag, !aTag.isEmpty {
                let tAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10, weight: .semibold),
                    .foregroundColor: accent,
                ]
                let tSize = (aTag as NSString).size(withAttributes: tAttr)
                let pillRect = CGRect(x: nameX + nameSize.width + 6, y: authorRect.minY + 16, width: tSize.width + 10, height: 17)
                accent.withAlphaComponent(0.14).setFill()
                UIBezierPath(roundedRect: pillRect, cornerRadius: 5).fill()
                (aTag as NSString).draw(at: CGPoint(x: pillRect.minX + 5, y: pillRect.minY + 2), withAttributes: tAttr)
            }

            let metaStr = (authorMetaLbl.text ?? post.publishTimeText) as NSString
            metaStr.draw(
                at: CGPoint(x: nameX, y: authorRect.minY + 38),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .regular),
                    .foregroundColor: textSecondary,
                ]
            )

            // 3. 帖子正文大卡片
            let bodyRect = CGRect(x: outerPad, y: authorRect.maxY + cardGap, width: cardW, height: bodyCardH)
            let bodyPath = UIBezierPath(roundedRect: bodyRect, cornerRadius: 18)
            cardFill.setFill()
            bodyPath.fill()
            cardStroke.setStroke()
            bodyPath.lineWidth = 0.75
            bodyPath.stroke()

            var curY = bodyRect.minY + innerPad
            let xLeft = bodyRect.minX + innerPad

            // 标题
            titleAttr.draw(with: CGRect(x: xLeft, y: curY, width: contentW, height: titleH + 4), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            curY += titleH

            // 左侧竖条引用导语块
            if quoteBoxH > 0 {
                curY += 12
                let qRect = CGRect(x: xLeft, y: curY, width: contentW, height: quoteBoxH)
                let qPath = UIBezierPath(roundedRect: qRect, cornerRadius: 10)
                cg.saveGState()
                qPath.addClip()
                subtleFill.setFill()
                cg.fill(qRect)
                accent.setFill()
                cg.fill(CGRect(x: qRect.minX, y: qRect.minY, width: 3, height: qRect.height))
                cg.restoreGState()
                quoteAttr.draw(with: CGRect(x: qRect.minX + 13, y: qRect.minY + 10, width: contentW - 25, height: quoteTextH + 4), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                curY += quoteBoxH
            }

            // 高清配图
            if !loadedImages.isEmpty {
                curY += 12
                for (idx, img) in loadedImages.enumerated() {
                    let h = imageHeights[idx]
                    let imgRect = CGRect(x: xLeft, y: curY, width: contentW, height: h)
                    let clip = UIBezierPath(roundedRect: imgRect, cornerRadius: 12)
                    cg.saveGState()
                    clip.addClip()
                    // 等比居中铺满绘制
                    let imgAspect = img.size.width / max(img.size.height, 1)
                    let boxAspect = imgRect.width / max(imgRect.height, 1)
                    var drawRect = imgRect
                    if imgAspect > boxAspect {
                        let drawW = imgRect.height * imgAspect
                        drawRect = CGRect(x: imgRect.midX - drawW / 2, y: imgRect.minY, width: drawW, height: imgRect.height)
                    } else {
                        let drawH = imgRect.width / max(imgAspect, 0.01)
                        drawRect = CGRect(x: imgRect.minX, y: imgRect.midY - drawH / 2, width: imgRect.width, height: drawH)
                    }
                    img.draw(in: drawRect)
                    cg.restoreGState()
                    curY += h + (idx < loadedImages.count - 1 ? 10 : 0)
                }
            }

            // 完整正文
            if bodyTextH > 0 {
                curY += 14
                bodyAttr.draw(with: CGRect(x: xLeft, y: curY, width: contentW, height: bodyTextH + 4), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                curY += bodyTextH
            }

            // #话题 胶囊
            if tagH > 0 {
                curY += 14
                let hAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 12, weight: .medium),
                    .foregroundColor: accent,
                ]
                let hSize = (tagText as NSString).size(withAttributes: hAttr)
                let pillRect = CGRect(x: xLeft, y: curY, width: hSize.width + 18, height: 24)
                accent.withAlphaComponent(0.12).setFill()
                UIBezierPath(roundedRect: pillRect, cornerRadius: 12).fill()
                (tagText as NSString).draw(at: CGPoint(x: pillRect.minX + 9, y: pillRect.minY + 4), withAttributes: hAttr)
            }

            // 4. 底部品牌水印栏
            let footY = bodyRect.maxY + 15
            let footCol: UIColor = isDark ? UIColor.white.withAlphaComponent(0.50) : UIColor.black.withAlphaComponent(0.42)
            let leftText = "知行 · \(bundle.quote.name) (\(bundle.quote.code)) 讨论区"
            (leftText as NSString).draw(
                in: CGRect(x: outerPad + 4, y: footY, width: totalW - outerPad * 2 - 115, height: 18),
                withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
                    .foregroundColor: footCol,
                ]
            )
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            let nowStr = df.string(from: Date())
            let rAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
                .foregroundColor: footCol,
            ]
            let rSize = (nowStr as NSString).size(withAttributes: rAttr)
            (nowStr as NSString).draw(at: CGPoint(x: totalW - outerPad - 4 - rSize.width, y: footY), withAttributes: rAttr)
        }
    }
}

// MARK: - 顶部 Hero 卡片支付宝风格趋势渐变背景 + 立体渐变折线箭头与星芒装饰

private final class HeroTrendGlowView: UIView {
    private var tint: UIColor
    private var isUp: Bool

    init(tintColor: UIColor, isUp: Bool) {
        tint = tintColor
        self.isUp = isUp
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func updateTrend(tintColor: UIColor, isUp: Bool) {
        tint = tintColor
        self.isUp = isUp
        setNeedsDisplay()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            setNeedsDisplay()
        }
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext(), rect.width > 20, rect.height > 20 else { return }
        let isDark = traitCollection.userInterfaceStyle == .dark
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        // 1. 顶部柔光渐变带（对齐支付宝：涨为柔粉暖红光带、跌为柔青翠绿光带，浅色/深色/玻璃自适应）
        let topAlpha: CGFloat = isDark ? 0.24 : 0.16
        let midAlpha: CGFloat = isDark ? 0.08 : 0.05
        let washColors = [
            tint.withAlphaComponent(topAlpha).cgColor,
            tint.withAlphaComponent(midAlpha).cgColor,
            tint.withAlphaComponent(0.0).cgColor,
        ] as CFArray
        if let g = CGGradient(colorsSpace: colorSpace, colors: washColors, locations: [0, 0.52, 1.0]) {
            cg.drawLinearGradient(
                g,
                start: CGPoint(x: rect.maxX * 0.85, y: 0),
                end: CGPoint(x: rect.maxX * 0.35, y: rect.maxY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // 右上角柔光径向氛围
        let radialColors = [
            tint.withAlphaComponent(isDark ? 0.28 : 0.20).cgColor,
            tint.withAlphaComponent(0.0).cgColor,
        ] as CFArray
        if let rg = CGGradient(colorsSpace: colorSpace, colors: radialColors, locations: [0, 1]) {
            let center = CGPoint(x: rect.maxX - 36, y: 24)
            cg.drawRadialGradient(rg, startCenter: center, startRadius: 4, endCenter: center, endRadius: 96, options: [])
        }

        // 2. 右上角立体渐变趋势折线箭头（对齐图2支付宝粉红/翠绿立体大箭头，垂直居中更大气）
        let arrowBox = CGRect(x: rect.maxX - 92, y: max(12, (rect.height - 58) * 0.5), width: 78, height: 58)
        let arrowPath = UIBezierPath()
        if isUp {
            // 上升折线 + 实心三角箭头
            arrowPath.move(to: CGPoint(x: arrowBox.minX + 6, y: arrowBox.maxY - 10))
            arrowPath.addLine(to: CGPoint(x: arrowBox.minX + 26, y: arrowBox.minY + 18))
            arrowPath.addLine(to: CGPoint(x: arrowBox.minX + 38, y: arrowBox.maxY - 16))
            arrowPath.addLine(to: CGPoint(x: arrowBox.maxX - 14, y: arrowBox.minY + 12))
        } else {
            // 下跌折线
            arrowPath.move(to: CGPoint(x: arrowBox.minX + 6, y: arrowBox.minY + 14))
            arrowPath.addLine(to: CGPoint(x: arrowBox.minX + 26, y: arrowBox.maxY - 16))
            arrowPath.addLine(to: CGPoint(x: arrowBox.minX + 38, y: arrowBox.minY + 18))
            arrowPath.addLine(to: CGPoint(x: arrowBox.maxX - 14, y: arrowBox.maxY - 12))
        }
        arrowPath.lineWidth = 10.5
        arrowPath.lineCapStyle = .round
        arrowPath.lineJoinStyle = .round

        // 箭头头部三角形
        let headPath = UIBezierPath()
        if isUp {
            headPath.move(to: CGPoint(x: arrowBox.maxX - 2, y: arrowBox.minY + 2))
            headPath.addLine(to: CGPoint(x: arrowBox.maxX - 24, y: arrowBox.minY + 5))
            headPath.addLine(to: CGPoint(x: arrowBox.maxX - 8, y: arrowBox.minY + 25))
            headPath.close()
        } else {
            headPath.move(to: CGPoint(x: arrowBox.maxX - 2, y: arrowBox.maxY - 2))
            headPath.addLine(to: CGPoint(x: arrowBox.maxX - 24, y: arrowBox.maxY - 5))
            headPath.addLine(to: CGPoint(x: arrowBox.maxX - 8, y: arrowBox.maxY - 25))
            headPath.close()
        }

        // 用渐变色填充折线与箭头，并带柔和投影增强立体质感
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: 4), blur: 8, color: tint.withAlphaComponent(isDark ? 0.35 : 0.28).cgColor)
        let strokedLine = arrowPath.cgPath.copy(strokingWithWidth: 10.5, lineCap: .round, lineJoin: .round, miterLimit: 4)
        let combined = CGMutablePath()
        combined.addPath(strokedLine)
        combined.addPath(headPath.cgPath)
        cg.addPath(combined)
        cg.clip()

        let startCol = tint.withAlphaComponent(isDark ? 0.32 : 0.25)
        let endCol = tint.withAlphaComponent(isDark ? 0.88 : 0.78)
        let arrowColors = [startCol.cgColor, endCol.cgColor] as CFArray
        if let ag = CGGradient(colorsSpace: colorSpace, colors: arrowColors, locations: [0, 1]) {
            cg.drawLinearGradient(
                ag,
                start: CGPoint(x: arrowBox.minX, y: arrowBox.maxY),
                end: CGPoint(x: arrowBox.maxX, y: arrowBox.minY),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        cg.restoreGState()

        // 3. 两枚精致四角星芒点缀（对齐图2右上角小星芒）
        func drawSparkle(center: CGPoint, radius r: CGFloat, alpha: CGFloat) {
            let sp = UIBezierPath()
            sp.move(to: CGPoint(x: center.x, y: center.y - r))
            sp.addQuadCurve(to: CGPoint(x: center.x + r, y: center.y), controlPoint: center)
            sp.addQuadCurve(to: CGPoint(x: center.x, y: center.y + r), controlPoint: center)
            sp.addQuadCurve(to: CGPoint(x: center.x - r, y: center.y), controlPoint: center)
            sp.addQuadCurve(to: CGPoint(x: center.x, y: center.y - r), controlPoint: center)
            sp.close()
            tint.withAlphaComponent(alpha).setFill()
            sp.fill()
        }
        drawSparkle(center: CGPoint(x: arrowBox.minX - 6, y: arrowBox.minY + 14), radius: 3.5, alpha: isDark ? 0.55 : 0.45)
        drawSparkle(center: CGPoint(x: arrowBox.maxX + 2, y: arrowBox.maxY - 12), radius: 4.2, alpha: isDark ? 0.75 : 0.65)
    }
}

// MARK: - 淡主题色渐变作者卡视图

private final class ThemeSoftGradientCardView: UIView {
    private let grad = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = 18
        layer.cornerCurve = .continuous
        clipsToBounds = true
        layer.borderWidth = 0.5
        grad.startPoint = CGPoint(x: 0, y: 0)
        grad.endPoint = CGPoint(x: 1, y: 1)
        layer.insertSublayer(grad, at: 0)
        applyColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func updateTintColor(_ tintColor: UIColor) {
        grad.colors = [
            tintColor.withAlphaComponent(0.24).cgColor,
            tintColor.withAlphaComponent(0.0).cgColor,
        ]
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyColors()
    }

    private func applyColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let accent = AppTheme.primaryColor.resolvedColor(with: traitCollection)
        grad.colors = [
            accent.withAlphaComponent(isDark ? 0.22 : 0.14).cgColor,
            accent.withAlphaComponent(isDark ? 0.06 : 0.04).cgColor,
        ]
        layer.borderColor = accent.withAlphaComponent(isDark ? 0.26 : 0.18).cgColor
    }
}

// MARK: - 全屏多图放大与左右滑动浏览器（支持双指缩放）

final class FundDiscussionImageBrowserViewController: UIViewController, UIScrollViewDelegate {
    private let imageURLs: [String]
    private var currentIndex: Int

    private let pagingScroll = UIScrollView()
    private let pageLabel = UILabel()
    private var zoomScrolls: [UIScrollView] = []
    private var imageViews: [UIImageView] = []
    private var didInitialScroll = false

    init(imageURLs: [String], initialIndex: Int) {
        self.imageURLs = imageURLs
        currentIndex = max(0, min(imageURLs.count - 1, initialIndex))
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        pagingScroll.isPagingEnabled = true
        pagingScroll.showsHorizontalScrollIndicator = false
        pagingScroll.delegate = self
        pagingScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pagingScroll)

        pageLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        pageLabel.textColor = .white
        pageLabel.textAlignment = .center
        pageLabel.text = "\(currentIndex + 1) / \(imageURLs.count)"
        pageLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pageLabel)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)),
            for: .normal
        )
        closeBtn.tintColor = .white
        closeBtn.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        closeBtn.layer.cornerRadius = 16
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(dismissSelf), for: .touchUpInside)
        view.addSubview(closeBtn)

        NSLayoutConstraint.activate([
            pagingScroll.topAnchor.constraint(equalTo: view.topAnchor),
            pagingScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pagingScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pagingScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            pageLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            pageLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),

            closeBtn.centerYAnchor.constraint(equalTo: pageLabel.centerYAnchor),
            closeBtn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            closeBtn.widthAnchor.constraint(equalToConstant: 32),
            closeBtn.heightAnchor.constraint(equalToConstant: 32),
        ])

        for urlStr in imageURLs {
            let zScroll = UIScrollView()
            zScroll.minimumZoomScale = 1.0
            zScroll.maximumZoomScale = 4.0
            zScroll.bouncesZoom = true
            zScroll.isMultipleTouchEnabled = true
            zScroll.delegate = self
            zScroll.showsVerticalScrollIndicator = false
            zScroll.showsHorizontalScrollIndicator = false

            let iv = UIImageView()
            iv.contentMode = .scaleAspectFit
            iv.isUserInteractionEnabled = true
            zScroll.addSubview(iv)

            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTapZoom(_:)))
            doubleTap.numberOfTapsRequired = 2
            zScroll.addGestureRecognizer(doubleTap)

            DiscussionImageLoader.shared.load(urlString: urlStr) { [weak iv] img in
                iv?.image = img
            }
            pagingScroll.addSubview(zScroll)
            zoomScrolls.append(zScroll)
            imageViews.append(iv)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = pagingScroll.bounds.width
        let h = pagingScroll.bounds.height
        guard w > 0, h > 0 else { return }
        pagingScroll.contentSize = CGSize(width: w * CGFloat(imageURLs.count), height: h)
        for (i, z) in zoomScrolls.enumerated() {
            z.frame = CGRect(x: CGFloat(i) * w, y: 0, width: w, height: h)
            if z.zoomScale == 1.0 {
                imageViews[i].frame = z.bounds
            }
        }
        if !didInitialScroll {
            didInitialScroll = true
            pagingScroll.setContentOffset(CGPoint(x: CGFloat(currentIndex) * w, y: 0), animated: false)
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        guard let idx = zoomScrolls.firstIndex(of: scrollView) else { return nil }
        return imageViews[idx]
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        guard let idx = zoomScrolls.firstIndex(of: scrollView) else { return }
        let iv = imageViews[idx]
        let offsetX = max((scrollView.bounds.width - scrollView.contentSize.width) * 0.5, 0)
        let offsetY = max((scrollView.bounds.height - scrollView.contentSize.height) * 0.5, 0)
        iv.center = CGPoint(x: scrollView.contentSize.width * 0.5 + offsetX, y: scrollView.contentSize.height * 0.5 + offsetY)
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        guard scrollView === pagingScroll, scrollView.bounds.width > 0 else { return }
        let newIdx = max(0, min(imageURLs.count - 1, Int(round(scrollView.contentOffset.x / scrollView.bounds.width))))
        if newIdx != currentIndex {
            // 切换图片时还原上一张缩放比例
            if currentIndex < zoomScrolls.count {
                zoomScrolls[currentIndex].setZoomScale(1.0, animated: false)
            }
            currentIndex = newIdx
        }
        pageLabel.text = "\(currentIndex + 1) / \(imageURLs.count)"
    }

    @objc private func handleDoubleTapZoom(_ gesture: UITapGestureRecognizer) {
        guard let zScroll = gesture.view as? UIScrollView else { return }
        if zScroll.zoomScale > 1.05 {
            zScroll.setZoomScale(1.0, animated: true)
        } else {
            let targetScale: CGFloat = 2.5
            let pt = gesture.location(in: zScroll)
            let w = zScroll.bounds.width / targetScale
            let h = zScroll.bounds.height / targetScale
            let zoomRect = CGRect(x: pt.x - w * 0.5, y: pt.y - h * 0.5, width: w, height: h)
            zScroll.zoom(to: zoomRect, animated: true)
        }
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }
}
