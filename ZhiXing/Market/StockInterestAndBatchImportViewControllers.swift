//
//  StockInterestAndBatchImportViewControllers.swift
//  ZhiXing
//
//  股票自选：兴趣找股（层叠滑动发现弹窗） + 自定义「添加股票」底部选择框 + 识图批量导入股票（引导 / 扫描动画 / 识别结果）
//  全面兼容浅色、深色、液态玻璃与 App 主题色
//

import PhotosUI
import UIKit
import Vision

// MARK: - 1. 兴趣找股数据模型与实时拉取服务

private struct InterestStockCardModel {
    let quote: MarketQuote
    let sectorName: String
    let pct5Day: Double?
    let pct1Month: Double?
    let reasonTitle: String
    let reasonDesc: String
    var sparkPoints: [Double]
}

private final class InterestStockDiscoveryService {
    static let shared = InterestStockDiscoveryService()

    /// 拉取多市场真实活跃股票池（复用 App 已验证可用的 A 股 / 港股 / 美股实时榜单接口，自动排除已自选股票并随机打散）
    func fetchCandidates(excluding watchedIds: Set<String>, completion: @escaping ([InterestStockCardModel]) -> Void) {
        let group = DispatchGroup()
        let lock = NSLock()
        var pool: [MarketQuote] = []
        var seen = watchedIds

        func appendQuotes(_ quotes: [MarketQuote]) {
            lock.lock()
            for q in quotes {
                guard q.price > 0, !q.name.contains("ST"), !seen.contains(q.id) else { continue }
                seen.insert(q.id)
                pool.append(q)
            }
            lock.unlock()
        }

        // 1. A 股涨幅榜
        group.enter()
        MarketService.shared.fetchLiveCNStockRanking(tabIndex: 0, mainBoardOnly: false) { quotes in
            appendQuotes(Array(quotes.prefix(20)))
            group.leave()
        }
        // 2. A 股热门成交额/活跃榜
        group.enter()
        MarketService.shared.fetchLiveCNStockRanking(tabIndex: 2, mainBoardOnly: false) { quotes in
            appendQuotes(Array(quotes.prefix(20)))
            group.leave()
        }
        // 3. 港股热门榜
        group.enter()
        MarketService.shared.fetchLiveHKStockRanking(tabIndex: 0) { rows in
            appendQuotes(Array(rows.prefix(12).map(\.quote)))
            group.leave()
        }
        // 4. 美股热门榜
        group.enter()
        MarketService.shared.fetchLiveUSStockRanking(tabIndex: 0) { rows in
            appendQuotes(Array(rows.prefix(12).map(\.quote)))
            group.leave()
        }

        group.notify(queue: .main) {
            if pool.isEmpty {
                completion(Self.fallbackCandidates(excluding: watchedIds))
                return
            }
            pool.shuffle()
            let models: [InterestStockCardModel] = pool.map { q in
                let sector: String = {
                    switch q.region {
                    case .cnSH: return q.code.hasPrefix("688") ? "科创板热门" : "沪市活跃股"
                    case .cnSZ: return q.code.hasPrefix("300") ? "创业板热门" : "深市活跃股"
                    case .hk: return "港股热门标的"
                    case .us: return "美股人气标的"
                    default: return "热门股票"
                    }
                }()
                let turnVal = Double(q.turnoverRateText.replacingOccurrences(of: "%", with: ""))
                let (rTitle, rDesc) = Self.buildReason(sector: sector, pct: q.changePercent, d5: nil, m1: nil, turn: turnVal)
                return InterestStockCardModel(
                    quote: q,
                    sectorName: sector,
                    pct5Day: nil,
                    pct1Month: nil,
                    reasonTitle: rTitle,
                    reasonDesc: rDesc,
                    sparkPoints: []
                )
            }
            completion(models)
        }
    }

    /// 异步补全单只股票的近 5 日 / 近 1 月真实涨跌幅与近期走势曲线
    func enrichCardMetrics(for quote: MarketQuote, completion: @escaping (_ d5: Double?, _ m1: Double?, _ pts: [Double]) -> Void) {
        StockDetailService.shared.fetchChartCandles(for: quote, period: .day) { candles in
            let closes = candles.map(\.close).filter { $0 > 0 }
            guard let last = closes.last, closes.count >= 2 else {
                completion(nil, nil, [])
                return
            }
            let d5: Double? = {
                let idx = max(0, closes.count - 6)
                let base = closes[idx]
                return base > 0 ? ((last - base) / base * 100.0) : nil
            }()
            let m1: Double? = {
                let idx = max(0, closes.count - 22)
                let base = closes[idx]
                return base > 0 ? ((last - base) / base * 100.0) : nil
            }()
            let recentPts = Array(closes.suffix(22))
            completion(d5, m1, recentPts)
        }
    }

    private static func buildReason(sector: String, pct: Double, d5: Double?, m1: Double?, turn: Double?) -> (String, String) {
        let sec = sector.isEmpty ? "热门板块" : sector
        if let m1, m1 >= 20 {
            return ("近 1 月强势异动股", "所属「\(sec)」板块近一月累计涨幅突出，交投活跃，适合持续跟踪趋势与量能变化。")
        }
        if let d5, d5 >= 6 {
            return ("近 5 日资金活跃上榜", "「\(sec)」板块近期资金关注度提升，短线趋势走强，换手表现较为充分。")
        }
        if pct >= 3 {
            return ("今日盘面领涨热门股", "所属「\(sec)」板块表现强势，今日放量拉升，市场关注度位居前列。")
        }
        if let turn, turn >= 6 {
            return ("近期高换手人气标的", "「\(sec)」板块活跃标的，盘中成交与换手保持高位，弹性特征明显。")
        }
        return ("近期热门股票上榜", "「\(sec)」板块核心代表标的，主力资金持续关注，适合加入自选长期观察。")
    }

    private static func fallbackCandidates(excluding watchedIds: Set<String>) -> [InterestStockCardModel] {
        let base: [(String, String, MarketRegion, String, Double, Double, Double, Double, String)] = [
            ("sh688256", "寒武纪-U", .cnSH, "AI 算力芯片", 684.20, 4.82, 11.35, 34.60, "2856亿"),
            ("sz300750", "宁德时代", .cnSZ, "动力电池龙头", 276.50, 2.36, 5.12, 14.20, "1.22万亿"),
            ("sh600519", "贵州茅台", .cnSH, "白酒核心资产", 1518.60, 0.86, 2.14, 5.40, "1.90万亿"),
            ("sh600030", "中信证券", .cnSH, "券商龙头", 28.45, 1.48, 4.05, 12.80, "4210亿"),
            ("sz002594", "比亚迪", .cnSZ, "新能源汽车", 298.40, 1.92, 6.28, 16.50, "8680亿"),
            ("sh600036", "招商银行", .cnSH, "高股息银行", 39.20, 0.54, 1.85, 6.90, "9880亿"),
        ]
        return base.compactMap { row in
            guard !watchedIds.contains(row.0) else { return nil }
            let code = String(row.0.dropFirst(2))
            let q = MarketQuote(
                id: row.0, code: code, name: row.1, shortName: row.1,
                kind: .stock, region: row.2,
                price: row.4, prevClose: row.4 / (1 + row.5 / 100.0),
                open: row.4, high: row.4, low: row.4,
                change: row.4 * row.5 / 100.0, changePercent: row.5,
                volumeText: "--", turnoverRateText: "2.35%", peText: "--", marketCapText: row.8
            )
            let (rt, rd) = buildReason(sector: row.3, pct: row.5, d5: row.6, m1: row.7, turn: 2.35)
            return InterestStockCardModel(
                quote: q, sectorName: row.3, pct5Day: row.6, pct1Month: row.7,
                reasonTitle: rt, reasonDesc: rd, sparkPoints: []
            )
        }
    }
}

// MARK: - 2. 兴趣找股层叠卡片弹窗（主题色氛围渐变 + 3 层叠影 + 左右滑切下一只 + 底部加自选）

final class StockInterestDiscoveryViewController: UIViewController {
    private let targetGroupId: String
    var onOpenStockDetail: ((MarketQuote) -> Void)?

    private let dimView = UIView()
    private let sheetView = UIView()
    private let sheetBlurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
    private let heroGradient = CAGradientLayer()
    private let heroGradientHost = UIView()
    private let closeButton = UIButton(type: .system)
    private let sloganLabel = UILabel()
    private let deckContainer = UIView()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    private let skipButton = UIButton(type: .system)
    private let addButton = UIButton(type: .system)
    private let disclaimerLabel = UILabel()

    private var candidates: [InterestStockCardModel] = []
    private var currentIndex = 0
    private var isAnimatingSwipe = false
    private var visibleCards: [InterestDeckCardView] = []
    private var sheetBottomConstraint: NSLayoutConstraint?

    init(targetGroupId: String) {
        self.targetGroupId = targetGroupId
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        setupLayout()
        applyTheme()
        loadCandidates()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        animateSheetIn()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        heroGradient.frame = heroGradientHost.bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyTheme()
            rebuildDeck()
        }
    }

    private func setupLayout() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        dimView.alpha = 0
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(dismissAnimated)))
        view.addSubview(dimView)

        sheetView.layer.cornerRadius = 26
        sheetView.layer.cornerCurve = .continuous
        sheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetView.clipsToBounds = true
        sheetView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheetView)

        sheetBlurView.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(sheetBlurView)

        heroGradientHost.isUserInteractionEnabled = false
        heroGradientHost.translatesAutoresizingMaskIntoConstraints = false
        heroGradient.startPoint = CGPoint(x: 0.5, y: 0)
        heroGradient.endPoint = CGPoint(x: 0.5, y: 1)
        heroGradientHost.layer.addSublayer(heroGradient)
        sheetView.addSubview(heroGradientHost)

        // 极淡柔和装饰圆球与倾斜小卡片（与确认效果图一致）
        let decorView = InterestHeroDecorView()
        decorView.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(decorView)

        closeButton.setImage(
            UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)),
            for: .normal
        )
        closeButton.tintColor = .white
        closeButton.backgroundColor = UIColor.white.withAlphaComponent(0.14)
        closeButton.layer.cornerRadius = 14
        closeButton.layer.borderWidth = 1.4
        closeButton.layer.borderColor = UIColor.white.withAlphaComponent(0.85).cgColor
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(self, action: #selector(dismissAnimated), for: .touchUpInside)
        sheetView.addSubview(closeButton)

        sloganLabel.text = "通过兴趣找股 · 发现好股票"
        sloganLabel.font = .systemFont(ofSize: 20, weight: .bold)
        sloganLabel.textColor = .white
        sloganLabel.textAlignment = .center
        sloganLabel.layer.shadowColor = UIColor.black.cgColor
        sloganLabel.layer.shadowOpacity = 0.12
        sloganLabel.layer.shadowRadius = 6
        sloganLabel.layer.shadowOffset = CGSize(width: 0, height: 2)
        sloganLabel.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(sloganLabel)

        deckContainer.backgroundColor = .clear
        deckContainer.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(deckContainer)

        loadingIndicator.color = .white
        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        deckContainer.addSubview(loadingIndicator)

        skipButton.setTitle("换一个", for: .normal)
        skipButton.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .bold)
        skipButton.layer.cornerRadius = 12
        skipButton.layer.cornerCurve = .continuous
        skipButton.addTarget(self, action: #selector(skipTapped), for: .touchUpInside)

        addButton.setTitle("加自选", for: .normal)
        addButton.setTitleColor(.white, for: .normal)
        addButton.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .bold)
        addButton.layer.cornerRadius = 12
        addButton.layer.cornerCurve = .continuous
        addButton.addTarget(self, action: #selector(addTapped), for: .touchUpInside)

        let btnRow = UIStackView(arrangedSubviews: [skipButton, addButton])
        btnRow.axis = .horizontal
        btnRow.distribution = .fillEqually
        btnRow.spacing = 14
        btnRow.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(btnRow)

        disclaimerLabel.text = "免责声明：本页面根据第三方提供的公开数据及信息进行展示，不构成投资建议，投资者应独立决策并自行承担风险。市场有风险，入市需谨慎。"
        disclaimerLabel.font = .systemFont(ofSize: 10.5)
        disclaimerLabel.textColor = .tertiaryLabel
        disclaimerLabel.numberOfLines = 0
        disclaimerLabel.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(disclaimerLabel)

        let bottomC = sheetView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: 720)
        sheetBottomConstraint = bottomC

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheetView.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 34),
            bottomC,

            sheetBlurView.topAnchor.constraint(equalTo: sheetView.topAnchor),
            sheetBlurView.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            sheetBlurView.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            sheetBlurView.bottomAnchor.constraint(equalTo: sheetView.bottomAnchor),

            heroGradientHost.topAnchor.constraint(equalTo: sheetView.topAnchor),
            heroGradientHost.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            heroGradientHost.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            heroGradientHost.heightAnchor.constraint(equalToConstant: 360),

            decorView.topAnchor.constraint(equalTo: sheetView.topAnchor),
            decorView.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            decorView.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            decorView.heightAnchor.constraint(equalToConstant: 120),

            closeButton.topAnchor.constraint(equalTo: sheetView.topAnchor, constant: 16),
            closeButton.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 28),
            closeButton.heightAnchor.constraint(equalToConstant: 28),

            sloganLabel.topAnchor.constraint(equalTo: sheetView.topAnchor, constant: 48),
            sloganLabel.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 24),
            sloganLabel.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -24),

            deckContainer.topAnchor.constraint(equalTo: sloganLabel.bottomAnchor, constant: 18),
            deckContainer.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 22),
            deckContainer.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -22),
            deckContainer.heightAnchor.constraint(equalToConstant: 396),

            loadingIndicator.centerXAnchor.constraint(equalTo: deckContainer.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: deckContainer.centerYAnchor),

            btnRow.topAnchor.constraint(equalTo: deckContainer.bottomAnchor, constant: 16),
            btnRow.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 22),
            btnRow.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -22),
            btnRow.heightAnchor.constraint(equalToConstant: 46),

            disclaimerLabel.topAnchor.constraint(equalTo: btnRow.bottomAnchor, constant: 14),
            disclaimerLabel.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor, constant: 22),
            disclaimerLabel.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor, constant: -22),
            disclaimerLabel.bottomAnchor.constraint(equalTo: sheetView.safeAreaLayoutGuide.bottomAnchor, constant: -16),
        ])
    }

    private func applyTheme() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glass = AppGlassTheme.isEnabled
        let primary = AppTheme.primaryColor.resolvedColor(with: traitCollection)

        sheetBlurView.isHidden = !glass
        if glass {
            sheetView.backgroundColor = isDark
                ? UIColor(red: 0.09, green: 0.10, blue: 0.16, alpha: 0.78)
                : UIColor(red: 0.96, green: 0.97, blue: 1.0, alpha: 0.78)
        } else {
            sheetView.backgroundColor = isDark
                ? UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1)
                : UIColor(red: 0.97, green: 0.98, blue: 0.99, alpha: 1)
        }

        let topA: CGFloat = isDark ? 0.86 : 0.96
        let midA: CGFloat = isDark ? 0.48 : 0.76
        let lowA: CGFloat = isDark ? 0.12 : 0.18
        heroGradient.colors = [
            primary.withAlphaComponent(topA).cgColor,
            primary.withAlphaComponent(midA).cgColor,
            primary.withAlphaComponent(lowA).cgColor,
            primary.withAlphaComponent(0.0).cgColor,
        ]
        heroGradient.locations = [0.0, 0.42, 0.76, 1.0]

        skipButton.backgroundColor = primary.withAlphaComponent(isDark ? 0.22 : 0.11)
        skipButton.setTitleColor(primary, for: .normal)
        addButton.backgroundColor = primary
        addButton.layer.shadowColor = primary.cgColor
        addButton.layer.shadowOpacity = 0.28
        addButton.layer.shadowRadius = 10
        addButton.layer.shadowOffset = CGSize(width: 0, height: 4)
    }

    private func animateSheetIn() {
        sheetBottomConstraint?.constant = 0
        UIView.animate(withDuration: 0.34, delay: 0, usingSpringWithDamping: 0.88, initialSpringVelocity: 0.4) {
            self.dimView.alpha = 1
            self.view.layoutIfNeeded()
        }
    }

    @objc private func dismissAnimated() {
        sheetBottomConstraint?.constant = 760
        UIView.animate(withDuration: 0.24, animations: {
            self.dimView.alpha = 0
            self.view.layoutIfNeeded()
        }) { _ in
            self.dismiss(animated: false)
        }
    }

    private func loadCandidates() {
        loadingIndicator.startAnimating()
        let watchedIds = Set(MarketStore.shared.watchlist.map(\.id))
        InterestStockDiscoveryService.shared.fetchCandidates(excluding: watchedIds) { [weak self] list in
            guard let self else { return }
            self.loadingIndicator.stopAnimating()
            self.candidates = list
            self.currentIndex = 0
            self.rebuildDeck()
            self.prefetchSparklines(around: 0)
        }
    }

    private func prefetchSparklines(around index: Int) {
        guard !candidates.isEmpty else { return }
        for offset in 0 ..< min(3, candidates.count) {
            let idx = (index + offset) % candidates.count
            guard candidates[idx].sparkPoints.isEmpty else { continue }
            let q = candidates[idx].quote
            InterestStockDiscoveryService.shared.enrichCardMetrics(for: q) { [weak self] d5, m1, pts in
                guard let self,
                      let matchIdx = self.candidates.firstIndex(where: { $0.quote.id == q.id })
                else { return }
                let cur = self.candidates[matchIdx]
                self.candidates[matchIdx] = InterestStockCardModel(
                    quote: cur.quote,
                    sectorName: cur.sectorName,
                    pct5Day: d5 ?? cur.pct5Day,
                    pct1Month: m1 ?? cur.pct1Month,
                    reasonTitle: cur.reasonTitle,
                    reasonDesc: cur.reasonDesc,
                    sparkPoints: pts.isEmpty ? cur.sparkPoints : pts
                )
                if let card = self.visibleCards.first(where: { $0.quoteId == q.id }) {
                    card.updateMetrics(d5: d5, m1: m1, points: pts, isUp: q.changePercent >= 0)
                }
            }
        }
    }

    private func rebuildDeck() {
        visibleCards.forEach { $0.removeFromSuperview() }
        visibleCards.removeAll()
        guard !candidates.isEmpty else { return }

        let layerCount = min(3, candidates.count)
        // 从底层（pos-2）到顶层（pos-0）依次叠放，底边居中缩放确保露出清晰 3 层叠影
        for offset in stride(from: layerCount - 1, through: 0, by: -1) {
            let idx = (currentIndex + offset) % candidates.count
            let model = candidates[idx]
            let card = InterestDeckCardView(model: model)
            card.translatesAutoresizingMaskIntoConstraints = false
            deckContainer.addSubview(card)
            NSLayoutConstraint.activate([
                card.topAnchor.constraint(equalTo: deckContainer.topAnchor),
                card.leadingAnchor.constraint(equalTo: deckContainer.leadingAnchor),
                card.trailingAnchor.constraint(equalTo: deckContainer.trailingAnchor),
                card.bottomAnchor.constraint(equalTo: deckContainer.bottomAnchor, constant: -24),
            ])
            applyStackTransform(to: card, position: offset)

            if offset == 0 {
                card.isUserInteractionEnabled = true
                let pan = UIPanGestureRecognizer(target: self, action: #selector(handleCardPan(_:)))
                card.addGestureRecognizer(pan)
                let tap = UITapGestureRecognizer(target: self, action: #selector(handleCardTap))
                tap.require(toFail: pan)
                card.addGestureRecognizer(tap)
            } else {
                card.isUserInteractionEnabled = false
            }
            visibleCards.append(card)
        }
    }

    private func applyStackTransform(to card: InterestDeckCardView, position: Int) {
        switch position {
        case 0:
            card.transform = .identity
            card.alpha = 1.0
        case 1:
            card.transform = CGAffineTransform(translationX: 0, y: 12).scaledBy(x: 0.935, y: 0.985)
            card.alpha = 0.94
        default:
            card.transform = CGAffineTransform(translationX: 0, y: 23).scaledBy(x: 0.87, y: 0.97)
            card.alpha = 0.82
        }
    }

    @objc private func handleCardPan(_ pan: UIPanGestureRecognizer) {
        guard !isAnimatingSwipe, let topCard = visibleCards.last else { return }
        let translation = pan.translation(in: deckContainer)
        let dx = translation.x
        let dy = translation.y * 0.22

        switch pan.state {
        case .changed:
            let rot = max(-0.32, min(0.32, dx / 720.0))
            topCard.transform = CGAffineTransform(translationX: dx, y: dy).rotated(by: rot)
            let progress = min(abs(dx) / 90.0, 1.0)
            topCard.updateSwipeStamp(dx: dx, progress: progress)
        case .ended, .cancelled:
            let vx = pan.velocity(in: deckContainer).x
            // 左右滑动均只切换下一只股票，不自动加自选
            if dx < -85 || vx < -550 {
                completeSwipe(direction: -1, addToWatchlist: false)
            } else if dx > 85 || vx > 550 {
                completeSwipe(direction: 1, addToWatchlist: false)
            } else {
                UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.78, initialSpringVelocity: 0.5) {
                    topCard.transform = .identity
                    topCard.updateSwipeStamp(dx: 0, progress: 0)
                }
            }
        default:
            break
        }
    }

    @objc private func handleCardTap() {
        guard !candidates.isEmpty else { return }
        let quote = candidates[currentIndex % candidates.count].quote
        let callback = onOpenStockDetail
        dismiss(animated: false) {
            callback?(quote)
        }
    }

    @objc private func skipTapped() {
        completeSwipe(direction: -1, addToWatchlist: false)
    }

    @objc private func addTapped() {
        completeSwipe(direction: 1, addToWatchlist: true)
    }

    private func completeSwipe(direction: CGFloat, addToWatchlist: Bool) {
        guard !isAnimatingSwipe, !candidates.isEmpty, let topCard = visibleCards.last else { return }
        isAnimatingSwipe = true

        let safeIdx = currentIndex % candidates.count
        let curModel = candidates[safeIdx]
        if addToWatchlist {
            MarketStore.shared.addStock(curModel.quote, toGroupId: targetGroupId)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showToast("已将「\(curModel.quote.name)」加入股票自选")
        } else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }

        let targetX = direction * (view.bounds.width + 140)
        let targetRot = direction * 0.28

        UIView.animate(withDuration: 0.30, delay: 0, options: [.curveEaseOut], animations: {
            topCard.transform = CGAffineTransform(translationX: targetX, y: 26).rotated(by: targetRot)
            topCard.alpha = 0
            // 下方叠卡同步平滑上浮
            if self.visibleCards.count >= 2 {
                self.applyStackTransform(to: self.visibleCards[self.visibleCards.count - 2], position: 0)
            }
            if self.visibleCards.count >= 3 {
                self.applyStackTransform(to: self.visibleCards[self.visibleCards.count - 3], position: 1)
            }
        }) { _ in
            if addToWatchlist {
                // 已加入自选的股票立即从候选池移除，不再重复出现
                self.candidates.remove(at: safeIdx)
                if self.candidates.isEmpty {
                    self.currentIndex = 0
                    self.loadCandidates()
                } else {
                    self.currentIndex = safeIdx % self.candidates.count
                    self.rebuildDeck()
                    self.prefetchSparklines(around: self.currentIndex)
                }
            } else {
                self.currentIndex = (safeIdx + 1) % self.candidates.count
                self.rebuildDeck()
                self.prefetchSparklines(around: self.currentIndex)
            }
            self.isAnimatingSwipe = false
        }
    }

    private func showToast(_ text: String) {
        let lbl = UILabel()
        lbl.text = "  \(text)  "
        lbl.font = .systemFont(ofSize: 13, weight: .semibold)
        lbl.textColor = .white
        lbl.backgroundColor = UIColor.black.withAlphaComponent(0.82)
        lbl.layer.cornerRadius = 17
        lbl.clipsToBounds = true
        lbl.alpha = 0
        lbl.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.centerXAnchor.constraint(equalTo: sheetView.centerXAnchor),
            lbl.bottomAnchor.constraint(equalTo: skipButton.topAnchor, constant: -14),
            lbl.heightAnchor.constraint(equalToConstant: 34),
        ])
        UIView.animate(withDuration: 0.2) { lbl.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            UIView.animate(withDuration: 0.22, animations: { lbl.alpha = 0 }) { _ in
                lbl.removeFromSuperview()
            }
        }
    }
}

/// 顶部极淡装饰光球与倾斜小卡片
private final class InterestHeroDecorView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let cs = CGColorSpaceCreateDeviceRGB()

        // 左侧柔和极淡光球
        let orbCenter = CGPoint(x: 78, y: 30)
        let orbCols = [UIColor.white.withAlphaComponent(0.16).cgColor, UIColor.white.withAlphaComponent(0.01).cgColor] as CFArray
        if let g = CGGradient(colorsSpace: cs, colors: orbCols, locations: [0, 1]) {
            cg.drawRadialGradient(g, startCenter: CGPoint(x: 74, y: 26), startRadius: 1, endCenter: orbCenter, endRadius: 15, options: [])
        }

        // 右侧极淡倾斜 K 线小卡片
        cg.saveGState()
        cg.translateBy(x: rect.maxX - 70, y: 54)
        cg.rotate(by: -0.22)
        let box = CGRect(x: -41, y: -28, width: 82, height: 56)
        let path = UIBezierPath(roundedRect: box, cornerRadius: 14)
        UIColor.white.withAlphaComponent(0.09).setFill()
        path.fill()
        UIColor.white.withAlphaComponent(0.10).setStroke()
        path.lineWidth = 1
        path.stroke()

        let line = UIBezierPath()
        line.move(to: CGPoint(x: -22, y: 10))
        line.addLine(to: CGPoint(x: -8, y: -2))
        line.addLine(to: CGPoint(x: 2, y: 4))
        line.addLine(to: CGPoint(x: 20, y: -11))
        line.move(to: CGPoint(x: 11, y: -11))
        line.addLine(to: CGPoint(x: 20, y: -11))
        line.addLine(to: CGPoint(x: 20, y: -2))
        UIColor.white.withAlphaComponent(0.28).setStroke()
        line.lineWidth = 2.6
        line.lineCapStyle = .round
        line.lineJoinStyle = .round
        line.stroke()
        cg.restoreGState()
    }
}

/// 单张兴趣找股卡片视图
private final class InterestDeckCardView: UIView {
    let quoteId: String
    private let sparkView = InterestMiniSparkView()
    private let skipLeftStamp = UILabel()
    private let skipRightStamp = UILabel()

    private let metricsBox = UIView()
    private let d5ValLabel = UILabel()
    private let m1ValLabel = UILabel()

    init(model: InterestStockCardModel) {
        quoteId = model.quote.id
        super.init(frame: .zero)
        setupCard(model)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        refreshCardLayerColors()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshCardLayerColors()
        }
    }

    private func refreshCardLayerColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let primary = AppTheme.primaryColor.resolvedColor(with: traitCollection)
        layer.borderColor = (isDark
            ? UIColor.white.withAlphaComponent(0.12)
            : primary.withAlphaComponent(0.10)).cgColor
        layer.shadowColor = (isDark ? UIColor.black : primary).cgColor
        layer.shadowOpacity = isDark ? 0.36 : 0.14
    }

    private func setupCard(_ m: InterestStockCardModel) {
        let primary = AppTheme.primaryColor

        layer.cornerRadius = 20
        layer.cornerCurve = .continuous
        backgroundColor = UIColor { trait in
            let isDark = trait.userInterfaceStyle == .dark
            if AppGlassTheme.isEnabled {
                return isDark
                    ? UIColor(red: 0.14, green: 0.16, blue: 0.24, alpha: 0.86)
                    : UIColor.white.withAlphaComponent(0.88)
            }
            return isDark
                ? UIColor(red: 0.12, green: 0.13, blue: 0.19, alpha: 1)
                : .white
        }
        layer.borderWidth = 0.8
        layer.shadowRadius = 14
        layer.shadowOffset = CGSize(width: 0, height: 8)
        refreshCardLayerColors()

        let nameLbl = UILabel()
        nameLbl.text = m.quote.name
        nameLbl.font = .systemFont(ofSize: 22, weight: .heavy)
        nameLbl.textColor = .label
        nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let secLbl = UILabel()
        secLbl.text = "  \(m.sectorName)  "
        secLbl.font = .systemFont(ofSize: 11, weight: .semibold)
        secLbl.textColor = .secondaryLabel
        secLbl.layer.cornerRadius = 5
        secLbl.layer.borderWidth = 0.75
        secLbl.layer.borderColor = UIColor.secondaryLabel.withAlphaComponent(0.32).cgColor
        secLbl.clipsToBounds = true
        secLbl.heightAnchor.constraint(equalToConstant: 21).isActive = true
        secLbl.setContentHuggingPriority(.required, for: .horizontal)
        secLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let headRow = UIStackView(arrangedSubviews: [nameLbl, secLbl, UIView()])
        headRow.axis = .horizontal
        headRow.alignment = .center
        headRow.spacing = 8

        let subCode = UILabel()
        let mktPrefix: String = {
            switch m.quote.region {
            case .cnSH: return "SH"
            case .cnSZ: return "SZ"
            case .hk: return "HK"
            case .us: return "US"
            default: return ""
            }
        }()
        subCode.text = "\(mktPrefix) \(m.quote.code) · 现价 \(m.quote.formattedPrice)"
        subCode.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        subCode.textColor = .tertiaryLabel

        // 柔和主题色浅底指标盒（动态适配浅色 / 深色）
        metricsBox.backgroundColor = UIColor { trait in
            let isDark = trait.userInterfaceStyle == .dark
            return AppTheme.primaryColor.resolvedColor(with: trait).withAlphaComponent(isDark ? 0.16 : 0.06)
        }
        metricsBox.layer.cornerRadius = 14
        metricsBox.layer.cornerCurve = .continuous

        let mainPct = UILabel()
        mainPct.text = MarketTheme.formatPercent(m.quote.changePercent)
        mainPct.font = .monospacedDigitSystemFont(ofSize: 24, weight: .heavy)
        mainPct.textColor = MarketTheme.changeColor(for: m.quote.changePercent)
        mainPct.setContentCompressionResistancePriority(.required, for: .horizontal)

        let mainSub = UILabel()
        mainSub.text = "最新涨跌幅"
        mainSub.font = .systemFont(ofSize: 11)
        mainSub.textColor = .secondaryLabel

        let leftCol = UIStackView(arrangedSubviews: [mainPct, mainSub])
        leftCol.axis = .vertical
        leftCol.spacing = 4

        func makeMetricKV(_ title: String, valueLabel: UILabel, pct: Double?) -> UIStackView {
            let k = UILabel()
            k.text = title
            k.font = .systemFont(ofSize: 12)
            k.textColor = .secondaryLabel
            k.setContentCompressionResistancePriority(.required, for: .horizontal)
            if let pct {
                valueLabel.text = MarketTheme.formatPercent(pct)
                valueLabel.textColor = MarketTheme.changeColor(for: pct)
            } else {
                valueLabel.text = "--"
                valueLabel.textColor = .tertiaryLabel
            }
            valueLabel.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            valueLabel.textAlignment = .right
            valueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
            let r = UIStackView(arrangedSubviews: [k, valueLabel])
            r.axis = .horizontal
            r.spacing = 10
            return r
        }

        let rightCol = UIStackView(arrangedSubviews: [
            makeMetricKV("近5日涨跌幅", valueLabel: d5ValLabel, pct: m.pct5Day),
            makeMetricKV("近1月涨跌幅", valueLabel: m1ValLabel, pct: m.pct1Month),
        ])
        rightCol.axis = .vertical
        rightCol.spacing = 7

        let mRow = UIStackView(arrangedSubviews: [leftCol, UIView(), rightCol])
        mRow.axis = .horizontal
        mRow.alignment = .center
        mRow.spacing = 8
        mRow.translatesAutoresizingMaskIntoConstraints = false
        metricsBox.addSubview(mRow)
        NSLayoutConstraint.activate([
            mRow.topAnchor.constraint(equalTo: metricsBox.topAnchor, constant: 13),
            mRow.bottomAnchor.constraint(equalTo: metricsBox.bottomAnchor, constant: -13),
            mRow.leadingAnchor.constraint(equalTo: metricsBox.leadingAnchor, constant: 14),
            mRow.trailingAnchor.constraint(equalTo: metricsBox.trailingAnchor, constant: -14),
        ])

        // 迷你走势图 + 换手/总市值
        let sparkBox = UIView()
        sparkBox.backgroundColor = UIColor.label.withAlphaComponent(0.035)
        sparkBox.layer.cornerRadius = 12
        sparkBox.layer.cornerCurve = .continuous

        sparkView.update(points: m.sparkPoints, isUp: m.quote.changePercent >= 0)
        sparkView.translatesAutoresizingMaskIntoConstraints = false
        sparkView.widthAnchor.constraint(equalToConstant: 144).isActive = true
        sparkView.heightAnchor.constraint(equalToConstant: 40).isActive = true

        let turnLbl = UILabel()
        turnLbl.text = "换手 \(m.quote.turnoverRateText)"
        turnLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        turnLbl.textColor = .label
        turnLbl.textAlignment = .right

        let capLbl = UILabel()
        capLbl.text = "总市值 \(m.quote.marketCapText)"
        capLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        capLbl.textColor = .secondaryLabel
        capLbl.textAlignment = .right

        let metaCol = UIStackView(arrangedSubviews: [turnLbl, capLbl])
        metaCol.axis = .vertical
        metaCol.spacing = 3

        let sparkRow = UIStackView(arrangedSubviews: [sparkView, UIView(), metaCol])
        sparkRow.axis = .horizontal
        sparkRow.alignment = .center
        sparkRow.spacing = 8
        sparkRow.translatesAutoresizingMaskIntoConstraints = false
        sparkBox.addSubview(sparkRow)
        NSLayoutConstraint.activate([
            sparkRow.topAnchor.constraint(equalTo: sparkBox.topAnchor, constant: 9),
            sparkRow.bottomAnchor.constraint(equalTo: sparkBox.bottomAnchor, constant: -9),
            sparkRow.leadingAnchor.constraint(equalTo: sparkBox.leadingAnchor, constant: 12),
            sparkRow.trailingAnchor.constraint(equalTo: sparkBox.trailingAnchor, constant: -12),
        ])

        // 推荐理由标签 + 简评
        let reasonWrap = UIView()
        let reasonPill = UILabel()
        reasonPill.text = "  ✦ \(m.reasonTitle)  "
        reasonPill.font = .systemFont(ofSize: 12.5, weight: .bold)
        reasonPill.textColor = primary
        reasonPill.backgroundColor = primary.withAlphaComponent(0.11)
        reasonPill.layer.cornerRadius = 7
        reasonPill.clipsToBounds = true
        reasonPill.translatesAutoresizingMaskIntoConstraints = false
        reasonWrap.addSubview(reasonPill)
        NSLayoutConstraint.activate([
            reasonPill.topAnchor.constraint(equalTo: reasonWrap.topAnchor),
            reasonPill.bottomAnchor.constraint(equalTo: reasonWrap.bottomAnchor),
            reasonPill.leadingAnchor.constraint(equalTo: reasonWrap.leadingAnchor),
            reasonPill.heightAnchor.constraint(equalToConstant: 25),
        ])

        let descLbl = UILabel()
        descLbl.numberOfLines = 2
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 4
        descLbl.attributedText = NSAttributedString(
            string: m.reasonDesc,
            attributes: [
                .font: UIFont.systemFont(ofSize: 12.5),
                .foregroundColor: UIColor.secondaryLabel,
                .paragraphStyle: p,
            ]
        )

        // 底部极细线 + 右对齐「查看详情 ›」（已按要求去除左下角滑动提示语）
        let hairline = UIView()
        hairline.backgroundColor = UIColor { t in
            t.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.06)
        }
        hairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        let detailHint = UILabel()
        detailHint.text = "查看详情 ›"
        detailHint.font = .systemFont(ofSize: 12, weight: .semibold)
        detailHint.textColor = primary
        detailHint.textAlignment = .right

        let bodyStack = UIStackView(arrangedSubviews: [headRow, subCode, metricsBox, sparkBox, reasonWrap, descLbl, UIView(), hairline, detailHint])
        bodyStack.axis = .vertical
        bodyStack.spacing = 10
        bodyStack.setCustomSpacing(3, after: headRow)
        bodyStack.setCustomSpacing(12, after: subCode)
        bodyStack.setCustomSpacing(7, after: reasonWrap)
        bodyStack.setCustomSpacing(9, after: hairline)
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bodyStack)

        NSLayoutConstraint.activate([
            bodyStack.topAnchor.constraint(equalTo: topAnchor, constant: 18),
            bodyStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            bodyStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),
            bodyStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
        ])

        // 拖动切换浮标（左右滑均为「换一个」）
        for (lbl, isRight) in [(skipLeftStamp, true), (skipRightStamp, false)] {
            lbl.text = "  换一个  "
            lbl.font = .systemFont(ofSize: 13, weight: .heavy)
            lbl.textColor = .secondaryLabel
            lbl.backgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.9)
            lbl.layer.cornerRadius = 8
            lbl.layer.borderWidth = 2
            lbl.layer.borderColor = UIColor.secondaryLabel.cgColor
            lbl.clipsToBounds = true
            lbl.alpha = 0
            lbl.transform = CGAffineTransform(rotationAngle: isRight ? 0.16 : -0.16)
            lbl.translatesAutoresizingMaskIntoConstraints = false
            addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: topAnchor, constant: 18),
                lbl.heightAnchor.constraint(equalToConstant: 28),
                isRight
                    ? lbl.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18)
                    : lbl.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            ])
        }
    }

    func updateMetrics(d5: Double?, m1: Double?, points: [Double], isUp: Bool) {
        if let d5 {
            d5ValLabel.text = MarketTheme.formatPercent(d5)
            d5ValLabel.textColor = MarketTheme.changeColor(for: d5)
        }
        if let m1 {
            m1ValLabel.text = MarketTheme.formatPercent(m1)
            m1ValLabel.textColor = MarketTheme.changeColor(for: m1)
        }
        if points.count >= 2 {
            sparkView.update(points: points, isUp: isUp)
        }
    }

    func updateSwipeStamp(dx: CGFloat, progress: CGFloat) {
        skipLeftStamp.alpha = dx < -14 ? progress : 0
        skipRightStamp.alpha = dx > 14 ? progress : 0
    }
}

private final class InterestMiniSparkView: UIView {
    private var points: [Double] = []
    private var isUp = true

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(points: [Double], isUp: Bool) {
        self.points = points
        self.isUp = isUp
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext(), rect.width > 8, rect.height > 8 else { return }
        let color = MarketTheme.changeColor(for: isUp ? 1 : -1)
        let pts = points.count >= 2
            ? points
            : (isUp ? [1.0, 0.99, 1.01, 1.005, 1.02, 1.018, 1.035, 1.04] : [1.04, 1.035, 1.02, 1.025, 1.01, 1.005, 0.99, 0.985])
        guard let minV = pts.min(), let maxV = pts.max() else { return }
        let span = max(maxV - minV, 0.0001)
        let line = UIBezierPath()
        let fill = UIBezierPath()
        let padY: CGFloat = 4
        let drawH = rect.height - padY * 2
        for (i, v) in pts.enumerated() {
            let x = rect.width * CGFloat(i) / CGFloat(max(pts.count - 1, 1))
            let y = padY + drawH * (1.0 - CGFloat((v - minV) / span))
            if i == 0 {
                line.move(to: CGPoint(x: x, y: y))
                fill.move(to: CGPoint(x: x, y: rect.maxY))
                fill.addLine(to: CGPoint(x: x, y: y))
            } else {
                line.addLine(to: CGPoint(x: x, y: y))
                fill.addLine(to: CGPoint(x: x, y: y))
            }
        }
        fill.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        fill.close()

        cg.saveGState()
        fill.addClip()
        let cs = CGColorSpaceCreateDeviceRGB()
        let cols = [color.withAlphaComponent(0.22).cgColor, color.withAlphaComponent(0.0).cgColor] as CFArray
        if let g = CGGradient(colorsSpace: cs, colors: cols, locations: [0, 1]) {
            cg.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: 0), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
        }
        cg.restoreGState()

        color.setStroke()
        line.lineWidth = 2.0
        line.lineCapStyle = .round
        line.lineJoinStyle = .round
        line.stroke()
    }
}

// MARK: - 3. 自定义「添加股票」底部选择框（图3，适配浅色 / 深色 / 玻璃 UI）

final class StockAddActionSheetViewController: UIViewController {
    struct Option {
        let title: String
        let handler: () -> Void
    }

    private let options: [Option]
    private let dimView = UIView()
    private let sheetView = UIView()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
    private var sheetBottomConstraint: NSLayoutConstraint?

    init(options: [Option]) {
        self.options = options
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        dimView.alpha = 0
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(dismissSelf)))
        view.addSubview(dimView)

        sheetView.layer.cornerRadius = 22
        sheetView.layer.cornerCurve = .continuous
        sheetView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetView.clipsToBounds = true
        sheetView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheetView)

        blurView.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(blurView)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        sheetView.addSubview(stack)

        let hairlineColor = UIColor { t in
            t.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.06)
        }

        for (i, opt) in options.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(opt.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
            btn.setTitleColor(.label, for: .normal)
            btn.heightAnchor.constraint(equalToConstant: 56).isActive = true
            btn.addAction(UIAction { [weak self] _ in
                self?.closeAndRun(opt.handler)
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)

            if i < options.count - 1 {
                let sep = UIView()
                sep.backgroundColor = hairlineColor
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                stack.addArrangedSubview(sep)
            }
        }

        let gap = UIView()
        gap.backgroundColor = UIColor { t in
            t.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.06) : UIColor.black.withAlphaComponent(0.05)
        }
        gap.heightAnchor.constraint(equalToConstant: 8).isActive = true
        stack.addArrangedSubview(gap)

        let cancelBtn = UIButton(type: .system)
        cancelBtn.setTitle("取消", for: .normal)
        cancelBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .regular)
        cancelBtn.setTitleColor(.secondaryLabel, for: .normal)
        cancelBtn.heightAnchor.constraint(equalToConstant: 56).isActive = true
        cancelBtn.addTarget(self, action: #selector(dismissSelf), for: .touchUpInside)
        stack.addArrangedSubview(cancelBtn)

        let bottomC = sheetView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: 320)
        sheetBottomConstraint = bottomC

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: view.topAnchor),
            dimView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            sheetView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomC,

            blurView.topAnchor.constraint(equalTo: sheetView.topAnchor),
            blurView.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            blurView.bottomAnchor.constraint(equalTo: sheetView.bottomAnchor),

            stack.topAnchor.constraint(equalTo: sheetView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: sheetView.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: sheetView.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: sheetView.safeAreaLayoutGuide.bottomAnchor),
        ])

        applyStyle()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        sheetBottomConstraint?.constant = 0
        UIView.animate(withDuration: 0.26, delay: 0, options: [.curveEaseOut]) {
            self.dimView.alpha = 1
            self.view.layoutIfNeeded()
        }
    }

    private func applyStyle() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glass = AppGlassTheme.isEnabled
        blurView.isHidden = !glass
        if glass {
            sheetView.backgroundColor = isDark
                ? UIColor(red: 0.11, green: 0.12, blue: 0.18, alpha: 0.80)
                : UIColor.white.withAlphaComponent(0.76)
        } else {
            sheetView.backgroundColor = isDark
                ? UIColor(red: 0.11, green: 0.12, blue: 0.16, alpha: 1)
                : .white
        }
    }

    private func closeAndRun(_ block: @escaping () -> Void) {
        sheetBottomConstraint?.constant = 320
        UIView.animate(withDuration: 0.20, animations: {
            self.dimView.alpha = 0
            self.view.layoutIfNeeded()
        }) { _ in
            self.dismiss(animated: false, completion: block)
        }
    }

    @objc private func dismissSelf() {
        closeAndRun {}
    }
}

// MARK: - 4. 识图批量导入股票（图4 引导页 → 图5 主题色扫描线动画识别中 → 图6 主题色识别结果页）

final class StockBatchImportViewController: UIViewController, PHPickerViewControllerDelegate, UITableViewDataSource, UITableViewDelegate, UITableViewDragDelegate, UITableViewDropDelegate {
    private enum Phase {
        case guide
        case scanning
        case results
    }

    private struct RecognizedRow {
        let quote: MarketQuote
        var isSelected: Bool
    }

    private let targetGroupId: String
    private var phase: Phase = .guide
    private var recognizedRows: [RecognizedRow] = []

    private let skyBackdrop = MarketSkyHeaderBackdropView()
    private let guideContainer = UIView()
    private let scanContainer = UIView()
    private let scanView = StockOCRScanAnimationView()
    private let resultContainer = UIView()
    private let resultTipLabel = UILabel()
    private let resultTableView = UITableView(frame: .zero, style: .plain)
    private let importButton = UIButton(type: .system)
    private let emptyHintStack = UIStackView()
    private var toggleAllBarButton: UIBarButtonItem?

    init(targetGroupId: String) {
        self.targetGroupId = targetGroupId
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = FundSurfaceTheme.pageBackground

        skyBackdrop.showsWeatherEffects = false
        skyBackdrop.isFullPageMode = true
        skyBackdrop.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(skyBackdrop, at: 0)
        NSLayoutConstraint.activate([
            skyBackdrop.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        let navApp = UINavigationBarAppearance()
        navApp.configureWithTransparentBackground()
        navigationItem.standardAppearance = navApp
        navigationItem.scrollEdgeAppearance = navApp

        toggleAllBarButton = UIBarButtonItem(title: "全不选", style: .plain, target: self, action: #selector(toggleSelectAll))
        toggleAllBarButton?.tintColor = .label

        setupGuidePhase()
        setupScanningPhase()
        setupResultsPhase()
        switchTo(.guide)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func switchTo(_ newPhase: Phase) {
        phase = newPhase
        guideContainer.isHidden = (newPhase != .guide)
        scanContainer.isHidden = (newPhase != .scanning)
        resultContainer.isHidden = (newPhase != .results)

        switch newPhase {
        case .guide:
            title = "批量导入股票"
            navigationItem.rightBarButtonItem = nil
            scanView.stopAnimating()
        case .scanning:
            title = "上传导入图片"
            navigationItem.rightBarButtonItem = nil
            scanView.startAnimating()
        case .results:
            title = "股票识别结果"
            scanView.stopAnimating()
            renderResults()
        }
    }

    // MARK: 态 1：批量导入引导页（图4）

    private func setupGuidePhase() {
        guideContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(guideContainer)

        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = true
        scroll.showsVerticalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        guideContainer.addSubview(scroll)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        let sampleCard = buildSamplePreviewCard()
        stack.addArrangedSubview(makeGuideStep(num: "1", title: "上传图片", subtitle: "上传包含股票名称和代码的截图，如下图示例", extraView: sampleCard, hasNextLine: true))
        stack.addArrangedSubview(makeGuideStep(num: "2", title: "系统识别", subtitle: "系统识别图片中的股票信息", extraView: nil, hasNextLine: true))
        stack.addArrangedSubview(makeGuideStep(num: "3", title: "选择股票", subtitle: "查看识别结果，选中要导入自选的股票", extraView: nil, hasNextLine: true))
        stack.addArrangedSubview(makeGuideStep(num: "4", title: "添加自选股", subtitle: "一键添加股票到自选列表", extraView: nil, hasNextLine: false))

        let uploadBtn = UIButton(type: .system)
        uploadBtn.setTitle("上传图片", for: .normal)
        uploadBtn.setTitleColor(.white, for: .normal)
        uploadBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        uploadBtn.backgroundColor = AppTheme.primaryColor
        uploadBtn.layer.cornerRadius = 24
        uploadBtn.layer.cornerCurve = .continuous
        uploadBtn.layer.shadowColor = AppTheme.primaryColor.cgColor
        uploadBtn.layer.shadowOpacity = 0.28
        uploadBtn.layer.shadowRadius = 10
        uploadBtn.layer.shadowOffset = CGSize(width: 0, height: 4)
        uploadBtn.translatesAutoresizingMaskIntoConstraints = false
        uploadBtn.addTarget(self, action: #selector(pickImagesTapped), for: .touchUpInside)
        guideContainer.addSubview(uploadBtn)

        NSLayoutConstraint.activate([
            guideContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            guideContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            guideContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            guideContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scroll.topAnchor.constraint(equalTo: guideContainer.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: guideContainer.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: guideContainer.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: uploadBtn.topAnchor, constant: -14),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -20),

            uploadBtn.leadingAnchor.constraint(equalTo: guideContainer.leadingAnchor, constant: 20),
            uploadBtn.trailingAnchor.constraint(equalTo: guideContainer.trailingAnchor, constant: -20),
            uploadBtn.heightAnchor.constraint(equalToConstant: 48),
            uploadBtn.bottomAnchor.constraint(equalTo: guideContainer.safeAreaLayoutGuide.bottomAnchor, constant: -18),
        ])
    }

    private func makeGuideStep(num: String, title: String, subtitle: String, extraView: UIView?, hasNextLine: Bool) -> UIView {
        let wrap = UIView()
        let numLbl = UILabel()
        numLbl.text = num
        numLbl.font = UIFont.italicSystemFont(ofSize: 25)
        numLbl.font = UIFont(descriptor: UIFont.systemFont(ofSize: 25, weight: .black).fontDescriptor.withSymbolicTraits([.traitItalic, .traitBold]) ?? UIFont.systemFont(ofSize: 25, weight: .black).fontDescriptor, size: 25)
        numLbl.textColor = AppTheme.primaryColor
        numLbl.textAlignment = .center
        numLbl.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(numLbl)

        if hasNextLine {
            let dash = DashedVerticalLineView(color: AppTheme.primaryColor.withAlphaComponent(0.30))
            dash.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(dash)
            NSLayoutConstraint.activate([
                dash.centerXAnchor.constraint(equalTo: numLbl.centerXAnchor),
                dash.topAnchor.constraint(equalTo: numLbl.bottomAnchor, constant: 6),
                dash.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -4),
                dash.widthAnchor.constraint(equalToConstant: 2),
            ])
        }

        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 16, weight: .bold)
        titleLbl.textColor = .label

        let subLbl = UILabel()
        subLbl.text = subtitle
        subLbl.font = .systemFont(ofSize: 13)
        subLbl.textColor = .secondaryLabel
        subLbl.numberOfLines = 0

        let body = UIStackView(arrangedSubviews: [titleLbl, subLbl])
        body.axis = .vertical
        body.spacing = 4
        if let extraView {
            body.addArrangedSubview(extraView)
            body.setCustomSpacing(12, after: subLbl)
        }
        body.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(body)

        NSLayoutConstraint.activate([
            numLbl.topAnchor.constraint(equalTo: wrap.topAnchor),
            numLbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            numLbl.widthAnchor.constraint(equalToConstant: 26),

            body.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 2),
            body.leadingAnchor.constraint(equalTo: numLbl.trailingAnchor, constant: 12),
            body.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
            body.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: hasNextLine ? -22 : -6),
        ])
        return wrap
    }

    private func buildSamplePreviewCard() -> UIView {
        let card = UIView()
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 14
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor

        let rows: [(String, String, String, String, Bool)] = [
            ("贵州茅台", "600519.SH", "1518.60", "-0.32%", false),
            ("中信证券", "600030.SH", "28.45", "+1.48%", true),
            ("招商银行", "600036.SH", "39.20", "-0.69%", false),
        ]
        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 0
        vStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(vStack)

        let sepColor = UIColor { t in
            t.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.06)
        }

        for (i, r) in rows.enumerated() {
            let row = UIView()
            let nLbl = UILabel()
            nLbl.text = r.0
            nLbl.font = .systemFont(ofSize: 15, weight: .semibold)
            nLbl.textColor = .label
            let cLbl = UILabel()
            cLbl.text = r.1
            cLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            cLbl.textColor = .tertiaryLabel
            let left = UIStackView(arrangedSubviews: [nLbl, cLbl])
            left.axis = .vertical
            left.spacing = 2

            let col = MarketTheme.changeColor(for: r.4 ? 1 : -1)
            let pLbl = UILabel()
            pLbl.text = r.2
            pLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
            pLbl.textColor = col

            let pill = UILabel()
            pill.text = r.3
            pill.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
            pill.textColor = .white
            pill.textAlignment = .center
            pill.backgroundColor = col
            pill.layer.cornerRadius = 6
            pill.clipsToBounds = true
            pill.widthAnchor.constraint(equalToConstant: 66).isActive = true
            pill.heightAnchor.constraint(equalToConstant: 26).isActive = true

            let h = UIStackView(arrangedSubviews: [left, UIView(), pLbl, pill])
            h.axis = .horizontal
            h.alignment = .center
            h.spacing = 10
            h.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(h)
            NSLayoutConstraint.activate([
                h.topAnchor.constraint(equalTo: row.topAnchor, constant: 10),
                h.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -10),
                h.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                h.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            ])
            if i < rows.count - 1 {
                let sep = UIView()
                sep.backgroundColor = sepColor
                sep.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                    sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                    sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }
            vStack.addArrangedSubview(row)
        }
        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 4),
            vStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -4),
            vStack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        ])
        return card
    }

    // MARK: 态 2：识别中主题色扫描动画（图5）

    private func setupScanningPhase() {
        scanContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scanContainer)

        scanView.translatesAutoresizingMaskIntoConstraints = false
        scanContainer.addSubview(scanView)

        NSLayoutConstraint.activate([
            scanContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scanContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scanContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scanContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            scanView.centerXAnchor.constraint(equalTo: scanContainer.centerXAnchor),
            scanView.centerYAnchor.constraint(equalTo: scanContainer.centerYAnchor, constant: -30),
        ])
    }

    // MARK: 态 3：股票识别结果（图6，全主题色 + 支持长按拖动排序，按顺序导入）

    private func setupResultsPhase() {
        resultContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(resultContainer)

        resultTipLabel.text = "长按任意行可上下拖动调整导入顺序"
        resultTipLabel.font = .systemFont(ofSize: 12)
        resultTipLabel.textColor = .secondaryLabel
        resultTipLabel.translatesAutoresizingMaskIntoConstraints = false
        resultContainer.addSubview(resultTipLabel)

        resultTableView.backgroundColor = StockDetailUI.translucentCardBg
        resultTableView.layer.cornerRadius = 16
        resultTableView.layer.cornerCurve = .continuous
        resultTableView.layer.borderWidth = 0.5
        resultTableView.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        resultTableView.clipsToBounds = true
        resultTableView.separatorStyle = .singleLine
        resultTableView.separatorColor = UIColor { t in
            t.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.06)
        }
        resultTableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        resultTableView.rowHeight = 64
        resultTableView.dataSource = self
        resultTableView.delegate = self
        resultTableView.dragInteractionEnabled = true
        resultTableView.dragDelegate = self
        resultTableView.dropDelegate = self
        resultTableView.register(StockOCRResultCell.self, forCellReuseIdentifier: StockOCRResultCell.reuseId)
        resultTableView.translatesAutoresizingMaskIntoConstraints = false
        resultContainer.addSubview(resultTableView)

        importButton.setTitle("一键导入", for: .normal)
        importButton.setTitleColor(.white, for: .normal)
        importButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        importButton.backgroundColor = AppTheme.primaryColor
        importButton.layer.cornerRadius = 12
        importButton.layer.cornerCurve = .continuous
        importButton.translatesAutoresizingMaskIntoConstraints = false
        importButton.addTarget(self, action: #selector(confirmImportTapped), for: .touchUpInside)
        resultContainer.addSubview(importButton)

        // 无识别结果空态
        emptyHintStack.axis = .vertical
        emptyHintStack.alignment = .center
        emptyHintStack.spacing = 14
        emptyHintStack.isHidden = true
        emptyHintStack.translatesAutoresizingMaskIntoConstraints = false
        let emptyLbl = UILabel()
        emptyLbl.text = "未识别到有效股票，请上传清晰的股票代码/名称截图"
        emptyLbl.font = .systemFont(ofSize: 14)
        emptyLbl.textColor = .secondaryLabel
        emptyLbl.numberOfLines = 0
        emptyLbl.textAlignment = .center
        let retryBtn = UIButton(type: .system)
        retryBtn.setTitle("重新上传图片", for: .normal)
        retryBtn.setTitleColor(.white, for: .normal)
        retryBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .semibold)
        retryBtn.backgroundColor = AppTheme.primaryColor
        retryBtn.layer.cornerRadius = 20
        retryBtn.applyContentInsets(UIEdgeInsets(top: 10, left: 24, bottom: 10, right: 24))
        retryBtn.addTarget(self, action: #selector(pickImagesTapped), for: .touchUpInside)
        emptyHintStack.addArrangedSubview(emptyLbl)
        emptyHintStack.addArrangedSubview(retryBtn)
        resultContainer.addSubview(emptyHintStack)

        NSLayoutConstraint.activate([
            resultContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            resultContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            resultContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            resultContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            resultTipLabel.topAnchor.constraint(equalTo: resultContainer.topAnchor, constant: 6),
            resultTipLabel.leadingAnchor.constraint(equalTo: resultContainer.leadingAnchor, constant: 18),
            resultTipLabel.trailingAnchor.constraint(equalTo: resultContainer.trailingAnchor, constant: -18),

            resultTableView.topAnchor.constraint(equalTo: resultTipLabel.bottomAnchor, constant: 8),
            resultTableView.leadingAnchor.constraint(equalTo: resultContainer.leadingAnchor, constant: 14),
            resultTableView.trailingAnchor.constraint(equalTo: resultContainer.trailingAnchor, constant: -14),
            resultTableView.bottomAnchor.constraint(equalTo: importButton.topAnchor, constant: -14),

            importButton.leadingAnchor.constraint(equalTo: resultContainer.leadingAnchor, constant: 16),
            importButton.trailingAnchor.constraint(equalTo: resultContainer.trailingAnchor, constant: -16),
            importButton.heightAnchor.constraint(equalToConstant: 46),
            importButton.bottomAnchor.constraint(equalTo: resultContainer.safeAreaLayoutGuide.bottomAnchor, constant: -16),

            emptyHintStack.centerXAnchor.constraint(equalTo: resultContainer.centerXAnchor),
            emptyHintStack.centerYAnchor.constraint(equalTo: resultContainer.centerYAnchor, constant: -30),
            emptyHintStack.leadingAnchor.constraint(equalTo: resultContainer.leadingAnchor, constant: 32),
            emptyHintStack.trailingAnchor.constraint(equalTo: resultContainer.trailingAnchor, constant: -32),
        ])
    }

    private func renderResults() {
        let isEmpty = recognizedRows.isEmpty
        resultTipLabel.isHidden = isEmpty
        resultTableView.isHidden = isEmpty
        importButton.isHidden = isEmpty
        emptyHintStack.isHidden = !isEmpty
        navigationItem.rightBarButtonItem = isEmpty ? nil : toggleAllBarButton
        guard !isEmpty else { return }

        resultTableView.reloadData()
        updateImportButtonState()
    }

    private func updateImportButtonState() {
        let selectedCount = recognizedRows.filter(\.isSelected).count
        toggleAllBarButton?.title = (selectedCount == recognizedRows.count) ? "全不选" : "全选"
        importButton.setTitle(selectedCount > 0 ? "一键导入 (\(selectedCount))" : "请选择要导入的股票", for: .normal)
        importButton.isEnabled = selectedCount > 0
        importButton.alpha = selectedCount > 0 ? 1.0 : 0.45
    }

    // MARK: UITableViewDataSource / Delegate / Drag & Drop 拖动排序

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        recognizedRows.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: StockOCRResultCell.reuseId, for: indexPath) as? StockOCRResultCell else {
            return UITableViewCell()
        }
        let item = recognizedRows[indexPath.row]
        let (badgeText, badgeColor, formattedCode) = Self.marketBadgeInfo(for: item.quote)
        cell.configure(
            badgeText: badgeText,
            badgeColor: badgeColor,
            name: item.quote.name,
            code: formattedCode,
            isSelected: item.isSelected
        )
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < recognizedRows.count else { return }
        recognizedRows[indexPath.row].isSelected.toggle()
        tableView.reloadRows(at: [indexPath], with: .none)
        updateImportButtonState()
    }

    func tableView(_: UITableView, itemsForBeginning _: UIDragSession, at indexPath: IndexPath) -> [UIDragItem] {
        guard indexPath.row < recognizedRows.count else { return [] }
        let item = recognizedRows[indexPath.row]
        let provider = NSItemProvider(object: item.quote.id as NSString)
        let dragItem = UIDragItem(itemProvider: provider)
        dragItem.localObject = item
        return [dragItem]
    }

    func tableView(_: UITableView, dropSessionDidUpdate session: UIDropSession, withDestinationIndexPath _: IndexPath?) -> UITableViewDropProposal {
        guard session.localDragSession != nil else {
            return UITableViewDropProposal(operation: .cancel)
        }
        return UITableViewDropProposal(operation: .move, intent: .insertAtDestinationIndexPath)
    }

    func tableView(_ tableView: UITableView, performDropWith coordinator: UITableViewDropCoordinator) {
        guard let dropItem = coordinator.items.first,
              let src = dropItem.sourceIndexPath
        else { return }
        let dst = coordinator.destinationIndexPath ?? IndexPath(row: max(0, recognizedRows.count - 1), section: 0)
        guard src.row != dst.row, src.row < recognizedRows.count, dst.row < recognizedRows.count else { return }

        let moved = recognizedRows.remove(at: src.row)
        recognizedRows.insert(moved, at: dst.row)
        tableView.moveRow(at: src, to: dst)
        coordinator.drop(dropItem.dragItem, toRowAt: dst)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private static func marketBadgeInfo(for q: MarketQuote) -> (String, UIColor, String) {
        switch q.region {
        case .cnSH: return ("SH", AppTheme.primaryColor, "\(q.code).SH")
        case .cnSZ: return ("SZ", AppTheme.primaryColor, "\(q.code).SZ")
        case .hk: return ("HK", UIColor(red: 0.76, green: 0.35, blue: 0.16, alpha: 1), "\(q.code).HK")
        case .us: return ("US", UIColor(red: 0.18, green: 0.35, blue: 0.53, alpha: 1), "\(q.code).US")
        default: return ("股", AppTheme.primaryColor, q.code)
        }
    }

    // MARK: 相册选图 & Vision OCR 股票识别

    @objc private func pickImagesTapped() {
        var cfg = PHPickerConfiguration(photoLibrary: .shared())
        cfg.filter = .images
        cfg.selectionLimit = 6
        let picker = PHPickerViewController(configuration: cfg)
        picker.delegate = self
        present(picker, animated: true)
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard !results.isEmpty else { return }
        switchTo(.scanning)

        let group = DispatchGroup()
        let lock = NSLock()
        var images: [UIImage] = []
        for res in results where res.itemProvider.canLoadObject(ofClass: UIImage.self) {
            group.enter()
            res.itemProvider.loadObject(ofClass: UIImage.self) { obj, _ in
                defer { group.leave() }
                if let img = obj as? UIImage {
                    lock.lock()
                    images.append(img)
                    lock.unlock()
                }
            }
        }
        group.notify(queue: .global(qos: .userInitiated)) { [weak self] in
            self?.recognizeStocks(from: images)
        }
    }

    private func recognizeStocks(from images: [UIImage]) {
        let startTime = Date()
        var allLines: [String] = []
        for img in images {
            guard let cgImg = img.cgImage else { continue }
            let req = VNRecognizeTextRequest()
            req.recognitionLevel = .accurate
            req.recognitionLanguages = ["zh-Hans", "en-US"]
            req.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImg, options: [:])
            try? handler.perform([req])
            let lines = (req.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            allLines.append(contentsOf: lines)
        }

        let tokens = Self.extractStockSearchTokens(from: allLines)
        if tokens.isEmpty {
            finishRecognition(quotes: [], startTime: startTime)
            return
        }

        // 并发调用真实行情搜索验证每一个候选代码/名称，过滤板块代码(BKxxxx)，并严格按截图原始顺序排列去重
        let cappedTokens = Array(tokens.prefix(24))
        let group = DispatchGroup()
        let lock = NSLock()
        var resolvedByIndex: [Int: MarketQuote] = [:]

        for (idx, token) in cappedTokens.enumerated() {
            group.enter()
            MarketService.shared.search(keyword: token) { matches in
                defer { group.leave() }
                let stockMatches = matches.filter {
                    ($0.kind == .stock || $0.kind == .index)
                        && !$0.code.uppercased().hasPrefix("BK")
                }
                let picked = stockMatches.first(where: {
                    $0.code.caseInsensitiveCompare(token) == .orderedSame
                        || $0.name == token
                }) ?? stockMatches.first
                guard let picked else { return }
                lock.lock()
                resolvedByIndex[idx] = picked
                lock.unlock()
            }
        }

        group.notify(queue: .main) { [weak self] in
            var ordered: [MarketQuote] = []
            var seenIds = Set<String>()
            for idx in 0 ..< cappedTokens.count {
                guard let q = resolvedByIndex[idx], !seenIds.contains(q.id) else { continue }
                seenIds.insert(q.id)
                ordered.append(q)
            }
            self?.finishRecognition(quotes: ordered, startTime: startTime)
        }
    }

    private func finishRecognition(quotes: [MarketQuote], startTime: Date) {
        // 至少展示 0.9 秒扫描动效，过渡更自然
        let elapsed = Date().timeIntervalSince(startTime)
        let delay = max(0, 0.9 - elapsed)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.recognizedRows = quotes.map { RecognizedRow(quote: $0, isSelected: true) }
            self.switchTo(.results)
        }
    }

    /// 从 OCR 文本行中提取 A 股 6 位代码、港股 5 位代码、美股 Ticker 与股票中文名称
    private static func extractStockSearchTokens(from lines: [String]) -> [String] {
        var tokens: [String] = []
        var seen = Set<String>()
        func add(_ t: String) {
            let clean = t.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, !seen.contains(clean.uppercased()) else { return }
            seen.insert(clean.uppercased())
            tokens.append(clean)
        }

        let codeRx = try? NSRegularExpression(pattern: #"(?:^|[^0-9])((?:60|68|00|30|43|83|87|51|56|58|15|16)\d{4})(?:[^0-9]|$)"#)
        let hkRx = try? NSRegularExpression(pattern: #"(?:^|[^0-9])(0\d{4})(?:\.HK|[^0-9]|$)"#, options: .caseInsensitive)
        let usRx = try? NSRegularExpression(pattern: #"\b([A-Z]{2,5})(?:\.US|\.O|\.N)?\b"#)
        let ignoreUS: Set = ["SH", "SZ", "HK", "US", "ETF", "LOF", "QDII", "ST", "VIP", "APP", "USD", "CNY", "HKD", "PE", "PB", "ALL", "TOP", "MAX", "MIN"]

        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            let ns = line as NSString
            let fullRange = NSRange(location: 0, length: ns.length)

            if let matches = codeRx?.matches(in: line, range: fullRange) {
                for m in matches where m.numberOfRanges >= 2 {
                    add(ns.substring(with: m.range(at: 1)))
                }
            }
            if let matches = hkRx?.matches(in: line, range: fullRange) {
                for m in matches where m.numberOfRanges >= 2 {
                    add(ns.substring(with: m.range(at: 1)))
                }
            }
            if let matches = usRx?.matches(in: line, range: fullRange) {
                for m in matches where m.numberOfRanges >= 2 {
                    let sym = ns.substring(with: m.range(at: 1))
                    if !ignoreUS.contains(sym) { add(sym) }
                }
            }
        }

        // 若未提取到明确代码，补充提取纯中文股票名（2~6 个汉字，过滤常见界面词）
        if tokens.isEmpty {
            let uiNoise = ["股票自选", "最新价", "涨跌幅", "全部", "港股", "沪深京", "美股", "添加股票", "兴趣找股", "上证指数", "基金自选"]
            for rawLine in lines {
                let clean = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                let chineseOnly = clean.filter { ("\u{4E00}" ... "\u{9FFF}").contains($0) }
                if chineseOnly.count >= 2, chineseOnly.count <= 6, !uiNoise.contains(where: { clean.contains($0) }) {
                    add(chineseOnly)
                }
            }
        }
        return tokens
    }

    @objc private func toggleSelectAll() {
        let allOn = recognizedRows.allSatisfy(\.isSelected)
        for i in recognizedRows.indices {
            recognizedRows[i].isSelected = !allOn
        }
        renderResults()
    }

    @objc private func confirmImportTapped() {
        let picked = recognizedRows.filter(\.isSelected).map(\.quote)
        guard !picked.isEmpty else { return }
        // MarketStore.addStock 默认头插（index 0），倒序插入可确保导入后的自选顺序与当前拖动排序完全一致
        for q in picked.reversed() {
            MarketStore.shared.addStock(q, toGroupId: targetGroupId)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        navigationController?.popViewController(animated: true)
    }
}

/// 识图结果行 Cell（支持主题色勾选圆圈与右侧拖动排序把手）
private final class StockOCRResultCell: UITableViewCell {
    static let reuseId = "StockOCRResultCell"

    private let badgeLabel = UILabel()
    private let nameLabel = UILabel()
    private let codeLabel = UILabel()
    private let checkImageView = UIImageView()
    private let gripImageView = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none

        badgeLabel.font = .systemFont(ofSize: 10, weight: .bold)
        badgeLabel.textColor = .white
        badgeLabel.layer.cornerRadius = 4
        badgeLabel.clipsToBounds = true
        badgeLabel.setContentHuggingPriority(.required, for: .horizontal)

        nameLabel.font = .systemFont(ofSize: 15.5, weight: .semibold)
        nameLabel.textColor = .label

        let topLine = UIStackView(arrangedSubviews: [badgeLabel, nameLabel, UIView()])
        topLine.axis = .horizontal
        topLine.alignment = .center
        topLine.spacing = 6

        codeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        codeLabel.textColor = .secondaryLabel

        let leftCol = UIStackView(arrangedSubviews: [topLine, codeLabel])
        leftCol.axis = .vertical
        leftCol.spacing = 3

        checkImageView.setContentHuggingPriority(.required, for: .horizontal)

        gripImageView.image = UIImage(
            systemName: "line.3.horizontal",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)
        )
        gripImageView.tintColor = .tertiaryLabel
        gripImageView.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [leftCol, checkImageView, gripImageView])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            row.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(badgeText: String, badgeColor: UIColor, name: String, code: String, isSelected: Bool) {
        badgeLabel.text = " \(badgeText) "
        badgeLabel.backgroundColor = badgeColor
        nameLabel.text = name
        codeLabel.text = code
        checkImageView.image = UIImage(
            systemName: isSelected ? "checkmark.circle.fill" : "circle",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)
        )
        checkImageView.tintColor = isSelected ? AppTheme.primaryColor : .tertiaryLabel
    }
}

/// 虚线竖线（用于引导页 1→2→3→4 步骤连接）
private final class DashedVerticalLineView: UIView {
    private let lineColor: UIColor

    init(color: UIColor) {
        lineColor = color
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        cg.setStrokeColor(lineColor.cgColor)
        cg.setLineWidth(1.5)
        cg.setLineDash(phase: 0, lengths: [3, 3])
        cg.move(to: CGPoint(x: rect.midX, y: 0))
        cg.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        cg.strokePath()
    }
}

/// 主题色扫描框 + 发光扫描线从上向下循环动画（图5）
private final class StockOCRScanAnimationView: UIView {
    private let frameBox = UIView()
    private let cornersLayer = CAShapeLayer()
    private let photoIcon = UIImageView()
    private let beamClip = UIView()
    private let beamView = UIView()
    private let beamGrad = CAGradientLayer()
    private let scanLineBar = UIView()
    private let statusLabel = UILabel()
    private var isScanning = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setup() {
        frameBox.translatesAutoresizingMaskIntoConstraints = false
        addSubview(frameBox)

        cornersLayer.fillColor = UIColor.clear.cgColor
        cornersLayer.strokeColor = AppTheme.primaryColor.cgColor
        cornersLayer.lineWidth = 3.0
        cornersLayer.lineCap = .round
        cornersLayer.lineJoin = .round
        frameBox.layer.addSublayer(cornersLayer)

        photoIcon.image = UIImage(
            systemName: "photo",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 38, weight: .light)
        )
        photoIcon.tintColor = AppTheme.primaryColor.withAlphaComponent(0.75)
        photoIcon.translatesAutoresizingMaskIntoConstraints = false
        frameBox.addSubview(photoIcon)

        beamClip.clipsToBounds = true
        beamClip.layer.cornerRadius = 6
        beamClip.translatesAutoresizingMaskIntoConstraints = false
        frameBox.addSubview(beamClip)

        beamView.frame = CGRect(x: 0, y: -26, width: 76, height: 26)
        beamGrad.startPoint = CGPoint(x: 0.5, y: 0)
        beamGrad.endPoint = CGPoint(x: 0.5, y: 1)
        beamView.layer.addSublayer(beamGrad)

        // 底部清晰高亮的主题色扫描实线（带柔和发光）
        scanLineBar.layer.cornerRadius = 1.5
        scanLineBar.layer.shadowOpacity = 0.85
        scanLineBar.layer.shadowRadius = 5
        scanLineBar.layer.shadowOffset = .zero
        beamView.addSubview(scanLineBar)

        beamClip.addSubview(beamView)

        statusLabel.text = "识别中..."
        statusLabel.font = .systemFont(ofSize: 14.5, weight: .medium)
        statusLabel.textColor = .secondaryLabel
        statusLabel.textAlignment = .center
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(statusLabel)

        NSLayoutConstraint.activate([
            frameBox.topAnchor.constraint(equalTo: topAnchor),
            frameBox.centerXAnchor.constraint(equalTo: centerXAnchor),
            frameBox.widthAnchor.constraint(equalToConstant: 92),
            frameBox.heightAnchor.constraint(equalToConstant: 92),

            photoIcon.centerXAnchor.constraint(equalTo: frameBox.centerXAnchor),
            photoIcon.centerYAnchor.constraint(equalTo: frameBox.centerYAnchor),

            beamClip.topAnchor.constraint(equalTo: frameBox.topAnchor, constant: 6),
            beamClip.bottomAnchor.constraint(equalTo: frameBox.bottomAnchor, constant: -6),
            beamClip.leadingAnchor.constraint(equalTo: frameBox.leadingAnchor, constant: 6),
            beamClip.trailingAnchor.constraint(equalTo: frameBox.trailingAnchor, constant: -6),

            statusLabel.topAnchor.constraint(equalTo: frameBox.bottomAnchor, constant: 18),
            statusLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            statusLabel.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        refreshThemeColors()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = frameBox.bounds.width
        let h = frameBox.bounds.height
        guard w > 10, h > 10 else { return }
        let len: CGFloat = 18
        let path = UIBezierPath()
        // 左上
        path.move(to: CGPoint(x: 0, y: len)); path.addLine(to: CGPoint(x: 0, y: 4)); path.addQuadCurve(to: CGPoint(x: 4, y: 0), controlPoint: .zero); path.addLine(to: CGPoint(x: len, y: 0))
        // 右上
        path.move(to: CGPoint(x: w - len, y: 0)); path.addLine(to: CGPoint(x: w - 4, y: 0)); path.addQuadCurve(to: CGPoint(x: w, y: 4), controlPoint: CGPoint(x: w, y: 0)); path.addLine(to: CGPoint(x: w, y: len))
        // 左下
        path.move(to: CGPoint(x: 0, y: h - len)); path.addLine(to: CGPoint(x: 0, y: h - 4)); path.addQuadCurve(to: CGPoint(x: 4, y: h), controlPoint: CGPoint(x: 0, y: h)); path.addLine(to: CGPoint(x: len, y: h))
        // 右下
        path.move(to: CGPoint(x: w - len, y: h)); path.addLine(to: CGPoint(x: w - 4, y: h)); path.addQuadCurve(to: CGPoint(x: w, y: h - 4), controlPoint: CGPoint(x: w, y: h)); path.addLine(to: CGPoint(x: w, y: h - len))
        cornersLayer.path = path.cgPath

        let clipW = beamClip.bounds.width
        guard clipW > 10 else { return }
        beamView.frame = CGRect(x: 0, y: -26, width: clipW, height: 26)
        beamGrad.frame = beamView.bounds
        scanLineBar.frame = CGRect(x: 0, y: beamView.bounds.height - 3, width: clipW, height: 3)

        if isScanning, beamView.layer.animation(forKey: "ocr.scan") == nil {
            applyScanAnimations()
        }
    }

    private func refreshThemeColors() {
        let primary = AppTheme.primaryColor.resolvedColor(with: traitCollection)
        cornersLayer.strokeColor = primary.cgColor
        photoIcon.tintColor = primary.withAlphaComponent(0.75)
        scanLineBar.backgroundColor = primary
        scanLineBar.layer.shadowColor = primary.cgColor
        beamGrad.colors = [
            primary.withAlphaComponent(0.0).cgColor,
            primary.withAlphaComponent(0.24).cgColor,
            primary.withAlphaComponent(0.60).cgColor,
        ]
        beamGrad.locations = [0.0, 0.72, 1.0]
    }

    private func applyScanAnimations() {
        let clipH = beamClip.bounds.height
        guard clipH > 10 else { return }
        beamView.layer.removeAnimation(forKey: "ocr.scan")
        let anim = CABasicAnimation(keyPath: "position.y")
        anim.fromValue = -13.0
        anim.toValue = clipH + 13.0
        anim.duration = 1.45
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        anim.isRemovedOnCompletion = false
        beamView.layer.add(anim, forKey: "ocr.scan")

        statusLabel.layer.removeAnimation(forKey: "ocr.pulse")
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0.50
        pulse.toValue = 1.0
        pulse.duration = 0.85
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        statusLabel.layer.add(pulse, forKey: "ocr.pulse")
    }

    func startAnimating() {
        isScanning = true
        refreshThemeColors()
        setNeedsLayout()
        layoutIfNeeded()
        if beamClip.bounds.width > 10, beamClip.bounds.height > 10 {
            applyScanAnimations()
        }
    }

    func stopAnimating() {
        isScanning = false
        beamView.layer.removeAnimation(forKey: "ocr.scan")
        statusLabel.layer.removeAnimation(forKey: "ocr.pulse")
    }
}

// MARK: - 5. 从全部自选股票中选择（添加到自定义分组）

final class StockPickFromAllWatchlistViewController: UIViewController {
    private let groupId: String
    private let groupName: String
    private var candidates: [MarketQuote] = []
    private var selectedIds = Set<String>()

    private let skyBackdrop = MarketSkyHeaderBackdropView()
    private let scrollView = UIScrollView()
    private let listStack = UIStackView()
    private let confirmBtn = UIButton(type: .system)

    init(groupId: String, groupName: String) {
        self.groupId = groupId
        self.groupName = groupName
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "添加到「\(groupName)」"
        view.backgroundColor = FundSurfaceTheme.pageBackground

        skyBackdrop.showsWeatherEffects = false
        skyBackdrop.isFullPageMode = true
        skyBackdrop.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(skyBackdrop, at: 0)
        NSLayoutConstraint.activate([
            skyBackdrop.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdrop.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        let existing: Set<String> = {
            if let grp = MarketStore.shared.stockGroups.first(where: { $0.id == groupId }) {
                return Set(MarketStore.shared.stocks(inGroup: grp).map(\.id))
            }
            return []
        }()
        candidates = MarketStore.shared.watchlist.filter { $0.kind != .fund && !existing.contains($0.id) }

        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let card = UIView()
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(card)

        listStack.axis = .vertical
        listStack.spacing = 0
        listStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(listStack)

        confirmBtn.setTitle("确认添加", for: .normal)
        confirmBtn.setTitleColor(.white, for: .normal)
        confirmBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        confirmBtn.backgroundColor = AppTheme.primaryColor
        confirmBtn.layer.cornerRadius = 12
        confirmBtn.translatesAutoresizingMaskIntoConstraints = false
        confirmBtn.addTarget(self, action: #selector(confirmTapped), for: .touchUpInside)
        view.addSubview(confirmBtn)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: confirmBtn.topAnchor, constant: -12),

            card.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 10),
            card.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            card.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),

            listStack.topAnchor.constraint(equalTo: card.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            confirmBtn.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            confirmBtn.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            confirmBtn.heightAnchor.constraint(equalToConstant: 46),
            confirmBtn.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
        ])
        renderList()
    }

    private func renderList() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if candidates.isEmpty {
            let lbl = UILabel()
            lbl.text = "全部自选股票均已在该分组中"
            lbl.font = .systemFont(ofSize: 14)
            lbl.textColor = .secondaryLabel
            lbl.textAlignment = .center
            lbl.heightAnchor.constraint(equalToConstant: 120).isActive = true
            listStack.addArrangedSubview(lbl)
            confirmBtn.isEnabled = false
            confirmBtn.alpha = 0.45
            return
        }
        let sepColor = UIColor { t in
            t.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.06)
        }
        for (i, q) in candidates.enumerated() {
            let row = UIControl()
            let on = selectedIds.contains(q.id)
            let nLbl = UILabel()
            nLbl.text = q.name
            nLbl.font = .systemFont(ofSize: 15, weight: .semibold)
            nLbl.textColor = .label
            let cLbl = UILabel()
            cLbl.text = q.code
            cLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            cLbl.textColor = .secondaryLabel
            let left = UIStackView(arrangedSubviews: [nLbl, cLbl])
            left.axis = .vertical
            left.spacing = 2
            let iv = UIImageView(image: UIImage(
                systemName: on ? "checkmark.circle.fill" : "circle",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)
            ))
            iv.tintColor = on ? AppTheme.primaryColor : .tertiaryLabel
            let h = UIStackView(arrangedSubviews: [left, UIView(), iv])
            h.axis = .horizontal
            h.alignment = .center
            h.isUserInteractionEnabled = false
            h.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(h)
            NSLayoutConstraint.activate([
                h.topAnchor.constraint(equalTo: row.topAnchor, constant: 12),
                h.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -12),
                h.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                h.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            ])
            if i < candidates.count - 1 {
                let sep = UIView()
                sep.backgroundColor = sepColor
                sep.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                    sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                    sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }
            row.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                if self.selectedIds.contains(q.id) { self.selectedIds.remove(q.id) }
                else { self.selectedIds.insert(q.id) }
                self.renderList()
            }, for: .touchUpInside)
            listStack.addArrangedSubview(row)
        }
        confirmBtn.setTitle(selectedIds.isEmpty ? "请选择股票" : "确认添加 (\(selectedIds.count))", for: .normal)
        confirmBtn.isEnabled = !selectedIds.isEmpty
        confirmBtn.alpha = selectedIds.isEmpty ? 0.45 : 1.0
    }

    @objc private func confirmTapped() {
        for q in candidates where selectedIds.contains(q.id) {
            MarketStore.shared.addStock(q, toGroupId: groupId)
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        navigationController?.popViewController(animated: true)
    }
}
