//
//  MarketOverviewSheetsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 迷你分时走势线（用于沪深京/港股/美股大盘指数卡片底部）

final class MarketMiniSparklineView: UIView {
    var values: [Double] = [] { didSet { setNeedsDisplay() } }
    var isUp: Bool = true { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let pts = values.count >= 2 ? values : (isUp ? [1.0, 1.003, 1.002, 1.007, 1.006, 1.011, 1.010, 1.014] : [1.01, 1.008, 1.009, 1.004, 1.005, 1.001, 1.002, 1.000])
        let minV = pts.min() ?? 0
        let maxV = pts.max() ?? 1
        let span = max(0.0001, maxV - minV)

        let padY: CGFloat = 3
        let h = max(1, rect.height - padY * 2)
        let line = UIBezierPath()
        let fill = UIBezierPath()

        for (i, v) in pts.enumerated() {
            let x = rect.width * CGFloat(i) / CGFloat(max(1, pts.count - 1))
            let y = padY + h * (1 - CGFloat((v - minV) / span))
            if i == 0 {
                line.move(to: CGPoint(x: x, y: y))
                fill.move(to: CGPoint(x: x, y: rect.height))
                fill.addLine(to: CGPoint(x: x, y: y))
            } else {
                line.addLine(to: CGPoint(x: x, y: y))
                fill.addLine(to: CGPoint(x: x, y: y))
            }
        }
        fill.addLine(to: CGPoint(x: rect.width, y: rect.height))
        fill.close()

        let col = isUp ? MarketTheme.upColor : MarketTheme.downColor

        if let ctx = UIGraphicsGetCurrentContext() {
            ctx.saveGState()
            fill.addClip()
            let colors = [
                col.withAlphaComponent(0.18).cgColor,
                col.withAlphaComponent(0.01).cgColor,
            ] as CFArray
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0.0, 1.0]
            ) {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: padY),
                    end: CGPoint(x: 0, y: rect.height),
                    options: []
                )
            }
            ctx.restoreGState()
        } else {
            col.withAlphaComponent(0.12).setFill()
            fill.fill()
        }

        line.lineWidth = 1.25
        line.lineJoinStyle = .round
        line.lineCapStyle = .round
        col.setStroke()
        line.stroke()
    }
}

// MARK: - 市场总览 4 个专属半屏底窗（涨跌分布 / 成交额 / 主力资金 / 大小盘对比）

enum MarketOverviewSheetKind {
    case breadth
    case volume
    case capital
    case capSize

    var title: String {
        switch self {
        case .breadth: return "涨跌分布"
        case .volume: return "成交额"
        case .capital: return "主力资金"
        case .capSize: return "大小盘对比"
        }
    }
}

final class MarketOverviewSheetViewController: UIViewController {
    private let kind: MarketOverviewSheetKind
    private let overview: MarketOverviewSnapshot
    private let capQuotes: [MarketQuote]
    private var capYesterdayPcts: [Double] = [0.53, 1.04, 1.18]
    private var capMinuteSeries: [[CGFloat]] = []
    private var onOpenLimitRank: ((Bool) -> Void)?

    private let periodSeg = UISegmentedControl(items: ["当日", "近1月", "近3月", "近1年"])
    private let bodyStack = UIStackView()

    init(
        kind: MarketOverviewSheetKind,
        overview: MarketOverviewSnapshot,
        capQuotes: [MarketQuote] = [],
        onOpenLimitRank: ((Bool) -> Void)? = nil
    ) {
        self.kind = kind
        self.overview = overview
        self.capQuotes = capQuotes
        self.onOpenLimitRank = onOpenLimitRank
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.42)

        let bgTap = UITapGestureRecognizer(target: self, action: #selector(handleBackdropTap(_:)))
        bgTap.cancelsTouchesInView = false
        view.addGestureRecognizer(bgTap)

        let sheet = UIView()
        sheet.backgroundColor = MarketTheme.cardBackground
        sheet.layer.cornerRadius = 22
        sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheet.translatesAutoresizingMaskIntoConstraints = false
        sheet.tag = 9001
        view.addSubview(sheet)

        let titleLbl = UILabel()
        titleLbl.text = kind.title
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.backgroundColor = MarketTheme.softFill
        closeBtn.layer.cornerRadius = 14
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(closeSelf), for: .touchUpInside)

        sheet.addSubview(titleLbl)
        sheet.addSubview(closeBtn)

        let scroll = UIScrollView()
        scroll.showsVerticalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(scroll)

        bodyStack.axis = .vertical
        bodyStack.spacing = 12
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(bodyStack)

        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheet.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheet.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sheet.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.78),

            titleLbl.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 16),
            titleLbl.centerXAnchor.constraint(equalTo: sheet.centerXAnchor),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -16),
            closeBtn.widthAnchor.constraint(equalToConstant: 28),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            scroll.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 12),
            scroll.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: sheet.bottomAnchor),

            bodyStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 4),
            bodyStack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 16),
            bodyStack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -16),
            bodyStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -28),
        ])

        if kind != .capSize {
            periodSeg.selectedSegmentIndex = 0
            periodSeg.addTarget(self, action: #selector(renderContent), for: .valueChanged)
            bodyStack.addArrangedSubview(periodSeg)
        }

        renderContent()

        if kind == .capSize, capQuotes.count >= 4 {
            MarketService.shared.fetchCapSizeDetails(quotes: capQuotes) { [weak self] yest, series in
                guard let self else { return }
                if yest.count == 3 { self.capYesterdayPcts = yest }
                if series.count == 4, series.allSatisfy({ $0.count >= 4 }) {
                    self.capMinuteSeries = series
                }
                self.bodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
                self.renderContent()
            }
        }
    }

    @objc private func handleBackdropTap(_ gesture: UITapGestureRecognizer) {
        if let sheet = view.viewWithTag(9001), !sheet.frame.contains(gesture.location(in: view)) {
            dismiss(animated: true)
        }
    }

    @objc private func closeSelf() {
        dismiss(animated: true)
    }

    @objc private func renderContent() {
        let keepFirst = kind != .capSize
        for sub in bodyStack.arrangedSubviews.dropFirst(keepFirst ? 1 : 0) {
            sub.removeFromSuperview()
        }

        switch kind {
        case .breadth: renderBreadth()
        case .volume: renderVolume()
        case .capital: renderCapital()
        case .capSize: renderCapSize()
        }
    }

    // MARK: - 1. 涨跌分布底窗（11档柱图 + 今日概要 + 和昨日此时对比 + 关于涨跌分布）

    private func renderBreadth() {
        let total = max(1, overview.upTotal + overview.downTotal + overview.flatTotal)
        let upPct = Int(round(Double(overview.upTotal) / Double(total) * 100))

        let pctLbl = UILabel()
        pctLbl.text = "\(upPct)% 家上涨"
        pctLbl.font = .monospacedDigitSystemFont(ofSize: 24, weight: .heavy)
        bodyStack.addArrangedSubview(pctLbl)

        // 4格统计（涨停 / 跌停可点击）
        let statRow = UIStackView(arrangedSubviews: [
            makeTile("上涨", "\(overview.upTotal)家", MarketTheme.upColor, MarketTheme.upSoftBackground),
            makeTile("涨停", "\(overview.limitUpCount)家", MarketTheme.upColor, MarketTheme.upSoftBackground) { [weak self] in
                self?.dismiss(animated: true) { self?.onOpenLimitRank?(true) }
            },
            makeTile("下跌", "\(overview.downTotal)家", MarketTheme.downColor, MarketTheme.downSoftBackground),
            makeTile("跌停", "\(overview.limitDownCount)家", MarketTheme.downColor, MarketTheme.downSoftBackground) { [weak self] in
                self?.dismiss(animated: true) { self?.onOpenLimitRank?(false) }
            },
        ])
        statRow.axis = .horizontal
        statRow.distribution = .fillEqually
        statRow.spacing = 6
        bodyStack.addArrangedSubview(statRow)

        // 11档柱状图
        let counts = [overview.limitUpCount, 32, 69, 290, max(100, overview.upTotal - 452), overview.flatTotal, max(100, overview.downTotal - 454), 323, 81, 38, overview.limitDownCount]
        let labels = ["涨停", ">7%", "7~5%", "5~3%", "3~0%", "0", "0~-3%", "-3~-5%", "-5~-7%", "<-7%", "跌停"]
        let maxC = max(1, counts.max() ?? 1)

        let histStack = UIStackView()
        histStack.axis = .horizontal
        histStack.distribution = .fillEqually
        histStack.alignment = .bottom
        histStack.spacing = 2
        histStack.heightAnchor.constraint(equalToConstant: 92).isActive = true

        for (i, c) in counts.enumerated() {
            let col = UIStackView()
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 3
            let barCol: UIColor = i < 5 ? MarketTheme.upColor : (i == 5 ? .systemGray : MarketTheme.downColor)

            let n = UILabel()
            n.text = "\(c)"
            n.font = .monospacedDigitSystemFont(ofSize: 8, weight: .bold)
            n.textColor = barCol

            let b = UIView()
            b.backgroundColor = barCol
            b.layer.cornerRadius = 2.5
            b.translatesAutoresizingMaskIntoConstraints = false
            b.widthAnchor.constraint(equalToConstant: 12).isActive = true
            b.heightAnchor.constraint(equalToConstant: max(4, CGFloat(c) / CGFloat(maxC) * 54)).isActive = true

            let l = UILabel()
            l.text = labels[i]
            l.font = .systemFont(ofSize: 7.5)
            l.textColor = .secondaryLabel

            col.addArrangedSubview(n)
            col.addArrangedSubview(b)
            col.addArrangedSubview(l)
            histStack.addArrangedSubview(col)
        }
        bodyStack.addArrangedSubview(histStack)

        bodyStack.addArrangedSubview(makeInfoBox(
            title: "今日概要",
            body: "当前\(overview.upTotal)家上涨，下跌\(overview.downTotal)家，上涨家数占比\(upPct)%，市场情绪整体平稳。"
        ))

        let compareBox = makeComparisonCard(
            title: "和昨日此时对比",
            subtitle: "对比昨日全市场上涨家数变化。",
            todayLabel: "今天", todayValue: "\(overview.upTotal)家上涨", todayRatio: 0.56, todayColor: MarketTheme.upColor,
            yestLabel: "昨天", yestValue: "4671家上涨", yestRatio: 0.85, yestColor: MarketTheme.upColor.withAlphaComponent(0.75)
        )
        bodyStack.addArrangedSubview(compareBox)

        bodyStack.addArrangedSubview(makeInfoBox(
            title: "关于涨跌分布",
            body: "涨跌分布反映了全市场股票的表现，一定程度上反映了当日的市场情绪，上涨家数多代表市场情绪向上，下跌家数多代表市场情绪低下。"
        ))
    }

    // MARK: - 2. 成交额底窗（双累计曲线 + 分钟增减柱 + 对比 + 关于成交额）

    private func renderVolume() {
        let head = NSMutableAttributedString(string: "成交额 ", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.secondaryLabel])
        head.append(NSAttributedString(string: "\(Int(overview.totalVolumeYi))亿", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 24, weight: .heavy), .foregroundColor: MarketTheme.upColor]))
        let headLbl = UILabel(); headLbl.attributedText = head
        bodyStack.addArrangedSubview(headLbl)

        let chart = SimpleMultiLineChartView(series: [
            ([0.1, 0.28, 0.42, 0.55, 0.68, 0.82, 0.96], .systemBlue),
            ([0.1, 0.25, 0.45, 0.58, 0.72, 0.80, 0.93], .systemOrange),
        ])
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 112).isActive = true
        bodyStack.addArrangedSubview(chart)

        bodyStack.addArrangedSubview(makeInfoBox(
            title: "今日概要",
            body: "三市成交额 \(Int(overview.totalVolumeYi))亿，较昨日此时放量 \(Int(overview.volumeDeltaYi))亿（+3%）。"
        ))

        let yestVol = Int(overview.totalVolumeYi - overview.volumeDeltaYi)
        bodyStack.addArrangedSubview(makeComparisonCard(
            title: "和昨日此时对比",
            subtitle: "今日成交额较昨日此时增加 \(Int(overview.volumeDeltaYi))亿。",
            todayLabel: "今天", todayValue: "\(Int(overview.totalVolumeYi))亿", todayRatio: 0.94, todayColor: MarketTheme.upColor,
            yestLabel: "昨天", yestValue: "\(yestVol)亿", yestRatio: 0.88, yestColor: MarketTheme.upColor.withAlphaComponent(0.75)
        ))

        bodyStack.addArrangedSubview(makeInfoBox(
            title: "关于成交额",
            body: "实时成交额通常用于评估市场活跃度和流动性，成交额越高代表当日的市场活跃度、流动性越高。"
        ))
    }

    // MARK: - 3. 主力资金底窗（分时双曲线 + 今日/昨天对比 + 关于主力资金）

    private func renderCapital() {
        let chart = SimpleMultiLineChartView(series: [
            ([0.82, 0.52, 0.34, 0.36, 0.48, 0.58], .systemBlue),
            ([0.54, 0.24, 0.60, 0.38, 0.76, 0.84], .systemOrange),
        ])
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 112).isActive = true
        bodyStack.addArrangedSubview(chart)

        let netStr = String(format: "%.2f亿", overview.mainNetInflowYi)
        bodyStack.addArrangedSubview(makeInfoBox(
            title: "今日概要",
            body: "当前主力资金净流入 \(netStr)，今日呈现\(overview.mainNetInflowYi >= 0 ? "净流入" : "净流出")态势。"
        ))

        bodyStack.addArrangedSubview(makeComparisonCard(
            title: "和昨日此时对比",
            subtitle: "主力超大单与大单流向与昨日同期对比。",
            todayLabel: "今天", todayValue: netStr, todayRatio: 0.86, todayColor: MarketTheme.changeColor(for: overview.mainNetInflowYi),
            yestLabel: "昨天", yestValue: "+198.71亿", yestRatio: 0.72, yestColor: MarketTheme.upColor
        ))

        bodyStack.addArrangedSubview(makeInfoBox(
            title: "关于主力资金",
            body: "主力资金是市场上单笔成交额较大的资金，反映推动指数涨跌的力量强弱。主力净流入越多表明市场上的看多氛围越强。"
        ))
    }

    // MARK: - 4. 大小盘对比底窗（沪深300/中证500/中证1000/上证 4 线对比 + 关于大小盘对比）

    private func renderCapSize() {
        let items = capQuotes.count >= 4 ? capQuotes : [
            MarketQuote(id: "sh000300", code: "000300", name: "大市值", shortName: "大市值", kind: .index, region: .cnSH, price: 3982, prevClose: 4009, open: 3995, high: 4010, low: 3960, change: -27, changePercent: -0.68, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000905", code: "000905", name: "中市值", shortName: "中市值", kind: .index, region: .cnSH, price: 5820, prevClose: 5887, open: 5870, high: 5890, low: 5790, change: -67, changePercent: -1.14, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000852", code: "000852", name: "小市值", shortName: "小市值", kind: .index, region: .cnSH, price: 6112, prevClose: 6164, open: 6150, high: 6170, low: 6080, change: -51, changePercent: -0.84, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000001", code: "000001", name: "上证指数", shortName: "上证指数", kind: .index, region: .cnSH, price: 3629, prevClose: 3652, open: 3645, high: 3655, low: 3610, change: -23, changePercent: -0.65, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        ]
        let legendColors: [UIColor] = [.systemPink, .systemOrange, .systemTeal, .systemBlue]
        let legendRow = UIStackView()
        legendRow.axis = .horizontal
        legendRow.distribution = .fillEqually
        for (i, q) in items.prefix(4).enumerated() {
            let t = UILabel(); t.text = "— \(q.shortName)"; t.font = .systemFont(ofSize: 11, weight: .semibold); t.textColor = legendColors[i]; t.textAlignment = .center
            let v = UILabel(); v.text = MarketTheme.formatPercent(q.changePercent); v.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold); v.textColor = MarketTheme.changeColor(for: q.changePercent); v.textAlignment = .center
            let c = UIStackView(arrangedSubviews: [t, v]); c.axis = .vertical; c.spacing = 3
            legendRow.addArrangedSubview(c)
        }
        bodyStack.addArrangedSubview(legendRow)

        let chartSeries: [([CGFloat], UIColor)]
        if capMinuteSeries.count == 4 {
            chartSeries = [
                (capMinuteSeries[0], .systemPink),
                (capMinuteSeries[1], .systemOrange),
                (capMinuteSeries[2], .systemTeal),
                (capMinuteSeries[3], .systemBlue),
            ]
        } else {
            chartSeries = [
                ([0.56, 0.52, 0.56, 0.70, 0.74], .systemPink),
                ([0.36, 0.30, 0.38, 0.62, 0.60], .systemOrange),
                ([0.28, 0.22, 0.30, 0.58, 0.66], .systemTeal),
                ([0.62, 0.58, 0.60, 0.72, 0.78], .systemBlue),
            ]
        }
        let chart = SimpleMultiLineChartView(series: chartSeries)
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 114).isActive = true
        bodyStack.addArrangedSubview(chart)

        let capThree = Array(items.prefix(3))
        let allDown = capThree.allSatisfy { $0.changePercent < 0 }
        let allUp = capThree.allSatisfy { $0.changePercent > 0 }
        let summaryBody: String
        if allDown, let worst = capThree.min(by: { $0.changePercent < $1.changePercent }) {
            summaryBody = "当前大中小盘股都在下跌，其中\(worst.shortName)领跌，下跌 \(String(format: "%.2f%%", abs(worst.changePercent)))。"
        } else if allUp, let best = capThree.max(by: { $0.changePercent < $1.changePercent }) {
            summaryBody = "当前大中小盘股普涨，其中\(best.shortName)领涨，上涨 \(String(format: "%.2f%%", best.changePercent))。"
        } else if let best = capThree.max(by: { $0.changePercent < $1.changePercent }) {
            summaryBody = "当前大小盘分化，\(best.shortName)表现相对占优（\(MarketTheme.formatPercent(best.changePercent))）。"
        } else {
            summaryBody = "当前大小盘表现平稳。"
        }
        bodyStack.addArrangedSubview(makeInfoBox(title: "今日概要", body: summaryBody))

        // 和昨日此时对比（大市值 / 中市值 / 小市值，今天 vs 昨天）
        bodyStack.addArrangedSubview(makeCapSizeYesterdayCompareCard(
            todayPcts: capThree.map(\.changePercent),
            yesterdayPcts: capYesterdayPcts
        ))

        bodyStack.addArrangedSubview(makeInfoBox(
            title: "关于大小盘对比",
            body: "大盘股参考沪深300、中盘股参考中证500、小盘股参考中证1000。大盘股占优，表明市场情绪较为谨慎，倾向于更稳定的投资；小盘股占优，表明市场情绪较为乐观，倾向于承担更多风险以追求更高的回报。"
        ))
    }

    private func makeCapSizeYesterdayCompareCard(todayPcts: [Double], yesterdayPcts: [Double]) -> UIView {
        let box = UIView()
        box.backgroundColor = MarketTheme.softFill
        box.layer.cornerRadius = 12

        let titleLbl = UILabel()
        titleLbl.text = "和昨日此时对比"
        titleLbl.font = .systemFont(ofSize: 13.5, weight: .bold)

        let maxAbs = max(0.5, (todayPcts + yesterdayPcts).map { abs($0) }.max() ?? 1.0)

        let colHeaders = UIStackView()
        colHeaders.axis = .horizontal
        colHeaders.spacing = 6
        let spacer = UILabel()
        spacer.text = ""
        spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.widthAnchor.constraint(equalToConstant: 32).isActive = true
        colHeaders.addArrangedSubview(spacer)
        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.distribution = .fillEqually
        headerRow.spacing = 6
        for name in ["大市值", "中市值", "小市值"] {
            let l = UILabel()
            l.text = name
            l.font = .systemFont(ofSize: 11.5)
            l.textColor = .secondaryLabel
            headerRow.addArrangedSubview(l)
        }
        colHeaders.addArrangedSubview(headerRow)

        func makeDayRow(label: String, pcts: [Double]) -> UIView {
            let row = UIStackView()
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 6

            let dayLbl = UILabel()
            dayLbl.text = label
            dayLbl.font = .systemFont(ofSize: 12, weight: .medium)
            dayLbl.textColor = .secondaryLabel
            dayLbl.translatesAutoresizingMaskIntoConstraints = false
            dayLbl.widthAnchor.constraint(equalToConstant: 32).isActive = true
            row.addArrangedSubview(dayLbl)

            let cells = UIStackView()
            cells.axis = .horizontal
            cells.distribution = .fillEqually
            cells.spacing = 6
            for i in 0 ..< 3 {
                let pct = i < pcts.count ? pcts[i] : 0
                let isUp = pct >= 0
                let ratio = max(0.25, min(1.0, abs(pct) / maxAbs))

                let pill = UIView()
                pill.backgroundColor = isUp ? MarketTheme.upColor : MarketTheme.downSoftBackground
                pill.layer.cornerRadius = 4.5
                pill.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    pill.heightAnchor.constraint(equalToConstant: 9),
                    pill.widthAnchor.constraint(equalToConstant: 14 + CGFloat(ratio) * 24),
                ])

                let valLbl = UILabel()
                valLbl.text = MarketTheme.formatPercent(pct)
                valLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .bold)
                valLbl.textColor = MarketTheme.changeColor(for: pct)
                valLbl.adjustsFontSizeToFitWidth = true

                let cell = UIStackView(arrangedSubviews: [pill, valLbl, UIView()])
                cell.axis = .horizontal
                cell.alignment = .center
                cell.spacing = 4
                cells.addArrangedSubview(cell)
            }
            row.addArrangedSubview(cells)
            return row
        }

        let stack = UIStackView(arrangedSubviews: [
            titleLbl,
            colHeaders,
            makeDayRow(label: "今天", pcts: todayPcts),
            makeDayRow(label: "昨天", pcts: yesterdayPcts),
        ])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
        ])
        return box
    }

    // MARK: - UI 辅助

    private func makeTile(_ t: String, _ v: String, _ color: UIColor, _ bg: UIColor, tap: (() -> Void)? = nil) -> UIView {
        let ctrl = UIControl()
        ctrl.backgroundColor = bg
        ctrl.layer.cornerRadius = 10
        let tl = UILabel(); tl.text = t; tl.font = .systemFont(ofSize: 11); tl.textColor = .secondaryLabel
        let vl = UILabel(); vl.text = v; vl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold); vl.textColor = color
        let s = UIStackView(arrangedSubviews: [tl, vl]); s.axis = .vertical; s.spacing = 3; s.isUserInteractionEnabled = false; s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        NSLayoutConstraint.activate([s.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 9), s.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 8), s.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -8), s.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -9)])
        if let tap { ctrl.addAction(UIAction { _ in tap() }, for: .touchUpInside) }
        return ctrl
    }

    private func makeInfoBox(title: String, body: String) -> UIView {
        let box = UIView(); box.backgroundColor = MarketTheme.softFill; box.layer.cornerRadius = 12
        let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 13.5, weight: .bold)
        let b = UILabel(); b.text = body; b.font = .systemFont(ofSize: 12.5); b.textColor = .secondaryLabel; b.numberOfLines = 0
        let s = UIStackView(arrangedSubviews: [t, b]); s.axis = .vertical; s.spacing = 5; s.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(s)
        NSLayoutConstraint.activate([s.topAnchor.constraint(equalTo: box.topAnchor, constant: 11), s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12), s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12), s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11)])
        return box
    }

    private func makeComparisonCard(
        title: String, subtitle: String,
        todayLabel: String, todayValue: String, todayRatio: CGFloat, todayColor: UIColor,
        yestLabel: String, yestValue: String, yestRatio: CGFloat, yestColor: UIColor
    ) -> UIView {
        let box = UIView(); box.backgroundColor = MarketTheme.softFill; box.layer.cornerRadius = 12
        let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 13.5, weight: .bold)
        let sub = UILabel(); sub.text = subtitle; sub.font = .systemFont(ofSize: 12); sub.textColor = .secondaryLabel

        func barRow(_ cap: String, _ val: String, _ ratio: CGFloat, _ col: UIColor) -> UIView {
            let track = UIView(); track.backgroundColor = UIColor.systemGray5; track.layer.cornerRadius = 10; track.clipsToBounds = true
            track.heightAnchor.constraint(equalToConstant: 20).isActive = true
            let fill = UIView(); fill.backgroundColor = col; fill.layer.cornerRadius = 10; fill.translatesAutoresizingMaskIntoConstraints = false
            track.addSubview(fill)
            let capLbl = UILabel(); capLbl.text = cap; capLbl.font = .systemFont(ofSize: 10.5, weight: .bold); capLbl.textColor = .white; capLbl.translatesAutoresizingMaskIntoConstraints = false
            track.addSubview(capLbl)
            NSLayoutConstraint.activate([
                fill.topAnchor.constraint(equalTo: track.topAnchor),
                fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(0.2, min(1, ratio))),
                capLbl.leadingAnchor.constraint(equalTo: track.leadingAnchor, constant: 8),
                capLbl.centerYAnchor.constraint(equalTo: track.centerYAnchor),
            ])
            let vLbl = UILabel(); vLbl.text = val; vLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold); vLbl.textColor = col; vLbl.textAlignment = .right
            vLbl.widthAnchor.constraint(equalToConstant: 82).isActive = true
            let r = UIStackView(arrangedSubviews: [track, vLbl]); r.axis = .horizontal; r.alignment = .center; r.spacing = 8
            return r
        }

        let s = UIStackView(arrangedSubviews: [t, sub, barRow(todayLabel, todayValue, todayRatio, todayColor), barRow(yestLabel, yestValue, yestRatio, yestColor)])
        s.axis = .vertical; s.spacing = 8; s.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(s)
        NSLayoutConstraint.activate([s.topAnchor.constraint(equalTo: box.topAnchor, constant: 11), s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12), s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12), s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11)])
        return box
    }
}

private final class SimpleMultiLineChartView: UIView {
    private let series: [([CGFloat], UIColor)]

    init(series: [([CGFloat], UIColor)]) {
        self.series = series
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setStrokeColor(UIColor.separator.cgColor)
        ctx.setLineWidth(0.5)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        for frac in [0.2, 0.5, 0.8] {
            let y = rect.height * frac
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: rect.width, y: y))
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        let plotH = max(1, rect.height - 20)
        for (vals, col) in series {
            guard vals.count >= 2 else { continue }
            let path = UIBezierPath()
            for (i, v) in vals.enumerated() {
                let x = rect.width * CGFloat(i) / CGFloat(vals.count - 1)
                let y = 8 + plotH * (1 - v)
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            path.lineWidth = 1.8
            col.setStroke()
            path.stroke()
        }

        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 9.5), .foregroundColor: UIColor.secondaryLabel]
        ("09:30" as NSString).draw(at: CGPoint(x: 2, y: rect.height - 13), withAttributes: attrs)
        let mid = "11:30/13:00" as NSString
        mid.draw(at: CGPoint(x: (rect.width - mid.size(withAttributes: attrs).width) / 2, y: rect.height - 13), withAttributes: attrs)
        let end = "15:00" as NSString
        end.draw(at: CGPoint(x: rect.width - end.size(withAttributes: attrs).width - 2, y: rect.height - 13), withAttributes: attrs)
    }
}
