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

    init(sector: MarketSector) {
        self.sector = sector
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "\(sector.name)板块"
        view.backgroundColor = MarketTheme.pageBackground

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

        // 顶部汇总卡片
        let hero = UIView()
        hero.backgroundColor = MarketTheme.cardBackground
        hero.layer.cornerRadius = 15

        let pctLbl = UILabel()
        pctLbl.text = MarketTheme.formatPercent(sector.changePercent)
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 30, weight: .heavy)
        pctLbl.textColor = MarketTheme.changeColor(for: sector.changePercent)

        let capLbl = UILabel()
        capLbl.text = "板块今日涨跌幅"
        capLbl.font = .systemFont(ofSize: 12)
        capLbl.textColor = .secondaryLabel

        let leftCol = UIStackView(arrangedSubviews: [capLbl, pctLbl])
        leftCol.axis = .vertical
        leftCol.spacing = 4

        let breadthLbl = UILabel()
        breadthLbl.text = "涨跌家数 \(sector.upCount)涨 / \(sector.downCount)跌"
        breadthLbl.font = .systemFont(ofSize: 12.5, weight: .semibold)
        breadthLbl.textColor = .secondaryLabel
        breadthLbl.textAlignment = .right

        let inflowLbl = UILabel()
        inflowLbl.text = "主力净流入 \(MarketTheme.formatSigned(sector.mainNetInflowYi))亿"
        inflowLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        inflowLbl.textColor = MarketTheme.changeColor(for: sector.mainNetInflowYi)
        inflowLbl.textAlignment = .right

        let rightCol = UIStackView(arrangedSubviews: [breadthLbl, inflowLbl])
        rightCol.axis = .vertical
        rightCol.spacing = 6

        let row = UIStackView(arrangedSubviews: [leftCol, UIView(), rightCol])
        row.axis = .horizontal
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        hero.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: hero.topAnchor, constant: 14),
            row.leadingAnchor.constraint(equalTo: hero.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: hero.trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: hero.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(hero)

        let secLbl = UILabel()
        secLbl.text = "板块成分股（点击看 K 线详情）"
        secLbl.font = .systemFont(ofSize: 14.5, weight: .bold)
        stack.addArrangedSubview(secLbl)

        let listCard = UIView()
        listCard.backgroundColor = MarketTheme.cardBackground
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

        let stocks = MarketService.shared.hotStocksCatalog
        for (i, q) in stocks.enumerated() {
            let r = MarketQuoteRowView(quote: q, showDivider: i < stocks.count - 1)
            r.onTap = { [weak self] in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
            }
            listStack.addArrangedSubview(r)
        }
        stack.addArrangedSubview(listCard)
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
    private let segment = UISegmentedControl(items: ["短线情绪", "中长线恐贪", "股吧情绪"])
    private let gaugeView = SentimentGaugeView()
    private let scoreLbl = UILabel()
    private let tagLbl = UILabel()
    private let rotLbl = UILabel()
    private let posLbl = UILabel()
    private let descLbl = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "市场情绪"
        view.backgroundColor = MarketTheme.pageBackground

        segment.selectedSegmentIndex = 0
        segment.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segment.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(segment)

        let gaugeCard = UIView()
        gaugeCard.backgroundColor = MarketTheme.cardBackground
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

    private let marketSeg = UISegmentedControl()
    private let modeSeg = UISegmentedControl(items: ["实时主力净流入", "历史主力净流入"])
    private let heatSeg = UISegmentedControl()

    private let liveCard = UIView()
    private let historyCard = UIView()
    private let heatGridStack = UIStackView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "大盘主力资金流向"
        view.backgroundColor = MarketTheme.pageBackground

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
        heatTitle.text = "板块资金热力图（点击方块看板块资金）"
        heatTitle.font = .systemFont(ofSize: 14.5, weight: .bold)
        stack.addArrangedSubview(heatTitle)
        stack.addArrangedSubview(heatSeg)

        heatGridStack.axis = .vertical
        heatGridStack.spacing = 6
        stack.addArrangedSubview(heatGridStack)

        renderHeatmap()
    }

    private func buildLiveCard() {
        liveCard.backgroundColor = MarketTheme.cardBackground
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
        historyCard.backgroundColor = MarketTheme.cardBackground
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
        view.backgroundColor = MarketTheme.pageBackground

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
        v.backgroundColor = MarketTheme.cardBackground
        v.layer.cornerRadius = 15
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
        view.backgroundColor = MarketTheme.pageBackground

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
        card.backgroundColor = MarketTheme.cardBackground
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
        secTitle.text = "昨日涨停股今日表现（点击看 K 线）"
        secTitle.font = .systemFont(ofSize: 14.5, weight: .bold)
        stack.addArrangedSubview(secTitle)

        let listCard = UIView()
        listCard.backgroundColor = MarketTheme.cardBackground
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
    private let segment = UISegmentedControl(items: ["今日涨停 (61)", "今日跌停 (12)"])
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
        view.backgroundColor = MarketTheme.pageBackground

        segment.addTarget(self, action: #selector(renderList), for: .valueChanged)
        segment.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(segment)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        listCard.backgroundColor = MarketTheme.cardBackground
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
