//
//  MarketOverviewViewControllers.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 1. 板块详情页（点击行业/主题板块进入）

final class MarketSectorDetailViewController: UIViewController {
    private let sector: MarketSector
    private let heroCard = FundCardContainerView(cornerRadius: 20, showsShadow: true)
    private let segment = FundSegmentedPillsView(items: ["关联基金", "板块成分股"], selectedIndex: 0, layoutMode: .fullWidth)
    private let listCard = FundCardContainerView(cornerRadius: 18, showsShadow: true)
    private let listStack = UIStackView()
    private let sparkline = FundSparklineView(lineWidth: 2.2, showsAreaFill: true, showsEndDot: true)
    private let breadthBar = FundBreadthBarView(height: 8)
    private let inflowPill = UIView()
    private let inflowLabel = UILabel()
    private var selectedTab = 0 // 0=关联基金, 1=板块成分股
    private var liveFunds: [MarketQuote] = MarketService.shared.hotFundsCatalog

    init(sector: MarketSector) {
        self.sector = sector
        self.selectedTab = sector.category == .stock ? 1 : 0
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = sector.name
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self, mood: MarketSkyMood.mood(forChangePercent: sector.changePercent))

        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = true
        scroll.showsVerticalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -28),
        ])

        // 顶部板块概览 Hero 卡片
        heroCard.setGradientWash(start: CGPoint(x: 0.0, y: 0.0), end: CGPoint(x: 1.0, y: 0.9)) { [sector] tc in
            let isDark = tc.userInterfaceStyle == .dark
            let tint = FundSurfaceTheme.changeColor(for: sector.changePercent).resolvedColor(with: tc)
            let bg = FundSurfaceTheme.cardBackground.resolvedColor(with: tc)
            return [
                tint.withAlphaComponent(isDark ? 0.22 : 0.11),
                bg,
                bg,
            ]
        }

        let capLbl = UILabel()
        capLbl.text = "板块今日涨跌幅"
        capLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
        capLbl.textColor = .secondaryLabel

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(sector.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 32, weight: .heavy)
        pctLbl.textColor = FundSurfaceTheme.changeColor(for: sector.changePercent)

        let leftCol = UIStackView(arrangedSubviews: [capLbl, pctLbl])
        leftCol.axis = .vertical
        leftCol.spacing = 4

        sparkline.configure(
            values: FundSparklineView.syntheticSeries(seed: "sec_\(sector.id)", changePercent: sector.changePercent, points: 16),
            changePercent: sector.changePercent
        )
        sparkline.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            sparkline.widthAnchor.constraint(equalToConstant: 112),
            sparkline.heightAnchor.constraint(equalToConstant: 56),
        ])

        let topHeroRow = UIStackView(arrangedSubviews: [leftCol, UIView(), sparkline])
        topHeroRow.axis = .horizontal
        topHeroRow.alignment = .bottom

        breadthBar.configure(upCount: sector.upCount, downCount: sector.downCount)

        let upLbl = UILabel()
        upLbl.text = "\(sector.upCount)涨"
        upLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        upLbl.textColor = FundSurfaceTheme.upColor

        let slashLbl = UILabel()
        slashLbl.text = " / "
        slashLbl.font = .systemFont(ofSize: 12)
        slashLbl.textColor = .tertiaryLabel

        let downLbl = UILabel()
        downLbl.text = "\(sector.downCount)跌"
        downLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        downLbl.textColor = FundSurfaceTheme.downColor

        let breadthPair = UIStackView(arrangedSubviews: [upLbl, slashLbl, downLbl])
        breadthPair.axis = .horizontal
        breadthPair.alignment = .center

        inflowPill.layer.cornerRadius = 10
        inflowLabel.text = "主力净流入 \(MarketTheme.formatSigned(sector.mainNetInflowYi, decimals: 1))亿"
        inflowLabel.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        inflowLabel.translatesAutoresizingMaskIntoConstraints = false
        inflowPill.addSubview(inflowLabel)
        NSLayoutConstraint.activate([
            inflowLabel.topAnchor.constraint(equalTo: inflowPill.topAnchor, constant: 4),
            inflowLabel.bottomAnchor.constraint(equalTo: inflowPill.bottomAnchor, constant: -4),
            inflowLabel.leadingAnchor.constraint(equalTo: inflowPill.leadingAnchor, constant: 9),
            inflowLabel.trailingAnchor.constraint(equalTo: inflowPill.trailingAnchor, constant: -9),
        ])

        let metaRow = UIStackView(arrangedSubviews: [breadthPair, UIView(), inflowPill])
        metaRow.axis = .horizontal
        metaRow.alignment = .center

        let heroStack = UIStackView(arrangedSubviews: [topHeroRow, breadthBar, metaRow])
        heroStack.axis = .vertical
        heroStack.spacing = 12
        heroStack.translatesAutoresizingMaskIntoConstraints = false
        heroCard.contentContainer.addSubview(heroStack)
        NSLayoutConstraint.activate([
            heroStack.topAnchor.constraint(equalTo: heroCard.contentContainer.topAnchor, constant: 16),
            heroStack.leadingAnchor.constraint(equalTo: heroCard.contentContainer.leadingAnchor, constant: 16),
            heroStack.trailingAnchor.constraint(equalTo: heroCard.contentContainer.trailingAnchor, constant: -16),
            heroStack.bottomAnchor.constraint(equalTo: heroCard.contentContainer.bottomAnchor, constant: -16),
        ])
        stack.addArrangedSubview(heroCard)

        // 关联基金 / 板块成分股 胶囊切换
        segment.select(index: selectedTab, notify: false)
        segment.onSelectionChanged = { [weak self] idx in
            self?.selectedTab = idx
            self?.renderList()
        }
        stack.addArrangedSubview(segment)

        // 列表卡片
        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.contentContainer.addSubview(listStack)
        NSLayoutConstraint.activate([
            listStack.topAnchor.constraint(equalTo: listCard.contentContainer.topAnchor, constant: 2),
            listStack.leadingAnchor.constraint(equalTo: listCard.contentContainer.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listCard.contentContainer.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listCard.contentContainer.bottomAnchor, constant: -2),
        ])
        stack.addArrangedSubview(listCard)

        refreshInflowColors()
        renderList()

        // 异步刷新基金列表净值
        MarketService.shared.fetchLiveQuotes(for: liveFunds) { [weak self] updated in
            guard let self, !updated.isEmpty else { return }
            self.liveFunds = updated
            if self.selectedTab == 0 {
                self.renderList()
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            heroCard.refreshChrome()
            listCard.refreshChrome()
            refreshInflowColors()
            renderList()
        }
    }

    private func refreshInflowColors() {
        let color = FundSurfaceTheme.changeColor(for: sector.mainNetInflowYi)
        inflowLabel.textColor = color
        inflowPill.backgroundColor = color.withAlphaComponent(traitCollection.userInterfaceStyle == .dark ? 0.20 : 0.11)
    }

    private func renderList() {
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if selectedTab == 0 {
            let keywords = Array(sector.name.prefix(2))
            let sorted = liveFunds.sorted { lhs, rhs in
                let lm = keywords.allSatisfy { lhs.name.contains($0) } || lhs.name.contains(sector.leadStockName)
                let rm = keywords.allSatisfy { rhs.name.contains($0) } || rhs.name.contains(sector.leadStockName)
                if lm != rm { return lm && !rm }
                return lhs.changePercent > rhs.changePercent
            }
            for (i, q) in sorted.enumerated() {
                let navText = q.price > 0 ? String(format: "%.4f", q.price) : "--"
                let r = FundModernQuoteRowView(
                    title: q.name,
                    subtitle: q.code,
                    seed: q.id,
                    navText: navText,
                    changeText: MarketTheme.formatPercent(q.changePercent),
                    changeValue: q.changePercent,
                    badgeStyle: .solid,
                    showSparkline: true,
                    showDivider: i < sorted.count - 1
                )
                r.onTap = { [weak self] in
                    MarketStore.shared.recordFundBrowse(q)
                    self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: q), animated: true)
                }
                listStack.addArrangedSubview(r)
            }
        } else {
            let stocks = MarketService.shared.hotStocksCatalog
            for (i, q) in stocks.enumerated() {
                let priceText = q.price > 0 ? String(format: "%.2f", q.price) : "--"
                let r = FundModernQuoteRowView(
                    title: q.name,
                    subtitle: q.code,
                    seed: q.id,
                    navText: priceText,
                    changeText: MarketTheme.formatPercent(q.changePercent),
                    changeValue: q.changePercent,
                    badgeStyle: .solid,
                    showSparkline: true,
                    showDivider: i < stocks.count - 1
                )
                r.onTap = { [weak self] in
                    self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
                }
                listStack.addArrangedSubview(r)
            }
        }
    }
}

// MARK: - 2. 市场情绪详情页（短线情绪 / 中长线恐贪 / 股吧情绪 + 0-100圆弧仪表盘）

private final class SentimentGaugeView: UIView {
    var score: Int = 60 { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let center = CGPoint(x: rect.midX, y: rect.height * 0.68)
        let radius = min(rect.width * 0.38, rect.height * 0.56)
        let startAngle = CGFloat.pi * 0.80
        let endAngle = CGFloat.pi * 2.20
        let totalSpan = endAngle - startAngle

        // 分段彩色圆弧（绿 -> 黄 -> 橙 -> 红）
        let segments: [(CGFloat, CGFloat, UIColor)] = [
            (0.0, 0.25, .systemGreen),
            (0.25, 0.50, .systemYellow),
            (0.50, 0.75, .systemOrange),
            (0.75, 1.0, .systemRed),
        ]
        for seg in segments {
            let path = UIBezierPath(
                arcCenter: center,
                radius: radius,
                startAngle: startAngle + totalSpan * seg.0,
                endAngle: startAngle + totalSpan * seg.1,
                clockwise: true
            )
            path.lineWidth = 14
            path.lineCapStyle = .round
            seg.2.setStroke()
            path.stroke()
        }

        // 指针
        let clamped = max(0, min(100, score))
        let needleAngle = startAngle + totalSpan * (CGFloat(clamped) / 100.0)
        let needleLen = radius - 14
        let tip = CGPoint(
            x: center.x + cos(needleAngle) * needleLen,
            y: center.y + sin(needleAngle) * needleLen
        )
        ctx.setStrokeColor(UIColor.systemRed.cgColor)
        ctx.setLineWidth(3.2)
        ctx.setLineCap(.round)
        ctx.move(to: center)
        ctx.addLine(to: tip)
        ctx.strokePath()

        // 中心圆点
        ctx.setFillColor(MarketTheme.cardBackground.cgColor)
        ctx.setStrokeColor(UIColor.systemRed.cgColor)
        ctx.setLineWidth(3)
        ctx.addArc(center: center, radius: 7, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        ctx.drawPath(using: .fillStroke)
    }
}

final class MarketSentimentViewController: UIViewController {
    private let details = MarketService.shared.sentimentDetails()
    private let segment = ZXCapsuleTabBar(items: ["短线情绪", "中长线恐贪", "股吧情绪"])
    private let gaugeView = SentimentGaugeView()
    private let scoreLbl = UILabel()
    private let tagLbl = UILabel()
    private let rotLbl = UILabel()
    private let posLbl = UILabel()
    private let descLbl = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "市场情绪"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)

        segment.selectedSegmentIndex = 0
        segment.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segment.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(segment)

        let gaugeCard = UIView()
        gaugeCard.backgroundColor = StockDetailUI.translucentCardBg
        gaugeCard.layer.borderWidth = 0.5
        gaugeCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        gaugeCard.layer.cornerRadius = 16
        gaugeCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(gaugeCard)

        gaugeView.translatesAutoresizingMaskIntoConstraints = false
        gaugeView.widthAnchor.constraint(equalToConstant: 164).isActive = true
        gaugeView.heightAnchor.constraint(equalToConstant: 140).isActive = true

        scoreLbl.font = .monospacedDigitSystemFont(ofSize: 28, weight: .heavy)
        scoreLbl.textColor = .systemOrange

        tagLbl.font = .systemFont(ofSize: 11.5, weight: .bold)
        tagLbl.textColor = .white
        tagLbl.backgroundColor = .systemOrange
        tagLbl.layer.cornerRadius = 6
        tagLbl.clipsToBounds = true
        tagLbl.textAlignment = .center

        let scoreRow = UIStackView(arrangedSubviews: [scoreLbl, tagLbl, UIView()])
        scoreRow.axis = .horizontal
        scoreRow.alignment = .center
        scoreRow.spacing = 8
        tagLbl.widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        tagLbl.heightAnchor.constraint(equalToConstant: 22).isActive = true

        rotLbl.font = .monospacedDigitSystemFont(ofSize: 18, weight: .bold)
        rotLbl.textColor = .systemOrange
        posLbl.font = .monospacedDigitSystemFont(ofSize: 18, weight: .bold)
        posLbl.textColor = .systemOrange

        let metricsCol = UIStackView(arrangedSubviews: [
            makeMetricLabel("当前情绪值"), scoreRow,
            makeMetricLabel("板块轮动速度"), rotLbl,
            makeMetricLabel("仓位建议"), posLbl,
        ])
        metricsCol.axis = .vertical
        metricsCol.spacing = 4

        let cardRow = UIStackView(arrangedSubviews: [gaugeView, metricsCol])
        cardRow.axis = .horizontal
        cardRow.alignment = .center
        cardRow.spacing = 12
        cardRow.translatesAutoresizingMaskIntoConstraints = false
        gaugeCard.addSubview(cardRow)

        let descCard = UIView()
        descCard.backgroundColor = MarketTheme.primarySoftBackground
        descCard.layer.cornerRadius = 16
        descCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(descCard)

        let descTitle = UILabel()
        descTitle.text = "✦ 解读"
        descTitle.font = .systemFont(ofSize: 14.5, weight: .bold)
        descTitle.textColor = MarketTheme.primaryColor

        descLbl.font = .systemFont(ofSize: 13.5)
        descLbl.textColor = .label
        descLbl.numberOfLines = 0

        let descStack = UIStackView(arrangedSubviews: [descTitle, descLbl])
        descStack.axis = .vertical
        descStack.spacing = 8
        descStack.translatesAutoresizingMaskIntoConstraints = false
        descCard.addSubview(descStack)

        NSLayoutConstraint.activate([
            segment.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            segment.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segment.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            gaugeCard.topAnchor.constraint(equalTo: segment.bottomAnchor, constant: 14),
            gaugeCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            gaugeCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            cardRow.topAnchor.constraint(equalTo: gaugeCard.topAnchor, constant: 14),
            cardRow.leadingAnchor.constraint(equalTo: gaugeCard.leadingAnchor, constant: 12),
            cardRow.trailingAnchor.constraint(equalTo: gaugeCard.trailingAnchor, constant: -14),
            cardRow.bottomAnchor.constraint(equalTo: gaugeCard.bottomAnchor, constant: -14),

            descCard.topAnchor.constraint(equalTo: gaugeCard.bottomAnchor, constant: 14),
            descCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            descCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            descStack.topAnchor.constraint(equalTo: descCard.topAnchor, constant: 14),
            descStack.leadingAnchor.constraint(equalTo: descCard.leadingAnchor, constant: 14),
            descStack.trailingAnchor.constraint(equalTo: descCard.trailingAnchor, constant: -14),
            descStack.bottomAnchor.constraint(equalTo: descCard.bottomAnchor, constant: -14),
        ])

        renderSelected()
    }

    private func makeMetricLabel(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 11)
        l.textColor = .secondaryLabel
        return l
    }

    @objc private func segmentChanged() {
        renderSelected()
    }

    private func renderSelected() {
        let d = details[min(segment.selectedSegmentIndex, details.count - 1)]
        gaugeView.score = d.score
        scoreLbl.text = "\(d.score)"
        tagLbl.text = d.tag
        rotLbl.text = "\(d.rotationSpeed)"
        posLbl.text = d.positionAdvice
        descLbl.text = d.interpretation
    }
}

// MARK: - 3. 大盘主力资金流向（分市场 + 实时/历史切换 + 板块资金热力图）

private final class CapitalDualLineView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        // 网格线
        ctx.setStrokeColor(UIColor.separator.cgColor)
        ctx.setLineWidth(0.6)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        for frac in [0.2, 0.5, 0.8] {
            let y = rect.height * frac
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: rect.width, y: y))
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        func drawSeries(_ values: [CGFloat], color: UIColor) {
            let path = UIBezierPath()
            for (i, v) in values.enumerated() {
                let x = rect.width * CGFloat(i) / CGFloat(max(1, values.count - 1))
                let y = rect.height * v
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            path.lineWidth = 2
            color.setStroke()
            path.stroke()
        }

        drawSeries([0.38, 0.65, 0.76, 0.84, 0.80, 0.72, 0.68, 0.64], color: MarketTheme.upColor)
        drawSeries([0.82, 0.76, 0.78, 0.70, 0.54, 0.48, 0.44, 0.48], color: .systemBlue)
    }
}

private final class CapitalHistoryBarsView: UIView {
    var bars: [MarketCapitalDayBar] = [] { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !bars.isEmpty else { return }
        let midY = rect.height * 0.5
        ctx.setStrokeColor(UIColor.separator.cgColor)
        ctx.setLineWidth(0.8)
        ctx.move(to: CGPoint(x: 0, y: midY))
        ctx.addLine(to: CGPoint(x: rect.width, y: midY))
        ctx.strokePath()

        let maxAbs = max(1, bars.map { abs($0.netYi) }.max() ?? 1)
        let slotW = rect.width / CGFloat(bars.count)
        let barW = min(18, slotW * 0.58)
        for (i, item) in bars.enumerated() {
            let h = max(4, CGFloat(abs(item.netYi) / maxAbs) * (midY - 12))
            let x = slotW * CGFloat(i) + (slotW - barW) / 2
            let y = item.netYi >= 0 ? midY - h : midY
            let r = CGRect(x: x, y: y, width: barW, height: h)
            let path = UIBezierPath(roundedRect: r, cornerRadius: 3)
            (item.netYi >= 0 ? MarketTheme.upColor : MarketTheme.downColor).setFill()
            path.fill()
        }
    }
}

final class MarketCapitalFlowViewController: UIViewController {
    private let markets = ["沪深", "上证", "深证", "创业板", "科创板", "北交所"]
    private let heatCats = ["行业", "概念", "风格", "地域"]

    private let marketSeg = ZXCapsuleTabBar()
    private let modeSeg = ZXCapsuleTabBar(items: ["实时主力净流入", "历史主力净流入"])
    private let heatSeg = ZXCapsuleTabBar()

    private let liveCard = UIView()
    private let historyCard = UIView()
    private let heatGridStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "大盘主力资金流向"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)

        for (i, m) in markets.enumerated() { marketSeg.insertSegment(withTitle: m, at: i, animated: false) }
        marketSeg.selectedSegmentIndex = 0
        modeSeg.selectedSegmentIndex = 0
        modeSeg.addTarget(self, action: #selector(modeChanged), for: .valueChanged)

        for (i, c) in heatCats.enumerated() { heatSeg.insertSegment(withTitle: c, at: i, animated: false) }
        heatSeg.selectedSegmentIndex = 0
        heatSeg.addTarget(self, action: #selector(renderHeatmap), for: .valueChanged)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        stack.addArrangedSubview(marketSeg)
        stack.addArrangedSubview(modeSeg)

        buildLiveCard()
        buildHistoryCard()
        stack.addArrangedSubview(liveCard)
        stack.addArrangedSubview(historyCard)
        historyCard.isHidden = true

        let heatTitle = UILabel()
        heatTitle.text = "板块资金热力图"
        heatTitle.font = .systemFont(ofSize: 14.5, weight: .bold)
        stack.addArrangedSubview(heatTitle)
        stack.addArrangedSubview(heatSeg)

        heatGridStack.axis = .vertical
        heatGridStack.spacing = 6
        stack.addArrangedSubview(heatGridStack)

        renderHeatmap()
    }

    private func buildLiveCard() {
        liveCard.backgroundColor = StockDetailUI.translucentCardBg
        liveCard.layer.borderWidth = 0.5
        liveCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        liveCard.layer.cornerRadius = 15

        let chart = CapitalDualLineView()
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 120).isActive = true

        let metricsGrid = UIStackView()
        metricsGrid.axis = .vertical
        metricsGrid.spacing = 6
        let pairs: [(String, String, Double, String, String, Double)] = [
            ("● 主力净流入", "-229.19亿", -1, "● 沪深300", "3989.75", -1),
            ("超大单净流入", "-138.18亿", -1, "大单净流入", "-91.01亿", -1),
            ("中单净流入", "-69.55亿", -1, "小单净流入", "+298.74亿", 1),
        ]
        for p in pairs {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 12
            row.addArrangedSubview(makeKV(p.0, p.1, MarketTheme.changeColor(for: p.2)))
            row.addArrangedSubview(makeKV(p.3, p.4, MarketTheme.changeColor(for: p.5)))
            metricsGrid.addArrangedSubview(row)
        }

        let stack = UIStackView(arrangedSubviews: [chart, metricsGrid])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        liveCard.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: liveCard.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: liveCard.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: liveCard.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: liveCard.bottomAnchor, constant: -12),
        ])
    }

    private func buildHistoryCard() {
        historyCard.backgroundColor = StockDetailUI.translucentCardBg
        historyCard.layer.borderWidth = 0.5
        historyCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        historyCard.layer.cornerRadius = 15

        let bars = MarketService.shared.capitalHistoryBars()
        let header = makeKV("近 10 个交易日主力净流入（亿元）", "10日累计 -412.6亿", MarketTheme.downColor)

        let chart = CapitalHistoryBarsView()
        chart.bars = bars
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 112).isActive = true

        let rowsStack = UIStackView()
        rowsStack.axis = .vertical
        rowsStack.spacing = 6
        for item in bars.suffix(5).reversed() {
            let r = UIStackView()
            r.axis = .horizontal
            r.distribution = .equalSpacing
            let d = UILabel()
            d.text = item.date
            d.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
            d.textColor = .secondaryLabel
            let v = UILabel()
            v.text = "\(MarketTheme.formatSigned(item.netYi, decimals: 1))亿"
            v.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            v.textColor = MarketTheme.changeColor(for: item.netYi)
            let idx = UILabel()
            idx.text = "沪深 \(MarketTheme.formatPercent(item.indexChangePct))"
            idx.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            idx.textColor = MarketTheme.changeColor(for: item.indexChangePct)
            r.addArrangedSubview(d)
            r.addArrangedSubview(v)
            r.addArrangedSubview(idx)
            rowsStack.addArrangedSubview(r)
        }

        let stack = UIStackView(arrangedSubviews: [header, chart, rowsStack])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        historyCard.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: historyCard.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: historyCard.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: historyCard.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: historyCard.bottomAnchor, constant: -12),
        ])
    }

    private func makeKV(_ k: String, _ v: String, _ color: UIColor) -> UIView {
        let kl = UILabel()
        kl.text = k
        kl.font = .systemFont(ofSize: 11.5)
        kl.textColor = .secondaryLabel
        let vl = UILabel()
        vl.text = v
        vl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
        vl.textColor = color
        vl.textAlignment = .right
        let s = UIStackView(arrangedSubviews: [kl, vl])
        s.axis = .horizontal
        return s
    }

    @objc private func modeChanged() {
        let isHist = modeSeg.selectedSegmentIndex == 1
        liveCard.isHidden = isHist
        historyCard.isHidden = !isHist
    }

    @objc private func renderHeatmap() {
        heatGridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let tiles = MarketService.shared.capitalHeatTiles(categoryIndex: heatSeg.selectedSegmentIndex)
        for i in stride(from: 0, to: tiles.count, by: 3) {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 6
            for tile in tiles[i ..< min(i + 3, tiles.count)] {
                let box = UIControl()
                box.backgroundColor = tile.netYi >= 0 ? MarketTheme.upColor : MarketTheme.downColor
                box.layer.cornerRadius = 10

                let nLbl = UILabel()
                nLbl.text = tile.name
                nLbl.font = .systemFont(ofSize: 13, weight: .bold)
                nLbl.textColor = .white

                let netLbl = UILabel()
                netLbl.text = "\(MarketTheme.formatSigned(tile.netYi))亿"
                netLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
                netLbl.textColor = UIColor.white.withAlphaComponent(0.95)

                let pctLbl = UILabel()
                pctLbl.text = MarketTheme.formatPercent(tile.changePct)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
                pctLbl.textColor = UIColor.white.withAlphaComponent(0.86)

                let s = UIStackView(arrangedSubviews: [nLbl, netLbl, pctLbl])
                s.axis = .vertical
                s.spacing = 3
                s.isUserInteractionEnabled = false
                s.translatesAutoresizingMaskIntoConstraints = false
                box.addSubview(s)
                NSLayoutConstraint.activate([
                    s.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
                    s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 8),
                    s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -8),
                    s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
                ])
                box.addAction(UIAction { [weak self] _ in
                    self?.navigationController?.pushViewController(MarketSectorCapitalViewController(tile: tile), animated: true)
                }, for: .touchUpInside)
                row.addArrangedSubview(box)
            }
            heatGridStack.addArrangedSubview(row)
        }
    }
}

// MARK: - 4. 板块资金流向详情页（双环饼图 + 流入流出表 + 3/5/10日增仓 + 成分股排行）

private final class DualRingCapitalPieView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        func drawRing(radius: CGFloat, lineWidth: CGFloat, upRatio: CGFloat, alpha: CGFloat) {
            let start = -CGFloat.pi / 2
            let split = start + .pi * 2 * upRatio
            let p1 = UIBezierPath(arcCenter: center, radius: radius, startAngle: start, endAngle: split, clockwise: true)
            p1.lineWidth = lineWidth
            MarketTheme.upColor.withAlphaComponent(alpha).setStroke()
            p1.stroke()

            let p2 = UIBezierPath(arcCenter: center, radius: radius, startAngle: split, endAngle: start + .pi * 2, clockwise: true)
            p2.lineWidth = lineWidth
            MarketTheme.downColor.withAlphaComponent(alpha).setStroke()
            p2.stroke()
        }
        drawRing(radius: 48, lineWidth: 14, upRatio: 0.54, alpha: 1.0)
        drawRing(radius: 30, lineWidth: 14, upRatio: 0.46, alpha: 0.72)
    }
}

final class MarketSectorCapitalViewController: UIViewController {
    private let tile: MarketHeatTile

    init(tile: MarketHeatTile) {
        self.tile = tile
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "\(tile.name)-资金流向"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self, mood: MarketSkyMood.mood(forChangePercent: tile.changePct))

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 1. 双环饼图 + 流入流出表
        let pieCard = makeCard()
        let pie = DualRingCapitalPieView()
        pie.translatesAutoresizingMaskIntoConstraints = false
        pie.widthAnchor.constraint(equalToConstant: 124).isActive = true
        pie.heightAnchor.constraint(equalToConstant: 124).isActive = true

        let legend = UIStackView(arrangedSubviews: [
            makeInlineLabel("超大单占比 19.45%", MarketTheme.upColor),
            makeInlineLabel("大单占比 29.28%", MarketTheme.upColor),
            makeInlineLabel("中单占比 33.23%", MarketTheme.downColor),
            makeInlineLabel("小单占比 22.68%", MarketTheme.downColor),
        ])
        legend.axis = .vertical
        legend.spacing = 6

        let pieRow = UIStackView(arrangedSubviews: [pie, legend])
        pieRow.axis = .horizontal
        pieRow.alignment = .center
        pieRow.spacing = 16

        let headTitle = makeInlineLabel("· 今日资金流向（主力净流入 \(MarketTheme.formatSigned(tile.netYi))亿）", MarketTheme.changeColor(for: tile.netYi))
        let tableStack = UIStackView(arrangedSubviews: [
            make3ColRow("类型", "资金流出", "资金流入", isHeader: true),
            make3ColRow("主力 · 超大单", "157.07亿", "170.48亿"),
            make3ColRow("主力 · 大单", "229.17亿", "256.62亿"),
            make3ColRow("散户 · 中单", "291.09亿", "244.21亿"),
            make3ColRow("散户 · 小单", "198.68亿", "205.17亿"),
        ])
        tableStack.axis = .vertical
        tableStack.spacing = 7

        let c1 = UIStackView(arrangedSubviews: [headTitle, pieRow, tableStack])
        c1.axis = .vertical
        c1.spacing = 12
        c1.translatesAutoresizingMaskIntoConstraints = false
        pieCard.addSubview(c1)
        pin(c1, in: pieCard, inset: 14)
        stack.addArrangedSubview(pieCard)

        // 2. 3/5/10日增仓趋势
        let trendCard = makeCard()
        let trendStack = UIStackView(arrangedSubviews: [
            makeInlineLabel("最近主力增仓趋势", .label),
            make3ColRow("周期", "净流入(万)", "净占比", isHeader: true),
            make3ColRow("3日主力净流入", "488,972", "3.19%"),
            make3ColRow("5日主力净流入", "410,326", "1.73%"),
            make3ColRow("10日主力净流入", "73,663", "0.13%"),
        ])
        trendStack.axis = .vertical
        trendStack.spacing = 8
        trendStack.translatesAutoresizingMaskIntoConstraints = false
        trendCard.addSubview(trendStack)
        pin(trendStack, in: trendCard, inset: 14)
        stack.addArrangedSubview(trendCard)

        // 3. 成分股资金排行
        let secLbl = UILabel()
        secLbl.text = "板块主力资金流向排行"
        secLbl.font = .systemFont(ofSize: 14.5, weight: .bold)
        stack.addArrangedSubview(secLbl)

        let listCard = makeCard()
        listCard.clipsToBounds = true
        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.addSubview(listStack)
        pin(listStack, in: listCard, inset: 0)
        let stocks = MarketService.shared.hotStocksCatalog.prefix(5)
        for (i, q) in stocks.enumerated() {
            let row = MarketQuoteRowView(quote: q, showDivider: i < stocks.count - 1)
            row.onTap = { [weak self] in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
            }
            listStack.addArrangedSubview(row)
        }
        stack.addArrangedSubview(listCard)
    }

    private func makeCard() -> UIView {
        let v = UIView()
        v.backgroundColor = StockDetailUI.translucentCardBg
        v.layer.borderWidth = 0.5
        v.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        v.layer.cornerRadius = 15
        v.clipsToBounds = true
        v.zx_configureGlassSurface(
            cornerRadius: 15,
            level: .regular,
            solidBackground: MarketTheme.cardBackground,
            showsShadow: false
        )
        return v
    }

    private func pin(_ sub: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            sub.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            sub.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            sub.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }

    private func makeInlineLabel(_ text: String, _ color: UIColor) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 13, weight: .bold)
        l.textColor = color
        return l
    }

    private func make3ColRow(_ a: String, _ b: String, _ c: String, isHeader: Bool = false) -> UIView {
        let la = UILabel(); la.text = a
        let lb = UILabel(); lb.text = b; lb.textAlignment = .right
        let lc = UILabel(); lc.text = c; lc.textAlignment = .right
        let font: UIFont = isHeader ? .systemFont(ofSize: 11.5) : .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        la.font = font; lb.font = font; lc.font = font
        la.textColor = isHeader ? .secondaryLabel : .label
        lb.textColor = isHeader ? .secondaryLabel : MarketTheme.downColor
        lc.textColor = isHeader ? .secondaryLabel : MarketTheme.upColor
        let s = UIStackView(arrangedSubviews: [la, lb, lc])
        s.axis = .horizontal
        s.distribution = .fillEqually
        return s
    }
}

// MARK: - 5. 昨日涨停表现 & 今日涨停/跌停排行

final class MarketLimitUpViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "昨日涨停表现"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 顶部3列汇总（点击 61 跳涨停排行，点击 12 跳跌停排行）
        let card = UIView()
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.layer.cornerRadius = 15

        let upBtn = UIButton(type: .system)
        upBtn.setTitle("61", for: .normal)
        upBtn.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 18, weight: .heavy)
        upBtn.setTitleColor(MarketTheme.upColor, for: .normal)
        upBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketLimitRankViewController(initialIsUp: true), animated: true)
        }, for: .touchUpInside)

        let slash = UILabel()
        slash.text = " / "
        slash.textColor = .secondaryLabel

        let downBtn = UIButton(type: .system)
        downBtn.setTitle("12", for: .normal)
        downBtn.titleLabel?.font = .monospacedDigitSystemFont(ofSize: 18, weight: .heavy)
        downBtn.setTitleColor(MarketTheme.downColor, for: .normal)
        downBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(MarketLimitRankViewController(initialIsUp: false), animated: true)
        }, for: .touchUpInside)

        let midVal = UIStackView(arrangedSubviews: [upBtn, slash, downBtn])
        midVal.axis = .horizontal
        midVal.alignment = .center

        let col1 = makeStatCol("昨日涨停今涨", "+1.99%", MarketTheme.upColor)
        let col2Cap = UILabel()
        col2Cap.text = "今日涨停 / 跌停 ›"
        col2Cap.font = .systemFont(ofSize: 11)
        col2Cap.textColor = .secondaryLabel
        let col2 = UIStackView(arrangedSubviews: [col2Cap, midVal])
        col2.axis = .vertical
        col2.alignment = .center
        col2.spacing = 2
        let col3 = makeStatCol("连板晋级率", "32.4%", .label)

        let row = UIStackView(arrangedSubviews: [col1, col2, col3])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(card)

        let secTitle = UILabel()
        secTitle.text = "昨日涨停股今日表现"
        secTitle.font = .systemFont(ofSize: 14.5, weight: .bold)
        stack.addArrangedSubview(secTitle)

        let listCard = UIView()
        listCard.backgroundColor = StockDetailUI.translucentCardBg
        listCard.layer.borderWidth = 0.5
        listCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        listCard.layer.cornerRadius = 15
        listCard.clipsToBounds = true
        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.addSubview(listStack)
        NSLayoutConstraint.activate([
            listStack.topAnchor.constraint(equalTo: listCard.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),
        ])
        let items = MarketService.shared.hotStocksCatalog.prefix(5)
        for (i, q) in items.enumerated() {
            let r = MarketQuoteRowView(quote: q, showDivider: i < items.count - 1)
            r.onTap = { [weak self] in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
            }
            listStack.addArrangedSubview(r)
        }
        stack.addArrangedSubview(listCard)
    }

    private func makeStatCol(_ title: String, _ val: String, _ color: UIColor) -> UIView {
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11)
        t.textColor = .secondaryLabel
        t.textAlignment = .center
        let v = UILabel()
        v.text = val
        v.font = .monospacedDigitSystemFont(ofSize: 17, weight: .heavy)
        v.textColor = color
        v.textAlignment = .center
        let s = UIStackView(arrangedSubviews: [t, v])
        s.axis = .vertical
        s.spacing = 4
        return s
    }
}

final class MarketLimitRankViewController: UIViewController {
    private let segment = ZXCapsuleTabBar(items: ["今日涨停 (61)", "今日跌停 (12)"])
    private let listCard = UIView()
    private let listStack = UIStackView()

    init(initialIsUp: Bool) {
        super.init(nibName: nil, bundle: nil)
        segment.selectedSegmentIndex = initialIsUp ? 0 : 1
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)

        segment.addTarget(self, action: #selector(renderList), for: .valueChanged)
        segment.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(segment)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        listCard.backgroundColor = StockDetailUI.translucentCardBg
        listCard.layer.borderWidth = 0.5
        listCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        listCard.layer.cornerRadius = 15
        listCard.clipsToBounds = true
        listCard.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(listCard)

        listStack.axis = .vertical
        listStack.translatesAutoresizingMaskIntoConstraints = false
        listCard.addSubview(listStack)

        NSLayoutConstraint.activate([
            segment.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            segment.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            segment.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: segment.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            listCard.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            listCard.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            listCard.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            listCard.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),

            listStack.topAnchor.constraint(equalTo: listCard.topAnchor),
            listStack.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            listStack.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            listStack.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),
        ])

        renderList()
    }

    @objc private func renderList() {
        let isUp = segment.selectedSegmentIndex == 0
        title = isUp ? "今日涨停排行" : "今日跌停排行"
        listStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let items = MarketService.shared.limitRankQuotes(isUp: isUp)
        for (i, q) in items.enumerated() {
            let r = MarketQuoteRowView(quote: q, subtitleOverride: "\(q.code) · \(q.statusText)", showDivider: i < items.count - 1)
            r.onTap = { [weak self] in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
            }
            listStack.addArrangedSubview(r)
        }
    }
}

// MARK: - 板块排行（全部 / 行业 / 概念 / 地域，左侧名称固定 + 右侧多列同步横滑 + 列头上下箭头排序）

final class MarketSectorRankingViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate {
    private enum SortColumn: Int, CaseIterable {
        case changePercent = 0
        case mainNetInflow = 1
        case limitUpCount = 2
        case upCount = 3
        case downCount = 4
        case leadStock = 5

        var title: String {
            switch self {
            case .changePercent: return "涨跌幅"
            case .mainNetInflow: return "主力净流入"
            case .limitUpCount: return "涨停数"
            case .upCount: return "上涨家数"
            case .downCount: return "下跌家数"
            case .leadStock: return "领涨股"
            }
        }

        var width: CGFloat {
            switch self {
            case .changePercent: return 84
            case .mainNetInflow: return 108
            case .limitUpCount: return 82
            case .upCount: return 86
            case .downCount: return 86
            case .leadStock: return 110
            }
        }
    }

    private let leftColumnWidth: CGFloat = 128
    private var selectedCategory: MarketSectorRankCategory = .all
    private var sortColumn: SortColumn = .changePercent
    private var isDescending = true
    private var rawItems: [MarketSectorRankItem] = []
    private var sortedItems: [MarketSectorRankItem] = []
    private var sharedOffsetX: CGFloat = 0
    private var isSyncingScroll = false

    private var categoryButtons: [UIButton] = []
    private let categoryUnderline = UIView()
    private var categoryUnderlineCenterX: NSLayoutConstraint?
    private var sortHeaderViews: [SectorSortHeaderControl] = []
    private let headerRightScroll = UIScrollView()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshCtrl = WaterDropRefreshControl()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "板块排行"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)
        setupUI()
        loadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        // 1. 顶部带动画下划线的 4-Tab 栏（全部 / 行业 / 概念 / 地域，无底色、融入背景）
        let tabsBar = UIView()
        tabsBar.backgroundColor = .clear
        tabsBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabsBar)

        let pillsStack = UIStackView()
        pillsStack.axis = .horizontal
        pillsStack.distribution = .fillEqually
        pillsStack.alignment = .fill
        pillsStack.translatesAutoresizingMaskIntoConstraints = false
        tabsBar.addSubview(pillsStack)

        for cat in MarketSectorRankCategory.allCases {
            let btn = UIButton(type: .system)
            btn.setTitle(cat.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .medium)
            btn.addAction(UIAction { [weak self] _ in
                guard let self, self.selectedCategory != cat else { return }
                self.selectedCategory = cat
                self.updateCategoryPillsVisual(animated: true)
                self.loadData()
            }, for: .touchUpInside)
            categoryButtons.append(btn)
            pillsStack.addArrangedSubview(btn)
        }

        categoryUnderline.backgroundColor = AppTheme.primaryColor
        categoryUnderline.layer.cornerRadius = 1.5
        categoryUnderline.translatesAutoresizingMaskIntoConstraints = false
        tabsBar.addSubview(categoryUnderline)

        let initCX = categoryUnderline.centerXAnchor.constraint(equalTo: categoryButtons[0].centerXAnchor)
        categoryUnderlineCenterX = initCX
        NSLayoutConstraint.activate([
            tabsBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            tabsBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            tabsBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            tabsBar.heightAnchor.constraint(equalToConstant: 38),

            pillsStack.topAnchor.constraint(equalTo: tabsBar.topAnchor),
            pillsStack.leadingAnchor.constraint(equalTo: tabsBar.leadingAnchor),
            pillsStack.trailingAnchor.constraint(equalTo: tabsBar.trailingAnchor),
            pillsStack.bottomAnchor.constraint(equalTo: tabsBar.bottomAnchor, constant: -4),

            initCX,
            categoryUnderline.bottomAnchor.constraint(equalTo: tabsBar.bottomAnchor, constant: -1),
            categoryUnderline.widthAnchor.constraint(equalToConstant: 22),
            categoryUnderline.heightAnchor.constraint(equalToConstant: 3),
        ])
        updateCategoryPillsVisual(animated: false)

        // 2. 融合背景的半透明大卡片容器（无竖线、无表头横线、左侧名称列完全透出背景）
        let tableCard = UIView()
        tableCard.backgroundColor = StockDetailUI.translucentCardBg
        tableCard.layer.cornerRadius = 16
        tableCard.layer.cornerCurve = .continuous
        tableCard.layer.borderWidth = 0.5
        tableCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        tableCard.clipsToBounds = true
        tableCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableCard)

        // 吸顶表头行（左侧固定「名称」 + 右侧可横滑排序列头）
        let headerBar = UIView()
        headerBar.backgroundColor = .clear
        headerBar.translatesAutoresizingMaskIntoConstraints = false
        tableCard.addSubview(headerBar)

        let nameHeader = UILabel()
        nameHeader.text = "名称"
        nameHeader.font = .systemFont(ofSize: 12)
        nameHeader.textColor = .tertiaryLabel
        nameHeader.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(nameHeader)

        headerRightScroll.showsHorizontalScrollIndicator = false
        headerRightScroll.alwaysBounceHorizontal = true
        headerRightScroll.delegate = self
        headerRightScroll.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(headerRightScroll)

        let headerColsStack = UIStackView()
        headerColsStack.axis = .horizontal
        headerColsStack.alignment = .fill
        headerColsStack.spacing = 0
        headerColsStack.translatesAutoresizingMaskIntoConstraints = false
        headerRightScroll.addSubview(headerColsStack)

        for col in SortColumn.allCases {
            let ctrl = SectorSortHeaderControl(title: col.title)
            ctrl.translatesAutoresizingMaskIntoConstraints = false
            ctrl.widthAnchor.constraint(equalToConstant: col.width).isActive = true
            ctrl.addAction(UIAction { [weak self] _ in
                self?.handleTapSort(col)
            }, for: .touchUpInside)
            sortHeaderViews.append(ctrl)
            headerColsStack.addArrangedSubview(ctrl)
        }
        updateSortHeadersVisual()

        // 3. 列表主体
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 60
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.register(SectorRankRowCell.self, forCellReuseIdentifier: SectorRankRowCell.reuseID)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        refreshCtrl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        tableView.refreshControl = refreshCtrl
        tableCard.addSubview(tableView)

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingIndicator)

        NSLayoutConstraint.activate([
            tableCard.topAnchor.constraint(equalTo: tabsBar.bottomAnchor, constant: 10),
            tableCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            tableCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            tableCard.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -10),

            headerBar.topAnchor.constraint(equalTo: tableCard.topAnchor, constant: 4),
            headerBar.leadingAnchor.constraint(equalTo: tableCard.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: tableCard.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 34),

            nameHeader.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 14),
            nameHeader.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            nameHeader.widthAnchor.constraint(equalToConstant: leftColumnWidth - 14),

            headerRightScroll.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: leftColumnWidth),
            headerRightScroll.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            headerRightScroll.topAnchor.constraint(equalTo: headerBar.topAnchor),
            headerRightScroll.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),

            headerColsStack.topAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.topAnchor),
            headerColsStack.leadingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.leadingAnchor),
            headerColsStack.trailingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.trailingAnchor, constant: -12),
            headerColsStack.bottomAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.bottomAnchor),
            headerColsStack.heightAnchor.constraint(equalTo: headerRightScroll.frameLayoutGuide.heightAnchor),

            tableView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: tableCard.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: tableCard.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: tableCard.bottomAnchor),

            loadingIndicator.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
        ])
    }

    private func updateCategoryPillsVisual(animated: Bool = true) {
        var activeBtn: UIButton?
        for (i, cat) in MarketSectorRankCategory.allCases.enumerated() {
            let on = cat == selectedCategory
            let b = categoryButtons[i]
            b.backgroundColor = .clear
            b.titleLabel?.font = .systemFont(ofSize: 14.5, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
            if on { activeBtn = b }
        }
        if let target = activeBtn {
            categoryUnderlineCenterX?.isActive = false
            categoryUnderlineCenterX = categoryUnderline.centerXAnchor.constraint(equalTo: target.centerXAnchor)
            categoryUnderlineCenterX?.isActive = true
            categoryUnderline.backgroundColor = AppTheme.primaryColor
            if animated {
                UIView.animate(withDuration: 0.22) { self.view.layoutIfNeeded() }
            }
        }
    }

    private func updateSortHeadersVisual() {
        for (i, col) in SortColumn.allCases.enumerated() {
            if col == sortColumn {
                sortHeaderViews[i].sortState = isDescending ? .descending : .ascending
            } else {
                sortHeaderViews[i].sortState = .none
            }
        }
    }

    private func handleTapSort(_ col: SortColumn) {
        if sortColumn == col {
            isDescending.toggle()
        } else {
            sortColumn = col
            isDescending = true
        }
        updateSortHeadersVisual()
        applySortAndReload()
    }

    @objc private func handlePullRefresh() {
        loadData(isPullRefresh: true)
    }

    private func loadData(isPullRefresh: Bool = false) {
        if !isPullRefresh, rawItems.isEmpty {
            loadingIndicator.startAnimating()
        }
        let targetCat = selectedCategory
        MarketService.shared.fetchLiveSectorRanking(category: targetCat) { [weak self] items in
            guard let self, self.selectedCategory == targetCat else { return }
            self.loadingIndicator.stopAnimating()
            self.refreshCtrl.endRefreshing()
            self.rawItems = items
            self.applySortAndReload()
        }
    }

    private func applySortAndReload() {
        sortedItems = rawItems.sorted { a, b in
            let asc: Bool
            switch sortColumn {
            case .changePercent: asc = a.changePercent < b.changePercent
            case .mainNetInflow: asc = a.mainNetInflowYi < b.mainNetInflowYi
            case .limitUpCount: asc = a.limitUpCount < b.limitUpCount
            case .upCount: asc = a.upCount < b.upCount
            case .downCount: asc = a.downCount < b.downCount
            case .leadStock: asc = a.leadStockChangePercent < b.leadStockChangePercent
            }
            return isDescending ? !asc : asc
        }
        tableView.reloadData()
    }

    private func syncHorizontalOffset(_ x: CGFloat, excluding source: UIScrollView) {
        guard !isSyncingScroll else { return }
        isSyncingScroll = true
        sharedOffsetX = x
        if headerRightScroll !== source {
            headerRightScroll.contentOffset = CGPoint(x: x, y: 0)
        }
        for case let cell as SectorRankRowCell in tableView.visibleCells {
            if cell.rightScroll !== source {
                cell.rightScroll.contentOffset = CGPoint(x: x, y: 0)
            }
        }
        isSyncingScroll = false
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView === headerRightScroll {
            syncHorizontalOffset(scrollView.contentOffset.x, excluding: scrollView)
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        sortedItems.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: SectorRankRowCell.reuseID, for: indexPath) as? SectorRankRowCell else {
            return UITableViewCell()
        }
        let item = sortedItems[indexPath.row]
        cell.configure(
            item: item,
            leftWidth: leftColumnWidth,
            columnWidths: SortColumn.allCases.map(\.width),
            offsetX: sharedOffsetX
        )
        cell.onHorizontalScroll = { [weak self] scrollView in
            self?.syncHorizontalOffset(scrollView.contentOffset.x, excluding: scrollView)
        }
        cell.onTapRow = { [weak self] in
            self?.navigationController?.pushViewController(
                CNSectorDetailViewController(sector: item.toMarketSector()),
                animated: true
            )
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = sortedItems[indexPath.row]
        navigationController?.pushViewController(
            CNSectorDetailViewController(sector: item.toMarketSector()),
            animated: true
        )
    }
}

/// 板块排行可排序列头（标题 + 上下双三角箭头指示器）
final class SectorSortHeaderControl: UIControl {
    enum SortState { case none, ascending, descending }

    var sortState: SortState = .none {
        didSet { updateArrows() }
    }

    var title: String {
        get { titleLabel.text ?? "" }
        set { titleLabel.text = newValue }
    }

    private let titleLabel = UILabel()
    private let upArrow = UILabel()
    private let downArrow = UILabel()

    init(title: String) {
        super.init(frame: .zero)
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 12)
        titleLabel.textColor = .tertiaryLabel

        upArrow.text = "▲"
        upArrow.font = .systemFont(ofSize: 6.5)
        downArrow.text = "▼"
        downArrow.font = .systemFont(ofSize: 6.5)

        let arrows = UIStackView(arrangedSubviews: [upArrow, downArrow])
        arrows.axis = .vertical
        arrows.spacing = -1
        arrows.alignment = .center

        let row = UIStackView(arrangedSubviews: [UIView(), titleLabel, arrows])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 3
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        updateArrows()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func updateArrows() {
        let inactive = UIColor.tertiaryLabel.withAlphaComponent(0.45)
        titleLabel.font = .systemFont(ofSize: 12, weight: .regular)
        switch sortState {
        case .none:
            upArrow.textColor = inactive
            downArrow.textColor = inactive
            titleLabel.textColor = .tertiaryLabel
        case .ascending:
            upArrow.textColor = AppTheme.primaryColor
            downArrow.textColor = inactive
            titleLabel.textColor = .secondaryLabel
        case .descending:
            upArrow.textColor = inactive
            downArrow.textColor = AppTheme.primaryColor
            titleLabel.textColor = .secondaryLabel
        }
    }
}

/// 板块排行列表行：左侧名称/代码固定，右侧多列与表头同步左右滑动
private final class SectorRankRowCell: UITableViewCell, UIScrollViewDelegate {
    static let reuseID = "SectorRankRowCell"

    let rightScroll = UIScrollView()
    var onHorizontalScroll: ((UIScrollView) -> Void)?
    var onTapRow: (() -> Void)?

    private let leftContainer = UIView()
    private let nameLbl = UILabel()
    private let codeLbl = UILabel()
    private let rightColsStack = UIStackView()
    private var leftWidthConstraint: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        leftContainer.backgroundColor = .clear
        leftContainer.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(leftContainer)

        nameLbl.font = .systemFont(ofSize: 15, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, codeLbl])
        leftStack.axis = .vertical
        leftStack.spacing = 3
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        leftContainer.addSubview(leftStack)

        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.alwaysBounceHorizontal = true
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rightScroll)

        let tapRight = UITapGestureRecognizer(target: self, action: #selector(handleTapRight))
        rightScroll.addGestureRecognizer(tapRight)

        rightColsStack.axis = .horizontal
        rightColsStack.alignment = .center
        rightColsStack.spacing = 0
        rightColsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightColsStack)

        let leftW = leftContainer.widthAnchor.constraint(equalToConstant: 128)
        leftWidthConstraint = leftW

        NSLayoutConstraint.activate([
            leftContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            leftContainer.topAnchor.constraint(equalTo: contentView.topAnchor),
            leftContainer.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            leftW,

            leftStack.leadingAnchor.constraint(equalTo: leftContainer.leadingAnchor, constant: 16),
            leftStack.trailingAnchor.constraint(equalTo: leftContainer.trailingAnchor, constant: -6),
            leftStack.centerYAnchor.constraint(equalTo: leftContainer.centerYAnchor),

            rightScroll.leadingAnchor.constraint(equalTo: leftContainer.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            rightScroll.topAnchor.constraint(equalTo: contentView.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            rightColsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightColsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor),
            rightColsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            rightColsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightColsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func handleTapRight() {
        onTapRow?()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        onHorizontalScroll?(scrollView)
    }

    func configure(item: MarketSectorRankItem, leftWidth: CGFloat, columnWidths: [CGFloat], offsetX: CGFloat) {
        leftWidthConstraint?.constant = leftWidth
        nameLbl.text = item.name
        codeLbl.text = item.displayCode

        rightColsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let netText: String = {
            let absYi = abs(item.mainNetInflowYi)
            if absYi >= 1.0 {
                return String(format: "%.2f亿", item.mainNetInflowYi)
            }
            return String(format: "%.2f万", item.mainNetInflowYi * 10000.0)
        }()

        let values: [(text: String, color: UIColor, sub: String?)] = [
            (MarketTheme.formatPercent(item.changePercent), MarketTheme.changeColor(for: item.changePercent), nil),
            (netText, MarketTheme.changeColor(for: item.mainNetInflowYi), nil),
            ("\(item.limitUpCount)家", item.limitUpCount > 0 ? MarketTheme.upColor : .secondaryLabel, nil),
            ("\(item.upCount)家", MarketTheme.upColor, nil),
            ("\(item.downCount)家", MarketTheme.downColor, nil),
            (item.leadStockName.isEmpty ? "--" : item.leadStockName, .label, item.leadStockName.isEmpty ? nil : MarketTheme.formatPercent(item.leadStockChangePercent)),
        ]

        for (idx, val) in values.enumerated() {
            let w = idx < columnWidths.count ? columnWidths[idx] : 84
            if let sub = val.sub {
                let top = UILabel()
                top.text = val.text
                top.font = .systemFont(ofSize: 13.5, weight: .medium)
                top.textColor = val.color
                top.textAlignment = .right
                top.lineBreakMode = .byTruncatingTail

                let bot = UILabel()
                bot.text = sub
                bot.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
                bot.textColor = MarketTheme.changeColor(for: item.leadStockChangePercent)
                bot.textAlignment = .right

                let col = UIStackView(arrangedSubviews: [top, bot])
                col.axis = .vertical
                col.spacing = 2
                col.translatesAutoresizingMaskIntoConstraints = false
                col.widthAnchor.constraint(equalToConstant: w).isActive = true
                rightColsStack.addArrangedSubview(col)
            } else {
                let lbl = UILabel()
                lbl.text = val.text
                lbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .medium)
                lbl.textColor = val.color
                lbl.textAlignment = .right
                lbl.adjustsFontSizeToFitWidth = true
                lbl.translatesAutoresizingMaskIntoConstraints = false
                lbl.widthAnchor.constraint(equalToConstant: w).isActive = true
                rightColsStack.addArrangedSubview(lbl)
            }
        }

        rightScroll.contentOffset = CGPoint(x: offsetX, y: 0)
    }
}

// MARK: - 板块异动分时标注图（首页展开态与「大盘异动」详情页共用）

final class MarketMovementChartView: UIView {
    var shCloses: [Double] = [] { didSet { setNeedsDisplay() } }
    var shPrevClose: Double = 0 { didSet { setNeedsDisplay() } }
    var events: [MarketMovementEvent] = [] { didSet { setNeedsDisplay() } }
    /// true = 首页展开态（标签带涨跌幅，如「半导体设备 +1.43%」）；false = 详情页顶部（仅板块名，如「半导体设备」）
    var showPercentInPill: Bool = true { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 80, rect.height > 60 else { return }
        let topPad: CGFloat = 14
        let bottomPad: CGFloat = 24
        let plotRect = CGRect(x: 0, y: topPad, width: rect.width, height: max(20, rect.height - topPad - bottomPad))

        // 1. 4×4 淡灰虚线网格
        ctx.saveGState()
        ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.25).cgColor)
        ctx.setLineWidth(0.5)
        ctx.setLineDash(phase: 0, lengths: [2.5, 2.5])
        for i in 0 ... 4 {
            let y = plotRect.minY + plotRect.height * CGFloat(i) / 4.0
            ctx.move(to: CGPoint(x: plotRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: y))
        }
        for i in 0 ... 4 {
            let x = plotRect.minX + plotRect.width * CGFloat(i) / 4.0
            ctx.move(to: CGPoint(x: x, y: plotRect.minY))
            ctx.addLine(to: CGPoint(x: x, y: plotRect.maxY))
        }
        ctx.strokePath()
        ctx.restoreGState()

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        // 底部时间轴
        ("09:30" as NSString).draw(at: CGPoint(x: 2, y: plotRect.maxY + 5), withAttributes: axisAttrs)
        let midStr = "11:30/13:00" as NSString
        midStr.draw(at: CGPoint(x: (rect.width - midStr.size(withAttributes: axisAttrs).width) / 2, y: plotRect.maxY + 5), withAttributes: axisAttrs)
        let endStr = "15:00" as NSString
        endStr.draw(at: CGPoint(x: rect.width - endStr.size(withAttributes: axisAttrs).width - 2, y: plotRect.maxY + 5), withAttributes: axisAttrs)

        guard shCloses.count >= 2 else { return }

        let baseClose = shPrevClose > 0 ? shPrevClose : shCloses[0]
        let minP = shCloses.min() ?? baseClose
        let maxP = shCloses.max() ?? baseClose
        let maxDev = max(baseClose * 0.002, max(abs(maxP - baseClose), abs(minP - baseClose)) * 1.06)
        let yMax = baseClose + maxDev
        let yMin = baseClose - maxDev
        let ySpan = max(0.01, yMax - yMin)
        let devPct = baseClose > 0 ? maxDev / baseClose * 100.0 : 0.3

        // 四角价位与涨跌幅刻度
        let upAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: MarketTheme.upColor,
        ]
        let dnAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: MarketTheme.downColor,
        ]
        (String(format: "%.2f", yMax) as NSString).draw(at: CGPoint(x: 2, y: plotRect.minY + 2), withAttributes: upAttrs)
        let maxPctNS = String(format: "%.2f%%", devPct) as NSString
        maxPctNS.draw(at: CGPoint(x: plotRect.maxX - maxPctNS.size(withAttributes: upAttrs).width - 2, y: plotRect.minY + 2), withAttributes: upAttrs)

        let minPriceNS = String(format: "%.2f", yMin) as NSString
        minPriceNS.draw(at: CGPoint(x: 2, y: plotRect.maxY - minPriceNS.size(withAttributes: dnAttrs).height - 2), withAttributes: dnAttrs)
        let minPctNS = String(format: "-%.2f%%", devPct) as NSString
        minPctNS.draw(at: CGPoint(x: plotRect.maxX - minPctNS.size(withAttributes: dnAttrs).width - 2, y: plotRect.maxY - minPctNS.size(withAttributes: dnAttrs).height - 2), withAttributes: dnAttrs)

        // 2. 上证指数真实分时蓝线
        let totalSlots = max(240, shCloses.count - 1)
        func pointFor(minuteIdx: Int) -> CGPoint {
            let clampedIdx = max(0, min(shCloses.count - 1, minuteIdx))
            let x = plotRect.minX + plotRect.width * CGFloat(clampedIdx) / CGFloat(totalSlots)
            let y = plotRect.maxY - plotRect.height * CGFloat((shCloses[clampedIdx] - yMin) / ySpan)
            return CGPoint(x: x, y: max(plotRect.minY + 2, min(plotRect.maxY - 2, y)))
        }

        let linePath = UIBezierPath()
        let areaPath = UIBezierPath()
        for i in 0 ..< shCloses.count {
            let pt = pointFor(minuteIdx: i)
            if i == 0 {
                linePath.move(to: pt)
                areaPath.move(to: CGPoint(x: pt.x, y: plotRect.maxY))
                areaPath.addLine(to: pt)
            } else {
                linePath.addLine(to: pt)
                areaPath.addLine(to: pt)
            }
        }
        let lastPt = pointFor(minuteIdx: shCloses.count - 1)
        areaPath.addLine(to: CGPoint(x: lastPt.x, y: plotRect.maxY))
        areaPath.close()

        let strokeCol = UIColor(red: 0.17, green: 0.45, blue: 0.90, alpha: 1)
        ctx.saveGState()
        areaPath.addClip()
        let gradColors = [strokeCol.withAlphaComponent(0.18).cgColor, strokeCol.withAlphaComponent(0.02).cgColor] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: gradColors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: plotRect.minY), end: CGPoint(x: 0, y: plotRect.maxY), options: [])
        }
        ctx.restoreGState()

        linePath.lineWidth = 1.35
        linePath.lineJoinStyle = .round
        strokeCol.setStroke()
        linePath.stroke()

        // 3. 精选最多 7 个不重复板块的真实异动打点 + 竖直引线 + 红绿边框胶囊标签（自动避让防重叠）
        var picked: [MarketMovementEvent] = []
        var seenNames = Set<String>()
        for ev in events.sorted(by: { $0.minuteOffset < $1.minuteOffset }) {
            if !seenNames.contains(ev.sectorName) {
                seenNames.insert(ev.sectorName)
                picked.append(ev)
            }
        }
        if picked.count > 7 {
            // 均匀采样 7 个时间点，保留首尾
            var sampled: [MarketMovementEvent] = []
            for i in 0 ..< 7 {
                let idx = i * (picked.count - 1) / 6
                sampled.append(picked[idx])
            }
            picked = sampled
        }

        let pillFont = UIFont.monospacedDigitSystemFont(ofSize: showPercentInPill ? 10.5 : 10, weight: .regular)
        var placedRects: [CGRect] = []
        let pillBg = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.secondarySystemBackground.withAlphaComponent(0.92)
                : UIColor.white.withAlphaComponent(0.92)
        }

        for (idx, ev) in picked.enumerated() {
            let anchor = pointFor(minuteIdx: ev.minuteOffset)
            let isUp = ev.sectorChangePercent >= 0
            let accent = isUp ? MarketTheme.upColor : MarketTheme.downColor
            let text = showPercentInPill
                ? "\(ev.sectorName) \(MarketTheme.formatPercent(ev.sectorChangePercent))"
                : ev.sectorName
            let ns = text as NSString
            let textAttrs: [NSAttributedString.Key: Any] = [.font: pillFont, .foregroundColor: accent]
            let txtSz = ns.size(withAttributes: textAttrs)
            let pillW = txtSz.width + 10
            let pillH: CGFloat = showPercentInPill ? 21 : 19

            // 水平居中于打点，贴边自动夹紧
            let pillX = max(plotRect.minX + 2, min(plotRect.maxX - pillW - 2, anchor.x - pillW / 2))

            // 交替尝试放曲线上方或下方，并避开已有胶囊
            let preferAbove = (idx % 2 == 0) ? (anchor.y > plotRect.minY + 38) : (anchor.y > plotRect.maxY - 46)
            var candidateYs: [CGFloat] = []
            if preferAbove {
                candidateYs = [
                    anchor.y - pillH - 22,
                    anchor.y - pillH - 46,
                    anchor.y + 18,
                    anchor.y + 42,
                    plotRect.minY + 14,
                    plotRect.maxY - pillH - 14,
                ]
            } else {
                candidateYs = [
                    anchor.y + 18,
                    anchor.y + 42,
                    anchor.y - pillH - 22,
                    anchor.y - pillH - 46,
                    plotRect.maxY - pillH - 14,
                    plotRect.minY + 14,
                ]
            }

            var chosenRect = CGRect(x: pillX, y: max(plotRect.minY + 4, min(plotRect.maxY - pillH - 4, candidateYs[0])), width: pillW, height: pillH)
            for cy in candidateYs {
                let clampedY = max(plotRect.minY + 4, min(plotRect.maxY - pillH - 4, cy))
                let cand = CGRect(x: pillX, y: clampedY, width: pillW, height: pillH)
                if !placedRects.contains(where: { $0.insetBy(dx: -3, dy: -2).intersects(cand) }) {
                    chosenRect = cand
                    break
                }
            }
            placedRects.append(chosenRect)

            // 竖直引线（从胶囊边缘连至曲线打点）
            let lineStartY = chosenRect.midY < anchor.y ? chosenRect.maxY : chosenRect.minY
            let leader = UIBezierPath()
            leader.move(to: CGPoint(x: anchor.x, y: lineStartY))
            leader.addLine(to: anchor)
            leader.lineWidth = 0.8
            accent.withAlphaComponent(0.75).setStroke()
            leader.stroke()

            // 曲线锚点小圆点
            let dot = UIBezierPath(ovalIn: CGRect(x: anchor.x - 2.3, y: anchor.y - 2.3, width: 4.6, height: 4.6))
            accent.setFill()
            dot.fill()

            // 胶囊边框 + 填充 + 文字
            let pillPath = UIBezierPath(roundedRect: chosenRect, cornerRadius: 4)
            pillBg.setFill()
            pillPath.fill()
            accent.withAlphaComponent(0.75).setStroke()
            pillPath.lineWidth = 0.8
            pillPath.stroke()

            ns.draw(at: CGPoint(x: chosenRect.minX + 5, y: chosenRect.midY - txtSz.height / 2), withAttributes: textAttrs)
        }
    }
}

// MARK: - 大盘异动详情页（顶部异动标注分时图 + 时间轴真实板块异动快讯 + 2列板块/个股涨跌标签 + 底部免责声明）

final class MarketMovementDetailViewController: UIViewController {
    private var events: [MarketMovementEvent]
    private var shQuote: MarketQuote?
    private var shCloses: [Double]

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let refreshCtrl = WaterDropRefreshControl()

    init(events: [MarketMovementEvent], shQuote: MarketQuote?, shCloses: [Double]) {
        self.events = events
        self.shQuote = shQuote
        self.shCloses = shCloses
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "大盘异动"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)

        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        refreshCtrl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        scrollView.refreshControl = refreshCtrl
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 10
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
            contentStack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])

        renderAll()
        if events.isEmpty || shCloses.count < 2 {
            loadFreshData()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    @objc private func handleRefresh() {
        loadFreshData()
    }

    private func loadFreshData() {
        let group = DispatchGroup()
        group.enter()
        MarketService.shared.fetchLiveSectorMovements { [weak self] list in
            if !list.isEmpty { self?.events = list }
            group.leave()
        }
        if let shBase = shQuote ?? MarketService.shared.allIndicesCatalog.first(where: { $0.id == "sh000001" }) {
            group.enter()
            MarketService.shared.fetchLiveQuotes(for: [shBase]) { [weak self] updated in
                if let q = updated.first { self?.shQuote = q }
                group.leave()
            }
            group.enter()
            MarketService.shared.fetchMinutePoints(for: shBase) { [weak self] candles in
                if candles.count >= 2 { self?.shCloses = candles.map(\.close) }
                group.leave()
            }
        }
        group.notify(queue: .main) { [weak self] in
            self?.refreshCtrl.endRefreshing()
            self?.renderAll()
        }
    }

    private func renderAll() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        // 1. 顶部异动标注分时图卡片
        let chartCard = UIView()
        chartCard.backgroundColor = StockDetailUI.translucentCardBg
        chartCard.layer.cornerRadius = 14
        chartCard.layer.borderWidth = 0.5
        chartCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        chartCard.clipsToBounds = true
        let chart = MarketMovementChartView()
        chart.shCloses = shCloses
        chart.shPrevClose = shQuote?.prevClose ?? (shCloses.first ?? 0)
        chart.events = events
        chart.showPercentInPill = false
        chart.translatesAutoresizingMaskIntoConstraints = false
        chartCard.addSubview(chart)
        NSLayoutConstraint.activate([
            chart.topAnchor.constraint(equalTo: chartCard.topAnchor, constant: 12),
            chart.leadingAnchor.constraint(equalTo: chartCard.leadingAnchor, constant: 14),
            chart.trailingAnchor.constraint(equalTo: chartCard.trailingAnchor, constant: -14),
            chart.bottomAnchor.constraint(equalTo: chartCard.bottomAnchor, constant: -12),
            chart.heightAnchor.constraint(equalToConstant: 186),
        ])
        contentStack.addArrangedSubview(chartCard)

        // 2. 时间轴异动快讯卡
        let timelineCard = UIView()
        timelineCard.backgroundColor = StockDetailUI.translucentCardBg
        timelineCard.layer.cornerRadius = 14
        timelineCard.layer.borderWidth = 0.5
        timelineCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        timelineCard.clipsToBounds = true
        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.spacing = 0
        listStack.translatesAutoresizingMaskIntoConstraints = false
        timelineCard.addSubview(listStack)
        NSLayoutConstraint.activate([
            listStack.topAnchor.constraint(equalTo: timelineCard.topAnchor, constant: 16),
            listStack.leadingAnchor.constraint(equalTo: timelineCard.leadingAnchor, constant: 14),
            listStack.trailingAnchor.constraint(equalTo: timelineCard.trailingAnchor, constant: -14),
            listStack.bottomAnchor.constraint(equalTo: timelineCard.bottomAnchor, constant: -16),
        ])

        if events.isEmpty {
            for skCard in SkeletonPresets.fundDynamicCards(count: 2) {
                listStack.addArrangedSubview(skCard)
            }
        } else {
            for (idx, ev) in events.enumerated() {
                listStack.addArrangedSubview(makeTimelineRow(event: ev, isLast: idx == events.count - 1))
            }
        }
        contentStack.addArrangedSubview(timelineCard)

        // 3. 底部来源与免责声明（与图4一致）
        let footerWrap = UIView()
        let srcLbl = UILabel()
        srcLbl.text = "—— 数据内容由 财联社 提供 ——"
        srcLbl.font = .systemFont(ofSize: 11.5)
        srcLbl.textColor = .tertiaryLabel
        srcLbl.textAlignment = .center

        let discLbl = UILabel()
        discLbl.text = "本页面内容不构成投资意见，投资者应独立决策并自行承担风险"
        discLbl.font = .systemFont(ofSize: 11)
        discLbl.textColor = .tertiaryLabel
        discLbl.textAlignment = .center
        discLbl.numberOfLines = 0

        let footerStack = UIStackView(arrangedSubviews: [srcLbl, discLbl])
        footerStack.axis = .vertical
        footerStack.spacing = 6
        footerStack.translatesAutoresizingMaskIntoConstraints = false
        footerWrap.addSubview(footerStack)
        NSLayoutConstraint.activate([
            footerStack.topAnchor.constraint(equalTo: footerWrap.topAnchor, constant: 14),
            footerStack.leadingAnchor.constraint(equalTo: footerWrap.leadingAnchor, constant: 20),
            footerStack.trailingAnchor.constraint(equalTo: footerWrap.trailingAnchor, constant: -20),
            footerStack.bottomAnchor.constraint(equalTo: footerWrap.bottomAnchor, constant: -12),
        ])
        contentStack.addArrangedSubview(footerWrap)
    }

    private func makeTimelineRow(event: MarketMovementEvent, isLast: Bool) -> UIView {
        let row = UIView()

        let timeLbl = UILabel()
        timeLbl.text = event.timeText
        timeLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular)
        timeLbl.textColor = .label
        timeLbl.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(timeLbl)

        let dot = UIView()
        dot.backgroundColor = UIColor.tertiaryLabel.withAlphaComponent(0.55)
        dot.layer.cornerRadius = 2.5
        dot.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(dot)

        let vLine = UIView()
        vLine.backgroundColor = UIColor.separator.withAlphaComponent(0.45)
        vLine.isHidden = isLast
        vLine.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(vLine)

        let para = NSMutableParagraphStyle()
        para.lineSpacing = 4.5
        let bodyLbl = UILabel()
        bodyLbl.attributedText = NSAttributedString(
            string: event.content,
            attributes: [
                .font: UIFont.systemFont(ofSize: 14.5, weight: .regular),
                .foregroundColor: UIColor.label,
                .paragraphStyle: para,
            ]
        )
        bodyLbl.numberOfLines = 0

        let rightStack = UIStackView(arrangedSubviews: [bodyLbl])
        rightStack.axis = .vertical
        rightStack.spacing = 10
        rightStack.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(rightStack)

        // 构建 2 列标签网格：第 1 格为板块名+涨跌幅，后续为关联个股+涨跌幅
        var chipViews: [UIView] = []
        chipViews.append(makeChip(
            title: event.sectorName,
            pct: event.sectorChangePercent,
            isSector: true
        ) { [weak self] in
            let sec = MarketSector(
                id: event.sectorName,
                name: event.sectorName,
                changePercent: event.sectorChangePercent,
                leadStockName: event.stocks.first?.name ?? event.sectorName,
                leadStockChange: event.stocks.first?.changePercent ?? event.sectorChangePercent,
                upCount: 0,
                downCount: 0,
                mainNetInflowYi: 0,
                category: .stock
            )
            self?.navigationController?.pushViewController(CNSectorDetailViewController(sector: sec), animated: true)
        })

        for st in event.stocks.prefix(5) {
            chipViews.append(makeChip(
                title: st.name,
                pct: st.changePercent,
                isSector: false
            ) { [weak self] in
                let region: MarketRegion = st.id.hasPrefix("sh") ? .cnSH : .cnSZ
                let code = String(st.id.dropFirst(2))
                let q = MarketQuote(
                    id: st.id,
                    code: code,
                    name: st.name,
                    shortName: st.name,
                    kind: .stock,
                    region: region,
                    price: 0,
                    prevClose: 0,
                    open: 0,
                    high: 0,
                    low: 0,
                    change: 0,
                    changePercent: st.changePercent,
                    volumeText: "--",
                    turnoverRateText: "--",
                    peText: "--",
                    marketCapText: "--"
                )
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
            })
        }

        let gridStack = UIStackView()
        gridStack.axis = .vertical
        gridStack.spacing = 8
        for i in stride(from: 0, to: chipViews.count, by: 2) {
            let pair = UIStackView()
            pair.axis = .horizontal
            pair.distribution = .fillEqually
            pair.spacing = 8
            pair.addArrangedSubview(chipViews[i])
            if i + 1 < chipViews.count {
                pair.addArrangedSubview(chipViews[i + 1])
            } else {
                pair.addArrangedSubview(UIView())
            }
            gridStack.addArrangedSubview(pair)
        }
        rightStack.addArrangedSubview(gridStack)

        NSLayoutConstraint.activate([
            timeLbl.topAnchor.constraint(equalTo: row.topAnchor, constant: 2),
            timeLbl.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            timeLbl.widthAnchor.constraint(equalToConstant: 38),

            dot.centerYAnchor.constraint(equalTo: timeLbl.centerYAnchor),
            dot.leadingAnchor.constraint(equalTo: timeLbl.trailingAnchor, constant: 6),
            dot.widthAnchor.constraint(equalToConstant: 5),
            dot.heightAnchor.constraint(equalToConstant: 5),

            vLine.topAnchor.constraint(equalTo: dot.bottomAnchor, constant: 4),
            vLine.centerXAnchor.constraint(equalTo: dot.centerXAnchor),
            vLine.widthAnchor.constraint(equalToConstant: 0.8),
            vLine.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -2),

            rightStack.topAnchor.constraint(equalTo: row.topAnchor),
            rightStack.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 10),
            rightStack.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            rightStack.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: isLast ? 0 : -20),
        ])
        return row
    }

    private func makeChip(title: String, pct: Double, isSector: Bool, onTap: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        ctrl.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.065)
                : UIColor.white.withAlphaComponent(0.32)
        }
        ctrl.layer.cornerRadius = 8

        let nameLbl = UILabel()
        nameLbl.text = title
        nameLbl.font = .systemFont(ofSize: 13, weight: isSector ? .medium : .regular)
        nameLbl.textColor = isSector ? .label : .secondaryLabel
        nameLbl.lineBreakMode = .byTruncatingTail

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(pct)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        pctLbl.textColor = MarketTheme.changeColor(for: pct)
        pctLbl.textAlignment = .right
        pctLbl.setContentHuggingPriority(.required, for: .horizontal)
        pctLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [nameLbl, pctLbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 6),
            row.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -8),
            row.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -6),
        ])
        ctrl.addAction(UIAction { _ in onTap() }, for: .touchUpInside)
        return ctrl
    }
}

// MARK: - 港股更多排行页（港股涨跌幅排名 / AH股 / 港股通，支持涨跌幅与最新价点击上下箭头实时排序）

final class MarketHKRankingViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let tabIndex: Int
    private var sortByPrice = false
    private var isAscending: Bool
    private var items: [MarketQuote] = []

    private let pctHeader = SectorSortHeaderControl(title: "涨跌幅")
    private let priceHeader = SectorSortHeaderControl(title: "最新价")
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshCtrl = WaterDropRefreshControl()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)

    init(tabIndex: Int) {
        self.tabIndex = tabIndex
        isAscending = (tabIndex == 1)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        switch tabIndex {
        case 2: title = "AH股"
        case 3: title = "港股通"
        default: title = "港股涨跌幅排名"
        }
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)
        setupUI()
        loadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        let headerBar = UIView()
        headerBar.backgroundColor = .clear
        headerBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerBar)

        let nameLbl = UILabel()
        nameLbl.text = "名称"
        nameLbl.font = .systemFont(ofSize: 12)
        nameLbl.textColor = .tertiaryLabel
        nameLbl.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(nameLbl)

        pctHeader.translatesAutoresizingMaskIntoConstraints = false
        pctHeader.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if !self.sortByPrice {
                self.isAscending.toggle()
            } else {
                self.sortByPrice = false
                self.isAscending = false
            }
            self.updateSortVisual()
            self.loadData()
        }, for: .touchUpInside)
        headerBar.addSubview(pctHeader)

        priceHeader.translatesAutoresizingMaskIntoConstraints = false
        priceHeader.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.sortByPrice {
                self.isAscending.toggle()
            } else {
                self.sortByPrice = true
                self.isAscending = false
            }
            self.updateSortVisual()
            self.loadData()
        }, for: .touchUpInside)
        headerBar.addSubview(priceHeader)
        updateSortVisual()

        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 62
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.register(HKRankRowCell.self, forCellReuseIdentifier: HKRankRowCell.reuseID)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        refreshCtrl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        tableView.refreshControl = refreshCtrl
        view.addSubview(tableView)

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingIndicator)

        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            headerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 32),

            nameLbl.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 16),
            nameLbl.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            priceHeader.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -16),
            priceHeader.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            priceHeader.widthAnchor.constraint(equalToConstant: 82),
            priceHeader.heightAnchor.constraint(equalToConstant: 30),

            pctHeader.trailingAnchor.constraint(equalTo: priceHeader.leadingAnchor, constant: -12),
            pctHeader.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            pctHeader.widthAnchor.constraint(equalToConstant: 88),
            pctHeader.heightAnchor.constraint(equalToConstant: 30),

            tableView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            loadingIndicator.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
        ])
    }

    private func updateSortVisual() {
        if sortByPrice {
            pctHeader.sortState = .none
            priceHeader.sortState = isAscending ? .ascending : .descending
        } else {
            pctHeader.sortState = isAscending ? .ascending : .descending
            priceHeader.sortState = .none
        }
    }

    @objc private func handleRefresh() {
        loadData(isPull: true)
    }

    private func loadData(isPull: Bool = false) {
        if !isPull, items.isEmpty {
            loadingIndicator.startAnimating()
        }
        MarketService.shared.fetchLiveHKRankingList(
            tabIndex: tabIndex,
            sortByPrice: sortByPrice,
            ascending: isAscending,
            limit: 60
        ) { [weak self] list in
            guard let self else { return }
            self.loadingIndicator.stopAnimating()
            self.refreshCtrl.endRefreshing()
            self.items = list
            self.tableView.reloadData()
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: HKRankRowCell.reuseID, for: indexPath) as? HKRankRowCell else {
            return UITableViewCell()
        }
        cell.configure(quote: items[indexPath.row])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        navigationController?.pushViewController(MarketStockDetailViewController(quote: items[indexPath.row]), animated: true)
    }
}

private final class HKRankRowCell: UITableViewCell {
    static let reuseID = "HKRankRowCell"

    private let nameLbl = UILabel()
    private let badgeLbl = UILabel()
    private let codeLbl = UILabel()
    private let pctLbl = UILabel()
    private let priceLbl = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        nameLbl.font = .systemFont(ofSize: 15.5, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        badgeLbl.text = "HK"
        badgeLbl.font = .systemFont(ofSize: 9.5, weight: .semibold)
        badgeLbl.textColor = UIColor(red: 0.94, green: 0.49, blue: 0.14, alpha: 1)
        badgeLbl.backgroundColor = UIColor(red: 0.94, green: 0.49, blue: 0.14, alpha: 0.12)
        badgeLbl.layer.cornerRadius = 3
        badgeLbl.clipsToBounds = true
        badgeLbl.textAlignment = .center
        badgeLbl.translatesAutoresizingMaskIntoConstraints = false
        badgeLbl.widthAnchor.constraint(equalToConstant: 20).isActive = true
        badgeLbl.heightAnchor.constraint(equalToConstant: 14).isActive = true

        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let subRow = UIStackView(arrangedSubviews: [badgeLbl, codeLbl, UIView()])
        subRow.axis = .horizontal
        subRow.alignment = .center
        subRow.spacing = 4

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, subRow])
        leftStack.axis = .vertical
        leftStack.spacing = 4
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(leftStack)

        pctLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
        pctLbl.textAlignment = .right
        pctLbl.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(pctLbl)

        priceLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
        priceLbl.textAlignment = .right
        priceLbl.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(priceLbl)

        NSLayoutConstraint.activate([
            priceLbl.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            priceLbl.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            priceLbl.widthAnchor.constraint(equalToConstant: 82),

            pctLbl.trailingAnchor.constraint(equalTo: priceLbl.leadingAnchor, constant: -12),
            pctLbl.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            pctLbl.widthAnchor.constraint(equalToConstant: 88),

            leftStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: pctLbl.leadingAnchor, constant: -8),
            leftStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(quote: MarketQuote) {
        nameLbl.text = quote.name
        codeLbl.text = quote.code
        let col = MarketTheme.changeColor(for: quote.changePercent)
        pctLbl.text = MarketTheme.formatPercent(quote.changePercent)
        pctLbl.textColor = col
        priceLbl.text = String(format: "%.3f", quote.price)
        priceLbl.textColor = col
    }
}

// MARK: - 全部股票（顶部可横滑 5 板块 Tab + 左侧名称固定 + 右侧 10 列同步横滑 + 每列上下箭头实时排序）

final class MarketCNRankingViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate {
    private enum SortColumn: Int, CaseIterable {
        case changePercent = 0
        case price = 1
        case min5 = 2
        case turnoverRatio = 3
        case amount = 4
        case mainFlow = 5
        case marketCap = 6
        case peRatio = 7
        case day5 = 8
        case day20 = 9
        case day60 = 10
        case day120 = 11
        case day250 = 12
        case ytd = 13

        var title: String {
            switch self {
            case .changePercent: return "涨跌幅"
            case .price: return "最新价"
            case .min5: return "5分钟涨幅"
            case .turnoverRatio: return "换手率"
            case .amount: return "成交额"
            case .mainFlow: return "主力净流入"
            case .marketCap: return "市值"
            case .peRatio: return "市盈率"
            case .day5: return "5日涨幅"
            case .day20: return "20日涨幅"
            case .day60: return "60日涨幅"
            case .day120: return "120日涨幅"
            case .day250: return "250日涨幅"
            case .ytd: return "年初至今涨幅"
            }
        }

        var sinaSortField: String {
            switch self {
            case .changePercent: return "changepercent"
            case .price: return "trade"
            case .min5: return "min5"
            case .turnoverRatio: return "turnoverratio"
            case .amount: return "amount"
            case .mainFlow: return "mainflow"
            case .marketCap: return "mktcap"
            case .peRatio: return "per"
            case .day5: return "day5"
            case .day20: return "day20"
            case .day60: return "day60"
            case .day120: return "day120"
            case .day250: return "day250"
            case .ytd: return "ytd"
            }
        }

        var width: CGFloat {
            switch self {
            case .changePercent: return 86
            case .price: return 78
            case .min5: return 88
            case .turnoverRatio: return 80
            case .amount: return 88
            case .mainFlow: return 96
            case .marketCap: return 92
            case .peRatio: return 84
            case .day5: return 86
            case .day20: return 88
            case .day60: return 88
            case .day120: return 92
            case .day250: return 92
            case .ytd: return 104
            }
        }
    }

    private let leftColumnWidth: CGFloat = 124
    private var selectedBoard: MarketCNBoardFilter
    private var sortColumn: SortColumn
    private var isAscending: Bool
    private var items: [MarketCNRankItem] = []
    private var sharedOffsetX: CGFloat = 0
    private var isSyncingScroll = false

    private let tabsScrollView = UIScrollView()
    private var boardButtons: [UIButton] = []
    private let headerRightScroll = UIScrollView()
    private var sortHeaderViews: [SectorSortHeaderControl] = []
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshCtrl = WaterDropRefreshControl()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)

    init(tabIndex: Int, mainBoardOnly: Bool) {
        selectedBoard = mainBoardOnly ? .mainBoard : .all
        switch tabIndex {
        case 1: sortColumn = .changePercent; isAscending = true
        case 2: sortColumn = .amount; isAscending = false
        case 3: sortColumn = .min5; isAscending = false
        case 4: sortColumn = .turnoverRatio; isAscending = false
        default: sortColumn = .changePercent; isAscending = false
        }
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "全部股票"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)
        setupUI()
        loadData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        // 1. 顶部可左右滑动的 5 个板块胶囊 Tab（全部 / 沪深主板 / 创业板 / 科创板 / 北交所）
        tabsScrollView.showsHorizontalScrollIndicator = false
        tabsScrollView.alwaysBounceHorizontal = true
        tabsScrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabsScrollView)

        let pillsStack = UIStackView()
        pillsStack.axis = .horizontal
        pillsStack.spacing = 10
        pillsStack.alignment = .center
        pillsStack.translatesAutoresizingMaskIntoConstraints = false
        tabsScrollView.addSubview(pillsStack)

        for board in MarketCNBoardFilter.allCases {
            let btn = UIButton(type: .system)
            btn.setTitle(board.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            btn.layer.cornerRadius = 15
            btn.applyContentInsets(UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16))
            btn.addAction(UIAction { [weak self] _ in
                guard let self, self.selectedBoard != board else { return }
                self.selectedBoard = board
                self.updateBoardPillsVisual()
                self.loadData()
            }, for: .touchUpInside)
            boardButtons.append(btn)
            pillsStack.addArrangedSubview(btn)
        }
        updateBoardPillsVisual()

        // 2. 吸顶表头（左侧固定「名称」+ 右侧可左右滑动的排序列头）
        let headerBar = UIView()
        headerBar.backgroundColor = .clear
        headerBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerBar)

        let nameHeader = UILabel()
        nameHeader.text = "名称"
        nameHeader.font = .systemFont(ofSize: 12)
        nameHeader.textColor = .tertiaryLabel
        nameHeader.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(nameHeader)

        headerRightScroll.showsHorizontalScrollIndicator = false
        headerRightScroll.alwaysBounceHorizontal = true
        headerRightScroll.delegate = self
        headerRightScroll.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(headerRightScroll)

        let headerColsStack = UIStackView()
        headerColsStack.axis = .horizontal
        headerColsStack.alignment = .fill
        headerColsStack.spacing = 0
        headerColsStack.translatesAutoresizingMaskIntoConstraints = false
        headerRightScroll.addSubview(headerColsStack)

        for col in SortColumn.allCases {
            let ctrl = SectorSortHeaderControl(title: col.title)
            ctrl.translatesAutoresizingMaskIntoConstraints = false
            ctrl.widthAnchor.constraint(equalToConstant: col.width).isActive = true
            ctrl.addAction(UIAction { [weak self] _ in
                self?.handleTapSort(col)
            }, for: .touchUpInside)
            sortHeaderViews.append(ctrl)
            headerColsStack.addArrangedSubview(ctrl)
        }
        updateSortHeadersVisual()

        // 3. 列表主体
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 60
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.register(CNRankRowCell.self, forCellReuseIdentifier: CNRankRowCell.reuseID)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        refreshCtrl.addTarget(self, action: #selector(handleRefresh), for: .valueChanged)
        tableView.refreshControl = refreshCtrl
        view.addSubview(tableView)

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingIndicator)

        NSLayoutConstraint.activate([
            tabsScrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            tabsScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabsScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabsScrollView.heightAnchor.constraint(equalToConstant: 36),

            pillsStack.topAnchor.constraint(equalTo: tabsScrollView.contentLayoutGuide.topAnchor),
            pillsStack.leadingAnchor.constraint(equalTo: tabsScrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            pillsStack.trailingAnchor.constraint(equalTo: tabsScrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            pillsStack.bottomAnchor.constraint(equalTo: tabsScrollView.contentLayoutGuide.bottomAnchor),
            pillsStack.heightAnchor.constraint(equalTo: tabsScrollView.frameLayoutGuide.heightAnchor),

            headerBar.topAnchor.constraint(equalTo: tabsScrollView.bottomAnchor, constant: 8),
            headerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 34),

            nameHeader.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 16),
            nameHeader.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            nameHeader.widthAnchor.constraint(equalToConstant: leftColumnWidth - 16),

            headerRightScroll.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: leftColumnWidth),
            headerRightScroll.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            headerRightScroll.topAnchor.constraint(equalTo: headerBar.topAnchor),
            headerRightScroll.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),

            headerColsStack.topAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.topAnchor),
            headerColsStack.leadingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.leadingAnchor),
            headerColsStack.trailingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            headerColsStack.bottomAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.bottomAnchor),
            headerColsStack.heightAnchor.constraint(equalTo: headerRightScroll.frameLayoutGuide.heightAnchor),

            tableView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            loadingIndicator.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
        ])
    }

    private func updateBoardPillsVisual() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let activeBg: UIColor = isDark ? MarketTheme.primaryColor : .label
        let activeFg: UIColor = isDark ? .white : .systemBackground
        let inactiveBg: UIColor = isDark ? MarketTheme.softFill : UIColor(red: 0.96, green: 0.965, blue: 0.973, alpha: 1)
        for (i, b) in MarketCNBoardFilter.allCases.enumerated() {
            let on = b == selectedBoard
            let btn = boardButtons[i]
            btn.backgroundColor = on ? activeBg : inactiveBg
            btn.applyForegroundColor(on ? activeFg : .secondaryLabel)
        }
    }

    private func updateSortHeadersVisual() {
        for (i, col) in SortColumn.allCases.enumerated() {
            if col == sortColumn {
                sortHeaderViews[i].sortState = isAscending ? .ascending : .descending
            } else {
                sortHeaderViews[i].sortState = .none
            }
        }
    }

    private func handleTapSort(_ col: SortColumn) {
        if sortColumn == col {
            isAscending.toggle()
        } else {
            sortColumn = col
            isAscending = false
        }
        updateSortHeadersVisual()
        loadData()
    }

    @objc private func handleRefresh() {
        loadData(isPull: true)
    }

    private func loadData(isPull: Bool = false) {
        if !isPull {
            items = []
            tableView.reloadData()
            loadingIndicator.startAnimating()
        }
        let targetBoard = selectedBoard
        let targetField = sortColumn.sinaSortField
        let targetAsc = isAscending
        MarketService.shared.fetchLiveCNFullRanking(
            board: targetBoard,
            sortField: targetField,
            ascending: targetAsc,
            limit: 60
        ) { [weak self] list in
            guard let self, self.selectedBoard == targetBoard, self.sortColumn.sinaSortField == targetField, self.isAscending == targetAsc else { return }
            self.loadingIndicator.stopAnimating()
            self.refreshCtrl.endRefreshing()
            self.items = list
            self.tableView.reloadData()
        }
    }

    private func syncHorizontalOffset(_ x: CGFloat, excluding source: UIScrollView) {
        guard !isSyncingScroll else { return }
        isSyncingScroll = true
        sharedOffsetX = x
        if headerRightScroll !== source {
            headerRightScroll.contentOffset = CGPoint(x: x, y: 0)
        }
        for case let cell as CNRankRowCell in tableView.visibleCells {
            if cell.rightScroll !== source {
                cell.rightScroll.contentOffset = CGPoint(x: x, y: 0)
            }
        }
        isSyncingScroll = false
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView === headerRightScroll {
            syncHorizontalOffset(scrollView.contentOffset.x, excluding: scrollView)
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: CNRankRowCell.reuseID, for: indexPath) as? CNRankRowCell else {
            return UITableViewCell()
        }
        let item = items[indexPath.row]
        cell.configure(
            item: item,
            leftWidth: leftColumnWidth,
            columnWidths: SortColumn.allCases.map(\.width),
            offsetX: sharedOffsetX
        )
        cell.onHorizontalScroll = { [weak self] sv in
            self?.syncHorizontalOffset(sv.contentOffset.x, excluding: sv)
        }
        cell.onTapRow = { [weak self] in
            self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: item.quote), animated: true)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        navigationController?.pushViewController(MarketStockDetailViewController(quote: items[indexPath.row].quote), animated: true)
    }
}

private final class CNRankRowCell: UITableViewCell, UIScrollViewDelegate {
    static let reuseID = "CNRankRowCell"

    let rightScroll = UIScrollView()
    var onHorizontalScroll: ((UIScrollView) -> Void)?
    var onTapRow: (() -> Void)?

    private let leftContainer = UIView()
    private let nameLbl = UILabel()
    private let starBadge = UILabel()
    private let codeLbl = UILabel()
    private let rightColsStack = UIStackView()
    private var leftWidthConstraint: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        leftContainer.backgroundColor = .clear
        leftContainer.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(leftContainer)

        nameLbl.font = .systemFont(ofSize: 15, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        starBadge.text = "科"
        starBadge.font = .systemFont(ofSize: 9.5, weight: .semibold)
        starBadge.textColor = UIColor(red: 0.14, green: 0.46, blue: 0.94, alpha: 1)
        starBadge.backgroundColor = UIColor(red: 0.14, green: 0.46, blue: 0.94, alpha: 0.12)
        starBadge.layer.cornerRadius = 3
        starBadge.clipsToBounds = true
        starBadge.textAlignment = .center
        starBadge.translatesAutoresizingMaskIntoConstraints = false
        starBadge.widthAnchor.constraint(equalToConstant: 15).isActive = true
        starBadge.heightAnchor.constraint(equalToConstant: 14).isActive = true

        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let subRow = UIStackView(arrangedSubviews: [starBadge, codeLbl, UIView()])
        subRow.axis = .horizontal
        subRow.alignment = .center
        subRow.spacing = 4

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, subRow])
        leftStack.axis = .vertical
        leftStack.spacing = 3
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        leftContainer.addSubview(leftStack)

        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.alwaysBounceHorizontal = true
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rightScroll)

        let tapRight = UITapGestureRecognizer(target: self, action: #selector(handleTapRight))
        rightScroll.addGestureRecognizer(tapRight)

        rightColsStack.axis = .horizontal
        rightColsStack.alignment = .center
        rightColsStack.spacing = 0
        rightColsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightColsStack)

        let leftW = leftContainer.widthAnchor.constraint(equalToConstant: 124)
        leftWidthConstraint = leftW

        NSLayoutConstraint.activate([
            leftContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            leftContainer.topAnchor.constraint(equalTo: contentView.topAnchor),
            leftContainer.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            leftW,

            leftStack.leadingAnchor.constraint(equalTo: leftContainer.leadingAnchor, constant: 16),
            leftStack.trailingAnchor.constraint(equalTo: leftContainer.trailingAnchor, constant: -6),
            leftStack.centerYAnchor.constraint(equalTo: leftContainer.centerYAnchor),

            rightScroll.leadingAnchor.constraint(equalTo: leftContainer.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            rightScroll.topAnchor.constraint(equalTo: contentView.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            rightColsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightColsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor),
            rightColsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            rightColsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightColsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func handleTapRight() {
        onTapRow?()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        onHorizontalScroll?(scrollView)
    }

    func configure(item: MarketCNRankItem, leftWidth: CGFloat, columnWidths: [CGFloat], offsetX: CGFloat) {
        leftWidthConstraint?.constant = leftWidth
        let q = item.quote
        nameLbl.text = q.name
        starBadge.isHidden = !item.isStarBoard
        codeLbl.text = q.code

        rightColsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let chgCol: UIColor = abs(q.changePercent) < 0.0005 ? .secondaryLabel : MarketTheme.changeColor(for: q.changePercent)
        let amtText = item.amountYi >= 1.0 ? String(format: "%.2f亿", item.amountYi) : String(format: "%.2f万", item.amountYi * 10000.0)
        let mktText = item.marketCapYi >= 10000 ? String(format: "%.2f万亿", item.marketCapYi / 10000.0) : (item.marketCapYi > 0 ? String(format: "%.2f亿", item.marketCapYi) : "--")
        let peText = item.peRatio != 0 ? String(format: "%.2f", item.peRatio) : "--"

        let fmtPctColor: (Double?) -> (String, UIColor) = { v in
            guard let v else { return ("--", .secondaryLabel) }
            if abs(v) < 0.0005 {
                return ("0.00%", .secondaryLabel)
            }
            return (MarketTheme.formatPercent(v), MarketTheme.changeColor(for: v))
        }

        let mainFlowPair: (String, UIColor) = {
            guard let mfWan = item.mainNetFlowWan else { return ("--", .secondaryLabel) }
            let absWan = abs(mfWan)
            let sign = mfWan < 0 ? "-" : ""
            let txt = absWan >= 10000.0
                ? String(format: "%@%.2f亿", sign, absWan / 10000.0)
                : String(format: "%@%.2f万", sign, absWan)
            let col: UIColor = absWan < 0.01 ? .secondaryLabel : MarketTheme.changeColor(for: mfWan)
            return (txt, col)
        }()

        let cols: [(String, UIColor)] = [
            (abs(q.changePercent) < 0.0005 ? "0.00%" : MarketTheme.formatPercent(q.changePercent), chgCol),
            (String(format: "%.2f", q.price), chgCol),
            fmtPctColor(item.min5Pct),
            (String(format: "%.2f%%", item.turnoverRatio), .label),
            (amtText, .label),
            mainFlowPair,
            (mktText, .label),
            (peText, .label),
            fmtPctColor(item.day5Pct),
            fmtPctColor(item.day20Pct),
            fmtPctColor(item.day60Pct),
            fmtPctColor(item.day120Pct),
            fmtPctColor(item.day250Pct),
            fmtPctColor(item.ytdPct),
        ]

        for (idx, pair) in cols.enumerated() {
            let w = idx < columnWidths.count ? columnWidths[idx] : 84
            let lbl = UILabel()
            lbl.text = pair.0
            lbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .medium)
            lbl.textColor = pair.1
            lbl.textAlignment = .right
            lbl.adjustsFontSizeToFitWidth = true
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.widthAnchor.constraint(equalToConstant: w).isActive = true
            rightColsStack.addArrangedSubview(lbl)
        }

        rightScroll.contentOffset = CGPoint(x: offsetX, y: 0)
    }
}

// MARK: - 全部 ETF 排行页（可左右滑动分类 Tab + 相同指数过滤 + 左侧固定名称 + 右侧 10 列联动横滑与点击排序）

final class MarketETFRankingViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate {
    private struct SortColDef {
        let title: String
        let sortKey: String
        let width: CGFloat
    }

    private let columns: [SortColDef] = [
        SortColDef(title: "涨跌幅", sortKey: "changepercent", width: 84),
        SortColDef(title: "最新价", sortKey: "trade", width: 76),
        SortColDef(title: "5分钟涨幅", sortKey: "min5", width: 88),
        SortColDef(title: "溢价率", sortKey: "premium", width: 78),
        SortColDef(title: "成交额", sortKey: "amount", width: 86),
        SortColDef(title: "基金规模", sortKey: "scale", width: 88),
        SortColDef(title: "5日涨幅", sortKey: "day5", width: 84),
        SortColDef(title: "20日涨幅", sortKey: "day20", width: 86),
        SortColDef(title: "60日涨幅", sortKey: "day60", width: 86),
        SortColDef(title: "120日涨幅", sortKey: "day120", width: 90),
        SortColDef(title: "250日涨幅", sortKey: "day250", width: 90),
        SortColDef(title: "年初至今涨幅", sortKey: "ytd", width: 102),
    ]

    private var selectedCategory: MarketETFCategory = .all
    private var dedupIndex: Bool
    private var activeSortColIndex: Int
    private var sortAscending: Bool

    private var items: [MarketETFRankItem] = []
    private var syncedOffsetX: CGFloat = 0
    private var isSyncingScroll = false

    private let leftColumnWidth: CGFloat = 136
    private let tabScrollView = UIScrollView()
    private let tabStack = UIStackView()
    private var tabButtons: [UIButton] = []

    private let filterCircleView = UIView()
    private let filterCheckIcon = UIImageView()

    private let headerRightScroll = UIScrollView()
    private var sortControls: [SectorSortHeaderControl] = []
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshCtrl = WaterDropRefreshControl()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)
    private let emptyLabel = UILabel()

    init(initialTab: Int = 0, dedupIndex: Bool = false) {
        self.dedupIndex = dedupIndex
        switch initialTab {
        case 1:
            activeSortColIndex = 0
            sortAscending = true
        case 2:
            activeSortColIndex = 4
            sortAscending = false
        case 3:
            activeSortColIndex = 2
            sortAscending = false
        case 4:
            activeSortColIndex = 3
            sortAscending = false
        default:
            activeSortColIndex = 0
            sortAscending = false
        }
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "全部 ETF"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)
        setupUI()
        updateTabStyles()
        updateFilterCheckStyle()
        updateSortHeaders()
        fetchData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        // 1. 顶部可左右滑动分类 Tab（全部 / 沪深 / 跨境 / 债券 / 商品 / 货币）
        tabScrollView.showsHorizontalScrollIndicator = false
        tabScrollView.alwaysBounceHorizontal = true
        tabScrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabScrollView)

        tabStack.axis = .horizontal
        tabStack.spacing = 8
        tabStack.alignment = .center
        tabStack.translatesAutoresizingMaskIntoConstraints = false
        tabScrollView.addSubview(tabStack)

        for cat in MarketETFCategory.allCases {
            let btn = UIButton(type: .system)
            btn.setTitle(cat.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            btn.layer.cornerRadius = 15
            btn.applyContentInsets(UIEdgeInsets(top: 6, left: 15, bottom: 6, right: 15))
            btn.addAction(UIAction { [weak self] _ in
                guard let self, self.selectedCategory != cat else { return }
                self.selectedCategory = cat
                self.updateTabStyles()
                self.scrollSelectedTabVisible(animated: true)
                self.fetchData()
            }, for: .touchUpInside)
            tabButtons.append(btn)
            tabStack.addArrangedSubview(btn)
        }

        // 2. 相同指数过滤行（圆形勾选框 + 文字 + 小号 ⓘ 提示图标）
        let filterContainer = UIView()
        filterContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(filterContainer)

        let checkCtrl = UIControl()
        checkCtrl.translatesAutoresizingMaskIntoConstraints = false
        filterCircleView.layer.cornerRadius = 8
        filterCircleView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            filterCircleView.widthAnchor.constraint(equalToConstant: 16),
            filterCircleView.heightAnchor.constraint(equalToConstant: 16),
        ])

        filterCheckIcon.image = UIImage(
            systemName: "checkmark",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .bold)
        )
        filterCheckIcon.tintColor = .white
        filterCheckIcon.translatesAutoresizingMaskIntoConstraints = false
        filterCircleView.addSubview(filterCheckIcon)
        NSLayoutConstraint.activate([
            filterCheckIcon.centerXAnchor.constraint(equalTo: filterCircleView.centerXAnchor),
            filterCheckIcon.centerYAnchor.constraint(equalTo: filterCircleView.centerYAnchor),
        ])

        let checkLbl = UILabel()
        checkLbl.text = "相同指数过滤"
        checkLbl.font = .systemFont(ofSize: 13)
        checkLbl.textColor = .secondaryLabel

        let checkInner = UIStackView(arrangedSubviews: [filterCircleView, checkLbl])
        checkInner.axis = .horizontal
        checkInner.alignment = .center
        checkInner.spacing = 6
        checkInner.isUserInteractionEnabled = false
        checkInner.translatesAutoresizingMaskIntoConstraints = false
        checkCtrl.addSubview(checkInner)
        NSLayoutConstraint.activate([
            checkInner.topAnchor.constraint(equalTo: checkCtrl.topAnchor),
            checkInner.bottomAnchor.constraint(equalTo: checkCtrl.bottomAnchor),
            checkInner.leadingAnchor.constraint(equalTo: checkCtrl.leadingAnchor),
            checkInner.trailingAnchor.constraint(equalTo: checkCtrl.trailingAnchor),
        ])
        checkCtrl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.dedupIndex.toggle()
            self.updateFilterCheckStyle()
            self.fetchData()
        }, for: .touchUpInside)

        let infoBtn = UIButton(type: .system)
        infoBtn.setImage(
            UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .light)),
            for: .normal
        )
        infoBtn.tintColor = .tertiaryLabel
        infoBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            infoBtn.widthAnchor.constraint(equalToConstant: 20),
            infoBtn.heightAnchor.constraint(equalToConstant: 20),
        ])
        infoBtn.addAction(UIAction { [weak self, weak infoBtn] _ in
            guard let self, let anchor = infoBtn else { return }
            self.showDedupTooltip(from: anchor)
        }, for: .touchUpInside)

        let filterRow = UIStackView(arrangedSubviews: [checkCtrl, infoBtn, UIView()])
        filterRow.axis = .horizontal
        filterRow.alignment = .center
        filterRow.spacing = 2
        filterRow.translatesAutoresizingMaskIntoConstraints = false
        filterContainer.addSubview(filterRow)
        NSLayoutConstraint.activate([
            filterRow.leadingAnchor.constraint(equalTo: filterContainer.leadingAnchor, constant: 16),
            filterRow.trailingAnchor.constraint(equalTo: filterContainer.trailingAnchor, constant: -16),
            filterRow.centerYAnchor.constraint(equalTo: filterContainer.centerYAnchor),
        ])

        // 3. 表头栏（左侧固定「名称」+ 右侧可横滑多列排序控件）
        let headerBar = UIView()
        headerBar.backgroundColor = .clear
        headerBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerBar)

        let nameHeader = UILabel()
        nameHeader.text = "名称"
        nameHeader.font = .systemFont(ofSize: 12)
        nameHeader.textColor = .tertiaryLabel
        nameHeader.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(nameHeader)

        headerRightScroll.showsHorizontalScrollIndicator = false
        headerRightScroll.bounces = false
        headerRightScroll.delegate = self
        headerRightScroll.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(headerRightScroll)

        let headerColsStack = UIStackView()
        headerColsStack.axis = .horizontal
        headerColsStack.spacing = 8
        headerColsStack.alignment = .center
        headerColsStack.translatesAutoresizingMaskIntoConstraints = false
        headerRightScroll.addSubview(headerColsStack)

        for (idx, col) in columns.enumerated() {
            let ctrl = SectorSortHeaderControl(title: col.title)
            ctrl.translatesAutoresizingMaskIntoConstraints = false
            ctrl.widthAnchor.constraint(equalToConstant: col.width).isActive = true
            ctrl.heightAnchor.constraint(equalToConstant: 32).isActive = true
            ctrl.addAction(UIAction { [weak self] _ in
                self?.toggleSort(columnIndex: idx)
            }, for: .touchUpInside)
            sortControls.append(ctrl)
            headerColsStack.addArrangedSubview(ctrl)
        }

        // 4. 列表主体（名称栏下不画分隔线）
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.rowHeight = 66
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(ETFRankSyncCell.self, forCellReuseIdentifier: ETFRankSyncCell.reuseId)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        refreshCtrl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        tableView.refreshControl = refreshCtrl
        view.addSubview(tableView)

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingIndicator)

        emptyLabel.text = "正在加载实时 ETF 榜单…"
        emptyLabel.font = .systemFont(ofSize: 13.5)
        emptyLabel.textColor = .tertiaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.isHidden = true
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            tabScrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            tabScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabScrollView.heightAnchor.constraint(equalToConstant: 40),

            tabStack.topAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.topAnchor),
            tabStack.bottomAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.bottomAnchor),
            tabStack.leadingAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.leadingAnchor, constant: 16),
            tabStack.trailingAnchor.constraint(equalTo: tabScrollView.contentLayoutGuide.trailingAnchor, constant: -16),
            tabStack.heightAnchor.constraint(equalTo: tabScrollView.frameLayoutGuide.heightAnchor),

            filterContainer.topAnchor.constraint(equalTo: tabScrollView.bottomAnchor, constant: 4),
            filterContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            filterContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            filterContainer.heightAnchor.constraint(equalToConstant: 28),

            headerBar.topAnchor.constraint(equalTo: filterContainer.bottomAnchor, constant: 4),
            headerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 36),

            nameHeader.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 16),
            nameHeader.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            nameHeader.widthAnchor.constraint(equalToConstant: leftColumnWidth - 16),

            headerRightScroll.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: leftColumnWidth),
            headerRightScroll.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            headerRightScroll.topAnchor.constraint(equalTo: headerBar.topAnchor),
            headerRightScroll.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),

            headerColsStack.topAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.topAnchor),
            headerColsStack.bottomAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.bottomAnchor),
            headerColsStack.leadingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.leadingAnchor, constant: 6),
            headerColsStack.trailingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            headerColsStack.heightAnchor.constraint(equalTo: headerRightScroll.frameLayoutGuide.heightAnchor),

            tableView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            loadingIndicator.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: tableView.centerYAnchor, constant: -30),

            emptyLabel.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor, constant: -30),
        ])
    }

    private func updateTabStyles() {
        for (idx, btn) in tabButtons.enumerated() {
            let active = idx == selectedCategory.rawValue
            btn.backgroundColor = active ? UIColor.label : UIColor.systemGray6
            btn.setTitleColor(active ? UIColor.systemBackground : UIColor.secondaryLabel, for: .normal)
        }
    }

    private func updateFilterCheckStyle() {
        filterCircleView.layer.borderWidth = dedupIndex ? 0 : 1.2
        filterCircleView.layer.borderColor = UIColor.systemGray3.cgColor
        filterCircleView.backgroundColor = dedupIndex ? MarketTheme.primaryColor : .clear
        filterCheckIcon.isHidden = !dedupIndex
    }

    private func showDedupTooltip(from anchor: UIView) {
        view.viewWithTag(99211)?.removeFromSuperview()

        let overlay = UIControl(frame: view.bounds)
        overlay.tag = 99211
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        overlay.addAction(UIAction { [weak overlay] _ in
            UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }, for: .touchUpInside)
        view.addSubview(overlay)

        let anchorRect = anchor.convert(anchor.bounds, to: view)
        let bubbleW: CGFloat = min(264, view.bounds.width - 32)
        let bubbleX = max(16, min(view.bounds.width - bubbleW - 16, anchorRect.midX - bubbleW * 0.45))
        let bubbleTop = anchorRect.maxY + 4

        let bubble = MainBoardTooltipBubbleView(
            text: "勾选后跟踪同一指数的 ETF 仅展示规模最大的一只",
            arrowCenterX: max(22, min(bubbleW - 22, anchorRect.midX - bubbleX))
        )
        bubble.onClose = { [weak overlay] in
            UIView.animate(withDuration: 0.16, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }
        bubble.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(bubble)
        NSLayoutConstraint.activate([
            bubble.topAnchor.constraint(equalTo: overlay.topAnchor, constant: bubbleTop),
            bubble.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: bubbleX),
            bubble.widthAnchor.constraint(equalToConstant: bubbleW),
        ])

        overlay.alpha = 0
        UIView.animate(withDuration: 0.18) { overlay.alpha = 1 }
    }

    private func scrollSelectedTabVisible(animated: Bool) {
        guard selectedCategory.rawValue < tabButtons.count else { return }
        let btn = tabButtons[selectedCategory.rawValue]
        let frameInScroll = btn.convert(btn.bounds, to: tabScrollView)
        let targetX = max(0, min(
            tabScrollView.contentSize.width - tabScrollView.bounds.width,
            frameInScroll.midX - tabScrollView.bounds.width * 0.5
        ))
        if tabScrollView.contentSize.width > tabScrollView.bounds.width {
            tabScrollView.setContentOffset(CGPoint(x: targetX, y: 0), animated: animated)
        }
    }

    private func updateSortHeaders() {
        for (idx, ctrl) in sortControls.enumerated() {
            if idx == activeSortColIndex {
                ctrl.sortState = sortAscending ? .ascending : .descending
            } else {
                ctrl.sortState = .none
            }
        }
    }

    private func toggleSort(columnIndex: Int) {
        if activeSortColIndex == columnIndex {
            sortAscending.toggle()
        } else {
            activeSortColIndex = columnIndex
            sortAscending = false
        }
        updateSortHeaders()
        fetchData()
    }

    @objc private func handlePullRefresh() {
        fetchData(isPull: true)
    }

    private func fetchData(isPull: Bool = false) {
        let cat = selectedCategory
        let dedup = dedupIndex
        let col = columns[activeSortColIndex]
        let asc = sortAscending
        if !isPull {
            items = []
            tableView.reloadData()
            emptyLabel.isHidden = true
            loadingIndicator.startAnimating()
        }
        MarketService.shared.fetchLiveCNETFFullRanking(
            category: cat,
            dedupIndex: dedup,
            sortKey: col.sortKey,
            ascending: asc,
            limit: 60
        ) { [weak self] list in
            guard let self,
                  self.selectedCategory == cat,
                  self.dedupIndex == dedup,
                  self.columns[self.activeSortColIndex].sortKey == col.sortKey,
                  self.sortAscending == asc
            else { return }
            self.refreshCtrl.endRefreshing()
            self.loadingIndicator.stopAnimating()
            self.items = list
            self.emptyLabel.isHidden = !list.isEmpty
            if list.isEmpty {
                self.emptyLabel.text = "暂无该分类 ETF 数据，下拉重试"
            }
            self.tableView.reloadData()
        }
    }

    private func syncHorizontalScroll(from source: UIScrollView) {
        guard !isSyncingScroll else { return }
        isSyncingScroll = true
        syncedOffsetX = source.contentOffset.x
        if source !== headerRightScroll {
            headerRightScroll.contentOffset = CGPoint(x: syncedOffsetX, y: 0)
        }
        for cell in tableView.visibleCells {
            if let etfCell = cell as? ETFRankSyncCell, etfCell.rightScroll !== source {
                etfCell.rightScroll.contentOffset = CGPoint(x: syncedOffsetX, y: 0)
            }
        }
        isSyncingScroll = false
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView === headerRightScroll {
            syncHorizontalScroll(from: scrollView)
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: ETFRankSyncCell.reuseId, for: indexPath) as? ETFRankSyncCell else {
            return UITableViewCell()
        }
        let item = items[indexPath.row]
        cell.configure(
            item: item,
            leftWidth: leftColumnWidth,
            columnWidths: columns.map(\.width),
            offsetX: syncedOffsetX
        )
        cell.onHorizontalScroll = { [weak self] sv in
            self?.syncHorizontalScroll(from: sv)
        }
        cell.onTapRow = { [weak self] in
            let vc = MarketStockDetailViewController(quote: item.quote)
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = items[indexPath.row]
        let vc = MarketStockDetailViewController(quote: item.quote)
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }
}

private final class ETFRankSyncCell: UITableViewCell, UIScrollViewDelegate {
    static let reuseId = "ETFRankSyncCell"

    let rightScroll = UIScrollView()
    var onHorizontalScroll: ((UIScrollView) -> Void)?
    var onTapRow: (() -> Void)?

    private let leftBox = UIView()
    private let nameLbl = UILabel()
    private let codeLbl = UILabel()
    private let rightColsStack = UIStackView()
    private var leftWidthConstraint: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        leftBox.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(leftBox)

        nameLbl.font = .systemFont(ofSize: 14, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 0
        nameLbl.lineBreakMode = .byWordWrapping

        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, codeLbl])
        leftStack.axis = .vertical
        leftStack.spacing = 2
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        leftBox.addSubview(leftStack)

        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.bounces = false
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rightScroll)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTapRight))
        rightScroll.addGestureRecognizer(tap)

        rightColsStack.axis = .horizontal
        rightColsStack.spacing = 8
        rightColsStack.alignment = .center
        rightColsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightColsStack)

        let lw = leftBox.widthAnchor.constraint(equalToConstant: 136)
        leftWidthConstraint = lw

        NSLayoutConstraint.activate([
            leftBox.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            leftBox.topAnchor.constraint(equalTo: contentView.topAnchor),
            leftBox.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            lw,

            leftStack.leadingAnchor.constraint(equalTo: leftBox.leadingAnchor, constant: 16),
            leftStack.trailingAnchor.constraint(equalTo: leftBox.trailingAnchor, constant: -4),
            leftStack.centerYAnchor.constraint(equalTo: leftBox.centerYAnchor),

            rightScroll.leadingAnchor.constraint(equalTo: leftBox.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            rightScroll.topAnchor.constraint(equalTo: contentView.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            rightColsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightColsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightColsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor, constant: 6),
            rightColsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            rightColsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func handleTapRight() {
        onTapRow?()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        onHorizontalScroll?(scrollView)
    }

    func configure(item: MarketETFRankItem, leftWidth: CGFloat, columnWidths: [CGFloat], offsetX: CGFloat) {
        leftWidthConstraint?.constant = leftWidth
        let q = item.quote
        nameLbl.text = q.name
        codeLbl.text = q.code

        rightColsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let chgCol = MarketTheme.changeColor(for: q.changePercent)
        let amtText = item.amountYi >= 1.0
            ? String(format: "%.2f亿", item.amountYi)
            : (item.amountYi > 0 ? String(format: "%.2f万", item.amountYi * 10000.0) : "--")
        let scaleText = item.fundScaleYi > 0 ? String(format: "%.2f亿", item.fundScaleYi) : "--"

        let fmtPctColor: (Double?) -> (String, UIColor) = { v in
            guard let v else { return ("--", .secondaryLabel) }
            if abs(v) < 0.0005 {
                return ("0.00%", .secondaryLabel)
            }
            return (MarketTheme.formatPercent(v), MarketTheme.changeColor(for: v))
        }

        let min5 = fmtPctColor(item.min5Pct)
        let prem = fmtPctColor(item.premiumRate)
        let d5 = fmtPctColor(item.day5Pct)
        let d20 = fmtPctColor(item.day20Pct)
        let d60 = fmtPctColor(item.day60Pct)
        let d120 = fmtPctColor(item.day120Pct)
        let d250 = fmtPctColor(item.day250Pct)
        let ytd = fmtPctColor(item.ytdPct)

        let cols: [(String, UIColor)] = [
            (abs(q.changePercent) < 0.0005 ? "0.00%" : MarketTheme.formatPercent(q.changePercent), chgCol),
            (String(format: "%.3f", q.price), chgCol),
            min5,
            prem,
            (amtText, .label),
            (scaleText, .label),
            d5,
            d20,
            d60,
            d120,
            d250,
            ytd,
        ]

        for (idx, pair) in cols.enumerated() {
            let w = idx < columnWidths.count ? columnWidths[idx] : 84
            let lbl = UILabel()
            lbl.text = pair.0
            lbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .medium)
            lbl.textColor = pair.1
            lbl.textAlignment = .right
            lbl.adjustsFontSizeToFitWidth = true
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.widthAnchor.constraint(equalToConstant: w).isActive = true
            rightColsStack.addArrangedSubview(lbl)
        }

        rightScroll.contentOffset = CGPoint(x: offsetX, y: 0)
    }
}

// MARK: - 美股更多排行页（成交额前 50 / 市值前 50 / 中概股排行：左侧固定名称 + 右侧 5 列联动横滑与点击排序）

final class MarketUSRankingViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIScrollViewDelegate {
    private struct SortColDef {
        let title: String
        let sortKey: String
        let width: CGFloat
    }

    private let columns: [SortColDef] = [
        SortColDef(title: "成交额", sortKey: "amount", width: 92),
        SortColDef(title: "最新价", sortKey: "price", width: 80),
        SortColDef(title: "涨跌幅", sortKey: "changepercent", width: 84),
        SortColDef(title: "市值", sortKey: "mktcap", width: 94),
        SortColDef(title: "相关ETF", sortKey: "etf", width: 118),
    ]

    private let tabIndex: Int
    private var activeSortColIndex: Int
    private var sortAscending = false
    private var items: [MarketUSRankItem] = []
    private var syncedOffsetX: CGFloat = 0
    private var isSyncingScroll = false

    private let leftColumnWidth: CGFloat = 136
    private let headerRightScroll = UIScrollView()
    private var sortControls: [SectorSortHeaderControl] = []
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let refreshCtrl = WaterDropRefreshControl()
    private let loadingIndicator = UIActivityIndicatorView(style: .medium)

    init(tabIndex: Int = 0) {
        self.tabIndex = tabIndex
        activeSortColIndex = (tabIndex == 1) ? 3 : 0
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        switch tabIndex {
        case 1: title = "市值前 50"
        case 2: title = "中概股排行"
        default: title = "成交额前 50"
        }
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)
        setupUI()
        updateSortHeaders()
        fetchData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        // 表头（左侧固定「名称」+ 右侧 5 列排序控件，名称下方不画线）
        let headerBar = UIView()
        headerBar.backgroundColor = .clear
        headerBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerBar)

        let nameHeader = UILabel()
        nameHeader.text = "名称"
        nameHeader.font = .systemFont(ofSize: 12)
        nameHeader.textColor = .tertiaryLabel
        nameHeader.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(nameHeader)

        headerRightScroll.showsHorizontalScrollIndicator = false
        headerRightScroll.bounces = false
        headerRightScroll.delegate = self
        headerRightScroll.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(headerRightScroll)

        let headerColsStack = UIStackView()
        headerColsStack.axis = .horizontal
        headerColsStack.spacing = 8
        headerColsStack.alignment = .center
        headerColsStack.translatesAutoresizingMaskIntoConstraints = false
        headerRightScroll.addSubview(headerColsStack)

        for (idx, col) in columns.enumerated() {
            let ctrl = SectorSortHeaderControl(title: col.title)
            ctrl.translatesAutoresizingMaskIntoConstraints = false
            ctrl.widthAnchor.constraint(equalToConstant: col.width).isActive = true
            ctrl.heightAnchor.constraint(equalToConstant: 32).isActive = true
            ctrl.addAction(UIAction { [weak self] _ in
                self?.toggleSort(columnIndex: idx)
            }, for: .touchUpInside)
            sortControls.append(ctrl)
            headerColsStack.addArrangedSubview(ctrl)
        }

        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.rowHeight = 62
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(USRankSyncCell.self, forCellReuseIdentifier: USRankSyncCell.reuseId)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        refreshCtrl.addTarget(self, action: #selector(handlePullRefresh), for: .valueChanged)
        tableView.refreshControl = refreshCtrl
        view.addSubview(tableView)

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loadingIndicator)

        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            headerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 34),

            nameHeader.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 16),
            nameHeader.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            nameHeader.widthAnchor.constraint(equalToConstant: leftColumnWidth - 16),

            headerRightScroll.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: leftColumnWidth),
            headerRightScroll.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            headerRightScroll.topAnchor.constraint(equalTo: headerBar.topAnchor),
            headerRightScroll.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),

            headerColsStack.topAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.topAnchor),
            headerColsStack.bottomAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.bottomAnchor),
            headerColsStack.leadingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.leadingAnchor, constant: 4),
            headerColsStack.trailingAnchor.constraint(equalTo: headerRightScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            headerColsStack.heightAnchor.constraint(equalTo: headerRightScroll.frameLayoutGuide.heightAnchor),

            tableView.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            loadingIndicator.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: tableView.centerYAnchor, constant: -30),
        ])
    }

    private func updateSortHeaders() {
        for (idx, ctrl) in sortControls.enumerated() {
            if idx == activeSortColIndex {
                ctrl.sortState = sortAscending ? .ascending : .descending
            } else {
                ctrl.sortState = .none
            }
        }
    }

    private func toggleSort(columnIndex: Int) {
        if activeSortColIndex == columnIndex {
            sortAscending.toggle()
        } else {
            activeSortColIndex = columnIndex
            sortAscending = false
        }
        updateSortHeaders()
        fetchData()
    }

    @objc private func handlePullRefresh() {
        fetchData(isPull: true)
    }

    private func fetchData(isPull: Bool = false) {
        let col = columns[activeSortColIndex]
        let asc = sortAscending
        if !isPull {
            items = []
            tableView.reloadData()
            loadingIndicator.startAnimating()
        }
        MarketService.shared.fetchLiveUSFullRanking(
            tabIndex: tabIndex,
            sortKey: col.sortKey,
            ascending: asc,
            limit: 50
        ) { [weak self] list in
            guard let self,
                  self.columns[self.activeSortColIndex].sortKey == col.sortKey,
                  self.sortAscending == asc
            else { return }
            self.refreshCtrl.endRefreshing()
            self.loadingIndicator.stopAnimating()
            self.items = list
            self.tableView.reloadData()
        }
    }

    private func syncHorizontalScroll(from source: UIScrollView) {
        guard !isSyncingScroll else { return }
        isSyncingScroll = true
        syncedOffsetX = source.contentOffset.x
        if source !== headerRightScroll {
            headerRightScroll.contentOffset = CGPoint(x: syncedOffsetX, y: 0)
        }
        for cell in tableView.visibleCells {
            if let usCell = cell as? USRankSyncCell, usCell.rightScroll !== source {
                usCell.rightScroll.contentOffset = CGPoint(x: syncedOffsetX, y: 0)
            }
        }
        isSyncingScroll = false
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView === headerRightScroll {
            syncHorizontalScroll(from: scrollView)
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: USRankSyncCell.reuseId, for: indexPath) as? USRankSyncCell else {
            return UITableViewCell()
        }
        let item = items[indexPath.row]
        cell.configure(
            item: item,
            leftWidth: leftColumnWidth,
            columnWidths: columns.map(\.width),
            offsetX: syncedOffsetX
        )
        cell.onHorizontalScroll = { [weak self] sv in
            self?.syncHorizontalScroll(from: sv)
        }
        cell.onTapRow = { [weak self] in
            let vc = MarketStockDetailViewController(quote: item.quote)
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = items[indexPath.row]
        let vc = MarketStockDetailViewController(quote: item.quote)
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }
}

private final class USRankSyncCell: UITableViewCell, UIScrollViewDelegate {
    static let reuseId = "USRankSyncCell"

    let rightScroll = UIScrollView()
    var onHorizontalScroll: ((UIScrollView) -> Void)?
    var onTapRow: (() -> Void)?

    private let leftBox = UIView()
    private let nameLbl = UILabel()
    private let badgeLbl = UILabel()
    private let codeLbl = UILabel()
    private let rightColsStack = UIStackView()
    private var leftWidthConstraint: NSLayoutConstraint?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear

        leftBox.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(leftBox)

        nameLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 2
        nameLbl.lineBreakMode = .byTruncatingTail

        badgeLbl.text = "US"
        badgeLbl.font = .systemFont(ofSize: 9.5, weight: .semibold)
        badgeLbl.textColor = .systemRed
        badgeLbl.backgroundColor = UIColor.systemRed.withAlphaComponent(0.12)
        badgeLbl.layer.cornerRadius = 3
        badgeLbl.clipsToBounds = true
        badgeLbl.textAlignment = .center
        badgeLbl.translatesAutoresizingMaskIntoConstraints = false
        badgeLbl.widthAnchor.constraint(equalToConstant: 20).isActive = true
        badgeLbl.heightAnchor.constraint(equalToConstant: 14).isActive = true

        codeLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        codeLbl.textColor = .tertiaryLabel

        let subRow = UIStackView(arrangedSubviews: [badgeLbl, codeLbl, UIView()])
        subRow.axis = .horizontal
        subRow.alignment = .center
        subRow.spacing = 4

        let leftStack = UIStackView(arrangedSubviews: [nameLbl, subRow])
        leftStack.axis = .vertical
        leftStack.spacing = 3
        leftStack.translatesAutoresizingMaskIntoConstraints = false
        leftBox.addSubview(leftStack)

        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.bounces = false
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rightScroll)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTapRight))
        rightScroll.addGestureRecognizer(tap)

        rightColsStack.axis = .horizontal
        rightColsStack.spacing = 8
        rightColsStack.alignment = .center
        rightColsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightColsStack)

        let lw = leftBox.widthAnchor.constraint(equalToConstant: 136)
        leftWidthConstraint = lw

        NSLayoutConstraint.activate([
            leftBox.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            leftBox.topAnchor.constraint(equalTo: contentView.topAnchor),
            leftBox.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            lw,

            leftStack.leadingAnchor.constraint(equalTo: leftBox.leadingAnchor, constant: 16),
            leftStack.trailingAnchor.constraint(equalTo: leftBox.trailingAnchor, constant: -4),
            leftStack.centerYAnchor.constraint(equalTo: leftBox.centerYAnchor),

            rightScroll.leadingAnchor.constraint(equalTo: leftBox.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            rightScroll.topAnchor.constraint(equalTo: contentView.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            rightColsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightColsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightColsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor, constant: 4),
            rightColsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor, constant: -16),
            rightColsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func handleTapRight() {
        onTapRow?()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        onHorizontalScroll?(scrollView)
    }

    func configure(item: MarketUSRankItem, leftWidth: CGFloat, columnWidths: [CGFloat], offsetX: CGFloat) {
        leftWidthConstraint?.constant = leftWidth
        let q = item.quote
        nameLbl.text = q.name
        codeLbl.text = q.code

        rightColsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let chgCol: UIColor = abs(q.changePercent) < 0.0005 ? .secondaryLabel : MarketTheme.changeColor(for: q.changePercent)
        let capText: String = {
            guard let capYi = item.marketCapYi else { return "--" }
            return capYi >= 10000 ? String(format: "%.2f万亿", capYi / 10000.0) : String(format: "%.2f亿", capYi)
        }()

        let cols: [(String, UIColor, UIFont, Int)] = [
            (q.volumeText, MarketTheme.upColor, .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold), 1),
            (String(format: "%.2f", q.price), chgCol, .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold), 1),
            (abs(q.changePercent) < 0.0005 ? "0.00%" : MarketTheme.formatPercent(q.changePercent), chgCol, .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold), 1),
            (capText, MarketTheme.upColor, .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold), 1),
            (item.relatedETF, .secondaryLabel, .systemFont(ofSize: 13, weight: .regular), 2),
        ]

        for (idx, col) in cols.enumerated() {
            let w = idx < columnWidths.count ? columnWidths[idx] : 84
            let lbl = UILabel()
            lbl.text = col.0
            lbl.textColor = col.1
            lbl.font = col.2
            lbl.numberOfLines = col.3
            lbl.textAlignment = .right
            lbl.adjustsFontSizeToFitWidth = (col.3 == 1)
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.widthAnchor.constraint(equalToConstant: w).isActive = true
            rightColsStack.addArrangedSubview(lbl)
        }

        rightScroll.contentOffset = CGPoint(x: offsetX, y: 0)
    }
}

// MARK: - 美股自定义管理页（所有指数与自定义标的均可自由排序，仅自定义项支持删除）

final class MarketUSCustomManageViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate {
    private let fixedIDs: Set<String> = ["usDJI", "usIXIC", "usINX", "usNDX"]

    private let recommendedUSStocks: [MarketQuote] = [
        MarketQuote(id: "usNVDA", code: "NVDA.O", name: "英伟达", shortName: "英伟达", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usAAPL", code: "AAPL.O", name: "苹果", shortName: "苹果", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usTSLA", code: "TSLA.O", name: "特斯拉", shortName: "特斯拉", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usMSFT", code: "MSFT.O", name: "微软", shortName: "微软", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usMU", code: "MU.O", name: "美光科技", shortName: "美光科技", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usMETA", code: "META.O", name: "Meta", shortName: "Meta", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usAMZN", code: "AMZN.O", name: "亚马逊", shortName: "亚马逊", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usGOOGL", code: "GOOGL.O", name: "谷歌", shortName: "谷歌", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usAVGO", code: "AVGO.O", name: "博通", shortName: "博通", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usAMD", code: "AMD.O", name: "超威半导体", shortName: "AMD", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usSPY", code: "SPY.A", name: "SPY", shortName: "SPY", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usQQQ", code: "QQQ.O", name: "QQQ", shortName: "QQQ", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usBABA", code: "BABA.N", name: "阿里巴巴", shortName: "阿里", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usPDD", code: "PDD.O", name: "拼多多", shortName: "拼多多", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usTSM", code: "TSM.N", name: "台积电", shortName: "台积电", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "usNFLX", code: "NFLX.O", name: "奈飞", shortName: "奈飞", kind: .stock, region: .us, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
    ]

    private var orderedItems: [MarketQuote] = MarketService.shared.regionIndices(for: "us")
    private var searchResults: [MarketQuote] = []
    private var isSearching = false

    private let searchBar = UISearchBar()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "美股自定义管理"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)

        MarketTheme.styleStockSearchBar(searchBar, placeholder: "搜索美股代码或名称（如 NVDA / 特斯拉）")
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.keyboardDismissMode = .onDrag
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            isSearching = false
            searchResults = []
            tableView.reloadData()
            return
        }
        isSearching = true
        MarketService.shared.search(keyword: q) { [weak self] results in
            guard let self else { return }
            let usOnly = results.filter { $0.region == .us && !self.fixedIDs.contains($0.id) }
            if usOnly.isEmpty {
                self.searchResults = self.recommendedUSStocks.filter {
                    $0.name.localizedCaseInsensitiveContains(q) || $0.code.localizedCaseInsensitiveContains(q)
                }
            } else {
                self.searchResults = usOnly
            }
            self.tableView.reloadData()
        }
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    private func persistOrderedItems() {
        let customs = orderedItems.filter { !fixedIDs.contains($0.id) }
        MarketUSCustomStore.shared.saveCustomQuotes(customs, orderIDs: orderedItems.map(\.id))
    }

    private func toggleCustomStock(_ quote: MarketQuote) {
        guard !fixedIDs.contains(quote.id) else { return }
        if orderedItems.contains(where: { $0.id == quote.id }) {
            orderedItems.removeAll { $0.id == quote.id }
        } else {
            orderedItems.append(quote)
        }
        persistOrderedItems()
        tableView.reloadData()
    }

    // MARK: - UITableViewDataSource & Delegate

    func numberOfSections(in _: UITableView) -> Int {
        isSearching ? 1 : 2
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        if isSearching {
            return searchResults.isEmpty ? "未找到匹配的美股" : "搜索结果（点击添加/移除）"
        }
        return section == 0
            ? "已展示指数与自选（拖动右侧图标排序，仅自定义可删除）"
            : "热门美股快捷添加"
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        if isSearching { return searchResults.count }
        return section == 0 ? orderedItems.count : recommendedUSStocks.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.selectionStyle = .none

        if isSearching {
            configureAddableCell(cell, quote: searchResults[indexPath.row])
            return cell
        }

        if indexPath.section == 0 {
            let q = orderedItems[indexPath.row]
            cell.textLabel?.text = q.name
            cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            cell.detailTextLabel?.text = fixedIDs.contains(q.id) ? "\(q.code) · 核心指数" : q.code
            cell.detailTextLabel?.textColor = .tertiaryLabel
        } else {
            configureAddableCell(cell, quote: recommendedUSStocks[indexPath.row])
        }
        return cell
    }

    private func configureAddableCell(_ cell: UITableViewCell, quote: MarketQuote) {
        let added = orderedItems.contains(where: { $0.id == quote.id })
        cell.textLabel?.text = quote.name
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.detailTextLabel?.text = quote.code
        cell.detailTextLabel?.textColor = .tertiaryLabel

        let btn = UIButton(type: .system)
        btn.setTitle(added ? "已添加" : "+ 添加", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        btn.setTitleColor(added ? .secondaryLabel : .white, for: .normal)
        btn.backgroundColor = added ? .systemGray5 : MarketTheme.primaryColor
        btn.layer.cornerRadius = 13
        btn.frame = CGRect(x: 0, y: 0, width: 64, height: 26)
        btn.addAction(UIAction { [weak self] _ in
            self?.toggleCustomStock(quote)
        }, for: .touchUpInside)
        cell.accessoryView = btn
    }

    func tableView(_: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        !isSearching && indexPath.section == 0
    }

    func tableView(_: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        guard !isSearching, indexPath.section == 0 else { return .none }
        let q = orderedItems[indexPath.row]
        return fixedIDs.contains(q.id) ? .none : .delete
    }

    func tableView(_: UITableView, shouldIndentWhileEditingRowAt indexPath: IndexPath) -> Bool {
        guard !isSearching, indexPath.section == 0 else { return false }
        return !fixedIDs.contains(orderedItems[indexPath.row].id)
    }

    func tableView(_: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        !isSearching && indexPath.section == 0
    }

    func tableView(_: UITableView, targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath, toProposedIndexPath proposedDestinationIndexPath: IndexPath) -> IndexPath {
        proposedDestinationIndexPath.section == 0 ? proposedDestinationIndexPath : sourceIndexPath
    }

    func tableView(_: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard !isSearching, indexPath.section == 0, editingStyle == .delete else { return }
        let q = orderedItems[indexPath.row]
        guard !fixedIDs.contains(q.id) else { return }
        orderedItems.remove(at: indexPath.row)
        persistOrderedItems()
        tableView.reloadData()
    }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard !isSearching, sourceIndexPath.section == 0, destinationIndexPath.section == 0 else { return }
        let moved = orderedItems.remove(at: sourceIndexPath.row)
        orderedItems.insert(moved, at: destinationIndexPath.row)
        persistOrderedItems()
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        if isSearching {
            toggleCustomStock(searchResults[indexPath.row])
        } else if indexPath.section == 1 {
            toggleCustomStock(recommendedUSStocks[indexPath.row])
        }
    }
}

// MARK: - 全球市场自定义管理页（所有指数与自定义标的均可自由排序，仅自定义项支持删除）

final class MarketGlobalCustomManageViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UISearchBarDelegate {
    private let fixedIDs: Set<String> = ["em_100_FTSE", "em_100_GDAXI", "em_100_FCHI", "jpN225", "krKS11", "em_100_TPX"]

    private let recommendedGlobalIndices: [MarketQuote] = [
        MarketQuote(id: "em_100_KOSDAQ", code: "KOSDAQ", name: "韩国科斯达克", shortName: "科斯达克", kind: .index, region: .kr, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_TWII", code: "TWII", name: "台湾加权指数", shortName: "台湾加权", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_SENSEX", code: "SENSEX", name: "印度孟买SENSEX", shortName: "印度SENSEX", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_VNINDEX", code: "VNINDEX", name: "越南胡志明指数", shortName: "越南胡志明", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_STI", code: "STI", name: "新加坡海峡时报", shortName: "新加坡海峡", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_AS51", code: "AS51", name: "澳大利亚标普200", shortName: "澳洲标普200", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_SX5E", code: "SX5E", name: "欧洲斯托克50", shortName: "斯托克50", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_SSMI", code: "SSMI", name: "瑞士SMI", shortName: "瑞士SMI", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_IBEX", code: "IBEX", name: "西班牙IBEX35", shortName: "西班牙IBEX", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_MIB", code: "MIB", name: "意大利富时MIB", shortName: "意大利MIB", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_TSX", code: "TSX", name: "加拿大S&P/TSX", shortName: "加拿大TSX", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_BVSP", code: "BVSP", name: "巴西IBOVESPA", shortName: "巴西指数", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        MarketQuote(id: "em_100_MXX", code: "MXX", name: "墨西哥MXX", shortName: "墨西哥MXX", kind: .index, region: .commodity, price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
    ]

    private var orderedItems: [MarketQuote] = MarketService.shared.regionIndices(for: "global")
    private var searchResults: [MarketQuote] = []
    private var isSearching = false

    private let searchBar = UISearchBar()
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "全球指数自定义管理"
        MarketSkyHeaderBackdropView.installFullPageWeatherBackdrop(in: self)

        MarketTheme.styleStockSearchBar(searchBar, placeholder: "搜索全球指数或股票（如 印度 / 台湾 / 斯托克）")
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(searchBar)

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.isEditing = true
        tableView.allowsSelectionDuringEditing = true
        tableView.keyboardDismissMode = .onDrag
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

            tableView.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            isSearching = false
            searchResults = []
            tableView.reloadData()
            return
        }
        isSearching = true
        let localMatch = recommendedGlobalIndices.filter {
            !fixedIDs.contains($0.id) &&
                ($0.name.localizedCaseInsensitiveContains(q) || $0.code.localizedCaseInsensitiveContains(q))
        }
        MarketService.shared.search(keyword: q) { [weak self] results in
            guard let self else { return }
            let remoteFiltered = results.filter { !self.fixedIDs.contains($0.id) }
            var merged: [MarketQuote] = localMatch
            let seen = Set(localMatch.map(\.id))
            for item in remoteFiltered where !seen.contains(item.id) {
                merged.append(item)
            }
            self.searchResults = merged
            self.tableView.reloadData()
        }
    }

    func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
        searchBar.resignFirstResponder()
    }

    private func persistOrderedItems() {
        let customs = orderedItems.filter { !fixedIDs.contains($0.id) }
        MarketGlobalCustomStore.shared.saveCustomQuotes(customs, orderIDs: orderedItems.map(\.id))
    }

    private func toggleCustomQuote(_ quote: MarketQuote) {
        guard !fixedIDs.contains(quote.id) else { return }
        if orderedItems.contains(where: { $0.id == quote.id }) {
            orderedItems.removeAll { $0.id == quote.id }
        } else {
            orderedItems.append(quote)
        }
        persistOrderedItems()
        tableView.reloadData()
    }

    // MARK: - UITableViewDataSource & Delegate

    func numberOfSections(in _: UITableView) -> Int {
        isSearching ? 1 : 2
    }

    func tableView(_: UITableView, titleForHeaderInSection section: Int) -> String? {
        if isSearching {
            return searchResults.isEmpty ? "未找到匹配的指数或标的" : "搜索结果（点击添加/移除）"
        }
        return section == 0
            ? "已展示指数与自选（拖动右侧图标排序，仅自定义可删除）"
            : "热门全球指数快捷添加"
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        if isSearching { return searchResults.count }
        return section == 0 ? orderedItems.count : recommendedGlobalIndices.count
    }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.selectionStyle = .none

        if isSearching {
            configureAddableCell(cell, quote: searchResults[indexPath.row])
            return cell
        }

        if indexPath.section == 0 {
            let q = orderedItems[indexPath.row]
            cell.textLabel?.text = q.name
            cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            cell.detailTextLabel?.text = fixedIDs.contains(q.id) ? "\(q.code) · 核心指数" : q.code
            cell.detailTextLabel?.textColor = .tertiaryLabel
        } else {
            configureAddableCell(cell, quote: recommendedGlobalIndices[indexPath.row])
        }
        return cell
    }

    private func configureAddableCell(_ cell: UITableViewCell, quote: MarketQuote) {
        let added = orderedItems.contains(where: { $0.id == quote.id })
        cell.textLabel?.text = quote.name
        cell.textLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        cell.detailTextLabel?.text = quote.code
        cell.detailTextLabel?.textColor = .tertiaryLabel

        let btn = UIButton(type: .system)
        btn.setTitle(added ? "已添加" : "+ 添加", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        btn.setTitleColor(added ? .secondaryLabel : .white, for: .normal)
        btn.backgroundColor = added ? .systemGray5 : MarketTheme.primaryColor
        btn.layer.cornerRadius = 13
        btn.frame = CGRect(x: 0, y: 0, width: 64, height: 26)
        btn.addAction(UIAction { [weak self] _ in
            self?.toggleCustomQuote(quote)
        }, for: .touchUpInside)
        cell.accessoryView = btn
    }

    func tableView(_: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        !isSearching && indexPath.section == 0
    }

    func tableView(_: UITableView, editingStyleForRowAt indexPath: IndexPath) -> UITableViewCell.EditingStyle {
        guard !isSearching, indexPath.section == 0 else { return .none }
        let q = orderedItems[indexPath.row]
        return fixedIDs.contains(q.id) ? .none : .delete
    }

    func tableView(_: UITableView, shouldIndentWhileEditingRowAt indexPath: IndexPath) -> Bool {
        guard !isSearching, indexPath.section == 0 else { return false }
        return !fixedIDs.contains(orderedItems[indexPath.row].id)
    }

    func tableView(_: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        !isSearching && indexPath.section == 0
    }

    func tableView(_: UITableView, targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath, toProposedIndexPath proposedDestinationIndexPath: IndexPath) -> IndexPath {
        proposedDestinationIndexPath.section == 0 ? proposedDestinationIndexPath : sourceIndexPath
    }

    func tableView(_: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard !isSearching, indexPath.section == 0, editingStyle == .delete else { return }
        let q = orderedItems[indexPath.row]
        guard !fixedIDs.contains(q.id) else { return }
        orderedItems.remove(at: indexPath.row)
        persistOrderedItems()
        tableView.reloadData()
    }

    func tableView(_: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
        guard !isSearching, sourceIndexPath.section == 0, destinationIndexPath.section == 0 else { return }
        let moved = orderedItems.remove(at: sourceIndexPath.row)
        orderedItems.insert(moved, at: destinationIndexPath.row)
        persistOrderedItems()
    }

    func tableView(_: UITableView, didSelectRowAt indexPath: IndexPath) {
        if isSearching {
            toggleCustomQuote(searchResults[indexPath.row])
        } else if indexPath.section == 1 {
            toggleCustomQuote(recommendedGlobalIndices[indexPath.row])
        }
    }
}
