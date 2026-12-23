//
//  MarketFundDetailViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 业绩走势 / 回撤修复交互图（支持点击/拖动十字线 + 坐标胶囊 + 联动顶部3项数值）

final class FundPerformanceChartView: UIView {
    var points: [FundPerfPoint] = [] { didSet { crosshairIndex = nil; setNeedsDisplay() } }
    var periodScale: Double = 1.0 { didSet { crosshairIndex = nil; setNeedsDisplay() } }
    var benchmarkShift: Double = 0.0 { didSet { setNeedsDisplay() } }
    var isDrawdownMode = false { didSet { crosshairIndex = nil; setNeedsDisplay() } }
    var maxDrawdownPct: Double = 9.64

    /// 十字线选中回调（nil 表示未选中/恢复最新汇总）
    var onCrosshairChanged: ((FundPerfPoint?) -> Void)?

    private var crosshairIndex: Int?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func clearCrosshair() {
        crosshairIndex = nil
        onCrosshairChanged?(nil)
        setNeedsDisplay()
    }

    private func scaledPoints() -> [FundPerfPoint] {
        points.enumerated().map { idx, pt in
            FundPerfPoint(
                date: pt.date,
                fundReturn: pt.fundReturn * periodScale,
                peerReturn: pt.peerReturn * periodScale,
                benchmarkReturn: (pt.benchmarkReturn + (idx > 0 ? benchmarkShift : 0)) * periodScale
            )
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent?) {
        handleTouch(touches.first)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent?) {
        handleTouch(touches.first)
    }

    override func touchesEnded(_: Set<UITouch>, with _: UIEvent?) {
        clearCrosshair()
    }

    override func touchesCancelled(_: Set<UITouch>, with _: UIEvent?) {
        clearCrosshair()
    }

    private func handleTouch(_ touch: UITouch?) {
        guard !isDrawdownMode, let touch else { return }
        let pts = scaledPoints()
        guard pts.count >= 2 else { return }
        let leftInset: CGFloat = 44
        let rightInset: CGFloat = 8
        let usableW = max(1, bounds.width - leftInset - rightInset)
        let x = touch.location(in: self).x
        let ratio = max(0, min(1, (x - leftInset) / usableW))
        let idx = min(pts.count - 1, max(0, Int(round(ratio * CGFloat(pts.count - 1)))))
        crosshairIndex = idx
        onCrosshairChanged?(pts[idx])
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let pts = scaledPoints()
        guard pts.count >= 2 else { return }

        let x0: CGFloat = 44
        let x1: CGFloat = rect.width - 8
        let y0: CGFloat = 12
        let y1: CGFloat = rect.height - 26
        let usableW = max(1, x1 - x0)
        let usableH = max(1, y1 - y0)

        let allVals = pts.flatMap { [$0.fundReturn, $0.peerReturn, $0.benchmarkReturn] }
        let maxV = max(12.0, ceil((allVals.max() ?? 12) / 4.0) * 4.0)
        let minV = min(-12.0, floor((allVals.min() ?? -12) / 4.0) * 4.0)
        let span = max(1.0, maxV - minV)

        func toX(_ i: Int) -> CGFloat { x0 + usableW * CGFloat(i) / CGFloat(pts.count - 1) }
        func toY(_ v: Double) -> CGFloat { y1 - usableH * CGFloat((v - minV) / span) }

        // 网格线 + 左侧 Y 轴标签（4 等分对称刻度，避免 0% 与中点标签重叠）
        let topAbs = max(12.0, ceil(max(abs(allVals.max() ?? 12), abs(allVals.min() ?? -12)) / 10.0) * 10.0)
        let yMax = max(10.0, ceil((allVals.max() ?? 10) / 10.0) * 10.0)
        let yMin = min(-10.0, floor((allVals.min() ?? -10) / 10.0) * 10.0)
        let useSym = abs(yMax + yMin) < (yMax - yMin) * 0.25
        let plotMax = useSym ? topAbs : yMax
        let plotMin = useSym ? -topAbs : yMin
        let plotSpan = max(1.0, plotMax - plotMin)
        let ticks: [Double] = [
            plotMax,
            plotMax - plotSpan * 0.25,
            plotMax - plotSpan * 0.5,
            plotMax - plotSpan * 0.75,
            plotMin,
        ]
        func toYPlot(_ v: Double) -> CGFloat { y1 - usableH * CGFloat((v - plotMin) / plotSpan) }

        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]
        ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.32).cgColor)
        ctx.setLineWidth(0.5)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        for v in ticks {
            let y = toYPlot(v)
            ctx.move(to: CGPoint(x: x0, y: y))
            ctx.addLine(to: CGPoint(x: x1, y: y))
            let str = String(format: "%.1f%%", v) as NSString
            let sz = str.size(withAttributes: labelAttrs)
            str.draw(at: CGPoint(x: x0 - sz.width - 4, y: y - sz.height / 2), withAttributes: labelAttrs)
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        // 底部 X 轴起中终日期
        let firstD = pts.first?.date ?? ""
        let midD = pts[pts.count / 2].date
        let lastD = pts.last?.date ?? ""
        (firstD as NSString).draw(at: CGPoint(x: x0, y: y1 + 6), withAttributes: labelAttrs)
        let midSz = (midD as NSString).size(withAttributes: labelAttrs)
        (midD as NSString).draw(at: CGPoint(x: (x0 + x1 - midSz.width) / 2, y: y1 + 6), withAttributes: labelAttrs)
        let lastSz = (lastD as NSString).size(withAttributes: labelAttrs)
        (lastD as NSString).draw(at: CGPoint(x: x1 - lastSz.width, y: y1 + 6), withAttributes: labelAttrs)

        if isDrawdownMode {
            // 真实最大回撤区间计算（高点 peakIdx → 谷底 troughIdx → 修复段 troughIdx...last）
            let dd = Self.computeMaxDrawdown(from: pts)
            let peakIdx = dd.peakIdx
            let troughIdx = dd.troughIdx
            let realDD = dd.maxDrawdownPct

            // 谷底至最新日期的修复区淡红阴影（对齐图4）
            if troughIdx < pts.count - 1 {
                let shadeRect = CGRect(x: toX(troughIdx), y: y0, width: max(6, x1 - toX(troughIdx)), height: usableH)
                MarketTheme.upColor.withAlphaComponent(0.08).setFill()
                ctx.fill(shadeRect)
            }

            func strokeRange(_ range: ClosedRange<Int>, color: UIColor, width: CGFloat) {
                guard range.lowerBound <= range.upperBound else { return }
                let p = UIBezierPath()
                for i in range {
                    let pt = CGPoint(x: toX(i), y: toYPlot(pts[i].fundReturn))
                    if i == range.lowerBound { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.lineWidth = width
                color.setStroke()
                p.stroke()
            }
            strokeRange(0 ... peakIdx, color: MarketTheme.primaryColor.withAlphaComponent(0.28), width: 1.4)
            strokeRange(peakIdx ... troughIdx, color: MarketTheme.downColor.withAlphaComponent(0.65), width: 1.6)
            if troughIdx < pts.count - 1 {
                strokeRange(troughIdx ... (pts.count - 1), color: MarketTheme.upColor, width: 2.0)
            }

            // 关键节点圆点（高点绿点、谷底绿点、末点红点）
            let peakPt = CGPoint(x: toX(peakIdx), y: toYPlot(pts[peakIdx].fundReturn))
            let troughPt = CGPoint(x: toX(troughIdx), y: toYPlot(pts[troughIdx].fundReturn))
            let lastPt = CGPoint(x: toX(pts.count - 1), y: toYPlot(pts[pts.count - 1].fundReturn))
            MarketTheme.downColor.setFill()
            UIBezierPath(ovalIn: CGRect(x: peakPt.x - 2.5, y: peakPt.y - 2.5, width: 5, height: 5)).fill()
            UIBezierPath(ovalIn: CGRect(x: troughPt.x - 2.5, y: troughPt.y - 2.5, width: 5, height: 5)).fill()
            MarketTheme.upColor.setFill()
            UIBezierPath(ovalIn: CGRect(x: lastPt.x - 2.5, y: lastPt.y - 2.5, width: 5, height: 5)).fill()

            // 标注气泡（对齐图4：绿色「最大回撤XX.XX%」在谷底左侧，红色「正在修复中」在修复曲线上方右侧）
            let ddLabel = String(format: "最大回撤%.2f%%", realDD)
            let ddX = max(x0 + 4, min(troughPt.x - 94, x1 - 150))
            let ddY = max(y0 + 18, min(y1 - 24, troughPt.y - 16))
            drawBadge(ddLabel, at: CGPoint(x: ddX, y: ddY), bg: MarketTheme.downColor.withAlphaComponent(0.85))

            let recLabel = dd.recoveryDays.map { "修复\($0)天" } ?? "正在修复中"
            let recX = max(x0 + 4, min(x1 - 74, troughPt.x - 10))
            let recY = max(y0 + 4, min(y1 - 44, min(troughPt.y, lastPt.y) - 24))
            drawBadge(recLabel, at: CGPoint(x: recX, y: recY), bg: MarketTheme.upColor.withAlphaComponent(0.82))
            return
        }

        // 主基金曲线柔和渐变面积填充（对齐图6/图7）
        if pts.count >= 2 {
            let area = UIBezierPath()
            area.move(to: CGPoint(x: toX(0), y: y1))
            for (i, pt) in pts.enumerated() {
                area.addLine(to: CGPoint(x: toX(i), y: toYPlot(pt.fundReturn)))
            }
            area.addLine(to: CGPoint(x: toX(pts.count - 1), y: y1))
            area.close()
            ctx.saveGState()
            area.addClip()
            let topCol = MarketTheme.primaryColor.withAlphaComponent(0.14).cgColor
            let botCol = MarketTheme.primaryColor.withAlphaComponent(0.0).cgColor
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [topCol, botCol] as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y1), options: [])
            }
            ctx.restoreGState()
        }

        // 业绩走势 3 线：基准灰线、跟踪指数/同类青线、本基金主题色主线
        func drawCurve(_ extractor: (FundPerfPoint) -> Double, color: UIColor, width: CGFloat) {
            let p = UIBezierPath()
            for (i, pt) in pts.enumerated() {
                let cg = CGPoint(x: toX(i), y: toYPlot(extractor(pt)))
                if i == 0 { p.move(to: cg) } else { p.addLine(to: cg) }
            }
            p.lineWidth = width
            color.setStroke()
            p.stroke()
        }
        drawCurve(\.benchmarkReturn, color: .systemGray3, width: 1.0)
        drawCurve(\.peerReturn, color: .systemTeal, width: 1.3)
        drawCurve(\.fundReturn, color: MarketTheme.primaryColor, width: 2.0)

        // 十字线 + 左侧数值胶囊 + 底部日期胶囊
        if let idx = crosshairIndex, idx < pts.count {
            let pt = pts[idx]
            let cx = toX(idx)
            let cy = toYPlot(pt.fundReturn)

            ctx.setStrokeColor(MarketTheme.primaryColor.cgColor)
            ctx.setLineWidth(1)
            ctx.setLineDash(phase: 0, lengths: [3, 3])
            ctx.move(to: CGPoint(x: cx, y: y0))
            ctx.addLine(to: CGPoint(x: cx, y: y1))
            ctx.move(to: CGPoint(x: x0, y: cy))
            ctx.addLine(to: CGPoint(x: x1, y: cy))
            ctx.strokePath()
            ctx.setLineDash(phase: 0, lengths: [])

            // 交叉圆点
            ctx.setFillColor(MarketTheme.primaryColor.cgColor)
            ctx.setStrokeColor(MarketTheme.cardBackground.cgColor)
            ctx.setLineWidth(2)
            ctx.addArc(center: CGPoint(x: cx, y: cy), radius: 5, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            ctx.drawPath(using: .fillStroke)

            // 左侧 Y 轴胶囊
            drawSoftPill(String(format: "%.2f%%", pt.fundReturn), center: CGPoint(x: 21, y: cy), width: 42)
            // 底部 X 轴日期胶囊
            let pillCenterX = max(x0 + 34, min(x1 - 34, cx))
            drawSoftPill(pt.date, center: CGPoint(x: pillCenterX, y: y1 + 13), width: 68)
        }
    }

    private func drawBadge(_ text: String, at origin: CGPoint, bg: UIColor) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9.5, weight: .bold),
            .foregroundColor: UIColor.white,
        ]
        let sz = (text as NSString).size(withAttributes: attrs)
        let r = CGRect(x: origin.x, y: origin.y, width: sz.width + 12, height: sz.height + 6)
        bg.setFill()
        UIBezierPath(roundedRect: r, cornerRadius: 4).fill()
        (text as NSString).draw(at: CGPoint(x: r.minX + 6, y: r.minY + 3), withAttributes: attrs)
    }

    private func drawSoftPill(_ text: String, center: CGPoint, width: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .bold),
            .foregroundColor: MarketTheme.primaryColor,
        ]
        let sz = (text as NSString).size(withAttributes: attrs)
        let r = CGRect(x: center.x - width / 2, y: center.y - 9, width: width, height: 18)
        MarketTheme.cardBackground.setFill()
        UIBezierPath(roundedRect: r, cornerRadius: 4).fill()
        MarketTheme.primarySoftBackground.setFill()
        UIBezierPath(roundedRect: r, cornerRadius: 4).fill()
        (text as NSString).draw(at: CGPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2), withAttributes: attrs)
    }

    /// 根据当前区间的真实净值曲线计算最大回撤、峰值索引、谷底索引及修复天数
    static func computeMaxDrawdown(from pts: [FundPerfPoint]) -> (maxDrawdownPct: Double, peakIdx: Int, troughIdx: Int, recoveryDays: Int?) {
        guard pts.count >= 2 else { return (0, 0, 0, nil) }
        var runPeakIdx = 0
        var runPeakVal = max(0.0001, 1.0 + pts[0].fundReturn / 100.0)
        var bestDD = 0.0
        var bestPeak = 0
        var bestTrough = 0

        for i in 1 ..< pts.count {
            let v = max(0.0001, 1.0 + pts[i].fundReturn / 100.0)
            if v > runPeakVal {
                runPeakVal = v
                runPeakIdx = i
            } else {
                let dd = (1.0 - v / runPeakVal) * 100.0
                if dd > bestDD {
                    bestDD = dd
                    bestPeak = runPeakIdx
                    bestTrough = i
                }
            }
        }

        var recDays: Int?
        let targetVal = max(0.0001, 1.0 + pts[bestPeak].fundReturn / 100.0)
        if bestTrough < pts.count - 1 {
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd"
            for j in (bestTrough + 1) ..< pts.count {
                let v = max(0.0001, 1.0 + pts[j].fundReturn / 100.0)
                if v >= targetVal {
                    if let d1 = df.date(from: pts[bestTrough].date), let d2 = df.date(from: pts[j].date) {
                        recDays = max(1, Int(d2.timeIntervalSince(d1) / 86400.0))
                    } else {
                        recDays = max(1, j - bestTrough)
                    }
                    break
                }
            }
        }
        return (bestDD, bestPeak, bestTrough, recDays)
    }
}

// MARK: - 基金详情主页面（支付宝同款连续滚动 + 选中皮肤头部 + 滚动吸顶锚点栏 + 主题色底部固定栏）

final class MarketFundDetailViewController: UIViewController {
    private var bundle: FundDetailBundle
    private var dynamicAllPeriods: [String] {
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 356
        let estab = bundle.establishedAgeText.isEmpty ? "成立以来" : bundle.establishedAgeText
        let mgrAge = bundle.currentManagerFundTenureText ?? estab
        return [
            "近1月", "近3月", "近6月", "近1年", "近3年",
            "成立来(\(estab))",
            "今年来(\(dayOfYear)天)",
            "现任经理管理来(\(mgrAge))",
        ]
    }

    private let quickPeriods = ["近1月", "近3月", "近6月", "近1年", "近3年"]
    private let benchmarkOptions: [(name: String, symbol: String)] = [
        ("沪深300", "sh000300"),
        ("中证500", "sh000905"),
        ("上证50", "sh000016"),
        ("上证指数", "sh000001"),
        ("深证成指", "sz399001"),
    ]
    private var benchmarkCache: [String: [String: Double]] = [:]

    private var selectedPeriod = "近1年"
    private var benchmarkIndex = 0
    private var useTrackingIndex = true
    private var inlinePerfUseTrackingIndex = true
    private var chartModeIndex = 0 // 0=业绩走势, 1=回撤修复
    private var inlinePerfTabIndex = 0 // 0=历史业绩, 1=历史净值, 2=定投收益, 3=历史分红
    private var holdingsExpanded = false

    // 动态可刷新区域容器（真实数据到达后刷新）
    private let heroSubLbl = UILabel()
    private let heroMetricsSlot = UIStackView()
    private let quotaSlot = UIStackView()
    private var perfModeTabButtons: [UIButton] = []
    private let perfPeerTitleLbl = UILabel()
    private let perfPeerArrow = UIImageView()
    private let perfBenchArrow = UIImageView()
    private let perfPeerCtrl = UIControl()
    private let perfBenchCtrl = UIControl()
    private var activeDropdownOverlay: UIView?
    private var currentRenderedSeries: [FundPerfPoint] = []

    // 顶部皮肤固定栏 + 吸顶锚点栏
    private let topSkinContainer = UIView()
    private let topSkinBackdrop = MineHeaderSkinBackdropView()
    private let stickyTitleStack = UIStackView()
    private let anchorBar = UIStackView()
    private var anchorBarHeightConstraint: NSLayoutConstraint?
    private var anchorButtons: [UIButton] = []

    // 滚动主体
    private let scrollView = UIScrollView()
    private let heroSkinBackdrop = MineHeaderSkinBackdropView()
    private let mainStack = UIStackView()

    // 4个锚点分区容器
    private let perfSection = UIStackView()
    private let holdSection = UIStackView()
    private let profileSection = UIStackView()
    private let rulesSection = UIStackView()

    /// 额度提醒按钮
    private let quotaRemindButton = UIButton(type: .system)

    // 业绩走势/回撤图控件
    private let chartModeSeg = UISegmentedControl(items: ["业绩走势", "回撤修复"])
    private let perfLegendBox = UIControl()
    private let perfCrossDateLbl = UILabel()
    private let perfMainValLbl = UILabel()
    private let perfPeerValLbl = UILabel()
    private let perfBenchNameLbl = UILabel()
    private let perfBenchValLbl = UILabel()
    private let drawdownHeaderStack = UIStackView()
    private let drawdownMaxValLbl = UILabel()
    private let drawdownRecValLbl = UILabel()
    private let perfChartView = FundPerformanceChartView()
    private let periodScrollView = UIScrollView()
    private let quickPeriodStack = UIStackView()
    private var quickPeriodButtons: [UIButton] = []
    private var quickPeriodKeys: [String] = []

    // 内联 3-Tab 业绩卡片（纯 UIControl + UILabel，避免 iOS UIButton.Configuration 切换时字体/颜色异常）
    private var inlinePerfTabControls: [(control: UIControl, label: UILabel)] = []
    private let inlinePerfBodyStack = UIStackView()

    /// 重仓股票容器
    private let inlineHoldingsListStack = UIStackView()

    // 底部固定栏
    private let bottomWatchBtn = UIButton(type: .system)
    private let bottomHoldBtn = UIButton(type: .system)
    private let bottomBuyBtn = UIButton(type: .system)

    private static let softCardBg = UIColor {
        $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.05) : UIColor(red: 0.975, green: 0.977, blue: 0.982, alpha: 1)
    }

    init(quote: MarketQuote) {
        bundle = MarketService.shared.fundDetailBundle(for: quote)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground

        setupTopSkinBar()
        setupBottomBar()
        setupScrollContent()
        applyCurrentSkin()
        updateWatchAndHoldingButtons()
        updateQuotaRemindButton()
        updatePerfChart()
        renderInlinePerfTab()
        renderInlineHoldings()
        fetchLiveFundBundle()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyCurrentSkin),
            name: MineHeaderSkinManager.didChangeNotification,
            object: nil
        )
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
        navigationController?.setNavigationBarHidden(true, animated: animated)
        updateWatchAndHoldingButtons()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private var liveETFManagers: [FundManagerProfile]?

    private func fetchLiveFundBundle() {
        let targetQuote = bundle.quote
        // 并发复用 ETF 完整基金经理数据源（真实头像、真实履历、主要管理、投资分布与全部在管基金）
        StockDetailService.shared.fetchETFProfile(for: targetQuote) { [weak self] snap in
            guard let self, !snap.managers.isEmpty else { return }
            self.liveETFManagers = snap.managers
            self.bundle.currentManagers = snap.managers
            self.profileSection.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.profileSection.addArrangedSubview(self.buildProfileSummaryCard())
            self.profileSection.addArrangedSubview(self.buildManagersInlineCard())
        }

        MarketService.shared.fetchLiveFundDetailBundle(for: targetQuote) { [weak self] updated in
            guard let self else { return }
            var merged = updated
            if let richMgrs = self.liveETFManagers, !richMgrs.isEmpty {
                merged.currentManagers = richMgrs
            }
            self.bundle = merged
            if !updated.benchmarkHistory.isEmpty {
                self.benchmarkCache["sh000300"] = updated.benchmarkHistory
            }
            self.useTrackingIndex = updated.trackingIndexName != nil && !updated.trackingIndexHistory.isEmpty
            self.inlinePerfUseTrackingIndex = self.useTrackingIndex
            self.heroSubLbl.text = "\(updated.quote.code) ｜ \(updated.fundTypeText) ｜ \(updated.riskLevelText)"
            self.reloadHeroAndDynamicCards()
            self.updateWatchAndHoldingButtons()
            self.rebuildQuickPeriodButtons()
            self.updateLegendTitles()
            self.updatePerfChart()
            self.renderInlinePerfTab()

            // 刷新「基金持仓」「基金档案」与「基金经理」
            self.holdSection.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.holdSection.addArrangedSubview(self.buildHoldingsCard())
            self.renderInlineHoldings()

            self.profileSection.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.profileSection.addArrangedSubview(self.buildProfileSummaryCard())
            self.profileSection.addArrangedSubview(self.buildManagersInlineCard())
        }
    }

    private func reloadHeroAndDynamicCards() {
        heroMetricsSlot.arrangedSubviews.forEach { $0.removeFromSuperview() }
        heroMetricsSlot.addArrangedSubview(buildHeroMetricsCard())

        quotaSlot.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if let q = bundle.dailyQuotaYuan, q > 0 {
            quotaSlot.isHidden = false
            quotaSlot.addArrangedSubview(buildQuotaTrackingCard())
            updateQuotaRemindButton()
        } else {
            quotaSlot.isHidden = true
        }
    }

    @objc private func applyCurrentSkin() {
        let skin = MineHeaderSkinManager.shared.currentSkin()
        topSkinBackdrop.apply(skin: skin)
        heroSkinBackdrop.apply(skin: skin)
    }

    @objc private func handleStoreChanged() {
        updateWatchAndHoldingButtons()
        updateQuotaRemindButton()
    }

    // MARK: - 顶部皮肤固定栏 + 滚动吸顶锚点栏

    private func setupTopSkinBar() {
        topSkinContainer.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.clipsToBounds = true
        view.addSubview(topSkinContainer)

        topSkinBackdrop.alpha = 0
        topSkinBackdrop.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.addSubview(topSkinBackdrop)

        let navRow = UIView()
        navRow.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.addSubview(navRow)

        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)), for: .normal)
        backBtn.tintColor = .white
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.addTarget(self, action: #selector(goBack), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)), for: .normal)
        searchBtn.tintColor = .white
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let stickyName = UILabel()
        stickyName.text = bundle.quote.name
        stickyName.font = .systemFont(ofSize: 14.5, weight: .bold)
        stickyName.textColor = .white
        stickyName.textAlignment = .center

        let stickyCode = UILabel()
        stickyCode.text = bundle.quote.code
        stickyCode.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        stickyCode.textColor = UIColor.white.withAlphaComponent(0.85)
        stickyCode.textAlignment = .center

        stickyTitleStack.axis = .vertical
        stickyTitleStack.alignment = .center
        stickyTitleStack.alpha = 0
        stickyTitleStack.addArrangedSubview(stickyName)
        stickyTitleStack.addArrangedSubview(stickyCode)
        stickyTitleStack.translatesAutoresizingMaskIntoConstraints = false

        navRow.addSubview(backBtn)
        navRow.addSubview(stickyTitleStack)
        navRow.addSubview(searchBtn)

        // 向下滚动才出现的 业绩 / 持仓 / 档案 / 规则 锚点栏
        anchorBar.axis = .horizontal
        anchorBar.distribution = .fillEqually
        anchorBar.alpha = 0
        anchorBar.clipsToBounds = true
        anchorBar.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.addSubview(anchorBar)

        for (idx, title) in ["业绩", "持仓", "档案", "规则"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 15.5, weight: idx == 0 ? .bold : .medium)
            b.setTitleColor(idx == 0 ? .white : UIColor.white.withAlphaComponent(0.75), for: .normal)
            b.tag = idx
            b.addTarget(self, action: #selector(anchorTapped(_:)), for: .touchUpInside)
            anchorButtons.append(b)
            anchorBar.addArrangedSubview(b)
        }

        let anchorH = anchorBar.heightAnchor.constraint(equalToConstant: 0)
        anchorBarHeightConstraint = anchorH

        NSLayoutConstraint.activate([
            topSkinContainer.topAnchor.constraint(equalTo: view.topAnchor),
            topSkinContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topSkinContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            topSkinBackdrop.topAnchor.constraint(equalTo: topSkinContainer.topAnchor),
            topSkinBackdrop.leadingAnchor.constraint(equalTo: topSkinContainer.leadingAnchor),
            topSkinBackdrop.trailingAnchor.constraint(equalTo: topSkinContainer.trailingAnchor),
            topSkinBackdrop.bottomAnchor.constraint(equalTo: topSkinContainer.bottomAnchor),

            navRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            navRow.leadingAnchor.constraint(equalTo: topSkinContainer.leadingAnchor),
            navRow.trailingAnchor.constraint(equalTo: topSkinContainer.trailingAnchor),
            navRow.heightAnchor.constraint(equalToConstant: 44),

            backBtn.leadingAnchor.constraint(equalTo: navRow.leadingAnchor, constant: 12),
            backBtn.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            backBtn.widthAnchor.constraint(equalToConstant: 36),
            backBtn.heightAnchor.constraint(equalToConstant: 36),

            searchBtn.trailingAnchor.constraint(equalTo: navRow.trailingAnchor, constant: -12),
            searchBtn.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            searchBtn.widthAnchor.constraint(equalToConstant: 36),
            searchBtn.heightAnchor.constraint(equalToConstant: 36),

            stickyTitleStack.leadingAnchor.constraint(equalTo: backBtn.trailingAnchor, constant: 8),
            stickyTitleStack.trailingAnchor.constraint(equalTo: searchBtn.leadingAnchor, constant: -8),
            stickyTitleStack.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),

            anchorBar.topAnchor.constraint(equalTo: navRow.bottomAnchor),
            anchorBar.leadingAnchor.constraint(equalTo: topSkinContainer.leadingAnchor),
            anchorBar.trailingAnchor.constraint(equalTo: topSkinContainer.trailingAnchor),
            anchorBar.bottomAnchor.constraint(equalTo: topSkinContainer.bottomAnchor),
            anchorH,
        ])
    }

    // MARK: - 底部固定栏（PK 对比 + 加自选/取消自选 + 主题色「记持仓」）

    private let bottomBar = UIView()

    private func setupBottomBar() {
        bottomBar.backgroundColor = MarketTheme.cardBackground
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let topLine = UIView()
        topLine.backgroundColor = .separator
        topLine.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(topLine)

        let pkBtn = makeBottomIconButton(icon: "arrow.left.arrow.right.square", title: "对比", action: #selector(openCompare))
        bottomWatchBtn.addTarget(self, action: #selector(toggleWatch), for: .touchUpInside)
        bottomWatchBtn.widthAnchor.constraint(equalToConstant: 56).isActive = true

        // 拼合双按钮（对齐图4：左侧浅主题色「持仓」+ 右侧主题色「买入」）
        bottomHoldBtn.backgroundColor = MarketTheme.primarySoftBackground
        bottomHoldBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        bottomHoldBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        bottomHoldBtn.addTarget(self, action: #selector(promptRecordHolding), for: .touchUpInside)

        bottomBuyBtn.setTitle("买入", for: .normal)
        bottomBuyBtn.backgroundColor = MarketTheme.primaryColor
        bottomBuyBtn.setTitleColor(.white, for: .normal)
        bottomBuyBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        bottomBuyBtn.titleLabel?.adjustsFontSizeToFitWidth = true
        bottomBuyBtn.titleLabel?.minimumScaleFactor = 0.8
        bottomBuyBtn.addTarget(self, action: #selector(openBuyChannelSheet), for: .touchUpInside)

        let splitActionPill = UIStackView(arrangedSubviews: [bottomHoldBtn, bottomBuyBtn])
        splitActionPill.axis = .horizontal
        splitActionPill.distribution = .fillEqually
        splitActionPill.spacing = 0
        splitActionPill.layer.cornerRadius = 24
        splitActionPill.clipsToBounds = true
        splitActionPill.heightAnchor.constraint(equalToConstant: 48).isActive = true

        let row = UIStackView(arrangedSubviews: [pkBtn, bottomWatchBtn, splitActionPill])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(row)

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            topLine.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            topLine.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            topLine.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            topLine.heightAnchor.constraint(equalToConstant: 0.5),

            row.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -8),
        ])
    }

    private func makeBottomIconButton(icon: String, title: String, action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: icon)
        config.title = title
        config.imagePlacement = .top
        config.imagePadding = 2
        config.baseForegroundColor = .label
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        btn.configuration = config
        btn.widthAnchor.constraint(equalToConstant: 52).isActive = true
        btn.addTarget(self, action: action, for: .touchUpInside)
        return btn
    }

    // MARK: - 单页连续滚动内容

    private func setupScrollContent() {
        scrollView.delegate = self
        scrollView.bounces = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(scrollView, belowSubview: topSkinContainer)

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(container)

        // 顶部皮肤大头部（随滚动滚走）
        let heroHeader = UIView()
        heroHeader.clipsToBounds = true
        heroHeader.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(heroHeader)

        heroSkinBackdrop.translatesAutoresizingMaskIntoConstraints = false
        heroHeader.addSubview(heroSkinBackdrop)

        heroSubLbl.text = "\(bundle.quote.code) ｜ \(bundle.fundTypeText) ｜ \(bundle.riskLevelText)"
        heroSubLbl.font = .systemFont(ofSize: 12)
        heroSubLbl.textColor = UIColor.white.withAlphaComponent(0.88)
        heroSubLbl.setContentHuggingPriority(.required, for: .vertical)

        let nameLbl = UILabel()
        nameLbl.text = bundle.quote.name
        nameLbl.font = .systemFont(ofSize: 20, weight: .bold)
        nameLbl.textColor = .white
        nameLbl.numberOfLines = 2
        nameLbl.setContentHuggingPriority(.required, for: .vertical)

        let heroTextStack = UIStackView(arrangedSubviews: [heroSubLbl, nameLbl])
        heroTextStack.axis = .vertical
        heroTextStack.spacing = 6
        heroTextStack.translatesAutoresizingMaskIntoConstraints = false
        heroHeader.addSubview(heroTextStack)

        mainStack.axis = .vertical
        mainStack.spacing = 12
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(mainStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            container.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            container.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),

            heroHeader.topAnchor.constraint(equalTo: container.topAnchor),
            heroHeader.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            heroHeader.trailingAnchor.constraint(equalTo: container.trailingAnchor),

            heroSkinBackdrop.topAnchor.constraint(equalTo: heroHeader.topAnchor),
            heroSkinBackdrop.leadingAnchor.constraint(equalTo: heroHeader.leadingAnchor),
            heroSkinBackdrop.trailingAnchor.constraint(equalTo: heroHeader.trailingAnchor),
            heroSkinBackdrop.bottomAnchor.constraint(equalTo: heroHeader.bottomAnchor),

            heroTextStack.topAnchor.constraint(equalTo: heroHeader.topAnchor, constant: (view.window?.safeAreaInsets.top ?? 54) + 50),
            heroTextStack.leadingAnchor.constraint(equalTo: heroHeader.leadingAnchor, constant: 16),
            heroTextStack.trailingAnchor.constraint(equalTo: heroHeader.trailingAnchor, constant: -16),
            heroTextStack.bottomAnchor.constraint(equalTo: heroHeader.bottomAnchor, constant: -34),

            mainStack.topAnchor.constraint(equalTo: heroHeader.bottomAnchor, constant: -20),
            mainStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            mainStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
            mainStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24),
        ])

        // 核心收益指标卡（内嵌关联板块，对齐图2）
        heroMetricsSlot.axis = .vertical
        mainStack.addArrangedSubview(heroMetricsSlot)

        // 1. 业绩区
        perfSection.axis = .vertical
        perfSection.spacing = 12
        quotaSlot.axis = .vertical
        quotaSlot.isHidden = true
        perfSection.addArrangedSubview(quotaSlot)
        perfSection.addArrangedSubview(buildPerformanceChartCard())
        perfSection.addArrangedSubview(buildInlinePerf4TabCard())
        mainStack.addArrangedSubview(perfSection)

        reloadHeroAndDynamicCards()

        // 2. 持仓区（单卡片对齐截图）
        holdSection.axis = .vertical
        holdSection.spacing = 12
        holdSection.addArrangedSubview(buildHoldingsCard())
        mainStack.addArrangedSubview(holdSection)

        // 3. 档案 & 基金经理区
        profileSection.axis = .vertical
        profileSection.spacing = 12
        profileSection.addArrangedSubview(buildProfileSummaryCard())
        profileSection.addArrangedSubview(buildManagersInlineCard())
        mainStack.addArrangedSubview(profileSection)

        // 4. 交易规则区
        rulesSection.axis = .vertical
        rulesSection.spacing = 12
        rulesSection.addArrangedSubview(buildRulesSummaryCard())
        mainStack.addArrangedSubview(rulesSection)
    }

    private func buildHeroMetricsCard() -> UIView {
        let card = makeCard()
        let vStack = UIStackView()
        vStack.axis = .vertical
        vStack.spacing = 0
        vStack.translatesAutoresizingMaskIntoConstraints = false

        let metricsWrap = UIView()
        metricsWrap.translatesAutoresizingMaskIntoConstraints = false

        if bundle.isNewFundWithinOneYear {
            let row = UIStackView(arrangedSubviews: [
                makeClickableMetric(
                    val: MarketTheme.formatPercent(bundle.sinceInceptionPct),
                    lbl: "成立来涨跌幅",
                    color: MarketTheme.changeColor(for: bundle.sinceInceptionPct),
                    isPrimary: true
                ) { [weak self] in self?.openFundHistory(initialTab: 0) },
                makeClickableMetric(
                    val: MarketTheme.formatPercent(bundle.quote.changePercent),
                    lbl: "日涨跌幅",
                    color: MarketTheme.changeColor(for: bundle.quote.changePercent)
                ) { [weak self] in self?.openFundHistory(initialTab: 1) },
                makeClickableMetric(
                    val: bundle.quote.formattedPrice,
                    lbl: "净值 \(bundle.navDateText)",
                    color: .label
                ) { [weak self] in self?.openFundHistory(initialTab: 1) },
            ])
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.translatesAutoresizingMaskIntoConstraints = false
            metricsWrap.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: metricsWrap.topAnchor, constant: 18),
                row.leadingAnchor.constraint(equalTo: metricsWrap.leadingAnchor, constant: 14),
                row.trailingAnchor.constraint(equalTo: metricsWrap.trailingAnchor, constant: -14),
                row.bottomAnchor.constraint(equalTo: metricsWrap.bottomAnchor, constant: -16),
            ])
            vStack.addArrangedSubview(metricsWrap)

            // 成立1年内新发售提示
            let hintWrap = UIView()
            let sep = UIView()
            sep.backgroundColor = UIColor.separator.withAlphaComponent(0.32)
            sep.translatesAutoresizingMaskIntoConstraints = false
            let hint = UILabel()
            hint.text = "本基金为成立1年内的新发售基金"
            hint.font = .systemFont(ofSize: 12, weight: .regular)
            hint.textColor = .tertiaryLabel
            hint.translatesAutoresizingMaskIntoConstraints = false
            hintWrap.addSubview(sep)
            hintWrap.addSubview(hint)
            NSLayoutConstraint.activate([
                sep.topAnchor.constraint(equalTo: hintWrap.topAnchor),
                sep.leadingAnchor.constraint(equalTo: hintWrap.leadingAnchor, constant: 14),
                sep.trailingAnchor.constraint(equalTo: hintWrap.trailingAnchor, constant: -14),
                sep.heightAnchor.constraint(equalToConstant: 0.5),
                hint.topAnchor.constraint(equalTo: sep.bottomAnchor, constant: 10),
                hint.leadingAnchor.constraint(equalTo: hintWrap.leadingAnchor, constant: 14),
                hint.trailingAnchor.constraint(equalTo: hintWrap.trailingAnchor, constant: -14),
                hint.bottomAnchor.constraint(equalTo: hintWrap.bottomAnchor, constant: -12),
            ])
            vStack.addArrangedSubview(hintWrap)
        } else {
            let secondValText = bundle.hasThreeYearReturn
                ? MarketTheme.formatPercent(bundle.threeYearPct)
                : MarketTheme.formatPercent(bundle.sinceInceptionPct)
            let secondLabel = bundle.hasThreeYearReturn ? "近3年涨跌幅" : "成立来涨跌幅"
            let secondColor = bundle.hasThreeYearReturn
                ? MarketTheme.changeColor(for: bundle.threeYearPct)
                : MarketTheme.changeColor(for: bundle.sinceInceptionPct)
            let row = UIStackView(arrangedSubviews: [
                makeClickableMetric(val: MarketTheme.formatPercent(bundle.oneYearPct), lbl: "近1年涨跌幅", color: MarketTheme.changeColor(for: bundle.oneYearPct), isPrimary: true) { [weak self] in
                    self?.openFundHistory(initialTab: 0)
                },
                makeClickableMetric(val: secondValText, lbl: secondLabel, color: secondColor) { [weak self] in
                    self?.openFundHistory(initialTab: 0)
                },
                makeClickableMetric(val: MarketTheme.formatPercent(bundle.quote.changePercent), lbl: "日涨跌幅", color: MarketTheme.changeColor(for: bundle.quote.changePercent)) { [weak self] in
                    self?.openFundHistory(initialTab: 1)
                },
                makeClickableMetric(val: bundle.quote.formattedPrice, lbl: "净值 \(bundle.navDateText)", color: .label) { [weak self] in
                    self?.openFundHistory(initialTab: 1)
                },
            ])
            row.axis = .horizontal
            row.distribution = .equalSpacing
            row.alignment = .bottom
            row.translatesAutoresizingMaskIntoConstraints = false
            metricsWrap.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: metricsWrap.topAnchor, constant: 20),
                row.leadingAnchor.constraint(equalTo: metricsWrap.leadingAnchor, constant: 16),
                row.trailingAnchor.constraint(equalTo: metricsWrap.trailingAnchor, constant: -16),
                row.bottomAnchor.constraint(equalTo: metricsWrap.bottomAnchor, constant: -18),
            ])
            vStack.addArrangedSubview(metricsWrap)
        }

        // 若有关联板块，合入同一卡片底部并用非通栏细线分隔（对齐图2）
        if let sectorName = bundle.relatedSectorName, let sectorQuote = bundle.relatedSectorQuote {
            let secCtrl = UIControl()
            let sep = UIView()
            sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
            sep.translatesAutoresizingMaskIntoConstraints = false

            let prefixLbl = UILabel()
            prefixLbl.text = "关联板块"
            prefixLbl.font = .systemFont(ofSize: 13.5, weight: .regular)
            prefixLbl.textColor = .secondaryLabel

            let nameLbl = UILabel()
            nameLbl.text = sectorName
            nameLbl.font = .systemFont(ofSize: 14.5, weight: .semibold)
            nameLbl.textColor = .label

            let pctLbl = UILabel()
            let hasLiveSectorQuote = sectorQuote.price > 0 || sectorQuote.changePercent != 0
            pctLbl.text = hasLiveSectorQuote ? MarketTheme.formatPercent(sectorQuote.changePercent) : ""
            pctLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
            pctLbl.textColor = MarketTheme.changeColor(for: sectorQuote.changePercent)
            pctLbl.isHidden = !hasLiveSectorQuote

            let arrow = makeStandardChevron()

            let row = UIStackView(arrangedSubviews: [prefixLbl, nameLbl, pctLbl, UIView(), arrow])
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 8
            row.isUserInteractionEnabled = false
            row.translatesAutoresizingMaskIntoConstraints = false

            secCtrl.addSubview(sep)
            secCtrl.addSubview(row)
            NSLayoutConstraint.activate([
                sep.topAnchor.constraint(equalTo: secCtrl.topAnchor),
                sep.leadingAnchor.constraint(equalTo: secCtrl.leadingAnchor, constant: 14),
                sep.trailingAnchor.constraint(equalTo: secCtrl.trailingAnchor, constant: -14),
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                row.topAnchor.constraint(equalTo: sep.bottomAnchor, constant: 13),
                row.leadingAnchor.constraint(equalTo: secCtrl.leadingAnchor, constant: 14),
                row.trailingAnchor.constraint(equalTo: secCtrl.trailingAnchor, constant: -14),
                row.bottomAnchor.constraint(equalTo: secCtrl.bottomAnchor, constant: -13),
            ])
            secCtrl.addAction(UIAction { [weak self] _ in
                let vc = MarketStockDetailViewController(quote: sectorQuote)
                vc.hidesBottomBarWhenPushed = true
                self?.navigationController?.pushViewController(vc, animated: true)
            }, for: .touchUpInside)
            vStack.addArrangedSubview(secCtrl)
        }

        card.addSubview(vStack)
        pin(vStack, in: card, inset: 0)
        return card
    }

    private func makeClickableMetric(val: String, lbl: String, color: UIColor, isPrimary: Bool = false, action: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let v = UILabel()
        v.text = val
        v.font = .monospacedDigitSystemFont(ofSize: isPrimary ? 21 : 15.5, weight: .bold)
        v.textColor = color
        v.adjustsFontSizeToFitWidth = true
        v.minimumScaleFactor = 0.78
        let l = UILabel()
        l.text = lbl
        l.font = .systemFont(ofSize: 11.5)
        l.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [v, l])
        s.axis = .vertical
        s.spacing = 4
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        NSLayoutConstraint.activate([
            s.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 2),
            s.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -2),
            s.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -2),
            s.topAnchor.constraint(greaterThanOrEqualTo: ctrl.topAnchor, constant: 2),
        ])
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    // MARK: - 额度追踪卡片 + 变动提醒底窗

    private func buildQuotaTrackingCard() -> UIView {
        let card = makeCard()
        let titleLbl = UILabel()
        titleLbl.text = "额度追踪"
        titleLbl.font = .systemFont(ofSize: 15, weight: .bold)

        quotaRemindButton.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        quotaRemindButton.layer.cornerRadius = 12
        quotaRemindButton.applyContentInsets(UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10))
        quotaRemindButton.addTarget(self, action: #selector(quotaRemindTapped), for: .touchUpInside)

        let head = UIStackView(arrangedSubviews: [titleLbl, quotaRemindButton, UIView()])
        head.axis = .horizontal
        head.alignment = .center
        head.spacing = 8

        let quota = bundle.dailyQuotaYuan ?? 0
        let desc = NSMutableAttributedString(
            string: quota > 0 ? "单日限额 " : "申购状态 ",
            attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel]
        )
        desc.append(NSAttributedString(
            string: quota > 0 ? "\(quota) 元" : "暂停申购",
            attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 15.5, weight: .bold), .foregroundColor: MarketTheme.upColor]
        ))
        let descLbl = UILabel()
        descLbl.attributedText = desc

        let s = UIStackView(arrangedSubviews: [head, descLbl])
        s.axis = .vertical
        s.spacing = 8
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func updateQuotaRemindButton() {
        let enabled = MarketStore.shared.isQuotaRemindEnabled(for: bundle.quote.id)
        var cfg = UIButton.Configuration.plain()
        cfg.image = UIImage(
            systemName: enabled ? "bell.fill" : "bell",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .regular)
        )
        cfg.title = enabled ? "已开提醒" : "变动提醒"
        cfg.imagePadding = 5
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        cfg.baseForegroundColor = enabled ? MarketTheme.primaryColor : .secondaryLabel
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 12, weight: .medium)
            return out
        }
        quotaRemindButton.configuration = cfg
        quotaRemindButton.layer.cornerRadius = 14
        quotaRemindButton.clipsToBounds = true
        quotaRemindButton.backgroundColor = enabled
            ? MarketTheme.primarySoftBackground
            : UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor(white: 0.96, alpha: 1) }
    }

    @objc private func quotaRemindTapped() {
        if MarketStore.shared.isQuotaRemindEnabled(for: bundle.quote.id) {
            MarketStore.shared.setQuotaRemindEnabled(false, fund: bundle.quote, quotaYuan: bundle.dailyQuotaYuan)
            return
        }
        let sheet = FundQuotaRemindSheetViewController(fund: bundle.quote, quotaYuan: bundle.dailyQuotaYuan)
        sheet.modalPresentationStyle = .overFullScreen
        sheet.modalTransitionStyle = .crossDissolve
        present(sheet, animated: true)
    }

    // MARK: - 业绩走势 / 回撤修复图卡片

    private func buildPerformanceChartCard() -> UIView {
        let card = makeCard()
        card.clipsToBounds = true

        // 顶部文件夹式 Tab 栏（极淡偏白顶条 + 选中白底圆角标签带微阴影 + 右侧横屏旋转按钮）
        let headerBar = UIView()
        headerBar.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.04) : UIColor(red: 0.982, green: 0.985, blue: 0.992, alpha: 1) }
        headerBar.translatesAutoresizingMaskIntoConstraints = false

        perfModeTabButtons.removeAll()
        let tabsRow = UIStackView()
        tabsRow.axis = .horizontal
        tabsRow.alignment = .fill
        tabsRow.spacing = 0
        tabsRow.translatesAutoresizingMaskIntoConstraints = false
        for (idx, title) in ["业绩走势", "回撤修复"].enumerated() {
            let btn = UIButton(type: .custom)
            btn.setTitle(title, for: .normal)
            btn.tag = idx
            btn.layer.cornerRadius = 12
            btn.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            btn.layer.shadowColor = UIColor.black.cgColor
            btn.layer.shadowRadius = 6
            btn.layer.shadowOffset = CGSize(width: 0, height: -1)
            btn.applyContentInsets(UIEdgeInsets(top: 12, left: 22, bottom: 10, right: 22))
            btn.addAction(UIAction { [weak self] _ in
                self?.switchChartMode(idx)
            }, for: .touchUpInside)
            perfModeTabButtons.append(btn)
            tabsRow.addArrangedSubview(btn)
        }

        let rotateBtn = UIButton(type: .system)
        rotateBtn.setImage(
            UIImage(systemName: "rectangle.portrait.rotate", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular)),
            for: .normal
        )
        rotateBtn.tintColor = .tertiaryLabel
        rotateBtn.translatesAutoresizingMaskIntoConstraints = false
        rotateBtn.addTarget(self, action: #selector(openLandscapeChart), for: .touchUpInside)

        headerBar.addSubview(tabsRow)
        headerBar.addSubview(rotateBtn)
        NSLayoutConstraint.activate([
            headerBar.heightAnchor.constraint(equalToConstant: 44),
            tabsRow.topAnchor.constraint(equalTo: headerBar.topAnchor),
            tabsRow.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            tabsRow.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),
            rotateBtn.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -10),
            rotateBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            rotateBtn.widthAnchor.constraint(equalToConstant: 32),
            rotateBtn.heightAnchor.constraint(equalToConstant: 32),
        ])
        updateChartModeTabsStyle()

        // 顶部图例（小圆角矩形色块 + 居中对齐，无背景无多余日期行，对齐图7/图13/图14）
        let col1 = makeRectLegendCol(title: "本基金", rectColor: MarketTheme.primaryColor, valLabel: perfMainValLbl)

        // 中列：跟踪指数 / 同类平均（有跟踪指数时显示下拉箭头并支持切换，无则仅显示「同类平均」无箭头）
        let peerRect = makeLegendRect(color: .systemTeal)
        perfPeerTitleLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        perfPeerTitleLbl.textColor = .label
        perfPeerArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        perfPeerArrow.tintColor = .secondaryLabel
        let peerTop = UIStackView(arrangedSubviews: [peerRect, perfPeerTitleLbl, perfPeerArrow])
        peerTop.axis = .horizontal
        peerTop.alignment = .center
        peerTop.spacing = 4
        perfPeerValLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        let col2Stack = UIStackView(arrangedSubviews: [peerTop, perfPeerValLbl])
        col2Stack.axis = .vertical
        col2Stack.alignment = .center
        col2Stack.spacing = 3
        col2Stack.isUserInteractionEnabled = false
        col2Stack.translatesAutoresizingMaskIntoConstraints = false
        perfPeerCtrl.addSubview(col2Stack)
        pin(col2Stack, in: perfPeerCtrl, inset: 0)
        perfPeerCtrl.addTarget(self, action: #selector(openPeerDropdown), for: .touchUpInside)

        // 右列：沪深300 自定义窄下拉菜单（对齐图14）
        let benchRect = makeLegendRect(color: .systemGray3)
        perfBenchNameLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        perfBenchNameLbl.textColor = .label
        perfBenchArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        perfBenchArrow.tintColor = .secondaryLabel
        let benchTop = UIStackView(arrangedSubviews: [benchRect, perfBenchNameLbl, perfBenchArrow])
        benchTop.axis = .horizontal
        benchTop.alignment = .center
        benchTop.spacing = 4
        perfBenchValLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        let col3Stack = UIStackView(arrangedSubviews: [benchTop, perfBenchValLbl])
        col3Stack.axis = .vertical
        col3Stack.alignment = .center
        col3Stack.spacing = 3
        col3Stack.isUserInteractionEnabled = false
        col3Stack.translatesAutoresizingMaskIntoConstraints = false
        perfBenchCtrl.addSubview(col3Stack)
        pin(col3Stack, in: perfBenchCtrl, inset: 0)
        perfBenchCtrl.addTarget(self, action: #selector(openBenchmarkDropdown), for: .touchUpInside)

        let legendRow = UIStackView(arrangedSubviews: [col1, perfPeerCtrl, perfBenchCtrl])
        legendRow.axis = .horizontal
        legendRow.distribution = .fillEqually
        legendRow.alignment = .center
        legendRow.spacing = 4
        legendRow.translatesAutoresizingMaskIntoConstraints = false

        perfLegendBox.backgroundColor = .clear
        perfLegendBox.addSubview(legendRow)
        NSLayoutConstraint.activate([
            legendRow.topAnchor.constraint(equalTo: perfLegendBox.topAnchor, constant: 6),
            legendRow.leadingAnchor.constraint(equalTo: perfLegendBox.leadingAnchor),
            legendRow.trailingAnchor.constraint(equalTo: perfLegendBox.trailingAnchor),
            legendRow.bottomAnchor.constraint(equalTo: perfLegendBox.bottomAnchor, constant: -2),
        ])
        updateLegendTitles()

        // 回撤修复顶部指标（标题更大、下方数值比标题略小，居中靠紧对齐图8）
        drawdownHeaderStack.axis = .horizontal
        drawdownHeaderStack.distribution = .fill
        drawdownHeaderStack.alignment = .center
        drawdownHeaderStack.spacing = 42
        drawdownHeaderStack.isHidden = true
        drawdownMaxValLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        drawdownMaxValLbl.textColor = .label
        drawdownRecValLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        drawdownRecValLbl.textColor = .label
        let ddLeftSpacer = UIView()
        let ddRightSpacer = UIView()
        drawdownHeaderStack.addArrangedSubview(ddLeftSpacer)
        drawdownHeaderStack.addArrangedSubview(makeDrawdownKV(rectColor: MarketTheme.downColor.withAlphaComponent(0.55), title: "最大回撤", valLabel: drawdownMaxValLbl))
        drawdownHeaderStack.addArrangedSubview(makeDrawdownKV(rectColor: MarketTheme.upColor.withAlphaComponent(0.22), title: "最大回撤修复天数", valLabel: drawdownRecValLbl))
        drawdownHeaderStack.addArrangedSubview(ddRightSpacer)
        ddLeftSpacer.widthAnchor.constraint(equalTo: ddRightSpacer.widthAnchor).isActive = true

        perfChartView.points = bundle.perfSeries
        perfChartView.maxDrawdownPct = bundle.maxDrawdownPct
        perfChartView.translatesAutoresizingMaskIntoConstraints = false
        perfChartView.heightAnchor.constraint(equalToConstant: 180).isActive = true
        perfChartView.onCrosshairChanged = { [weak self] pt in
            self?.updatePerfLegend(for: pt)
        }

        // 周期快捷栏（支持左右滑动，包含全部周期选项）+ 右侧浅淡 ⌄ 圆圈按钮
        let periodRow = UIStackView()
        periodRow.axis = .horizontal
        periodRow.spacing = 6
        periodRow.alignment = .center

        periodScrollView.showsHorizontalScrollIndicator = false
        periodScrollView.alwaysBounceHorizontal = true
        periodScrollView.translatesAutoresizingMaskIntoConstraints = false
        periodScrollView.heightAnchor.constraint(equalToConstant: 30).isActive = true

        quickPeriodStack.axis = .horizontal
        quickPeriodStack.spacing = 6
        quickPeriodStack.alignment = .center
        quickPeriodStack.translatesAutoresizingMaskIntoConstraints = false
        periodScrollView.addSubview(quickPeriodStack)
        NSLayoutConstraint.activate([
            quickPeriodStack.topAnchor.constraint(equalTo: periodScrollView.contentLayoutGuide.topAnchor),
            quickPeriodStack.leadingAnchor.constraint(equalTo: periodScrollView.contentLayoutGuide.leadingAnchor),
            quickPeriodStack.trailingAnchor.constraint(equalTo: periodScrollView.contentLayoutGuide.trailingAnchor),
            quickPeriodStack.bottomAnchor.constraint(equalTo: periodScrollView.contentLayoutGuide.bottomAnchor),
            quickPeriodStack.heightAnchor.constraint(equalTo: periodScrollView.frameLayoutGuide.heightAnchor),
        ])
        rebuildQuickPeriodButtons()

        let morePeriodBtn = UIButton(type: .system)
        morePeriodBtn.setImage(UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)), for: .normal)
        morePeriodBtn.tintColor = UIColor.tertiaryLabel.withAlphaComponent(0.75)
        morePeriodBtn.backgroundColor = MarketTheme.cardBackground
        morePeriodBtn.layer.cornerRadius = 14
        morePeriodBtn.layer.borderWidth = 0.6
        morePeriodBtn.layer.borderColor = UIColor.separator.withAlphaComponent(0.26).cgColor
        morePeriodBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        morePeriodBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        morePeriodBtn.addTarget(self, action: #selector(openPeriodSheet), for: .touchUpInside)

        periodRow.addArrangedSubview(periodScrollView)
        periodRow.addArrangedSubview(morePeriodBtn)

        let bodyStack = UIStackView(arrangedSubviews: [perfLegendBox, drawdownHeaderStack, perfChartView, periodRow])
        bodyStack.axis = .vertical
        bodyStack.spacing = 10
        bodyStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(headerBar)
        card.addSubview(bodyStack)
        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: card.topAnchor),
            headerBar.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: card.trailingAnchor),

            bodyStack.topAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: 10),
            bodyStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            bodyStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            bodyStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        return card
    }

    private func makeLegendRect(color: UIColor) -> UIView {
        let v = UIView()
        v.backgroundColor = color
        v.layer.cornerRadius = 1.75
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 10).isActive = true
        v.heightAnchor.constraint(equalToConstant: 3.5).isActive = true
        return v
    }

    private func makeRectLegendCol(title: String, rectColor: UIColor, valLabel: UILabel) -> UIView {
        let rect = makeLegendRect(color: rectColor)
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 12.5, weight: .regular)
        t.textColor = .label
        let top = UIStackView(arrangedSubviews: [rect, t])
        top.axis = .horizontal
        top.alignment = .center
        top.spacing = 4
        valLabel.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        let s = UIStackView(arrangedSubviews: [top, valLabel])
        s.axis = .vertical
        s.alignment = .center
        s.spacing = 3
        return s
    }

    private func updateLegendTitles() {
        let hasTrack = bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty
        if hasTrack {
            perfPeerTitleLbl.text = useTrackingIndex ? "跟踪指数" : "同类平均"
            perfPeerArrow.isHidden = false
            perfPeerCtrl.isUserInteractionEnabled = true
        } else {
            perfPeerTitleLbl.text = "同类平均"
            perfPeerArrow.isHidden = true
            perfPeerCtrl.isUserInteractionEnabled = false
        }
        perfBenchNameLbl.text = benchmarkOptions[benchmarkIndex].name
    }

    private func makeSimpleKV(_ k: String, _ v: String) -> UIView {
        let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 11); kl.textColor = .secondaryLabel
        let vl = UILabel(); vl.text = v; vl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        let s = UIStackView(arrangedSubviews: [kl, vl])
        s.axis = .vertical
        s.spacing = 3
        return s
    }

    private func makeDrawdownKV(rectColor: UIColor, title: String, valLabel: UILabel) -> UIView {
        let dot = UIView()
        dot.backgroundColor = rectColor
        dot.layer.cornerRadius = 1.5
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 3.5).isActive = true
        let kl = UILabel()
        kl.text = title
        kl.font = .systemFont(ofSize: 14, weight: .medium)
        kl.textColor = .secondaryLabel
        let top = UIStackView(arrangedSubviews: [dot, kl])
        top.axis = .horizontal
        top.alignment = .center
        top.spacing = 5
        let s = UIStackView(arrangedSubviews: [top, valLabel])
        s.axis = .vertical
        s.alignment = .center
        s.spacing = 4
        return s
    }

    private func switchChartMode(_ idx: Int) {
        chartModeIndex = idx
        updateChartModeTabsStyle()
        let isDD = idx == 1
        perfLegendBox.isHidden = isDD
        drawdownHeaderStack.isHidden = !isDD
        perfChartView.isDrawdownMode = isDD
    }

    private func updateChartModeTabsStyle() {
        for b in perfModeTabButtons {
            let active = b.tag == chartModeIndex
            b.backgroundColor = active ? MarketTheme.cardBackground : .clear
            b.layer.shadowOpacity = active ? 0.05 : 0
            b.titleLabel?.font = .systemFont(ofSize: 15.5, weight: active ? .bold : .regular)
            b.setTitleColor(active ? .label : .secondaryLabel, for: .normal)
        }
    }

    @objc private func openPeerDropdown() {
        guard let trackName = bundle.trackingIndexName, !bundle.trackingIndexHistory.isEmpty else { return }
        perfPeerArrow.image = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        let options: [(String, Bool)] = [
            ("跟踪指数: \(trackName)", useTrackingIndex),
            ("同类平均: \(bundle.fundTypeText)基金平均", !useTrackingIndex),
        ]
        presentCustomDropdown(anchor: perfPeerCtrl, width: 220, items: options, onDismiss: { [weak self] in
            self?.perfPeerArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        }) { [weak self] pickedIdx in
            guard let self else { return }
            self.useTrackingIndex = (pickedIdx == 0)
            self.updateLegendTitles()
            self.updatePerfChart()
        }
    }

    @objc private func openBenchmarkDropdown() {
        perfBenchArrow.image = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        let options: [(String, Bool)] = benchmarkOptions.enumerated().map { ($0.element.name, $0.offset == benchmarkIndex) }
        presentCustomDropdown(anchor: perfBenchCtrl, width: 106, items: options, onDismiss: { [weak self] in
            self?.perfBenchArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        }) { [weak self] pickedIdx in
            guard let self else { return }
            self.benchmarkIndex = pickedIdx
            self.updateLegendTitles()
            let sym = self.benchmarkOptions[pickedIdx].symbol
            if self.benchmarkCache[sym] != nil {
                self.updatePerfChart()
            } else {
                MarketService.shared.fetchIndexDailyHistory(symbol: sym) { [weak self] map in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        if !map.isEmpty {
                            self.benchmarkCache[sym] = map
                        }
                        self.updatePerfChart()
                    }
                }
            }
        }
    }

    /// 自定义浮层下拉框（对齐图13、图14：白底圆角轻阴影，点击外部自动收起）
    private func presentCustomDropdown(
        anchor: UIView,
        width: CGFloat,
        items: [(title: String, selected: Bool)],
        onDismiss: @escaping () -> Void,
        onSelect: @escaping (Int) -> Void
    ) {
        activeDropdownOverlay?.removeFromSuperview()
        let overlay = UIControl(frame: view.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        view.addSubview(overlay)
        activeDropdownOverlay = overlay

        let close: () -> Void = { [weak self, weak overlay] in
            overlay?.removeFromSuperview()
            if self?.activeDropdownOverlay === overlay {
                self?.activeDropdownOverlay = nil
            }
            onDismiss()
        }
        overlay.addAction(UIAction { _ in close() }, for: .touchUpInside)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 10
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.12
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)
        card.layer.borderWidth = 0.5
        card.layer.borderColor = UIColor.separator.withAlphaComponent(0.3).cgColor

        let anchorRect = anchor.convert(anchor.bounds, to: view)
        let x = min(view.bounds.width - width - 16, max(16, anchorRect.midX - width / 2))
        let y = anchorRect.maxY + 6
        let rowH: CGFloat = 42
        card.frame = CGRect(x: x, y: y, width: width, height: CGFloat(items.count) * rowH)
        overlay.addSubview(card)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.frame = card.bounds
        stack.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        card.addSubview(stack)

        for (i, item) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(item.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: item.selected ? .semibold : .regular)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.setTitleColor(item.selected ? MarketTheme.primaryColor : .label, for: .normal)
            btn.contentHorizontalAlignment = width > 140 ? .left : .center
            btn.applyContentInsets(UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
            btn.heightAnchor.constraint(equalToConstant: rowH).isActive = true
            btn.addAction(UIAction { _ in
                close()
                onSelect(i)
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)

            if i < items.count - 1 {
                let sepWrap = UIView()
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
                sep.translatesAutoresizingMaskIntoConstraints = false
                sepWrap.addSubview(sep)
                NSLayoutConstraint.activate([
                    sepWrap.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                    sep.topAnchor.constraint(equalTo: sepWrap.topAnchor),
                    sep.bottomAnchor.constraint(equalTo: sepWrap.bottomAnchor),
                    sep.leadingAnchor.constraint(equalTo: sepWrap.leadingAnchor, constant: 12),
                    sep.trailingAnchor.constraint(equalTo: sepWrap.trailingAnchor, constant: -12),
                ])
                stack.addArrangedSubview(sepWrap)
            }
        }
    }

    @objc private func openLandscapeChart() {
        let vc = FundPerformanceLandscapeViewController(
            bundle: bundle,
            allPeriods: dynamicAllPeriods,
            selectedPeriod: selectedPeriod,
            benchmarkOptions: benchmarkOptions,
            benchmarkIndex: benchmarkIndex,
            useTrackingIndex: useTrackingIndex,
            benchmarkCache: benchmarkCache
        ) { [weak self] pickedPeriod, pickedBench, pickedTrack, updatedCache in
            guard let self else { return }
            self.selectedPeriod = pickedPeriod
            self.benchmarkIndex = pickedBench
            self.useTrackingIndex = pickedTrack
            self.benchmarkCache = updatedCache
            self.updateLegendTitles()
            self.updatePerfChart()
        }
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    private func rebuildQuickPeriodButtons() {
        quickPeriodStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        quickPeriodButtons.removeAll()
        quickPeriodKeys.removeAll()
        for p in dynamicAllPeriods {
            let shortTitle = p.components(separatedBy: "(").first ?? p
            let b = UIButton(type: .system)
            b.setTitle(shortTitle, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
            b.layer.cornerRadius = 14
            b.applyContentInsets(UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
            b.heightAnchor.constraint(equalToConstant: 28).isActive = true
            b.setContentHuggingPriority(.required, for: .horizontal)
            b.setContentCompressionResistancePriority(.required, for: .horizontal)
            b.addAction(UIAction { [weak self] _ in
                self?.applyPeriod(p)
            }, for: .touchUpInside)
            quickPeriodButtons.append(b)
            quickPeriodKeys.append(p)
            quickPeriodStack.addArrangedSubview(b)
        }
    }

    private func applyPeriod(_ p: String) {
        selectedPeriod = p
        updatePerfChart()
    }

    private func updatePerfChart() {
        let cleanKey = selectedPeriod.components(separatedBy: "(").first ?? selectedPeriod
        for (i, b) in quickPeriodButtons.enumerated() {
            let key = quickPeriodKeys[i].components(separatedBy: "(").first ?? quickPeriodKeys[i]
            let on = quickPeriodKeys[i] == selectedPeriod || key == cleanKey
            b.backgroundColor = on ? MarketTheme.primarySoftBackground : .clear
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
            if on {
                periodScrollView.scrollRectToVisible(b.frame.insetBy(dx: -16, dy: 0), animated: true)
            }
        }

        let benchSym = benchmarkOptions[benchmarkIndex].symbol
        let benchMap = benchmarkCache[benchSym] ?? bundle.benchmarkHistory
        let series: [FundPerfPoint]
        if bundle.fullNavHistory.count >= 2 {
            series = MarketService.buildAlignedFundPerfSeries(
                navHistory: bundle.fullNavHistory,
                trackingMap: bundle.trackingIndexHistory,
                peerMap: bundle.peerAvgHistory,
                benchmarkMap: benchMap,
                periodKey: selectedPeriod,
                useTrackingIndex: useTrackingIndex && !bundle.trackingIndexHistory.isEmpty,
                managerStartDate: bundle.currentManagerFundStartDate
            )
        } else {
            series = bundle.perfSeries
        }
        currentRenderedSeries = series
        perfChartView.periodScale = 1.0
        perfChartView.benchmarkShift = 0.0
        perfChartView.points = series
        let dd = FundPerformanceChartView.computeMaxDrawdown(from: series)
        perfChartView.maxDrawdownPct = dd.maxDrawdownPct
        drawdownMaxValLbl.text = String(format: "%.2f%%", dd.maxDrawdownPct)
        drawdownRecValLbl.text = dd.recoveryDays.map { "\($0)天" } ?? "暂未修复"
        updatePerfLegend(for: nil)
    }

    private func updatePerfLegend(for point: FundPerfPoint?) {
        let active: FundPerfPoint
        if let point {
            active = point
        } else {
            active = currentRenderedSeries.last ?? bundle.perfSeries.last ?? FundPerfPoint(date: "", fundReturn: 0, peerReturn: 0, benchmarkReturn: 0)
        }
        perfMainValLbl.text = MarketTheme.formatPercent(active.fundReturn)
        perfMainValLbl.textColor = MarketTheme.changeColor(for: active.fundReturn)
        perfPeerValLbl.text = MarketTheme.formatPercent(active.peerReturn)
        perfPeerValLbl.textColor = MarketTheme.changeColor(for: active.peerReturn)
        perfBenchValLbl.text = MarketTheme.formatPercent(active.benchmarkReturn)
        perfBenchValLbl.textColor = MarketTheme.changeColor(for: active.benchmarkReturn)
    }

    @objc private func openPeriodSheet() {
        let sheet = FundPeriodPickerSheetViewController(periods: dynamicAllPeriods, selected: selectedPeriod) { [weak self] picked in
            self?.applyPeriod(picked)
        }
        sheet.modalPresentationStyle = .overFullScreen
        sheet.modalTransitionStyle = .crossDissolve
        present(sheet, animated: true)
    }

    // MARK: - 内联 4-Tab 业绩卡（与业绩走势一致的文件夹式 Tab 顶条 + 细淡右侧箭头 + 跟踪指数/同类均值切换）

    private func buildInlinePerf4TabCard() -> UIView {
        let card = makeCard()
        card.clipsToBounds = true

        let headerBar = UIView()
        headerBar.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.04) : UIColor(red: 0.982, green: 0.985, blue: 0.992, alpha: 1) }
        headerBar.translatesAutoresizingMaskIntoConstraints = false

        inlinePerfTabControls.removeAll()
        let tabsRow = UIStackView()
        tabsRow.axis = .horizontal
        tabsRow.alignment = .fill
        tabsRow.spacing = 0
        tabsRow.translatesAutoresizingMaskIntoConstraints = false
        for (idx, title) in ["历史业绩", "历史净值", "历史分红"].enumerated() {
            let ctrl = UIControl()
            ctrl.tag = idx
            ctrl.layer.cornerRadius = 12
            ctrl.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            ctrl.layer.shadowColor = UIColor.black.cgColor
            ctrl.layer.shadowRadius = 6
            ctrl.layer.shadowOffset = CGSize(width: 0, height: -1)

            let lbl = UILabel()
            lbl.text = title
            lbl.font = .systemFont(ofSize: 14, weight: .regular)
            lbl.textAlignment = .center
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false
            ctrl.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 10),
                lbl.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -10),
                lbl.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 15),
                lbl.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -15),
            ])
            ctrl.addTarget(self, action: #selector(inlinePerfTabTapped(_:)), for: .touchUpInside)
            inlinePerfTabControls.append((ctrl, lbl))
            tabsRow.addArrangedSubview(ctrl)
        }

        let moreCtrl = UIControl()
        moreCtrl.translatesAutoresizingMaskIntoConstraints = false
        let moreChevron = makeStandardChevron()
        moreCtrl.addSubview(moreChevron)
        NSLayoutConstraint.activate([
            moreChevron.centerXAnchor.constraint(equalTo: moreCtrl.centerXAnchor),
            moreChevron.centerYAnchor.constraint(equalTo: moreCtrl.centerYAnchor),
        ])
        moreCtrl.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.openFundHistory(initialTab: self.inlinePerfTabIndex)
        }, for: .touchUpInside)

        headerBar.addSubview(tabsRow)
        headerBar.addSubview(moreCtrl)
        NSLayoutConstraint.activate([
            headerBar.heightAnchor.constraint(equalToConstant: 42),
            tabsRow.topAnchor.constraint(equalTo: headerBar.topAnchor),
            tabsRow.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            tabsRow.bottomAnchor.constraint(equalTo: headerBar.bottomAnchor),
            moreCtrl.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -8),
            moreCtrl.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            moreCtrl.widthAnchor.constraint(equalToConstant: 28),
            moreCtrl.heightAnchor.constraint(equalToConstant: 28),
        ])

        inlinePerfBodyStack.axis = .vertical
        inlinePerfBodyStack.spacing = 12
        inlinePerfBodyStack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(headerBar)
        card.addSubview(inlinePerfBodyStack)
        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: card.topAnchor),
            headerBar.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: card.trailingAnchor),

            inlinePerfBodyStack.topAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: 10),
            inlinePerfBodyStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            inlinePerfBodyStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            inlinePerfBodyStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        return card
    }

    @objc private func inlinePerfTabTapped(_ sender: UIControl) {
        inlinePerfTabIndex = sender.tag
        renderInlinePerfTab()
    }

    private func renderInlinePerfTab() {
        for (i, item) in inlinePerfTabControls.enumerated() {
            let on = i == inlinePerfTabIndex
            item.control.backgroundColor = on ? MarketTheme.cardBackground : .clear
            item.control.layer.shadowOpacity = on ? 0.05 : 0
            item.label.font = .systemFont(ofSize: 14, weight: on ? .semibold : .regular)
            item.label.textColor = on ? .label : .secondaryLabel
        }
        inlinePerfBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        FundHistoryTableBuilder.populate(
            into: inlinePerfBodyStack,
            bundle: bundle,
            tabIndex: inlinePerfTabIndex,
            isFullPage: false,
            useTrackingIndex: inlinePerfUseTrackingIndex,
            onTapBenchmarkHeader: { [weak self] anchor in
                guard let self, let trackName = self.bundle.trackingIndexName, !self.bundle.trackingIndexHistory.isEmpty else { return }
                let options: [(String, Bool)] = [
                    ("跟踪指数: \(trackName)", self.inlinePerfUseTrackingIndex),
                    ("同类平均: \(self.bundle.fundTypeText)基金平均", !self.inlinePerfUseTrackingIndex),
                ]
                self.presentCustomDropdown(anchor: anchor, width: 220, items: options, onDismiss: {}) { [weak self] idx in
                    guard let self else { return }
                    self.inlinePerfUseTrackingIndex = (idx == 0)
                    self.renderInlinePerfTab()
                }
            },
            onTapRow: { [weak self] in
                guard let self else { return }
                self.openFundHistory(initialTab: self.inlinePerfTabIndex)
            }
        )
    }

    // MARK: - 基金持仓单卡片（对齐截图：基金持仓 > + 资产分布 + 重仓股票 + 展开前10大重仓股票 ⌄）

    private func buildHoldingsCard() -> UIView {
        let card = makeCard()
        let latestQ = bundle.quarters.first
        let reportDate = latestQ?.quarterDate ?? "2026-09-30"
        let hasFunds = !(latestQ?.funds.isEmpty ?? true)
        let hasStocks = !(latestQ?.stocks.isEmpty ?? true)
        let hasBonds = !(latestQ?.bonds.isEmpty ?? true) && !hasFunds && !hasStocks

        let headerCtrl = makeSectionHeader(title: "基金持仓", trailing: "›", titleSize: 16, titleWeight: .medium) { [weak self] in
            self?.openHoldingsFull()
        }
        let assetSub = makeSubLinkHeader(left: "资产分布 ›", right: "更新于\(reportDate)") { [weak self] in
            self?.openHoldingsFull()
        }

        let assetBox = UIControl()
        let softCardBg = Self.softCardBg
        assetBox.backgroundColor = softCardBg
        assetBox.layer.cornerRadius = 10
        let assetRow = UIStackView()
        assetRow.axis = .horizontal
        assetRow.distribution = .fill
        assetRow.spacing = 28
        assetRow.isUserInteractionEnabled = false
        assetRow.translatesAutoresizingMaskIntoConstraints = false
        let slices = latestQ?.assets ?? []
        for (idx, sl) in slices.enumerated() {
            let n = UILabel()
            n.text = sl.name
            n.font = .systemFont(ofSize: 12, weight: idx == 0 ? .semibold : .regular)
            n.textColor = idx == 0 ? .label : .secondaryLabel
            let p = UILabel()
            p.text = String(format: "%.2f%%", sl.percent)
            p.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: idx == 0 ? .semibold : .regular)
            p.textColor = idx == 0 ? .label : .secondaryLabel
            let col = UIStackView(arrangedSubviews: [n, p])
            col.axis = .vertical
            col.alignment = .leading
            col.spacing = 4
            assetRow.addArrangedSubview(col)
        }
        assetRow.addArrangedSubview(UIView())
        assetBox.addSubview(assetRow)
        pin(assetRow, in: assetBox, inset: 12)
        assetBox.addAction(UIAction { [weak self] _ in self?.openHoldingsFull() }, for: .touchUpInside)

        // 若有行业分布则展示行业分布预览卡（对齐图11：前5大类 + 彩色分段占比条）
        var cardChildren: [UIView] = [headerCtrl, assetSub, assetBox]
        if let q = latestQ, !q.industries.isEmpty || !q.stocks.isEmpty {
            let txItems = FundHoldingsFullViewController.computeTianxiangIndustries(from: q).filter { $0.percent > 0.005 }
            let previewItems = Array(txItems.prefix(5))
            if !previewItems.isEmpty {
                let indSub = makeSubLinkHeader(left: "行业分布 ›", right: "更新于\(reportDate)") { [weak self] in
                    self?.openHoldingsFull()
                }
                let indBox = UIControl()
                indBox.backgroundColor = softCardBg
                indBox.layer.cornerRadius = 10
                indBox.addAction(UIAction { [weak self] _ in self?.openHoldingsFull() }, for: .touchUpInside)

                let topRow = UIStackView()
                topRow.axis = .horizontal
                topRow.distribution = .equalSpacing
                topRow.alignment = .top
                topRow.isUserInteractionEnabled = false
                for (idx, ind) in previewItems.enumerated() {
                    let dot = UIView()
                    dot.backgroundColor = ind.color
                    dot.layer.cornerRadius = 1.5
                    dot.translatesAutoresizingMaskIntoConstraints = false
                    dot.widthAnchor.constraint(equalToConstant: 3).isActive = true
                    dot.heightAnchor.constraint(equalToConstant: 11).isActive = true
                    let nl = UILabel()
                    nl.text = ind.name
                    nl.font = .systemFont(ofSize: 12, weight: idx == 0 ? .semibold : .regular)
                    nl.textColor = idx == 0 ? .label : .secondaryLabel
                    let h = UIStackView(arrangedSubviews: [dot, nl])
                    h.axis = .horizontal; h.alignment = .center; h.spacing = 3
                    let vl = UILabel()
                    vl.text = String(format: "%.2f%%", ind.percent)
                    vl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: idx == 0 ? .semibold : .regular)
                    vl.textColor = idx == 0 ? .label : .secondaryLabel
                    let col = UIStackView(arrangedSubviews: [h, vl])
                    col.axis = .vertical; col.alignment = .leading; col.spacing = 3
                    topRow.addArrangedSubview(col)
                }

                // 分段彩色进度条
                let barContainer = UIView()
                barContainer.layer.cornerRadius = 4
                barContainer.clipsToBounds = true
                barContainer.isUserInteractionEnabled = false
                barContainer.translatesAutoresizingMaskIntoConstraints = false
                barContainer.heightAnchor.constraint(equalToConstant: 8).isActive = true
                let barStack = UIStackView()
                barStack.axis = .horizontal
                barStack.spacing = 2
                barStack.translatesAutoresizingMaskIntoConstraints = false
                barContainer.addSubview(barStack)
                pin(barStack, in: barContainer, inset: 0)
                let sumPct = max(1, previewItems.reduce(0.0) { $0 + $1.percent })
                var firstSeg: UIView?
                let firstPct = max(0.01, previewItems[0].percent / sumPct)
                for (idx, ind) in previewItems.enumerated() {
                    let seg = UIView()
                    seg.backgroundColor = ind.color
                    barStack.addArrangedSubview(seg)
                    if idx == 0 {
                        firstSeg = seg
                    } else if let fs = firstSeg {
                        let ratio = max(0.02, (ind.percent / sumPct) / firstPct)
                        seg.widthAnchor.constraint(equalTo: fs.widthAnchor, multiplier: CGFloat(ratio)).isActive = true
                    }
                }

                let indInner = UIStackView(arrangedSubviews: [topRow, barContainer])
                indInner.axis = .vertical
                indInner.spacing = 10
                indInner.isUserInteractionEnabled = false
                indInner.translatesAutoresizingMaskIntoConstraints = false
                indBox.addSubview(indInner)
                pin(indInner, in: indBox, inset: 12)

                cardChildren.append(indSub)
                cardChildren.append(indBox)
            }
        }

        let holdingTitle = hasFunds ? "重仓基金 ›" : (hasBonds ? "重仓债券 ›" : "重仓股票 ›")
        let stockSub = makeSubLinkHeader(left: holdingTitle, right: "更新于\(reportDate)") { [weak self] in
            self?.openHoldingsFull()
        }

        // 将「重仓基金/重仓债券/重仓股票」表头、前N大重仓占比汇总行以及数据行统一放入浅灰背景框内（对齐图8/图12/图13）
        let holdingsContainer = UIView()
        holdingsContainer.backgroundColor = softCardBg
        holdingsContainer.layer.cornerRadius = 10

        let boxInner = UIStackView()
        boxInner.axis = .vertical
        boxInner.spacing = 8
        boxInner.translatesAutoresizingMaskIntoConstraints = false

        if hasBonds, let bonds = latestQ?.bonds, !bonds.isEmpty {
            let totalPct = bonds.prefix(5).reduce(0.0) { $0 + $1.weightPct }
            let sumLbl = UILabel()
            sumLbl.text = String(format: "前%d大重仓债占比%.2f%%", min(5, bonds.count), totalPct)
            sumLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
            sumLbl.textColor = .label
            boxInner.addArrangedSubview(sumLbl)
        } else if !hasFunds, let stocks = latestQ?.stocks, !stocks.isEmpty {
            let totalPct = stocks.prefix(10).reduce(0.0) { $0 + $1.weightPct }
            let sumLbl = UILabel()
            sumLbl.text = String(format: "前%d大重仓股占比%.2f%%", min(10, stocks.count), totalPct)
            sumLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
            sumLbl.textColor = .label
            let concTag = UILabel()
            concTag.text = totalPct >= 40 ? " 持股集中度较高 " : (totalPct >= 25 ? " 持股集中度适中 " : " 持股较分散 ")
            concTag.font = .systemFont(ofSize: 10.5, weight: .regular)
            concTag.textColor = MarketTheme.primaryColor
            concTag.backgroundColor = MarketTheme.primarySoftBackground
            concTag.layer.cornerRadius = 4
            concTag.clipsToBounds = true
            let sumRow = UIStackView(arrangedSubviews: [sumLbl, concTag, UIView()])
            sumRow.axis = .horizontal
            sumRow.alignment = .center
            sumRow.spacing = 6
            boxInner.addArrangedSubview(sumRow)
        }

        let tableHead: UIView = {
            if hasFunds || hasBonds {
                let h0 = UILabel(); h0.text = hasBonds ? "债券简称" : "基金简称"; h0.font = .systemFont(ofSize: 11.5); h0.textColor = .secondaryLabel
                let h1 = UILabel(); h1.text = "持仓占比"; h1.font = .systemFont(ofSize: 11.5); h1.textColor = .secondaryLabel; h1.textAlignment = .center
                let h2 = UILabel(); h2.text = "较上季度变化"; h2.font = .systemFont(ofSize: 11.5); h2.textColor = .secondaryLabel; h2.textAlignment = .right
                let r = UIStackView(arrangedSubviews: [h0, h1, h2])
                r.axis = .horizontal
                r.spacing = 8
                h0.widthAnchor.constraint(equalTo: h1.widthAnchor, multiplier: 1.55).isActive = true
                h1.widthAnchor.constraint(equalTo: h2.widthAnchor, multiplier: 0.95).isActive = true
                return r
            }
            return make4ColRow("股票简称", "涨跌幅", "持仓占比", "较上季度变化", isHeader: true)
        }()
        boxInner.addArrangedSubview(tableHead)

        inlineHoldingsListStack.axis = .vertical
        inlineHoldingsListStack.spacing = 6
        boxInner.addArrangedSubview(inlineHoldingsListStack)

        holdingsContainer.addSubview(boxInner)
        pin(boxInner, in: holdingsContainer, inset: 12)

        cardChildren.append(stockSub)
        cardChildren.append(holdingsContainer)
        let s = UIStackView(arrangedSubviews: cardChildren)
        s.axis = .vertical
        s.spacing = 10
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func openHeldFund(_ item: FundHoldingFund) {
        if item.isETF {
            let isSH = item.code.hasPrefix("5") || item.code.hasPrefix("6")
            let sym = isSH ? "sh\(item.code)" : "sz\(item.code)"
            let q = MarketQuote(
                id: sym,
                code: item.code,
                name: item.name,
                shortName: item.name,
                kind: .stock,
                region: isSH ? .cnSH : .cnSZ,
                price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
        } else {
            let q = MarketQuote(
                id: "fund_\(item.code)",
                code: item.code,
                name: item.name,
                shortName: item.name,
                kind: .fund,
                region: .fund,
                price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            navigationController?.pushViewController(MarketFundDetailViewController(quote: q), animated: true)
        }
    }

    private func renderInlineHoldings() {
        inlineHoldingsListStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if let funds = bundle.quarters.first?.funds, !funds.isEmpty {
            for item in funds.prefix(4) {
                let row = FundHoldingFundRowView(item: item)
                row.onTap = { [weak self] in self?.openHeldFund(item) }
                inlineHoldingsListStack.addArrangedSubview(row)
            }
            return
        }
        let all = bundle.quarters.first?.stocks ?? []
        if all.isEmpty, let bonds = bundle.quarters.first?.bonds, !bonds.isEmpty {
            for bond in bonds.prefix(5) {
                let row = FundHoldingBondRowView(item: bond)
                inlineHoldingsListStack.addArrangedSubview(row)
            }
            return
        }
        let display = holdingsExpanded ? all : Array(all.prefix(4))
        for item in display {
            let row = FundHoldingStockRowView(item: item)
            row.onTap = { [weak self] in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: item.quote), animated: true)
            }
            inlineHoldingsListStack.addArrangedSubview(row)
        }

        let toggleBtn = UIButton(type: .system)
        var tCfg = UIButton.Configuration.plain()
        tCfg.attributedTitle = AttributedString(
            holdingsExpanded ? "收起重仓股票" : "展开前10大重仓股票",
            attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 12.5, weight: .medium), .foregroundColor: UIColor.secondaryLabel])
        )
        tCfg.image = UIImage(systemName: holdingsExpanded ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular))
        tCfg.imagePlacement = .trailing
        tCfg.imagePadding = 4
        tCfg.baseForegroundColor = .secondaryLabel
        tCfg.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 0, bottom: 2, trailing: 0)
        toggleBtn.configuration = tCfg
        toggleBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.holdingsExpanded.toggle()
            self.renderInlineHoldings()
        }, for: .touchUpInside)
        inlineHoldingsListStack.addArrangedSubview(toggleBtn)
    }

    // MARK: - 基金档案双卡（基金规模 4 柱图 + 个人/机构持有）

    private func buildProfileSummaryCard() -> UIView {
        let card = makeCard()
        let header = makeSectionHeader(title: "基金档案", trailing: "概况、公告、规模、分红 ›") { [weak self] in
            self?.openProfileFull(initialTab: 0)
        }

        let estDate = UILabel()
        estDate.text = "基金成立于\(bundle.establishedDate)"
        estDate.font = .systemFont(ofSize: 12)
        estDate.textColor = .secondaryLabel

        let estAge = UILabel()
        estAge.text = bundle.establishedAgeText.hasPrefix("已成立") ? bundle.establishedAgeText : "已成立\(bundle.establishedAgeText)"
        estAge.font = .systemFont(ofSize: 15, weight: .bold)

        // 左卡：基金规模 + 4柱图 + 当前规模
        let leftBox = UIControl()
        leftBox.backgroundColor = Self.softCardBg
        leftBox.layer.cornerRadius = 12
        leftBox.addAction(UIAction { [weak self] _ in self?.openProfileFull(initialTab: 2) }, for: .touchUpInside)

        let scaleTitle = UILabel()
        scaleTitle.text = String(format: "基金规模 %.2f亿", bundle.scaleYi)
        scaleTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        let scaleSub = UILabel()
        let absDelta = abs(bundle.scaleDeltaYi)
        let deltaVerb = bundle.scaleDeltaYi >= 0 ? "增加" : "减少"
        let deltaStr = absDelta < 1.0 ? String(format: "%.2f万", absDelta * 10000.0) : String(format: "%.2f亿", absDelta)
        scaleSub.text = "较上季度\(deltaVerb)\(deltaStr)"
        scaleSub.font = .systemFont(ofSize: 11)
        scaleSub.textColor = .secondaryLabel

        let barsStack = UIStackView()
        barsStack.axis = .horizontal
        barsStack.distribution = .fillEqually
        barsStack.alignment = .bottom
        barsStack.spacing = 8
        barsStack.heightAnchor.constraint(equalToConstant: 66).isActive = true
        let maxS = max(1, bundle.scaleHistory.map(\.scaleYi).max() ?? 1)
        for (idx, pt) in bundle.scaleHistory.enumerated() {
            let isLast = idx == bundle.scaleHistory.count - 1
            let col = UIStackView()
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 3
            if isLast {
                let tag = UILabel()
                tag.text = "当前规模"
                tag.font = .systemFont(ofSize: 10.5, weight: .regular)
                tag.textColor = MarketTheme.primaryColor
                col.addArrangedSubview(tag)
            }
            let bar = UIView()
            bar.backgroundColor = isLast ? MarketTheme.primaryColor : UIColor.systemGray4
            bar.layer.cornerRadius = 4
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.widthAnchor.constraint(equalToConstant: 24).isActive = true
            bar.heightAnchor.constraint(equalToConstant: max(12, CGFloat(pt.scaleYi / maxS) * 48)).isActive = true
            col.addArrangedSubview(bar)
            barsStack.addArrangedSubview(col)
        }

        let leftInner = UIStackView(arrangedSubviews: [scaleTitle, scaleSub, UIView(), barsStack])
        leftInner.axis = .vertical
        leftInner.spacing = 3
        leftInner.isUserInteractionEnabled = false
        leftInner.translatesAutoresizingMaskIntoConstraints = false
        leftBox.addSubview(leftInner)
        NSLayoutConstraint.activate([
            leftInner.topAnchor.constraint(equalTo: leftBox.topAnchor, constant: 11),
            leftInner.leadingAnchor.constraint(equalTo: leftBox.leadingAnchor, constant: 10),
            leftInner.trailingAnchor.constraint(equalTo: leftBox.trailingAnchor, constant: -10),
            leftInner.bottomAnchor.constraint(equalTo: leftBox.bottomAnchor),
            leftBox.heightAnchor.constraint(equalToConstant: 132),
        ])

        // 右卡：个人持有 / 机构持有（图1：100%机构持有配浅灰环图；图2：占比高者居上 + 浅色斜块分界）
        let rightBox = UIControl()
        rightBox.backgroundColor = Self.softCardBg
        rightBox.layer.cornerRadius = 12
        rightBox.clipsToBounds = true
        rightBox.addAction(UIAction { [weak self] _ in self?.openProfileFull(initialTab: 2) }, for: .touchUpInside)

        let indPct = max(0, bundle.individualHolderPct)
        let instPct = max(0, bundle.institutionHolderPct)
        let onlyInst = indPct <= 0.005 && instPct > 0
        let onlyInd = instPct <= 0.005 && indPct > 0

        if onlyInst || onlyInd {
            let titleText = onlyInst ? "机构持有" : "个人持有"
            let pctText = String(format: "%.2f%%", onlyInst ? instPct : indPct)
            let topCol = makeSimpleKV(titleText, pctText)

            let ring = DonutPieChartView()
            ring.slices = [(100.0, UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.14) : UIColor(red: 0.90, green: 0.91, blue: 0.93, alpha: 1) })]
            ring.isUserInteractionEnabled = false
            ring.translatesAutoresizingMaskIntoConstraints = false
            let ringWrap = UIView()
            ringWrap.isUserInteractionEnabled = false
            ringWrap.addSubview(ring)
            NSLayoutConstraint.activate([
                ring.widthAnchor.constraint(equalToConstant: 58),
                ring.heightAnchor.constraint(equalToConstant: 58),
                ring.centerXAnchor.constraint(equalTo: ringWrap.centerXAnchor),
                ring.topAnchor.constraint(equalTo: ringWrap.topAnchor, constant: 2),
                ring.bottomAnchor.constraint(equalTo: ringWrap.bottomAnchor),
            ])

            let rightInner = UIStackView(arrangedSubviews: [topCol, ringWrap])
            rightInner.axis = .vertical
            rightInner.spacing = 4
            rightInner.isUserInteractionEnabled = false
            rightInner.translatesAutoresizingMaskIntoConstraints = false
            rightBox.addSubview(rightInner)
            pin(rightInner, in: rightBox, inset: 11)
        } else {
            // 占比高的放上方左侧，占比低的放下方右侧，中间叠加柔和斜切分界色块（对齐图2）
            let diagBg = FundHolderDiagonalSplitView()
            diagBg.isUserInteractionEnabled = false
            diagBg.translatesAutoresizingMaskIntoConstraints = false
            rightBox.addSubview(diagBg)
            pin(diagBg, in: rightBox, inset: 0)

            let indFirst = indPct >= instPct
            let topTitle = indFirst ? "个人持有" : "机构持有"
            let topPct = indFirst ? indPct : instPct
            let botTitle = indFirst ? "机构持有" : "个人持有"
            let botPct = indFirst ? instPct : indPct

            let topCol = makeSimpleKV(topTitle, String(format: "%.2f%%", topPct))
            let botTitleLbl = UILabel(); botTitleLbl.text = botTitle; botTitleLbl.font = .systemFont(ofSize: 11); botTitleLbl.textColor = .secondaryLabel; botTitleLbl.textAlignment = .right
            let botValLbl = UILabel(); botValLbl.text = String(format: "%.2f%%", botPct); botValLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold); botValLbl.textAlignment = .right
            let botCol = UIStackView(arrangedSubviews: [botTitleLbl, botValLbl])
            botCol.axis = .vertical
            botCol.spacing = 2

            let rightInner = UIStackView(arrangedSubviews: [topCol, UIView(), botCol])
            rightInner.axis = .vertical
            rightInner.isUserInteractionEnabled = false
            rightInner.translatesAutoresizingMaskIntoConstraints = false
            rightBox.addSubview(rightInner)
            pin(rightInner, in: rightBox, inset: 11)
        }
        rightBox.heightAnchor.constraint(equalToConstant: 132).isActive = true

        let grid = UIStackView(arrangedSubviews: [leftBox, rightBox])
        grid.axis = .horizontal
        grid.spacing = 8
        leftBox.widthAnchor.constraint(equalTo: rightBox.widthAnchor, multiplier: 1.42).isActive = true

        let footRow = UIStackView()
        footRow.axis = .horizontal
        let f1 = UILabel(); f1.text = "更新于\(bundle.scaleHistory.last?.quarterDate ?? "")"; f1.font = .systemFont(ofSize: 10.5); f1.textColor = .tertiaryLabel
        let f2 = UILabel(); f2.text = "更新于\(bundle.holderUpdateDate)"; f2.font = .systemFont(ofSize: 10.5); f2.textColor = .tertiaryLabel; f2.textAlignment = .right
        footRow.addArrangedSubview(f1)
        footRow.addArrangedSubview(f2)

        let s = UIStackView(arrangedSubviews: [header, estDate, estAge, grid, footRow])
        s.axis = .vertical
        s.spacing = 6
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    // MARK: - 基金经理卡片（支持多位现任经理，点头像进经理个人详情，右上进历任基金经理）

    private func buildManagersInlineCard() -> UIView {
        let card = makeCard()
        let header = makeSectionHeader(title: "基金经理", trailing: "历任基金经理 ›") { [weak self] in
            guard let self else { return }
            self.navigationController?.pushViewController(FundManagerHistoryViewController(bundle: self.bundle), animated: true)
        }

        let body = UIStackView()
        body.axis = .vertical
        body.spacing = 12
        for (idx, mgr) in bundle.currentManagers.enumerated() {
            if idx > 0 {
                let div = UIView()
                div.backgroundColor = .separator
                div.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                body.addArrangedSubview(div)
            }
            body.addArrangedSubview(makeManagerInlineBlock(mgr))
        }

        let s = UIStackView(arrangedSubviews: [header, body])
        s.axis = .vertical
        s.spacing = 12
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func makeManagerInlineBlock(_ mgr: FundManagerProfile) -> UIView {
        let wrap = UIStackView()
        wrap.axis = .vertical
        wrap.spacing = 8

        let topCtrl = UIControl()
        let avatar = MarketManagerAvatarView(text: mgr.avatarText, hex: mgr.avatarColorHex, imageURL: mgr.avatarURL, size: 42, cornerRadius: 10)
        let nameLbl = UILabel()
        nameLbl.text = mgr.name
        nameLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        let chevron = makeStandardChevron()

        let topRow = UIStackView(arrangedSubviews: [avatar, nameLbl, UIView(), chevron])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 10
        topRow.isUserInteractionEnabled = false
        topRow.translatesAutoresizingMaskIntoConstraints = false
        topCtrl.addSubview(topRow)
        pin(topRow, in: topCtrl, inset: 0)
        topCtrl.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(FundManagerDetailViewController(manager: mgr), animated: true)
        }, for: .touchUpInside)

        let bio = UILabel()
        bio.text = mgr.shortBio
        bio.font = .systemFont(ofSize: 12.5)
        bio.textColor = .secondaryLabel
        bio.numberOfLines = 2

        let box1 = makeManagerMetricTile(sub: "从业\(mgr.experienceText)", label: "年均回报 ", value: mgr.avgAnnualReturnText, valColor: mgr.avgAnnualReturnValue.map { MarketTheme.changeColor(for: $0) } ?? .label)
        let box2 = makeManagerMetricTile(sub: "本基金任期\(mgr.currentFundTenureText)", label: "任期回报 ", value: MarketTheme.formatPercent(mgr.currentFundReturnPct), valColor: MarketTheme.changeColor(for: mgr.currentFundReturnPct))
        let boxes = UIStackView(arrangedSubviews: [box1, box2])
        boxes.axis = .horizontal
        boxes.distribution = .fillEqually
        boxes.spacing = 8

        wrap.addArrangedSubview(topCtrl)
        wrap.addArrangedSubview(bio)
        wrap.addArrangedSubview(boxes)
        return wrap
    }

    private func makeManagerMetricTile(sub: String, label: String, value: String, valColor: UIColor) -> UIView {
        let box = UIView()
        box.backgroundColor = Self.softCardBg
        box.layer.cornerRadius = 10

        let sLbl = UILabel()
        sLbl.text = sub
        sLbl.font = .systemFont(ofSize: 11)
        sLbl.textColor = .secondaryLabel

        let attr = NSMutableAttributedString(string: label, attributes: [.font: UIFont.systemFont(ofSize: 12.5, weight: .semibold), .foregroundColor: UIColor.label])
        attr.append(NSAttributedString(string: value, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold), .foregroundColor: valColor]))
        let vLbl = UILabel()
        vLbl.attributedText = attr

        let st = UIStackView(arrangedSubviews: [sLbl, vLbl])
        st.axis = .vertical
        st.spacing = 4
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        pin(st, in: box, inset: 10)
        return box
    }

    // MARK: - 交易规则摘要卡片

    private func buildRulesSummaryCard() -> UIView {
        let card = makeCard()
        let header = makeSectionHeader(title: "交易规则", trailing: "买入、卖出规则 ›") { [weak self] in
            guard let self else { return }
            self.navigationController?.pushViewController(FundRulesFullViewController(bundle: self.bundle), animated: true)
        }

        let timeline = FundRuleTimelineView(nodes: [
            ("买入", "今日"),
            ("确认份额", bundle.buyConfirmDate),
            ("查看盈亏", bundle.buyProfitDate),
        ])

        let box1 = makeSimpleRuleBox("无锁定期", "随时买卖")
        let box2 = makeSimpleRuleBox("买入费率", bundle.buyFeeDiscountText)
        let boxes = UIStackView(arrangedSubviews: [box1, box2])
        boxes.axis = .horizontal
        boxes.distribution = .fillEqually
        boxes.spacing = 8

        let s = UIStackView(arrangedSubviews: [header, timeline, boxes])
        s.axis = .vertical
        s.spacing = 12
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func makeSimpleRuleBox(_ t: String, _ sub: String) -> UIView {
        let v = UIView()
        v.backgroundColor = Self.softCardBg
        v.layer.cornerRadius = 10
        let l1 = UILabel(); l1.text = t; l1.font = .systemFont(ofSize: 13.5, weight: .bold)
        let l2 = UILabel(); l2.text = sub; l2.font = .systemFont(ofSize: 11.5); l2.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [l1, l2])
        s.axis = .vertical
        s.spacing = 4
        s.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(s)
        pin(s, in: v, inset: 11)
        return v
    }

    // MARK: - 底部按钮状态与跳转

    private func updateWatchAndHoldingButtons() {
        let watched = MarketStore.shared.isWatched(bundle.quote.id)
        var cfg = UIButton.Configuration.plain()
        cfg.image = UIImage(
            systemName: watched ? "minus.square" : "plus.square",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)
        )
        cfg.title = watched ? "取消自选" : "加自选"
        cfg.imagePlacement = .top
        cfg.imagePadding = 3
        cfg.contentInsets = .zero
        cfg.baseForegroundColor = watched ? MarketTheme.primaryColor : .label
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        bottomWatchBtn.configuration = cfg

        let hasHold = MarketStore.shared.holding(for: bundle.quote.id) != nil
        bottomHoldBtn.setTitle(hasHold ? "编辑持仓" : "持仓", for: .normal)
        let isSuspended = bundle.dailyQuotaYuan == 0
        bottomBuyBtn.setTitle(isSuspended ? "预约开放买入" : "买入", for: .normal)
        bottomBuyBtn.titleLabel?.font = .systemFont(ofSize: isSuspended ? 13.5 : 15, weight: .bold)
    }

    @objc private func openBuyChannelSheet() {
        if bundle.dailyQuotaYuan == 0 {
            let sheet = FundQuotaRemindSheetViewController(fund: bundle.quote, quotaYuan: bundle.dailyQuotaYuan)
            sheet.modalPresentationStyle = .overFullScreen
            sheet.modalTransitionStyle = .crossDissolve
            present(sheet, animated: true)
            return
        }
        FundManagerDetailViewController.presentBuyChannelSheet(from: self, for: bundle.quote)
    }

    @objc private func goBack() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func openSearch() {
        navigationController?.pushViewController(MarketSearchViewController(), animated: true)
    }

    @objc private func toggleWatch() {
        MarketStore.shared.toggleWatch(bundle.quote)
        updateWatchAndHoldingButtons()
    }

    @objc private func openCompare() {
        navigationController?.pushViewController(FundCompareSelectViewController(preselectedFund: bundle.quote), animated: true)
    }

    @objc private func promptRecordHolding() {
        let existing = MarketStore.shared.holding(for: bundle.quote.id)
        let alert = UIAlertController(title: existing == nil ? "记一笔基金持仓" : "编辑基金持仓", message: "填写后在「我的自选」自动展示总市值与盈亏", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "持有份额（如 10000）"
            tf.keyboardType = .decimalPad
            if let existing { tf.text = "\(Int(existing.shares))" }
        }
        alert.addTextField { tf in
            tf.placeholder = "持仓成本净值（如 \(self.bundle.quote.formattedPrice)）"
            tf.keyboardType = .decimalPad
            if let existing { tf.text = String(format: "%.4f", existing.costPrice) }
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if existing != nil {
            alert.addAction(UIAlertAction(title: "清空持仓", style: .destructive) { [weak self] _ in
                guard let self else { return }
                MarketStore.shared.removeHolding(for: self.bundle.quote.id)
                self.updateWatchAndHoldingButtons()
            })
        }
        alert.addAction(UIAlertAction(title: "保存", style: .default) { [weak self] _ in
            guard let self,
                  let sText = alert.textFields?[0].text, let shares = Double(sText), shares > 0
            else { return }
            let cost = Double(alert.textFields?[1].text ?? "") ?? self.bundle.quote.price
            MarketStore.shared.saveHolding(MarketHolding(itemId: self.bundle.quote.id, shares: shares, costPrice: cost), autoAddQuote: self.bundle.quote)
            self.updateWatchAndHoldingButtons()
        })
        present(alert, animated: true)
    }

    @objc private func anchorTapped(_ sender: UIButton) {
        let sections = [perfSection, holdSection, profileSection, rulesSection]
        let target = sections[min(sender.tag, sections.count - 1)]
        let frameInScroll = target.convert(target.bounds, to: scrollView)
        let stickyH = view.safeAreaInsets.top + 44 + 40
        let desiredY = sender.tag == 0 ? 0 : max(0, frameInScroll.minY - stickyH - 10)
        let maxY = max(0, scrollView.contentSize.height - scrollView.bounds.height)
        scrollView.setContentOffset(CGPoint(x: 0, y: min(desiredY, maxY)), animated: true)
        setActiveAnchor(sender.tag)
    }

    private func setActiveAnchor(_ index: Int) {
        for (i, b) in anchorButtons.enumerated() {
            let on = i == index
            b.titleLabel?.font = .systemFont(ofSize: 15.5, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .white : UIColor.white.withAlphaComponent(0.75), for: .normal)
        }
    }

    private func openFundHistory(initialTab: Int) {
        navigationController?.pushViewController(
            FundHistoryFullViewController(
                bundle: bundle,
                initialTab: initialTab,
                initialUseTrackingIndex: inlinePerfUseTrackingIndex
            ),
            animated: true
        )
    }

    private func openHoldingsFull() {
        navigationController?.pushViewController(FundHoldingsFullViewController(bundle: bundle), animated: true)
    }

    private func openProfileFull(initialTab: Int) {
        navigationController?.pushViewController(FundProfileFullViewController(bundle: bundle, initialTab: initialTab), animated: true)
    }

    // MARK: - 小工具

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

    private func makeStandardChevron() -> UIImageView {
        let iv = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)))
        iv.tintColor = .tertiaryLabel
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        iv.widthAnchor.constraint(equalToConstant: 10).isActive = true
        iv.heightAnchor.constraint(equalToConstant: 14).isActive = true
        iv.setContentHuggingPriority(.required, for: .horizontal)
        iv.setContentCompressionResistancePriority(.required, for: .horizontal)
        return iv
    }

    private func makeSectionHeader(
        title: String,
        trailing: String,
        titleSize: CGFloat = 15.5,
        titleWeight: UIFont.Weight = .bold,
        action: @escaping () -> Void
    ) -> UIView {
        let ctrl = UIControl()
        let l = UILabel(); l.text = title; l.font = .systemFont(ofSize: titleSize, weight: titleWeight)
        let cleanTrailing = trailing.replacingOccurrences(of: "›", with: "").trimmingCharacters(in: .whitespaces)
        var rightViews: [UIView] = [l, UIView()]
        if !cleanTrailing.isEmpty {
            let r = UILabel()
            r.text = cleanTrailing
            r.font = .systemFont(ofSize: 12)
            r.textColor = .secondaryLabel
            rightViews.append(r)
        }
        rightViews.append(makeStandardChevron())
        let s = UIStackView(arrangedSubviews: rightViews)
        s.axis = .horizontal
        s.alignment = .center
        s.spacing = 4
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        pin(s, in: ctrl, inset: 0)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeSubLinkHeader(left: String, right: String, action: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let cleanLeft = left.replacingOccurrences(of: "›", with: "").trimmingCharacters(in: .whitespaces)
        let l = UILabel(); l.text = cleanLeft; l.font = .systemFont(ofSize: 12.5); l.textColor = .secondaryLabel
        let r = UILabel(); r.text = right; r.font = .systemFont(ofSize: 11); r.textColor = .tertiaryLabel
        let s = UIStackView(arrangedSubviews: [l, makeStandardChevron(), UIView(), r])
        s.axis = .horizontal
        s.alignment = .center
        s.spacing = 3
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        pin(s, in: ctrl, inset: 0)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func make4ColRow(_ a: String, _ b: String, _ c: String, _ d: String, isHeader: Bool) -> UIView {
        let la = UILabel(); la.text = a
        let lb = UILabel(); lb.text = b; lb.textAlignment = .right
        let lc = UILabel(); lc.text = c; lc.textAlignment = .right
        let ld = UILabel(); ld.text = d; ld.textAlignment = .right
        let f: UIFont = isHeader ? .systemFont(ofSize: 11) : .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        [la, lb, lc, ld].forEach { $0.font = f; $0.textColor = .secondaryLabel }
        let s = UIStackView(arrangedSubviews: [la, lb, lc, ld])
        s.axis = .horizontal
        s.spacing = 4
        la.widthAnchor.constraint(equalTo: lb.widthAnchor, multiplier: 1.45).isActive = true
        lb.widthAnchor.constraint(equalTo: lc.widthAnchor).isActive = true
        lc.widthAnchor.constraint(equalTo: ld.widthAnchor, multiplier: 0.92).isActive = true
        return s
    }

    private func makeAvatarView(text: String, hex: String, size: CGFloat, cornerRadius: CGFloat) -> UIView {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: size * 0.42, weight: .bold)
        lbl.textColor = .white
        lbl.textAlignment = .center
        lbl.backgroundColor = MineHeaderSkinManager.color(fromHex: hex)
        lbl.layer.cornerRadius = cornerRadius
        lbl.clipsToBounds = true
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.widthAnchor.constraint(equalToConstant: size).isActive = true
        lbl.heightAnchor.constraint(equalToConstant: size).isActive = true
        return lbl
    }
}

extension MarketFundDetailViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let y = scrollView.contentOffset.y
        let showSticky = y > 56
        let targetH: CGFloat = showSticky ? 40 : 0
        if anchorBarHeightConstraint?.constant != targetH {
            anchorBarHeightConstraint?.constant = targetH
            UIView.animate(withDuration: 0.2) {
                self.topSkinBackdrop.alpha = showSticky ? 1 : 0
                self.stickyTitleStack.alpha = showSticky ? 1 : 0
                self.anchorBar.alpha = showSticky ? 1 : 0
                self.view.layoutIfNeeded()
            }
        }

        let sections = [perfSection, holdSection, profileSection, rulesSection]
        var active = 0
        for (i, sec) in sections.enumerated() {
            let minY = sec.convert(sec.bounds, to: scrollView).minY
            if y + 50 >= minY { active = i }
        }
        setActiveAnchor(active)
    }
}

// MARK: - 基金业绩走势全屏横屏页 + 右侧滑出周期选择抽屉（对齐图7、图8、图10）

final class FundPerformanceLandscapeViewController: UIViewController {
    private let bundle: FundDetailBundle
    private let allPeriods: [String]
    private var selectedPeriod: String
    private let benchmarkOptions: [(name: String, symbol: String)]
    private var benchmarkIndex: Int
    private var useTrackingIndex: Bool
    private var benchmarkCache: [String: [String: Double]]
    private let onDone: (String, Int, Bool, [String: [String: Double]]) -> Void

    private let chartView = FundPerformanceChartView()
    private let mainValLbl = UILabel()
    private let peerTitleLbl = UILabel()
    private let peerArrow = UIImageView()
    private let peerValLbl = UILabel()
    private let peerCtrl = UIControl()
    private let benchNameLbl = UILabel()
    private let benchArrow = UIImageView()
    private let benchValLbl = UILabel()
    private let benchCtrl = UIControl()
    private var bottomPeriodButtons: [(String, UIButton)] = []
    private var currentRenderedSeries: [FundPerfPoint] = []

    private var activeDropdownOverlay: UIView?
    private var drawerOverlay: UIView?
    private var drawerTrailingConstraint: NSLayoutConstraint?

    init(
        bundle: FundDetailBundle,
        allPeriods: [String],
        selectedPeriod: String,
        benchmarkOptions: [(name: String, symbol: String)],
        benchmarkIndex: Int,
        useTrackingIndex: Bool,
        benchmarkCache: [String: [String: Double]],
        onDone: @escaping (String, Int, Bool, [String: [String: Double]]) -> Void
    ) {
        self.bundle = bundle
        self.allPeriods = allPeriods
        self.selectedPeriod = selectedPeriod
        self.benchmarkOptions = benchmarkOptions
        self.benchmarkIndex = benchmarkIndex
        self.useTrackingIndex = useTrackingIndex
        self.benchmarkCache = benchmarkCache
        self.onDone = onDone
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
        updateLegendTitles()
        applyPeriod(selectedPeriod)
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

    private func makeRect(_ color: UIColor) -> UIView {
        let v = UIView()
        v.backgroundColor = color
        v.layer.cornerRadius = 1.75
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 10).isActive = true
        v.heightAnchor.constraint(equalToConstant: 3.5).isActive = true
        return v
    }

    private func setupUI() {
        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)), for: .normal)
        backBtn.tintColor = .white
        backBtn.backgroundColor = UIColor.systemGray3
        backBtn.layer.cornerRadius = 16
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.widthAnchor.constraint(equalToConstant: 32).isActive = true
        backBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true
        backBtn.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        let nameLbl = UILabel()
        nameLbl.text = bundle.quote.name
        nameLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        nameLbl.textColor = .label

        let codeLbl = UILabel()
        codeLbl.text = bundle.quote.code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        codeLbl.textColor = .secondaryLabel

        let topBar = UIStackView(arrangedSubviews: [backBtn, nameLbl, codeLbl, UIView()])
        topBar.axis = .horizontal
        topBar.alignment = .center
        topBar.spacing = 10
        topBar.translatesAutoresizingMaskIntoConstraints = false

        let topSep = UIView()
        topSep.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        topSep.translatesAutoresizingMaskIntoConstraints = false

        // 图例行（小圆角矩形 + 真实数据 + 自定义下拉）
        let c1Title = UILabel()
        c1Title.text = "本基金"
        c1Title.font = .systemFont(ofSize: 12.5, weight: .regular)
        c1Title.textColor = .label
        let c1Top = UIStackView(arrangedSubviews: [makeRect(MarketTheme.primaryColor), c1Title])
        c1Top.axis = .horizontal
        c1Top.alignment = .center
        c1Top.spacing = 4
        mainValLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let col1 = UIStackView(arrangedSubviews: [c1Top, mainValLbl])
        col1.axis = .vertical
        col1.alignment = .center
        col1.spacing = 2

        peerTitleLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        peerTitleLbl.textColor = .label
        peerArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        peerArrow.tintColor = .secondaryLabel
        let c2Top = UIStackView(arrangedSubviews: [makeRect(.systemTeal), peerTitleLbl, peerArrow])
        c2Top.axis = .horizontal
        c2Top.alignment = .center
        c2Top.spacing = 4
        peerValLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let col2Stack = UIStackView(arrangedSubviews: [c2Top, peerValLbl])
        col2Stack.axis = .vertical
        col2Stack.alignment = .center
        col2Stack.spacing = 2
        col2Stack.isUserInteractionEnabled = false
        col2Stack.translatesAutoresizingMaskIntoConstraints = false
        peerCtrl.addSubview(col2Stack)
        NSLayoutConstraint.activate([
            col2Stack.topAnchor.constraint(equalTo: peerCtrl.topAnchor),
            col2Stack.bottomAnchor.constraint(equalTo: peerCtrl.bottomAnchor),
            col2Stack.leadingAnchor.constraint(equalTo: peerCtrl.leadingAnchor),
            col2Stack.trailingAnchor.constraint(equalTo: peerCtrl.trailingAnchor),
        ])
        peerCtrl.addTarget(self, action: #selector(openPeerDropdown), for: .touchUpInside)

        benchNameLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        benchNameLbl.textColor = .label
        benchArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        benchArrow.tintColor = .secondaryLabel
        let c3Top = UIStackView(arrangedSubviews: [makeRect(.systemGray3), benchNameLbl, benchArrow])
        c3Top.axis = .horizontal
        c3Top.alignment = .center
        c3Top.spacing = 4
        benchValLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let col3Stack = UIStackView(arrangedSubviews: [c3Top, benchValLbl])
        col3Stack.axis = .vertical
        col3Stack.alignment = .center
        col3Stack.spacing = 2
        col3Stack.isUserInteractionEnabled = false
        col3Stack.translatesAutoresizingMaskIntoConstraints = false
        benchCtrl.addSubview(col3Stack)
        NSLayoutConstraint.activate([
            col3Stack.topAnchor.constraint(equalTo: benchCtrl.topAnchor),
            col3Stack.bottomAnchor.constraint(equalTo: benchCtrl.bottomAnchor),
            col3Stack.leadingAnchor.constraint(equalTo: benchCtrl.leadingAnchor),
            col3Stack.trailingAnchor.constraint(equalTo: benchCtrl.trailingAnchor),
        ])
        benchCtrl.addTarget(self, action: #selector(openBenchmarkDropdown), for: .touchUpInside)

        let legendRow = UIStackView(arrangedSubviews: [col1, peerCtrl, benchCtrl])
        legendRow.axis = .horizontal
        legendRow.distribution = .fillEqually
        legendRow.alignment = .center
        legendRow.translatesAutoresizingMaskIntoConstraints = false

        chartView.maxDrawdownPct = bundle.maxDrawdownPct
        chartView.translatesAutoresizingMaskIntoConstraints = false
        chartView.onCrosshairChanged = { [weak self] pt in
            self?.updateLegend(for: pt)
        }

        let bottomScroll = UIScrollView()
        bottomScroll.showsHorizontalScrollIndicator = false
        bottomScroll.translatesAutoresizingMaskIntoConstraints = false

        let periodStack = UIStackView()
        periodStack.axis = .horizontal
        periodStack.spacing = 14
        periodStack.alignment = .center
        periodStack.translatesAutoresizingMaskIntoConstraints = false
        bottomScroll.addSubview(periodStack)

        let shortLabels: [(String, String)] = allPeriods.map { full in
            if let idx = full.firstIndex(of: "(") {
                return (full, String(full[..<idx]))
            }
            return (full, full)
        }
        bottomPeriodButtons.removeAll()
        for (fullKey, shortTitle) in shortLabels {
            let btn = UIButton(type: .system)
            btn.setTitle(shortTitle, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
            btn.layer.cornerRadius = 15
            btn.applyContentInsets(UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14))
            btn.addAction(UIAction { [weak self] _ in
                self?.applyPeriod(fullKey)
            }, for: .touchUpInside)
            bottomPeriodButtons.append((fullKey, btn))
            periodStack.addArrangedSubview(btn)
        }

        let drawerBtn = UIButton(type: .system)
        drawerBtn.setImage(UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)), for: .normal)
        drawerBtn.tintColor = UIColor.tertiaryLabel.withAlphaComponent(0.75)
        drawerBtn.backgroundColor = MarketTheme.cardBackground
        drawerBtn.layer.cornerRadius = 16
        drawerBtn.layer.borderWidth = 0.6
        drawerBtn.layer.borderColor = UIColor.separator.withAlphaComponent(0.26).cgColor
        drawerBtn.translatesAutoresizingMaskIntoConstraints = false
        drawerBtn.addTarget(self, action: #selector(openPeriodDrawer), for: .touchUpInside)

        view.addSubview(topBar)
        view.addSubview(topSep)
        view.addSubview(legendRow)
        view.addSubview(chartView)
        view.addSubview(bottomScroll)
        view.addSubview(drawerBtn)

        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            topBar.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            topBar.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 18),
            topBar.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -18),

            topSep.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 10),
            topSep.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 18),
            topSep.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -18),
            topSep.heightAnchor.constraint(equalToConstant: 0.5),

            legendRow.topAnchor.constraint(equalTo: topSep.bottomAnchor, constant: 8),
            legendRow.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 32),
            legendRow.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -32),

            chartView.topAnchor.constraint(equalTo: legendRow.bottomAnchor, constant: 6),
            chartView.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 18),
            chartView.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -18),
            chartView.bottomAnchor.constraint(equalTo: bottomScroll.topAnchor, constant: -10),

            drawerBtn.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -18),
            drawerBtn.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -10),
            drawerBtn.widthAnchor.constraint(equalToConstant: 32),
            drawerBtn.heightAnchor.constraint(equalToConstant: 32),

            bottomScroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 18),
            bottomScroll.trailingAnchor.constraint(equalTo: drawerBtn.leadingAnchor, constant: -12),
            bottomScroll.centerYAnchor.constraint(equalTo: drawerBtn.centerYAnchor),
            bottomScroll.heightAnchor.constraint(equalToConstant: 34),

            periodStack.topAnchor.constraint(equalTo: bottomScroll.contentLayoutGuide.topAnchor),
            periodStack.bottomAnchor.constraint(equalTo: bottomScroll.contentLayoutGuide.bottomAnchor),
            periodStack.leadingAnchor.constraint(equalTo: bottomScroll.contentLayoutGuide.leadingAnchor),
            periodStack.trailingAnchor.constraint(equalTo: bottomScroll.contentLayoutGuide.trailingAnchor),
            periodStack.heightAnchor.constraint(equalTo: bottomScroll.frameLayoutGuide.heightAnchor),
        ])
    }

    private func updateLegendTitles() {
        let hasTrack = bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty
        if hasTrack {
            peerTitleLbl.text = useTrackingIndex ? "跟踪指数" : "同类平均"
            peerArrow.isHidden = false
            peerCtrl.isUserInteractionEnabled = true
        } else {
            peerTitleLbl.text = "同类平均"
            peerArrow.isHidden = true
            peerCtrl.isUserInteractionEnabled = false
        }
        benchNameLbl.text = benchmarkOptions[benchmarkIndex].name
    }

    private func applyPeriod(_ p: String) {
        selectedPeriod = p
        let key = p.components(separatedBy: "(").first ?? p
        for (fullKey, b) in bottomPeriodButtons {
            let on = fullKey == selectedPeriod || (fullKey.components(separatedBy: "(").first == key)
            b.backgroundColor = on ? MarketTheme.primarySoftBackground : .clear
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .semibold : .regular)
        }

        let benchSym = benchmarkOptions[benchmarkIndex].symbol
        let benchMap = benchmarkCache[benchSym] ?? bundle.benchmarkHistory
        let series: [FundPerfPoint]
        if bundle.fullNavHistory.count >= 2 {
            series = MarketService.buildAlignedFundPerfSeries(
                navHistory: bundle.fullNavHistory,
                trackingMap: bundle.trackingIndexHistory,
                peerMap: bundle.peerAvgHistory,
                benchmarkMap: benchMap,
                periodKey: selectedPeriod,
                useTrackingIndex: useTrackingIndex && !bundle.trackingIndexHistory.isEmpty,
                managerStartDate: bundle.currentManagerFundStartDate
            )
        } else {
            series = bundle.perfSeries
        }
        currentRenderedSeries = series
        chartView.periodScale = 1.0
        chartView.benchmarkShift = 0.0
        chartView.points = series
        updateLegend(for: nil)
    }

    private func updateLegend(for point: FundPerfPoint?) {
        let active = point ?? currentRenderedSeries.last ?? bundle.perfSeries.last ?? FundPerfPoint(date: "", fundReturn: 0, peerReturn: 0, benchmarkReturn: 0)
        mainValLbl.text = MarketTheme.formatPercent(active.fundReturn)
        mainValLbl.textColor = MarketTheme.changeColor(for: active.fundReturn)
        peerValLbl.text = MarketTheme.formatPercent(active.peerReturn)
        peerValLbl.textColor = MarketTheme.changeColor(for: active.peerReturn)
        benchValLbl.text = MarketTheme.formatPercent(active.benchmarkReturn)
        benchValLbl.textColor = MarketTheme.changeColor(for: active.benchmarkReturn)
    }

    @objc private func openPeerDropdown() {
        guard let trackName = bundle.trackingIndexName, !bundle.trackingIndexHistory.isEmpty else { return }
        peerArrow.image = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        presentDropdown(
            anchor: peerCtrl,
            width: 220,
            items: [
                ("跟踪指数: \(trackName)", useTrackingIndex),
                ("同类平均: \(bundle.fundTypeText)基金平均", !useTrackingIndex),
            ],
            onDismiss: { [weak self] in
                self?.peerArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
            }
        ) { [weak self] idx in
            guard let self else { return }
            self.useTrackingIndex = (idx == 0)
            self.updateLegendTitles()
            self.applyPeriod(self.selectedPeriod)
        }
    }

    @objc private func openBenchmarkDropdown() {
        benchArrow.image = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        let opts = benchmarkOptions.enumerated().map { ($0.element.name, $0.offset == benchmarkIndex) }
        presentDropdown(
            anchor: benchCtrl,
            width: 106,
            items: opts,
            onDismiss: { [weak self] in
                self?.benchArrow.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
            }
        ) { [weak self] idx in
            guard let self else { return }
            self.benchmarkIndex = idx
            self.updateLegendTitles()
            let sym = self.benchmarkOptions[idx].symbol
            if self.benchmarkCache[sym] != nil {
                self.applyPeriod(self.selectedPeriod)
            } else {
                MarketService.shared.fetchIndexDailyHistory(symbol: sym) { [weak self] map in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        if !map.isEmpty { self.benchmarkCache[sym] = map }
                        self.applyPeriod(self.selectedPeriod)
                    }
                }
            }
        }
    }

    private func presentDropdown(
        anchor: UIView,
        width: CGFloat,
        items: [(title: String, selected: Bool)],
        onDismiss: @escaping () -> Void,
        onSelect: @escaping (Int) -> Void
    ) {
        activeDropdownOverlay?.removeFromSuperview()
        let overlay = UIControl(frame: view.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        view.addSubview(overlay)
        activeDropdownOverlay = overlay

        let close: () -> Void = { [weak self, weak overlay] in
            overlay?.removeFromSuperview()
            if self?.activeDropdownOverlay === overlay { self?.activeDropdownOverlay = nil }
            onDismiss()
        }
        overlay.addAction(UIAction { _ in close() }, for: .touchUpInside)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 10
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.12
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)
        card.layer.borderWidth = 0.5
        card.layer.borderColor = UIColor.separator.withAlphaComponent(0.3).cgColor

        let anchorRect = anchor.convert(anchor.bounds, to: view)
        let rowH: CGFloat = 38
        let x = min(view.bounds.width - width - 16, max(16, anchorRect.midX - width / 2))
        let y = anchorRect.maxY + 4
        card.frame = CGRect(x: x, y: y, width: width, height: CGFloat(items.count) * rowH)
        overlay.addSubview(card)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.frame = card.bounds
        stack.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        card.addSubview(stack)

        for (i, item) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(item.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13, weight: item.selected ? .semibold : .regular)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.setTitleColor(item.selected ? MarketTheme.primaryColor : .label, for: .normal)
            btn.contentHorizontalAlignment = width > 140 ? .left : .center
            btn.applyContentInsets(UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10))
            btn.heightAnchor.constraint(equalToConstant: rowH).isActive = true
            btn.addAction(UIAction { _ in
                close()
                onSelect(i)
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            if i < items.count - 1 {
                let sepWrap = UIView()
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
                sep.translatesAutoresizingMaskIntoConstraints = false
                sepWrap.addSubview(sep)
                NSLayoutConstraint.activate([
                    sepWrap.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                    sep.topAnchor.constraint(equalTo: sepWrap.topAnchor),
                    sep.bottomAnchor.constraint(equalTo: sepWrap.bottomAnchor),
                    sep.leadingAnchor.constraint(equalTo: sepWrap.leadingAnchor, constant: 12),
                    sep.trailingAnchor.constraint(equalTo: sepWrap.trailingAnchor, constant: -12),
                ])
                stack.addArrangedSubview(sepWrap)
            }
        }
    }

    /// 右侧滑出周期选择抽屉（对齐图8与图10：第一行5个短周期单行不换行）
    @objc private func openPeriodDrawer() {
        guard drawerOverlay == nil else { return }

        let overlay = UIView()
        overlay.backgroundColor = .clear
        overlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(overlay)

        let backdrop = UIControl()
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.38)
        backdrop.alpha = 0
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        backdrop.addTarget(self, action: #selector(closePeriodDrawer), for: .touchUpInside)
        overlay.addSubview(backdrop)

        let drawer = UIView()
        drawer.backgroundColor = MarketTheme.cardBackground
        drawer.layer.cornerRadius = 18
        drawer.layer.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
        drawer.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(drawer)

        let titleLbl = UILabel()
        titleLbl.text = "周期选择"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.addTarget(self, action: #selector(closePeriodDrawer), for: .touchUpInside)

        let head = UIStackView(arrangedSubviews: [titleLbl, UIView(), closeBtn])
        head.axis = .horizontal
        head.alignment = .center

        let shortPeriods = allPeriods.filter { !$0.contains("(") }
        let longPeriods = allPeriods.filter { $0.contains("(") }

        let shortRow = UIStackView()
        shortRow.axis = .horizontal
        shortRow.distribution = .fillEqually
        shortRow.spacing = 6
        for p in shortPeriods {
            shortRow.addArrangedSubview(makeDrawerPill(title: p, compact: true))
        }

        let contentStack = UIStackView(arrangedSubviews: [head, shortRow])
        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        var idx = 0
        while idx < longPeriods.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .center
            row.addArrangedSubview(makeDrawerPill(title: longPeriods[idx], compact: false))
            if idx + 1 < longPeriods.count, longPeriods[idx].count + longPeriods[idx + 1].count < 24 {
                row.addArrangedSubview(makeDrawerPill(title: longPeriods[idx + 1], compact: false))
                idx += 2
            } else {
                idx += 1
            }
            row.addArrangedSubview(UIView())
            contentStack.addArrangedSubview(row)
        }

        drawer.addSubview(contentStack)

        let drawerWidth: CGFloat = min(410, max(350, view.bounds.width * 0.48))
        let trailing = drawer.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: drawerWidth)
        drawerTrailingConstraint = trailing

        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            backdrop.topAnchor.constraint(equalTo: overlay.topAnchor),
            backdrop.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
            backdrop.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),

            drawer.topAnchor.constraint(equalTo: overlay.topAnchor),
            drawer.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),
            drawer.widthAnchor.constraint(equalToConstant: drawerWidth),
            trailing,

            contentStack.topAnchor.constraint(equalTo: drawer.safeAreaLayoutGuide.topAnchor, constant: 18),
            contentStack.leadingAnchor.constraint(equalTo: drawer.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: drawer.safeAreaLayoutGuide.trailingAnchor, constant: -16),
        ])

        drawerOverlay = overlay
        overlay.layoutIfNeeded()
        trailing.constant = 0
        UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut]) {
            backdrop.alpha = 1
            overlay.layoutIfNeeded()
        }
    }

    private func makeDrawerPill(title: String, compact: Bool) -> UIButton {
        let key = title.components(separatedBy: "(").first ?? title
        let curKey = selectedPeriod.components(separatedBy: "(").first ?? selectedPeriod
        let on = title == selectedPeriod || key == curKey
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: on ? .semibold : .regular)
        b.titleLabel?.numberOfLines = 1
        b.titleLabel?.lineBreakMode = .byClipping
        b.setTitleColor(on ? MarketTheme.primaryColor : .label, for: .normal)
        b.backgroundColor = on ? MarketTheme.primarySoftBackground : MarketTheme.cardBackground
        b.layer.cornerRadius = 17
        b.layer.borderWidth = on ? 0 : 0.8
        b.layer.borderColor = UIColor.separator.withAlphaComponent(0.55).cgColor
        b.applyContentInsets(UIEdgeInsets(top: 6, left: compact ? 6 : 12, bottom: 6, right: compact ? 6 : 12))
        b.heightAnchor.constraint(equalToConstant: 34).isActive = true
        b.addAction(UIAction { [weak self] _ in
            self?.applyPeriod(title)
            self?.closePeriodDrawer()
        }, for: .touchUpInside)
        return b
    }

    @objc private func closePeriodDrawer() {
        guard let overlay = drawerOverlay else { return }
        drawerTrailingConstraint?.constant = 440
        UIView.animate(withDuration: 0.22, animations: {
            overlay.subviews.first?.alpha = 0
            overlay.layoutIfNeeded()
        }) { _ in
            overlay.removeFromSuperview()
            self.drawerOverlay = nil
            self.drawerTrailingConstraint = nil
        }
    }

    @objc private func closeTapped() {
        onDone(selectedPeriod, benchmarkIndex, useTrackingIndex, benchmarkCache)
        dismiss(animated: true)
    }
}
