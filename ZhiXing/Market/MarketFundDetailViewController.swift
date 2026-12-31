//
//  MarketFundDetailViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import SafariServices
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
            // 真实最大回撤区间计算（高点 peakIdx → 谷底 troughIdx → 修复点 recEndIdx → 后续走势）
            let dd = Self.computeMaxDrawdown(from: pts)
            let peakIdx = dd.peakIdx
            let troughIdx = dd.troughIdx
            let recEndIdx = dd.recoveryIdx ?? (pts.count - 1)
            let realDD = dd.maxDrawdownPct

            // 仅在谷底至修复完成点（或仍在修复时至末点）绘制淡红背景带（对齐图2）
            if troughIdx < recEndIdx {
                let shadeRect = CGRect(x: toX(troughIdx), y: y0, width: max(4, toX(recEndIdx) - toX(troughIdx)), height: usableH)
                MarketTheme.upColor.withAlphaComponent(0.10).setFill()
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
            if troughIdx < recEndIdx {
                strokeRange(troughIdx ... recEndIdx, color: MarketTheme.upColor, width: 2.0)
            }
            // 修复完成后，后续曲线恢复常规浅色线条（对齐图2）
            if let recIdx = dd.recoveryIdx, recIdx < pts.count - 1 {
                strokeRange(recIdx ... (pts.count - 1), color: MarketTheme.primaryColor.withAlphaComponent(0.28), width: 1.4)
            }

            // 关键节点圆点（高点绿点、谷底绿点、修复完成点红点）
            let peakPt = CGPoint(x: toX(peakIdx), y: toYPlot(pts[peakIdx].fundReturn))
            let troughPt = CGPoint(x: toX(troughIdx), y: toYPlot(pts[troughIdx].fundReturn))
            let recPt = CGPoint(x: toX(recEndIdx), y: toYPlot(pts[recEndIdx].fundReturn))
            MarketTheme.downColor.setFill()
            UIBezierPath(ovalIn: CGRect(x: peakPt.x - 2.5, y: peakPt.y - 2.5, width: 5, height: 5)).fill()
            UIBezierPath(ovalIn: CGRect(x: troughPt.x - 2.5, y: troughPt.y - 2.5, width: 5, height: 5)).fill()
            MarketTheme.upColor.setFill()
            UIBezierPath(ovalIn: CGRect(x: recPt.x - 2.5, y: recPt.y - 2.5, width: 5, height: 5)).fill()

            // 标注气泡（绿色「最大回撤X.XX%」在谷底左侧，红色「X天修复 / 正在修复中」在修复点上方）
            let ddLabel = String(format: "最大回撤%.2f%%", realDD)
            let ddX = max(x0 + 4, min(troughPt.x - 94, x1 - 150))
            let ddY = max(y0 + 24, min(y1 - 24, troughPt.y + 4))
            drawBadge(ddLabel, at: CGPoint(x: ddX, y: ddY), bg: MarketTheme.downColor.withAlphaComponent(0.85))

            let recLabel = dd.recoveryDays.map { "\($0)天修复" } ?? "正在修复中"
            let recX = max(x0 + 4, min(x1 - 74, recPt.x - 42))
            let recY = max(y0 + 4, min(y1 - 44, min(troughPt.y, recPt.y) - 28))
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
    static func computeMaxDrawdown(from pts: [FundPerfPoint]) -> (maxDrawdownPct: Double, peakIdx: Int, troughIdx: Int, recoveryIdx: Int?, recoveryDays: Int?) {
        guard pts.count >= 2 else { return (0, 0, 0, nil, nil) }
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

        var recIdx: Int?
        var recDays: Int?
        let targetVal = max(0.0001, 1.0 + pts[bestPeak].fundReturn / 100.0)
        if bestTrough < pts.count - 1 {
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd"
            for j in (bestTrough + 1) ..< pts.count {
                let v = max(0.0001, 1.0 + pts[j].fundReturn / 100.0)
                if v >= targetVal {
                    recIdx = j
                    if let d1 = df.date(from: pts[bestTrough].date), let d2 = df.date(from: pts[j].date) {
                        recDays = max(1, Int(d2.timeIntervalSince(d1) / 86400.0))
                    } else {
                        recDays = max(1, j - bestTrough)
                    }
                    break
                }
            }
        }
        return (bestDD, bestPeak, bestTrough, recIdx, recDays)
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
    private var isBondTrackFund: Bool {
        bundle.fundTypeText.contains("债") && bundle.trackingIndexName == nil
    }

    private var benchmarkOptions: [(name: String, symbol: String)] {
        if isBondTrackFund {
            return [
                ("赛道表现", "sh000012"),
                ("沪深300", "sh000300"),
                ("中证500", "sh000905"),
                ("上证50", "sh000016"),
                ("上证指数", "sh000001"),
                ("深证成指", "sz399001"),
            ]
        }
        return [
            ("沪深300", "sh000300"),
            ("中证500", "sh000905"),
            ("上证50", "sh000016"),
            ("上证指数", "sh000001"),
            ("深证成指", "sz399001"),
        ]
    }

    private var benchmarkCache: [String: [String: Double]] = [:]

    private var selectedPeriod = "近1年"
    private var benchmarkIndex = 0
    private var useTrackingIndex = true
    private var inlinePerfUseTrackingIndex = true
    private var chartModeIndex = 0 // 0=业绩走势, 1=回撤修复
    private var inlinePerfTabIndex = 0 // 0=历史业绩, 1=历史净值, 2=定投收益, 3=历史分红
    private var holdingsExpanded = false
    private var isRenderingSharePoster = false

    // 动态可刷新区域容器（真实数据到达后刷新）
    private let heroSubLbl = UILabel()
    private let heroMetricsSlot = UIStackView()
    private let quotaSlot = UIStackView()
    private let analysisSlot = UIStackView()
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
    private var heroHeaderView: UIView?
    private let perfSection = UIStackView()
    private let holdSection = UIStackView()
    private let profileSection = UIStackView()
    private let rulesSection = UIStackView()
    private let screenshotObserver = MarketScreenshotShareObserver()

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
    private let discussionUnreadDot = UIView()
    private var latestDiscussionPostId: String?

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

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        screenshotObserver.start(in: self) { [weak self] in
            guard let self else { return nil }
            let pts = self.bundle.perfSeries.suffix(60).map(\.fundReturn)
            let riskTag = "\(self.bundle.riskLevelText) · \(self.bundle.fundTypeText)"
            let payload: MarketSharePayload = .fund(
                quote: self.bundle.quote,
                oneYearPct: self.bundle.oneYearPct,
                dayPct: self.bundle.quote.changePercent,
                navText: self.bundle.quote.formattedPrice,
                riskTag: riskTag,
                points: pts
            )
            return (payload, self.renderFundDetailFullPoster())
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        screenshotObserver.stop()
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
            let hasTrack = (updated.trackingIndexName != nil && !updated.trackingIndexHistory.isEmpty) || self.isBondTrackFund
            self.useTrackingIndex = hasTrack
            self.inlinePerfUseTrackingIndex = hasTrack
            self.benchmarkIndex = 0
            if self.isBondTrackFund, self.benchmarkCache["sh000012"] == nil {
                MarketService.shared.fetchIndexDailyHistory(symbol: "sh000012") { [weak self] map in
                    DispatchQueue.main.async {
                        guard let self, !map.isEmpty else { return }
                        self.benchmarkCache["sh000012"] = map
                        self.updatePerfChart()
                    }
                }
            }
            self.heroSubLbl.text = "\(updated.quote.code) ｜ \(updated.fundTypeText) ｜ \(updated.riskLevelText)"
            self.reloadHeroAndDynamicCards()
            self.updateWatchAndHoldingButtons()
            self.rebuildQuickPeriodButtons()
            self.updateLegendTitles()
            self.updatePerfChart()
            self.renderInlinePerfTab()

            // 刷新「基金持仓」「基金档案」「基金经理」与「交易规则 + 基金公司 + 基金产品概要」
            self.holdSection.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.holdSection.addArrangedSubview(self.buildHoldingsCard())
            self.renderInlineHoldings()

            self.profileSection.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.profileSection.addArrangedSubview(self.buildProfileSummaryCard())
            self.profileSection.addArrangedSubview(self.buildManagersInlineCard())

            self.rebuildRulesSection()

            self.analysisSlot.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.analysisSlot.addArrangedSubview(self.buildFundAnalysisCard())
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

        let shareBtn = UIButton(type: .system)
        shareBtn.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)), for: .normal)
        shareBtn.tintColor = .white
        shareBtn.translatesAutoresizingMaskIntoConstraints = false
        shareBtn.addTarget(self, action: #selector(openShareFund), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16.5, weight: .medium)), for: .normal)
        searchBtn.tintColor = .white
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let stickyName = UILabel()
        stickyName.text = bundle.quote.name
        stickyName.font = .systemFont(ofSize: 16.5, weight: .semibold)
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
        navRow.addSubview(shareBtn)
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
            searchBtn.widthAnchor.constraint(equalToConstant: 32),
            searchBtn.heightAnchor.constraint(equalToConstant: 32),

            shareBtn.trailingAnchor.constraint(equalTo: searchBtn.leadingAnchor, constant: -4),
            shareBtn.centerYAnchor.constraint(equalTo: navRow.centerYAnchor, constant: -1.5),
            shareBtn.widthAnchor.constraint(equalToConstant: 32),
            shareBtn.heightAnchor.constraint(equalToConstant: 32),

            stickyTitleStack.leadingAnchor.constraint(equalTo: backBtn.trailingAnchor, constant: 8),
            stickyTitleStack.trailingAnchor.constraint(equalTo: shareBtn.leadingAnchor, constant: -8),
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
        bottomBar.zx_configureGlassSurface(
            cornerRadius: 0,
            level: .elevated,
            solidBackground: MarketTheme.cardBackground,
            showsShadow: false
        )
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let topLine = UIView()
        topLine.backgroundColor = .separator
        topLine.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(topLine)

        let discussBtn = makeDiscussionBottomButton(action: #selector(openDiscussion))
        let pkBtn = makePKBottomButton(action: #selector(openCompare))
        bottomWatchBtn.addTarget(self, action: #selector(toggleWatch), for: .touchUpInside)
        bottomWatchBtn.widthAnchor.constraint(equalToConstant: 48).isActive = true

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

        let row = UIStackView(arrangedSubviews: [discussBtn, pkBtn, bottomWatchBtn, splitActionPill])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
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

    private func makeDiscussionBottomButton(action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 22))
        let bubbleImg = renderer.image { _ in
            let strokeColor = UIColor.secondaryLabel
            strokeColor.setStroke()
            // 支付宝同款圆角对话气泡（左下小尖角 + 内部微笑弧线）
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 6, y: 2.5))
            path.addLine(to: CGPoint(x: 18, y: 2.5))
            path.addQuadCurve(to: CGPoint(x: 21.5, y: 6), controlPoint: CGPoint(x: 21.5, y: 2.5))
            path.addLine(to: CGPoint(x: 21.5, y: 14.5))
            path.addQuadCurve(to: CGPoint(x: 18, y: 18), controlPoint: CGPoint(x: 21.5, y: 18))
            path.addLine(to: CGPoint(x: 8.5, y: 18))
            path.addLine(to: CGPoint(x: 4.5, y: 20.5))
            path.addLine(to: CGPoint(x: 4.5, y: 17.5))
            path.addQuadCurve(to: CGPoint(x: 2.5, y: 14.5), controlPoint: CGPoint(x: 2.5, y: 17.5))
            path.addLine(to: CGPoint(x: 2.5, y: 6))
            path.addQuadCurve(to: CGPoint(x: 6, y: 2.5), controlPoint: CGPoint(x: 2.5, y: 2.5))
            path.close()
            path.lineWidth = 1.4
            path.lineJoinStyle = .round
            path.stroke()

            let smile = UIBezierPath()
            smile.move(to: CGPoint(x: 8.5, y: 10.5))
            smile.addQuadCurve(to: CGPoint(x: 15.5, y: 10.5), controlPoint: CGPoint(x: 12, y: 13.8))
            smile.lineWidth = 1.4
            smile.lineCapStyle = .round
            smile.stroke()
        }.withRenderingMode(.alwaysTemplate)

        var config = UIButton.Configuration.plain()
        config.image = bubbleImg
        config.title = "讨论区"
        config.imagePlacement = .top
        config.imagePadding = 2
        config.contentInsets = .zero
        config.baseForegroundColor = .secondaryLabel
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        btn.configuration = config
        btn.widthAnchor.constraint(equalToConstant: 46).isActive = true
        btn.addTarget(self, action: action, for: .touchUpInside)

        // 右上角未读红点（有新帖且未看过时显示）
        discussionUnreadDot.backgroundColor = .systemRed
        discussionUnreadDot.layer.cornerRadius = 3.5
        discussionUnreadDot.layer.borderWidth = 1.0
        discussionUnreadDot.layer.borderColor = UIColor.systemBackground.cgColor
        discussionUnreadDot.isHidden = true
        discussionUnreadDot.isUserInteractionEnabled = false
        discussionUnreadDot.translatesAutoresizingMaskIntoConstraints = false
        btn.addSubview(discussionUnreadDot)
        NSLayoutConstraint.activate([
            discussionUnreadDot.topAnchor.constraint(equalTo: btn.topAnchor, constant: 1),
            discussionUnreadDot.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -8),
            discussionUnreadDot.widthAnchor.constraint(equalToConstant: 7),
            discussionUnreadDot.heightAnchor.constraint(equalToConstant: 7),
        ])

        checkDiscussionUnreadDot()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDiscussionReadChanged),
            name: FundDiscussionReadStore.didChangeNotification,
            object: nil
        )
        return btn
    }

    private func checkDiscussionUnreadDot() {
        let code = bundle.quote.code
        FundDiscussionService.shared.fetchLatestPostId(fundCode: code) { [weak self] latestId in
            guard let self else { return }
            self.latestDiscussionPostId = latestId
            guard let latestId, !latestId.isEmpty else {
                self.discussionUnreadDot.isHidden = true
                return
            }
            let seenId = FundDiscussionReadStore.shared.lastSeenPostId(for: code)
            self.discussionUnreadDot.isHidden = (seenId == latestId)
        }
    }

    @objc private func handleDiscussionReadChanged() {
        guard let latestId = latestDiscussionPostId else {
            discussionUnreadDot.isHidden = true
            return
        }
        let seenId = FundDiscussionReadStore.shared.lastSeenPostId(for: bundle.quote.code)
        discussionUnreadDot.isHidden = (seenId == latestId)
    }

    @objc private func openDiscussion() {
        if let latestId = latestDiscussionPostId {
            FundDiscussionReadStore.shared.markSeen(fundCode: bundle.quote.code, latestPostId: latestId)
            discussionUnreadDot.isHidden = true
        }
        let cachedEst = MarketFundWatchlistViewController.cachedFundEstimate(for: bundle.quote.code)?.estPct
        let vc = MarketFundDiscussionViewController(bundle: bundle, liveEstPct: cachedEst)
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openShareFund() {
        let pts = bundle.perfSeries.suffix(60).map(\.fundReturn)
        let riskTag = "\(bundle.riskLevelText) · \(bundle.fundTypeText)"
        let fullPoster = renderFundDetailFullPoster()
        MarketShareCardSheetViewController.present(
            from: self,
            payload: .fund(
                quote: bundle.quote,
                oneYearPct: bundle.oneYearPct,
                dayPct: bundle.quote.changePercent,
                navText: bundle.quote.formattedPrice,
                riskTag: riskTag,
                points: pts
            ),
            customPosterImage: fullPoster
        )
    }

    /// 合成与基金详情页视觉完全一致的整页高清长图（顶部全宽星空/皮肤头 + 重叠衔接的核心指标卡 + 当前选中的业绩/回撤/历史Tab + 全部展开的重仓股票/基金/债券 + 基金档案/基金经理/交易规则/基金公司，排除「基金产品概要」）
    private func renderFundDetailFullPoster() -> UIImage? {
        guard let hh = heroHeaderView else { return nil }
        let pageW = max(scrollView.bounds.width, view.bounds.width)
        guard pageW > 40 else { return nil }

        // 临时展开全部重仓（股票/基金/债券），并隐藏「基金产品概要」卡片
        isRenderingSharePoster = true
        renderInlineHoldings()
        let productSummaryCard: UIView? = rulesSection.arrangedSubviews.count >= 3 ? rulesSection.arrangedSubviews.last : nil
        let prevProductHidden = productSummaryCard?.isHidden ?? false
        productSummaryCard?.isHidden = true
        view.layoutIfNeeded()

        defer {
            isRenderingSharePoster = false
            renderInlineHoldings()
            productSummaryCard?.isHidden = prevProductHidden
            view.layoutIfNeeded()
        }

        let cardInset: CGFloat = 14
        let overlap: CGFloat = 20
        let gap: CGFloat = 12
        let footerH: CGFloat = 44

        let heroH = hh.bounds.height
        let metricsH = heroMetricsSlot.isHidden ? 0 : heroMetricsSlot.bounds.height
        let perfH = perfSection.isHidden ? 0 : perfSection.bounds.height
        let holdH = holdSection.isHidden ? 0 : holdSection.bounds.height
        let profileH = profileSection.isHidden ? 0 : profileSection.bounds.height
        let rulesH = rulesSection.isHidden ? 0 : rulesSection.bounds.height

        var totalH = heroH
        if metricsH > 0 { totalH = max(totalH, heroH - overlap + metricsH) }
        if perfH > 0 { totalH += gap + perfH }
        if holdH > 0 { totalH += gap + holdH }
        if profileH > 0 { totalH += gap + profileH }
        if rulesH > 0 { totalH += gap + rulesH }
        totalH += footerH

        let scale: CGFloat = totalH > 3600 ? 2.0 : 3.0
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let isDark = traitCollection.userInterfaceStyle == .dark
        let bgCol = FundSurfaceTheme.pageBackground.resolvedColor(with: traitCollection)

        return UIGraphicsImageRenderer(size: CGSize(width: pageW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext

            // 1. 与基金详情页完全一致的页面底色（无多余外边框）
            bgCol.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: pageW, height: totalH))

            // 2. 顶部全宽皮肤/星空头部
            cg.saveGState()
            hh.layer.render(in: cg)
            cg.restoreGState()

            var curY = heroH - overlap

            // 3. 核心收益指标卡（与实际页面一致向上重叠 20pt）
            if metricsH > 0 {
                cg.saveGState()
                cg.translateBy(x: cardInset, y: curY)
                heroMetricsSlot.layer.render(in: cg)
                cg.restoreGState()
                curY += metricsH
            }

            // 4. 业绩区（严格保留当前选中的 业绩走势/回撤修复 及 历史业绩/历史净值/定投收益/历史分红）
            if perfH > 0 {
                curY += gap
                cg.saveGState()
                cg.translateBy(x: cardInset, y: curY)
                perfSection.layer.render(in: cg)
                cg.restoreGState()
                curY += perfH
            }

            // 5. 持仓区（完整展示全部重仓股票 / 基金 / 债券）
            if holdH > 0 {
                curY += gap
                cg.saveGState()
                cg.translateBy(x: cardInset, y: curY)
                holdSection.layer.render(in: cg)
                cg.restoreGState()
                curY += holdH
            }

            // 6. 基金档案 & 基金经理
            if profileH > 0 {
                curY += gap
                cg.saveGState()
                cg.translateBy(x: cardInset, y: curY)
                profileSection.layer.render(in: cg)
                cg.restoreGState()
                curY += profileH
            }

            // 7. 交易规则 & 基金公司（已隐藏基金产品概要）
            if rulesH > 0 {
                curY += gap
                cg.saveGState()
                cg.translateBy(x: cardInset, y: curY)
                rulesSection.layer.render(in: cg)
                cg.restoreGState()
            }

            // 8. 底部品牌水印
            let footY = totalH - 30
            let footCol: UIColor = isDark ? UIColor.white.withAlphaComponent(0.45) : UIColor.black.withAlphaComponent(0.40)
            let leftText = "知行 · \(bundle.quote.name) (\(bundle.quote.code))"
            (leftText as NSString).draw(
                in: CGRect(x: cardInset + 2, y: footY, width: pageW - cardInset * 2 - 115, height: 18),
                withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: footCol]
            )
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            let nowStr = df.string(from: Date())
            let rAttr: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular), .foregroundColor: footCol]
            let rSize = (nowStr as NSString).size(withAttributes: rAttr)
            (nowStr as NSString).draw(at: CGPoint(x: pageW - cardInset - 2 - rSize.width, y: footY), withAttributes: rAttr)
        }
    }

    private func makePKBottomButton(action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 22))
        let pkImg = renderer.image { ctx in
            let cg = ctx.cgContext
            let strokeColor = UIColor.secondaryLabel
            strokeColor.setStroke()
            let rect = CGRect(x: 2, y: 2, width: 17.5, height: 18)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 3.5)
            path.lineWidth = 1.4
            path.stroke()
            // 右侧小尖角（对齐图3 PK 标签样式）
            let tip = UIBezierPath()
            tip.move(to: CGPoint(x: 19.5, y: 8.5))
            tip.addLine(to: CGPoint(x: 22.5, y: 11))
            tip.addLine(to: CGPoint(x: 19.5, y: 13.5))
            tip.lineWidth = 1.4
            tip.lineJoinStyle = .round
            tip.stroke()
            cg.setFillColor(UIColor.clear.cgColor)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 9.5, weight: .bold),
                .foregroundColor: strokeColor,
            ]
            let txt = "PK" as NSString
            let sz = txt.size(withAttributes: attrs)
            txt.draw(at: CGPoint(x: rect.midX - sz.width / 2, y: rect.midY - sz.height / 2), withAttributes: attrs)
        }.withRenderingMode(.alwaysTemplate)

        var config = UIButton.Configuration.plain()
        config.image = pkImg
        config.title = "对比"
        config.imagePlacement = .top
        config.imagePadding = 2
        config.contentInsets = .zero
        config.baseForegroundColor = .secondaryLabel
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
        heroHeaderView = heroHeader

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
        analysisSlot.axis = .vertical
        analysisSlot.addArrangedSubview(buildFundAnalysisCard())
        perfSection.addArrangedSubview(analysisSlot)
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
        rebuildRulesSection()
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

        // 实时涨跌估算（基于持仓/跟踪指数实时行情加权计算，始终展示）
        let estWrap = UIView()
        let estSep = UIView()
        estSep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        estSep.translatesAutoresizingMaskIntoConstraints = false
        let estTitle = UILabel()
        estTitle.text = "涨跌估算"
        estTitle.font = .systemFont(ofSize: 13, weight: .regular)
        estTitle.textColor = .secondaryLabel
        let estInfoBtn = UIButton(type: .system)
        estInfoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)), for: .normal)
        estInfoBtn.tintColor = .tertiaryLabel
        estInfoBtn.translatesAutoresizingMaskIntoConstraints = false
        estInfoBtn.widthAnchor.constraint(equalToConstant: 20).isActive = true
        estInfoBtn.heightAnchor.constraint(equalToConstant: 20).isActive = true
        estInfoBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            FundCompareResultViewController.presentMetricInfoSheet(
                on: self.view,
                title: "涨跌估算",
                message: "主动或持仓型基金：依据前十大重仓股权重与实时涨跌幅加权，并按最新总股票仓位（GP）折算：∑(股票涨跌 × 权重) / ∑权重 × 股票仓位系数。\n\nETF 联接 / FOF 基金：按所持场内 ETF 实时涨跌幅加权 × 最新基金持仓占比（JJ）折算，剔除现金仓位影响。\n\n指数或 QDII 基金：优先取跟踪指数涨跌 × 实际股票仓位系数（无仓位默认 95%）；海外 QDII 人民币份额进一步叠加汇率：(1 + 指数涨跌 × 仓位) × (1 + 汇率涨跌) - 1。\n\n估算结果仅供参考，实际收益请以基金公司官方公布的净值为准。"
            )
        }, for: .touchUpInside)
        let estTitleWrap = UIStackView(arrangedSubviews: [estTitle, estInfoBtn])
        estTitleWrap.axis = .horizontal
        estTitleWrap.alignment = .center
        estTitleWrap.spacing = 2
        let estPctLbl = UILabel()
        estPctLbl.text = "--"
        estPctLbl.textColor = .tertiaryLabel
        estPctLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        let estNavLbl = UILabel()
        estNavLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular)
        estNavLbl.textColor = .secondaryLabel
        let estTimeLbl = UILabel()
        estTimeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        estTimeLbl.textColor = .tertiaryLabel
        let estRow = UIStackView(arrangedSubviews: [estTitleWrap, estPctLbl, estNavLbl, UIView(), estTimeLbl])
        estRow.axis = .horizontal
        estRow.alignment = .center
        estRow.spacing = 8
        estRow.translatesAutoresizingMaskIntoConstraints = false
        estWrap.addSubview(estSep)
        estWrap.addSubview(estRow)
        NSLayoutConstraint.activate([
            estSep.topAnchor.constraint(equalTo: estWrap.topAnchor),
            estSep.leadingAnchor.constraint(equalTo: estWrap.leadingAnchor, constant: 14),
            estSep.trailingAnchor.constraint(equalTo: estWrap.trailingAnchor, constant: -14),
            estSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            estRow.topAnchor.constraint(equalTo: estSep.bottomAnchor, constant: 11),
            estRow.leadingAnchor.constraint(equalTo: estWrap.leadingAnchor, constant: 14),
            estRow.trailingAnchor.constraint(equalTo: estWrap.trailingAnchor, constant: -14),
            estRow.bottomAnchor.constraint(equalTo: estWrap.bottomAnchor, constant: -11),
        ])
        vStack.addArrangedSubview(estWrap)

        let fundCodeDigits = bundle.quote.code.filter(\.isNumber)
        if fundCodeDigits.count == 6 {
            MarketFundWatchlistViewController.fetchRealTimeFundEstimate(code: fundCodeDigits, name: bundle.quote.name, nav: bundle.quote.price) { estPct, estNav, estTime in
                DispatchQueue.main.async {
                    if let estPct {
                        estPctLbl.text = MarketTheme.formatPercent(estPct)
                        estPctLbl.textColor = MarketTheme.changeColor(for: estPct)
                        estNavLbl.text = estNav.map { String(format: "(%.4f)", $0) } ?? ""
                        estTimeLbl.text = estTime ?? ""
                    } else if let sq = self.bundle.relatedSectorQuote, sq.price > 0 || sq.changePercent != 0 {
                        let name = self.bundle.quote.name
                        let factor: Double = (name.contains("指数") || name.contains("联接") || name.contains("ETF")) ? 0.95 : 1.0
                        let pct = sq.changePercent * factor
                        let nav = self.bundle.quote.price > 0 ? self.bundle.quote.price * (1.0 + pct / 100.0) : 0
                        estPctLbl.text = MarketTheme.formatPercent(pct)
                        estPctLbl.textColor = MarketTheme.changeColor(for: pct)
                        estNavLbl.text = nav > 0 ? String(format: "(%.4f)", nav) : ""
                        estTimeLbl.text = estTime ?? ""
                    }
                }
            }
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
        let denied = MarketStore.shared.isQuotaRemindDenied(for: bundle.quote.id)
        var cfg = UIButton.Configuration.plain()
        cfg.image = UIImage(
            systemName: enabled ? "bell.fill" : "bell",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12.5, weight: .regular)
        )
        cfg.title = enabled ? "已提醒" : "变动提醒"
        cfg.imagePadding = 5
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        cfg.baseForegroundColor = (enabled || denied) ? .tertiaryLabel : .secondaryLabel
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 12, weight: .medium)
            return out
        }
        quotaRemindButton.configuration = cfg
        quotaRemindButton.isEnabled = !enabled && !denied
        quotaRemindButton.layer.cornerRadius = 14
        quotaRemindButton.clipsToBounds = true
        quotaRemindButton.backgroundColor = .clear
        quotaRemindButton.layer.borderWidth = 1.0 / UIScreen.main.scale
        quotaRemindButton.layer.borderColor = UIColor.separator.withAlphaComponent((enabled || denied) ? 0.18 : 0.28).cgColor
    }

    @objc private func quotaRemindTapped() {
        guard !MarketStore.shared.isQuotaRemindEnabled(for: bundle.quote.id),
              !MarketStore.shared.isQuotaRemindDenied(for: bundle.quote.id)
        else { return }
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
        } else if isBondTrackFund {
            perfPeerTitleLbl.text = useTrackingIndex ? "同赛道平均" : "同类平均"
            perfPeerArrow.isHidden = false
            perfPeerCtrl.isUserInteractionEnabled = true
        } else {
            perfPeerTitleLbl.text = "同类平均"
            perfPeerArrow.isHidden = true
            perfPeerCtrl.isUserInteractionEnabled = false
        }
        let safeIdx = min(benchmarkIndex, max(0, benchmarkOptions.count - 1))
        perfBenchNameLbl.text = benchmarkOptions[safeIdx].name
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
        let hasTrack = bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty
        guard hasTrack || isBondTrackFund else { return }
        perfPeerArrow.image = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        let options: [(String, Bool)] = {
            if let trackName = bundle.trackingIndexName, hasTrack {
                return [
                    ("跟踪指数: \(trackName)", useTrackingIndex),
                    ("同类平均: \(bundle.fundTypeText)基金平均", !useTrackingIndex),
                ]
            }
            let trackSub = bundle.fundTypeText.components(separatedBy: "-").last.flatMap { $0.isEmpty ? nil : $0 } ?? "中长债"
            return [
                ("同赛道平均：\(trackSub)基金平均", useTrackingIndex),
                ("同类平均：\(bundle.fundTypeText)基金平均", !useTrackingIndex),
            ]
        }()
        presentCustomDropdown(anchor: perfPeerCtrl, width: 226, items: options, onDismiss: { [weak self] in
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

        let benchSym = benchmarkOptions[min(benchmarkIndex, max(0, benchmarkOptions.count - 1))].symbol
        let benchMap = benchmarkCache[benchSym] ?? bundle.benchmarkHistory
        let series: [FundPerfPoint]
        if bundle.fullNavHistory.count >= 2 {
            let isBondTrack = bundle.fundTypeText.contains("债") && bundle.trackingIndexName == nil
            let effectiveUseTrack = isBondTrack
                ? (!useTrackingIndex && !bundle.trackingIndexHistory.isEmpty)
                : (useTrackingIndex && !bundle.trackingIndexHistory.isEmpty)
            series = MarketService.buildAlignedFundPerfSeries(
                navHistory: bundle.fullNavHistory,
                trackingMap: bundle.trackingIndexHistory,
                peerMap: bundle.peerAvgHistory,
                benchmarkMap: benchMap,
                periodKey: selectedPeriod,
                useTrackingIndex: effectiveUseTrack,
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
        let displayedFundReturn: Double = {
            if point != nil { return active.fundReturn }
            let cleanKey = selectedPeriod.components(separatedBy: "(").first ?? selectedPeriod
            switch cleanKey {
            case "成立来", "成立以来":
                return bundle.sinceInceptionPct
            case "今年来", "今年以来":
                return bundle.yearToDatePct
            case "近1月", "近3月", "近6月", "近1年", "近3年":
                if let r = bundle.perfRows.first(where: { $0.period == cleanKey })?.changePct {
                    return r
                }
                return active.fundReturn
            default:
                return active.fundReturn
            }
        }()
        perfMainValLbl.text = MarketTheme.formatPercent(displayedFundReturn)
        perfMainValLbl.textColor = MarketTheme.changeColor(for: displayedFundReturn)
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
                guard let self else { return }
                let hasTrack = self.bundle.trackingIndexName != nil && !self.bundle.trackingIndexHistory.isEmpty
                guard hasTrack || self.isBondTrackFund else { return }
                let options: [(String, Bool)] = {
                    if let trackName = self.bundle.trackingIndexName, hasTrack {
                        return [
                            ("跟踪指数: \(trackName)", self.inlinePerfUseTrackingIndex),
                            ("同类平均: \(self.bundle.fundTypeText)基金平均", !self.inlinePerfUseTrackingIndex),
                        ]
                    }
                    let trackSub = self.bundle.fundTypeText.components(separatedBy: "-").last.flatMap { $0.isEmpty ? nil : $0 } ?? "中长债"
                    return [
                        ("同赛道平均：\(trackSub)基金平均", self.inlinePerfUseTrackingIndex),
                        ("同类平均：\(self.bundle.fundTypeText)基金平均", !self.inlinePerfUseTrackingIndex),
                    ]
                }()
                self.presentCustomDropdown(anchor: anchor, width: 226, items: options, onDismiss: {}) { [weak self] idx in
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

    // MARK: - 基金分析卡片（债券/普通基金对齐图1/图2；QDII 基金对齐图7：先看跟踪指数表现 + 后看基金表现）

    private func buildFundAnalysisCard() -> UIView {
        if bundle.isQDII {
            return buildQDIIAnalysisCard()
        }
        let card = makeCard()

        let titleLbl = UILabel()
        titleLbl.text = "基金分析"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)
        titleLbl.textColor = .label
        let subTitleLbl = UILabel()
        subTitleLbl.text = "综合表现"
        subTitleLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
        subTitleLbl.textColor = .secondaryLabel
        let headerRow = UIStackView(arrangedSubviews: [titleLbl, subTitleLbl, UIView()])
        headerRow.axis = .horizontal
        headerRow.alignment = .lastBaseline
        headerRow.spacing = 8

        let headerSep = UIView()
        headerSep.backgroundColor = UIColor.separator.withAlphaComponent(0.16)
        headerSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        // 赛道方向名称
        let trackLabel: String = {
            if let tn = bundle.trackingIndexName, !tn.isEmpty { return tn }
            if let sn = bundle.relatedSectorName, !sn.isEmpty { return sn }
            let parts = bundle.fundTypeText.components(separatedBy: "-")
            if parts.count >= 2, !parts[1].isEmpty { return parts[1] }
            return bundle.fundTypeText
        }()

        let dirLbl = UILabel()
        dirLbl.text = "本基金主要投向 \(trackLabel)"
        dirLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
        dirLbl.textColor = .label
        let infoBtn = UIButton(type: .system)
        infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .regular)), for: .normal)
        infoBtn.tintColor = .tertiaryLabel
        infoBtn.addAction(UIAction { [weak self] _ in
            self?.present(StockInfoModalViewController(
                title: "投资方向说明",
                message: "该信息为产品最新的投资方向，由基金公司根据市场行情和投资策略等决定，可能会有变化，不构成投资建议和保证。"
            ), animated: true)
        }, for: .touchUpInside)
        let dirRow = UIStackView(arrangedSubviews: [dirLbl, infoBtn, UIView()])
        dirRow.axis = .horizontal
        dirRow.alignment = .center
        dirRow.spacing = 5

        // 框1：先看赛道表现（近3年）
        let trackBox = UIView()
        trackBox.backgroundColor = MarketTheme.cardBackground
        trackBox.layer.cornerRadius = 10
        trackBox.layer.borderWidth = 1.0 / UIScreen.main.scale
        trackBox.layer.borderColor = UIColor.separator.withAlphaComponent(0.25).cgColor

        let trackCaption = UILabel()
        trackCaption.text = "先看赛道表现（近3年）"
        trackCaption.font = .systemFont(ofSize: 12.5, weight: .regular)
        trackCaption.textColor = .secondaryLabel

        let track3YText: String = {
            if let r3 = bundle.perfRows.first(where: { $0.period == "近3年" }) {
                if r3.peerAvgText != "--" { return r3.peerAvgText }
                if r3.indexText != "--" { return r3.indexText }
            }
            return "--"
        }()
        let track3YColor: UIColor = {
            if track3YText.hasPrefix("+") { return MarketTheme.upColor }
            if track3YText.hasPrefix("-"), track3YText != "--" { return MarketTheme.downColor }
            return .secondaryLabel
        }()

        let trackNameLbl = UILabel()
        trackNameLbl.text = trackLabel
        trackNameLbl.font = .systemFont(ofSize: 18, weight: .semibold)
        trackNameLbl.textColor = .label
        let trackRetLbl = UILabel()
        trackRetLbl.text = track3YText
        trackRetLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
        trackRetLbl.textColor = track3YColor
        let trackValRow = UIStackView(arrangedSubviews: [trackNameLbl, trackRetLbl, UIView()])
        trackValRow.axis = .horizontal
        trackValRow.alignment = .lastBaseline
        trackValRow.spacing = 8

        let trackInner = UIStackView(arrangedSubviews: [trackCaption, trackValRow])
        trackInner.axis = .vertical
        trackInner.spacing = 8
        trackInner.translatesAutoresizingMaskIntoConstraints = false
        trackBox.addSubview(trackInner)
        pin(trackInner, in: trackBox, inset: 12)

        // 基于真实数据计算 4 维指标
        // 1) 收益能力（由近1年/近3年真实同类排名计算超越比例）
        let beatPctInt: Int = {
            let candidate = bundle.perfRows.first(where: { $0.period == "近1年" && $0.rankText.contains("/") })
                ?? bundle.perfRows.first(where: { $0.period == "近3年" && $0.rankText.contains("/") })
            if let rkStr = candidate?.rankText {
                let parts = rkStr.components(separatedBy: "/")
                if parts.count == 2, let rk = Double(parts[0]), let sc = Double(parts[1]), sc > 0 {
                    return min(99, max(1, Int(round((1.0 - rk / sc) * 100.0))))
                }
            }
            return bundle.oneYearPct >= 0 ? 68 : 32
        }()
        let profitLevel = beatPctInt >= 75 ? 4 : (beatPctInt >= 50 ? 3 : (beatPctInt >= 25 ? 2 : 1))
        let profitTitle = profitLevel >= 4 ? "收益能力强" : (profitLevel == 3 ? "收益能力较强" : "收益能力一般")

        // 2) 收益稳定性（基于近3年真实净值计算最大回撤，对齐支付宝近3年口径）
        let threeYearNavSlice: [(date: String, nav: Double)] = {
            if bundle.fullNavHistory.count >= 30 {
                return Array(bundle.fullNavHistory.suffix(728))
            }
            return bundle.fullNavHistory
        }()
        let realMaxDD: Double = {
            if threeYearNavSlice.count >= 20 {
                var peak = threeYearNavSlice[0].nav
                var mdd = 0.0
                for pt in threeYearNavSlice {
                    if pt.nav > peak { peak = pt.nav }
                    if peak > 0 {
                        let dd = (peak - pt.nav) / peak * 100.0
                        if dd > mdd { mdd = dd }
                    }
                }
                return mdd
            }
            return bundle.maxDrawdownPct
        }()
        let stableLevel = realMaxDD <= 3.0 ? 4 : (realMaxDD <= 10.0 ? 3 : (realMaxDD <= 20.0 ? 2 : 1))
        let stableTitle = stableLevel >= 4 ? "收益稳定性强" : (stableLevel == 3 ? "收益稳定性较强" : "收益波动较大")

        // 3) 历史盈利概率（近3年滚动持有 6 个月/126 交易日正收益比例）
        let winProbPct: Double = {
            guard threeYearNavSlice.count >= 30 else { return bundle.oneYearPct >= 0 ? 72.0 : 40.0 }
            let step = min(126, max(15, threeYearNavSlice.count / 3))
            var wins = 0
            var total = 0
            for i in 0 ..< (threeYearNavSlice.count - step) {
                if threeYearNavSlice[i].nav > 0 {
                    total += 1
                    if threeYearNavSlice[i + step].nav > threeYearNavSlice[i].nav { wins += 1 }
                }
            }
            return total > 0 ? (Double(wins) / Double(total) * 100.0) : 50.0
        }()
        let probLevel = winProbPct >= 80 ? 4 : (winProbPct >= 60 ? 3 : (winProbPct >= 45 ? 2 : 1))
        let probTitle = probLevel >= 4 ? "历史盈利概率高" : (probLevel >= 3 ? "历史盈利概率较高" : "历史盈利概率低")

        // 4) 策略稳定性（基于产品规模与成立年限）
        let scaleLevel = bundle.scaleYi >= 20 ? 4 : (bundle.scaleYi >= 5 ? 3 : (bundle.scaleYi >= 1 ? 2 : 1))
        let stratTitle = scaleLevel >= 4 ? "策略稳定性强" : (scaleLevel == 3 ? "策略稳定性较强" : "策略稳定性一般")
        let stratSub = String(format: "基金规模%.2f亿", bundle.scaleYi)

        func makeAnalysisTile(title: String, subtitle: String, level: Int) -> UIView {
            let isStrong = level >= 3
            let tile = UIView()
            tile.backgroundColor = isStrong
                ? UIColor { $0.userInterfaceStyle == .dark ? UIColor.systemOrange.withAlphaComponent(0.12) : UIColor(red: 1.0, green: 0.968, blue: 0.935, alpha: 1) }
                : Self.softCardBg
            tile.layer.cornerRadius = 10

            let tAttr = NSMutableAttributedString(string: title, attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .semibold),
                .foregroundColor: UIColor.label,
            ])
            if isStrong,
               let thumb = UIImage(systemName: "hand.thumbsup.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular))?.withTintColor(UIColor(red: 0.90, green: 0.44, blue: 0.25, alpha: 1), renderingMode: .alwaysOriginal)
            {
                tAttr.append(NSAttributedString(string: " "))
                let ta = NSTextAttachment()
                ta.image = thumb
                ta.bounds = CGRect(x: 0, y: -1, width: 12, height: 12)
                tAttr.append(NSAttributedString(attachment: ta))
            }
            let tLbl = UILabel()
            tLbl.attributedText = tAttr
            tLbl.adjustsFontSizeToFitWidth = true
            tLbl.minimumScaleFactor = 0.85

            let sLbl = UILabel()
            sLbl.text = subtitle
            sLbl.font = .systemFont(ofSize: 11.5, weight: .regular)
            sLbl.textColor = .secondaryLabel
            sLbl.adjustsFontSizeToFitWidth = true
            sLbl.minimumScaleFactor = 0.85

            // 4 格能量条（高分段橙红色，低分段主题蓝/灰）
            let bars = UIStackView()
            bars.axis = .horizontal
            bars.spacing = 3
            let activeColor = isStrong ? UIColor(red: 0.91, green: 0.46, blue: 0.26, alpha: 1) : MarketTheme.primaryColor
            let inactiveColor = UIColor.separator.withAlphaComponent(0.22)
            for i in 0 ..< 4 {
                let seg = UIView()
                seg.backgroundColor = i < level ? activeColor : inactiveColor
                seg.layer.cornerRadius = 2.5
                seg.translatesAutoresizingMaskIntoConstraints = false
                seg.widthAnchor.constraint(equalToConstant: 11).isActive = true
                seg.heightAnchor.constraint(equalToConstant: 6).isActive = true
                bars.addArrangedSubview(seg)
            }
            bars.addArrangedSubview(UIView())

            let st = UIStackView(arrangedSubviews: [tLbl, sLbl, bars])
            st.axis = .vertical
            st.spacing = 6
            st.setCustomSpacing(10, after: sLbl)
            st.translatesAutoresizingMaskIntoConstraints = false
            tile.addSubview(st)
            pin(st, in: tile, inset: 11)
            return tile
        }

        // 框2：再看本基金表现（2x2 宫格）
        let fundBox = UIView()
        fundBox.backgroundColor = MarketTheme.cardBackground
        fundBox.layer.cornerRadius = 10
        fundBox.layer.borderWidth = 1.0 / UIScreen.main.scale
        fundBox.layer.borderColor = UIColor.separator.withAlphaComponent(0.22).cgColor

        let fundCaption = UILabel()
        fundCaption.text = "再看本基金表现"
        fundCaption.font = .systemFont(ofSize: 12.5, weight: .regular)
        fundCaption.textColor = .secondaryLabel

        // 顶部摘要横幅（对齐图7：本基金近3年收益率+16.51%，跑赢策略基准）
        let summaryBanner = UIView()
        summaryBanner.backgroundColor = Self.softCardBg
        summaryBanner.layer.cornerRadius = 8
        let sumLbl = UILabel()
        let ret3Str = MarketTheme.formatPercent(bundle.threeYearPct)
        let peer3Num = Double(track3YText.replacingOccurrences(of: "%", with: "").replacingOccurrences(of: "+", with: "")) ?? 0
        let beatBenchText = bundle.threeYearPct >= peer3Num ? "，跑赢策略基准" : "，跑输策略基准"
        let sumAttr = NSMutableAttributedString(string: "本基金近3年收益率", attributes: [
            .font: UIFont.systemFont(ofSize: 13.5, weight: .medium),
            .foregroundColor: UIColor.label,
        ])
        sumAttr.append(NSAttributedString(string: ret3Str, attributes: [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold),
            .foregroundColor: MarketTheme.changeColor(for: bundle.threeYearPct),
        ]))
        sumAttr.append(NSAttributedString(string: beatBenchText, attributes: [
            .font: UIFont.systemFont(ofSize: 13.5, weight: .medium),
            .foregroundColor: UIColor.label,
        ]))
        sumLbl.attributedText = sumAttr
        sumLbl.translatesAutoresizingMaskIntoConstraints = false
        summaryBanner.addSubview(sumLbl)
        pin(sumLbl, in: summaryBanner, inset: 10)

        let winProbSubtitle = winProbPct >= 96.0 ? "盈利概率超96%" : String(format: "盈利概率%.2f%%", winProbPct)

        let r1 = UIStackView(arrangedSubviews: [
            makeAnalysisTile(title: profitTitle, subtitle: "优于\(beatPctInt)%同策略基金", level: profitLevel),
            makeAnalysisTile(title: stableTitle, subtitle: String(format: "最大回撤%.2f%%", realMaxDD), level: stableLevel),
        ])
        r1.axis = .horizontal; r1.distribution = .fillEqually; r1.spacing = 8

        let r2 = UIStackView(arrangedSubviews: [
            makeAnalysisTile(title: probTitle, subtitle: winProbSubtitle, level: probLevel),
            makeAnalysisTile(title: stratTitle, subtitle: stratSub, level: scaleLevel),
        ])
        r2.axis = .horizontal; r2.distribution = .fillEqually; r2.spacing = 8

        let fundInner = UIStackView(arrangedSubviews: [fundCaption, summaryBanner, r1, r2])
        fundInner.axis = .vertical
        fundInner.spacing = 8
        fundInner.translatesAutoresizingMaskIntoConstraints = false
        fundBox.addSubview(fundInner)
        pin(fundInner, in: fundBox, inset: 10)

        let body = UIStackView(arrangedSubviews: [headerRow, headerSep, dirRow, trackBox, fundBox])
        body.axis = .vertical
        body.spacing = 10
        body.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(body)
        pin(body, in: card, inset: 14)
        return card
    }

    /// QDII 基金专属「基金分析」卡片（严格对齐图7：先看 跟踪指数表现 + 后看 基金表现/跟踪误差仪表条）
    private func buildQDIIAnalysisCard() -> UIView {
        let card = makeCard()

        func makeStepHeader(pillText: String, title: String) -> UIView {
            let pill = UIView()
            pill.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.systemBlue.withAlphaComponent(0.18) : UIColor(red: 0.906, green: 0.941, blue: 1.0, alpha: 1) }
            pill.layer.cornerRadius = 11

            let star = UIImageView(image: UIImage(systemName: "sparkle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .bold)))
            star.tintColor = UIColor(red: 0.16, green: 0.44, blue: 0.94, alpha: 1)
            let pLbl = UILabel()
            pLbl.text = pillText
            pLbl.font = .systemFont(ofSize: 12, weight: .semibold)
            pLbl.textColor = UIColor(red: 0.16, green: 0.44, blue: 0.94, alpha: 1)
            let pRow = UIStackView(arrangedSubviews: [star, pLbl])
            pRow.axis = .horizontal; pRow.alignment = .center; pRow.spacing = 3; pRow.translatesAutoresizingMaskIntoConstraints = false
            pill.addSubview(pRow)
            NSLayoutConstraint.activate([
                pRow.topAnchor.constraint(equalTo: pill.topAnchor, constant: 3.5),
                pRow.bottomAnchor.constraint(equalTo: pill.bottomAnchor, constant: -3.5),
                pRow.leadingAnchor.constraint(equalTo: pill.leadingAnchor, constant: 8),
                pRow.trailingAnchor.constraint(equalTo: pill.trailingAnchor, constant: -8),
            ])

            let tLbl = UILabel()
            tLbl.text = title
            tLbl.font = .systemFont(ofSize: 15, weight: .semibold)
            tLbl.textColor = .label
            let row = UIStackView(arrangedSubviews: [pill, tLbl, UIView()])
            row.axis = .horizontal; row.alignment = .center; row.spacing = 8
            return row
        }

        // 先看：跟踪指数表现（不可点进去）
        let step1Head = makeStepHeader(pillText: "先看", title: "跟踪指数表现")
        let idxName: String = {
            if let tn = bundle.trackingIndexName, !tn.isEmpty { return tn }
            if let sn = bundle.relatedSectorName, !sn.isEmpty { return sn }
            return bundle.quote.name
        }()
        let idxBox = UIView()
        idxBox.backgroundColor = Self.softCardBg
        idxBox.layer.cornerRadius = 10
        let idxLbl = UILabel(); idxLbl.text = idxName; idxLbl.font = .systemFont(ofSize: 15.5, weight: .medium); idxLbl.textColor = .label; idxLbl.lineBreakMode = .byTruncatingTail
        let idxRow = UIStackView(arrangedSubviews: [idxLbl, UIView()])
        idxRow.axis = .horizontal; idxRow.alignment = .center; idxRow.spacing = 8; idxRow.translatesAutoresizingMaskIntoConstraints = false
        idxBox.addSubview(idxRow)
        pin(idxRow, in: idxBox, inset: 14)

        // 后看：基金表现（真实计算年化跟踪误差 + 3 段区间标尺 + 右侧评估气泡）
        let step2Head = makeStepHeader(pillText: "后看", title: "基金表现")
        let trackingErrorPct: Double = {
            let navs = Array(bundle.fullNavHistory.suffix(250))
            if navs.count >= 20, !bundle.trackingIndexHistory.isEmpty {
                var diffs: [Double] = []
                for i in 1 ..< navs.count {
                    let prev = navs[i - 1], cur = navs[i]
                    if prev.nav > 0,
                       let idxPrev = bundle.trackingIndexHistory[prev.date], idxPrev > 0,
                       let idxCur = bundle.trackingIndexHistory[cur.date]
                    {
                        let rFund = cur.nav / prev.nav - 1.0
                        let rIdx = idxCur / idxPrev - 1.0
                        diffs.append(rFund - rIdx)
                    }
                }
                if diffs.count >= 10 {
                    let mean = diffs.reduce(0, +) / Double(diffs.count)
                    let variance = diffs.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(diffs.count - 1)
                    return sqrt(variance) * sqrt(250.0) * 100.0
                }
            }
            if let r1 = bundle.perfRows.first(where: { $0.period == "近1年" }),
               let fChg = r1.changePct,
               let idxVal = Double(r1.indexText.replacingOccurrences(of: "%", with: "").replacingOccurrences(of: "+", with: ""))
            {
                return max(0.5, min(12.0, abs(fChg - idxVal)))
            }
            return 4.88
        }()
        let lowThr = max(1.5, trackingErrorPct * 1.2)
        let highThr = max(lowThr + 1.2, trackingErrorPct * 1.5)
        let tierRank = trackingErrorPct <= lowThr ? 1 : (trackingErrorPct <= highThr ? 2 : 3)
        let tierTitle = tierRank == 1 ? "跟踪精准" : (tierRank == 2 ? "跟踪较好" : "跟踪一般")

        let perfBox = UIView()
        perfBox.backgroundColor = Self.softCardBg
        perfBox.layer.cornerRadius = 10

        let errLbl = UILabel()
        errLbl.text = String(format: "跟踪误差 %.2f%%", trackingErrorPct)
        errLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        errLbl.textColor = .label

        let gauge = FundTrackingErrorGaugeView(
            value: trackingErrorPct,
            lowThreshold: lowThr,
            highThreshold: highThr
        )
        gauge.translatesAutoresizingMaskIntoConstraints = false
        gauge.heightAnchor.constraint(equalToConstant: 44).isActive = true

        let leftCol = UIStackView(arrangedSubviews: [errLbl, gauge])
        leftCol.axis = .vertical; leftCol.spacing = 8

        // 右侧暖色评价气泡
        let bubble = UIView()
        bubble.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.systemOrange.withAlphaComponent(0.14) : UIColor(red: 0.988, green: 0.949, blue: 0.902, alpha: 1) }
        bubble.layer.cornerRadius = 8
        bubble.translatesAutoresizingMaskIntoConstraints = false
        bubble.widthAnchor.constraint(equalToConstant: 126).isActive = true

        let bTitleAttr = NSMutableAttributedString(string: tierTitle, attributes: [
            .font: UIFont.systemFont(ofSize: 14.5, weight: .semibold),
            .foregroundColor: UIColor.label,
        ])
        if tierRank == 1,
           let thumb = UIImage(systemName: "hand.thumbsup.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular))?.withTintColor(UIColor(red: 0.90, green: 0.44, blue: 0.25, alpha: 1), renderingMode: .alwaysOriginal)
        {
            bTitleAttr.append(NSAttributedString(string: " "))
            let ta = NSTextAttachment()
            ta.image = thumb
            ta.bounds = CGRect(x: 0, y: -1, width: 13, height: 13)
            bTitleAttr.append(NSAttributedString(attachment: ta))
        }
        let bTitle = UILabel(); bTitle.attributedText = bTitleAttr; bTitle.textAlignment = .center
        let bSub = UILabel(); bSub.text = "是同指数下第\(tierRank)梯队"; bSub.font = .systemFont(ofSize: 11.5); bSub.textColor = .secondaryLabel; bSub.textAlignment = .center
        let bStack = UIStackView(arrangedSubviews: [bTitle, bSub])
        bStack.axis = .vertical; bStack.spacing = 4; bStack.alignment = .center; bStack.translatesAutoresizingMaskIntoConstraints = false
        bubble.addSubview(bStack)
        pin(bStack, in: bubble, inset: 10)

        let perfRow = UIStackView(arrangedSubviews: [leftCol, bubble])
        perfRow.axis = .horizontal; perfRow.alignment = .center; perfRow.spacing = 12; perfRow.translatesAutoresizingMaskIntoConstraints = false
        perfBox.addSubview(perfRow)
        pin(perfRow, in: perfBox, inset: 12)

        let body = UIStackView(arrangedSubviews: [step1Head, idxBox, step2Head, perfBox])
        body.axis = .vertical; body.spacing = 10; body.setCustomSpacing(16, after: idxBox)
        body.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(body)
        pin(body, in: card, inset: 14)
        return card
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

        let hasAnyHolding = hasFunds || hasBonds || !(latestQ?.stocks.isEmpty ?? true)
        let holdingTitle = hasFunds ? "重仓基金 ›" : (hasBonds ? "重仓债券 ›" : (hasAnyHolding ? "重仓股票 ›" : "重仓持仓 ›"))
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

        if hasAnyHolding {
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
                sumLbl.text = String(format: "前%d大重仓股占比 %.2f%%", min(10, stocks.count), totalPct)
                sumLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
                sumLbl.textColor = .label
                sumLbl.adjustsFontSizeToFitWidth = true
                sumLbl.minimumScaleFactor = 0.80
                sumLbl.lineBreakMode = .byTruncatingTail
                sumLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
                let concTag = UILabel()
                concTag.text = totalPct >= 40 ? " 持股集中度较高 " : (totalPct >= 25 ? " 持股集中度适中 " : " 持股较分散 ")
                concTag.font = .systemFont(ofSize: 10.5, weight: .regular)
                concTag.textColor = MarketTheme.primaryColor
                concTag.backgroundColor = MarketTheme.primarySoftBackground
                concTag.layer.cornerRadius = 4
                concTag.clipsToBounds = true
                concTag.setContentHuggingPriority(.required, for: .horizontal)
                concTag.setContentCompressionResistancePriority(.required, for: .horizontal)
                let sumRow = UIStackView(arrangedSubviews: [sumLbl, concTag, UIView()])
                sumRow.axis = .horizontal
                sumRow.alignment = .center
                sumRow.spacing = 8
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
        }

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
            let list = isRenderingSharePoster ? funds : Array(funds.prefix(4))
            for item in list {
                let row = FundHoldingFundRowView(item: item)
                row.onTap = { [weak self] in self?.openHeldFund(item) }
                inlineHoldingsListStack.addArrangedSubview(row)
            }
            return
        }
        let all = bundle.quarters.first?.stocks ?? []
        if all.isEmpty, let bonds = bundle.quarters.first?.bonds, !bonds.isEmpty {
            let list = isRenderingSharePoster ? bonds : Array(bonds.prefix(5))
            for bond in list {
                let row = FundHoldingBondRowView(item: bond)
                inlineHoldingsListStack.addArrangedSubview(row)
            }
            let note = UILabel()
            note.text = "注：银行间债券暂不提供二级市场实时分时走势"
            note.font = .systemFont(ofSize: 11)
            note.textColor = .tertiaryLabel
            note.textAlignment = .center
            inlineHoldingsListStack.addArrangedSubview(note)
            return
        }
        guard !all.isEmpty else {
            let emptyLbl = UILabel()
            emptyLbl.text = "暂未获取到该基金的持仓明细"
            emptyLbl.font = .systemFont(ofSize: 13)
            emptyLbl.textColor = .secondaryLabel
            emptyLbl.textAlignment = .center
            let wrap = UIView()
            emptyLbl.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(emptyLbl)
            NSLayoutConstraint.activate([
                emptyLbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 12),
                emptyLbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -12),
                emptyLbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
                emptyLbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
            ])
            inlineHoldingsListStack.addArrangedSubview(wrap)
            return
        }
        let display = (holdingsExpanded || isRenderingSharePoster) ? all : Array(all.prefix(4))
        for item in display {
            let row = FundHoldingStockRowView(item: item)
            if !item.quote.code.isEmpty {
                row.onTap = { [weak self] in
                    self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: item.quote), animated: true)
                }
            }
            inlineHoldingsListStack.addArrangedSubview(row)
        }

        if !isRenderingSharePoster && all.count > 4 {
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
        estAge.font = .systemFont(ofSize: 15, weight: .regular)

        // 左卡：基金规模 + 4柱图 + 当前规模
        let leftBox = UIControl()
        leftBox.backgroundColor = Self.softCardBg
        leftBox.layer.cornerRadius = 12
        leftBox.addAction(UIAction { [weak self] _ in self?.openProfileFull(initialTab: 2) }, for: .touchUpInside)

        let scaleTitle = UILabel()
        scaleTitle.text = String(format: "基金规模 %.2f亿", bundle.scaleYi)
        scaleTitle.font = .systemFont(ofSize: 13.5, weight: .regular)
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
        barsStack.heightAnchor.constraint(equalToConstant: 80).isActive = true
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
                tag.font = .systemFont(ofSize: 9.5, weight: .regular)
                tag.textColor = MarketTheme.primaryColor.withAlphaComponent(0.75)
                tag.adjustsFontSizeToFitWidth = true
                tag.minimumScaleFactor = 0.78
                tag.lineBreakMode = .byClipping
                col.addArrangedSubview(tag)
            }
            let bar = ScaleGradientBarView(isCurrent: isLast)
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.widthAnchor.constraint(equalToConstant: 26).isActive = true
            bar.heightAnchor.constraint(equalToConstant: max(18, CGFloat(pt.scaleYi / maxS) * 62)).isActive = true
            col.addArrangedSubview(bar)
            barsStack.addArrangedSubview(col)
        }

        let leftInner = UIStackView(arrangedSubviews: [scaleTitle, scaleSub, UIView(), barsStack])
        leftInner.axis = .vertical
        leftInner.spacing = 3
        leftInner.isUserInteractionEnabled = false
        leftInner.translatesAutoresizingMaskIntoConstraints = false
        leftBox.clipsToBounds = true
        leftBox.addSubview(leftInner)
        NSLayoutConstraint.activate([
            leftInner.topAnchor.constraint(equalTo: leftBox.topAnchor, constant: 11),
            leftInner.leadingAnchor.constraint(equalTo: leftBox.leadingAnchor, constant: 10),
            leftInner.trailingAnchor.constraint(equalTo: leftBox.trailingAnchor, constant: -10),
            leftInner.bottomAnchor.constraint(equalTo: leftBox.bottomAnchor),
            leftBox.heightAnchor.constraint(equalToConstant: 138),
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
            let kLbl = UILabel(); kLbl.text = titleText; kLbl.font = .systemFont(ofSize: 11); kLbl.textColor = .secondaryLabel
            let vLbl = UILabel(); vLbl.text = pctText; vLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular); vLbl.textColor = .label
            let topCol = UIStackView(arrangedSubviews: [kLbl, vLbl])
            topCol.axis = .vertical
            topCol.spacing = 1

            let ring = DonutPieChartView()
            ring.ringWidth = 11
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
            rightInner.spacing = 3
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

            let topTitleLbl = UILabel(); topTitleLbl.text = topTitle; topTitleLbl.font = .systemFont(ofSize: 11); topTitleLbl.textColor = .secondaryLabel
            let topValLbl = UILabel(); topValLbl.text = String(format: "%.2f%%", topPct); topValLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular); topValLbl.textColor = .label
            let topCol = UIStackView(arrangedSubviews: [topTitleLbl, topValLbl])
            topCol.axis = .vertical
            topCol.spacing = 1

            let botTitleLbl = UILabel(); botTitleLbl.text = botTitle; botTitleLbl.font = .systemFont(ofSize: 11); botTitleLbl.textColor = .secondaryLabel; botTitleLbl.textAlignment = .right
            let botValLbl = UILabel(); botValLbl.text = String(format: "%.2f%%", botPct); botValLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .regular); botValLbl.textAlignment = .right
            let botCol = UIStackView(arrangedSubviews: [botTitleLbl, botValLbl])
            botCol.axis = .vertical
            botCol.spacing = 1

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
                div.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
                div.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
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
        wrap.spacing = 10

        let topCtrl = UIControl()
        let avatar = MarketManagerAvatarView(text: mgr.avatarText, hex: mgr.avatarColorHex, imageURL: mgr.avatarURL, size: 42, cornerRadius: 8)
        let nameLbl = UILabel()
        nameLbl.text = mgr.name
        nameLbl.font = .systemFont(ofSize: 16, weight: .semibold)

        let topRow = UIStackView(arrangedSubviews: [avatar, nameLbl, UIView()])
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

        let bioPara = NSMutableParagraphStyle()
        bioPara.lineSpacing = 4
        let bio = UILabel()
        bio.attributedText = NSAttributedString(
            string: mgr.shortBio,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13),
                .foregroundColor: UIColor.secondaryLabel,
                .paragraphStyle: bioPara,
            ]
        )
        bio.numberOfLines = 2
        bio.lineBreakMode = .byTruncatingTail

        let box1 = makeManagerMetricTile(
            sub: "从业\(mgr.experienceText)",
            label: "年均回报",
            value: mgr.avgAnnualReturnText,
            valColor: mgr.avgAnnualReturnValue.map { MarketTheme.changeColor(for: $0) } ?? .label,
            onTapInfo: { [weak self] in self?.presentAnnualReturnInfoModal() }
        )
        let box2 = makeManagerMetricTile(
            sub: "本基金任期\(mgr.currentFundTenureText)",
            label: "任期回报",
            value: MarketTheme.formatPercent(mgr.currentFundReturnPct),
            valColor: MarketTheme.changeColor(for: mgr.currentFundReturnPct),
            onTapInfo: nil
        )
        let boxes = UIStackView(arrangedSubviews: [box1, box2])
        boxes.axis = .horizontal
        boxes.distribution = .fillEqually
        boxes.spacing = 8

        wrap.addArrangedSubview(topCtrl)
        wrap.addArrangedSubview(bio)
        wrap.addArrangedSubview(boxes)
        return wrap
    }

    private func makeManagerMetricTile(
        sub: String,
        label: String,
        value: String,
        valColor: UIColor,
        onTapInfo: (() -> Void)?
    ) -> UIView {
        let box = UIView()
        box.backgroundColor = Self.softCardBg
        box.layer.cornerRadius = 10

        let sLbl = UILabel()
        sLbl.text = sub
        sLbl.font = .systemFont(ofSize: 12)
        sLbl.textColor = .secondaryLabel

        let attr = NSMutableAttributedString(string: label, attributes: [.font: UIFont.systemFont(ofSize: 14.5, weight: .regular), .foregroundColor: UIColor.label])
        attr.append(NSAttributedString(string: value, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .medium), .foregroundColor: valColor]))
        let vLbl = UILabel()
        vLbl.attributedText = attr
        vLbl.adjustsFontSizeToFitWidth = true
        vLbl.minimumScaleFactor = 0.85

        let valRow = UIStackView(arrangedSubviews: [vLbl])
        valRow.axis = .horizontal
        valRow.alignment = .center
        valRow.spacing = 4

        if let onTapInfo {
            let infoBtn = UIButton(type: .system)
            infoBtn.setImage(
                UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular)),
                for: .normal
            )
            infoBtn.tintColor = .tertiaryLabel
            infoBtn.translatesAutoresizingMaskIntoConstraints = false
            infoBtn.widthAnchor.constraint(equalToConstant: 16).isActive = true
            infoBtn.heightAnchor.constraint(equalToConstant: 16).isActive = true
            infoBtn.addAction(UIAction { _ in onTapInfo() }, for: .touchUpInside)
            valRow.addArrangedSubview(infoBtn)
        }
        valRow.addArrangedSubview(UIView())

        let st = UIStackView(arrangedSubviews: [sLbl, valRow])
        st.axis = .vertical
        st.spacing = 7
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor, constant: 14),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -14),
        ])
        return box
    }

    private func presentAnnualReturnInfoModal() {
        let modal = StockInfoModalViewController(
            title: "年均回报说明",
            message: "基金经理管理基金以来的年化回报，取自恒生聚源的基金经理收益率，再进行年化计算得出。"
        )
        present(modal, animated: true)
    }

    // MARK: - 交易规则 + 基金公司 + 基金产品概要区块（对齐图2/图8）

    private func rebuildRulesSection() {
        rulesSection.arrangedSubviews.forEach { $0.removeFromSuperview() }
        rulesSection.addArrangedSubview(buildRulesSummaryCard())
        rulesSection.addArrangedSubview(buildFundCompanyCard())
        rulesSection.addArrangedSubview(buildProductSummaryCard())
    }

    private func buildRulesSummaryCard() -> UIView {
        let card = makeCard()
        let header = makeSectionHeader(title: "交易规则", trailing: "买入、卖出规则 ›") { [weak self] in
            guard let self else { return }
            self.navigationController?.pushViewController(FundRulesFullViewController(bundle: self.bundle), animated: true)
        }

        let timeline = FundRuleTimelineView(nodes: [
            ("买入", bundle.buyCutoffText),
            ("确认份额", bundle.buyConfirmDate),
            ("查看盈亏", bundle.buyProfitDate),
        ])

        let box1 = makeSimpleRuleBox("无锁定期", "随时买卖")
        let isZeroFee = bundle.buyFeeDiscountText == "0费率" || bundle.buyFeeDiscountText == "0.00%"
        let box2 = makeSimpleRuleBox(isZeroFee ? "买入0费率" : "买入费率", isZeroFee ? "0.00%" : bundle.buyFeeDiscountText)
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

    private func buildFundCompanyCard() -> UIView {
        let card = makeCard()
        let titleLbl = UILabel()
        titleLbl.text = "基金公司"
        titleLbl.font = .systemFont(ofSize: 16, weight: .bold)
        titleLbl.textColor = .label

        let badge = UIView()
        badge.backgroundColor = MarketTheme.primarySoftBackground
        badge.layer.cornerRadius = 6
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.widthAnchor.constraint(equalToConstant: 24).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 24).isActive = true
        let badgeIcon = UIImageView(image: UIImage(systemName: "building.2.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)))
        badgeIcon.tintColor = MarketTheme.primaryColor
        badgeIcon.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(badgeIcon)
        NSLayoutConstraint.activate([
            badgeIcon.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            badgeIcon.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
        ])

        let compName = UILabel()
        compName.text = bundle.managerCompany
        compName.font = .systemFont(ofSize: 15.5, weight: .semibold)
        compName.textColor = .label
        let compRow = UIStackView(arrangedSubviews: [badge, compName, UIView()])
        compRow.axis = .horizontal; compRow.alignment = .center; compRow.spacing = 8

        let scaleK = UILabel(); scaleK.text = "规模"; scaleK.font = .systemFont(ofSize: 12); scaleK.textColor = .secondaryLabel
        let scaleV = UILabel(); scaleV.text = bundle.companyScaleText; scaleV.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular); scaleV.textColor = .label
        let scaleCol = UIStackView(arrangedSubviews: [scaleK, scaleV]); scaleCol.axis = .vertical; scaleCol.spacing = 4

        let estabK = UILabel(); estabK.text = "成立年份"; estabK.font = .systemFont(ofSize: 12); estabK.textColor = .secondaryLabel
        let estabV = UILabel(); estabV.text = bundle.companyEstablishDate; estabV.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular); estabV.textColor = .label
        let estabCol = UIStackView(arrangedSubviews: [estabK, estabV]); estabCol.axis = .vertical; estabCol.spacing = 4

        let metricsRow = UIStackView(arrangedSubviews: [scaleCol, estabCol])
        metricsRow.axis = .horizontal; metricsRow.distribution = .fillEqually; metricsRow.spacing = 12

        let introPara = NSMutableParagraphStyle(); introPara.lineSpacing = 4.5
        let introLbl = UILabel()
        introLbl.attributedText = NSAttributedString(
            string: bundle.companyIntroText.isEmpty ? "恪守“价值投资、勤勉尽责”的理念，致力于为投资者提供专业稳健的资产管理服务。" : bundle.companyIntroText,
            attributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .regular), .foregroundColor: UIColor.label, .paragraphStyle: introPara]
        )
        introLbl.numberOfLines = 0

        let s = UIStackView(arrangedSubviews: [titleLbl, compRow, metricsRow, introLbl])
        s.axis = .vertical
        s.spacing = 12
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 14)
        return card
    }

    private func buildProductSummaryCard() -> UIView {
        let card = makeCard()
        let ctrl = UIControl()
        ctrl.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "基金产品概要"
        titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLbl.textColor = .label

        let seenKey = "zx_seen_summary_\(bundle.quote.code)"
        let latestMarker = bundle.productSummaryPdfURL ?? "default_\(bundle.quote.code)"
        let hasUnread = bundle.productSummaryPdfURL != nil && UserDefaults.standard.string(forKey: seenKey) != latestMarker

        let redDot = UIView()
        redDot.backgroundColor = UIColor(red: 0.94, green: 0.28, blue: 0.22, alpha: 1)
        redDot.layer.cornerRadius = 4.5
        redDot.isHidden = !hasUnread
        redDot.translatesAutoresizingMaskIntoConstraints = false
        redDot.widthAnchor.constraint(equalToConstant: 9).isActive = true
        redDot.heightAnchor.constraint(equalToConstant: 9).isActive = true

        let chev = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)))
        chev.tintColor = .tertiaryLabel

        let row = UIStackView(arrangedSubviews: [titleLbl, UIView(), redDot, chev])
        row.axis = .horizontal; row.alignment = .center; row.spacing = 8; row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 16),
            row.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -16),
            row.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -14),
        ])

        ctrl.addAction(UIAction { [weak self, weak redDot] _ in
            guard let self else { return }
            UserDefaults.standard.set(latestMarker, forKey: seenKey)
            redDot?.isHidden = true
            if let pdfStr = self.bundle.productSummaryPdfURL, let url = URL(string: pdfStr) {
                let sf = SFSafariViewController(url: url)
                sf.preferredControlTintColor = MarketTheme.primaryColor
                self.present(sf, animated: true)
            } else {
                self.navigationController?.pushViewController(FundProductSummaryViewController(bundle: self.bundle), animated: true)
            }
        }, for: .touchUpInside)

        card.addSubview(ctrl)
        NSLayoutConstraint.activate([
            ctrl.topAnchor.constraint(equalTo: card.topAnchor),
            ctrl.bottomAnchor.constraint(equalTo: card.bottomAnchor),
            ctrl.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            ctrl.trailingAnchor.constraint(equalTo: card.trailingAnchor),
        ])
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
        cfg.baseForegroundColor = .secondaryLabel
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .regular)
            return out
        }
        bottomWatchBtn.configuration = cfg

        // 底部统一不展示「持仓」按钮，区分「预约开放买入」（暂时暂停申购/限额为0，可订阅开放提醒）与「暂停买入」（封闭期/场内等彻底不可申购）
        bottomHoldBtn.isHidden = true
        let isPermanentSuspend = bundle.isPurchaseSuspended && bundle.dailyQuotaYuan == nil
        let isQuotaReserve = (bundle.isPurchaseSuspended && bundle.dailyQuotaYuan != nil) || bundle.dailyQuotaYuan == 0
        if isPermanentSuspend {
            bottomBuyBtn.isEnabled = false
            bottomBuyBtn.setTitle("暂停买入", for: .normal)
            bottomBuyBtn.setTitle("暂停买入", for: .disabled)
            bottomBuyBtn.setTitleColor(.white, for: .disabled)
            bottomBuyBtn.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.16) : UIColor(red: 0.80, green: 0.81, blue: 0.83, alpha: 1) }
            bottomBuyBtn.titleLabel?.font = .systemFont(ofSize: 15.5, weight: .medium)
        } else {
            bottomBuyBtn.isEnabled = true
            bottomBuyBtn.backgroundColor = MarketTheme.primaryColor
            bottomBuyBtn.setTitle(isQuotaReserve ? "预约开放买入" : "买入", for: .normal)
            bottomBuyBtn.titleLabel?.font = .systemFont(ofSize: isQuotaReserve ? 14.5 : 15.5, weight: .semibold)
        }
    }

    @objc private func openBuyChannelSheet() {
        let isQuotaReserve = (bundle.isPurchaseSuspended && bundle.dailyQuotaYuan != nil) || bundle.dailyQuotaYuan == 0
        if isQuotaReserve {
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
        navigationController?.pushViewController(MarketFundSearchViewController(), animated: true)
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
        let alert = UIAlertController(title: existing == nil ? "记一笔基金持仓" : "编辑基金持仓", message: "填写后在「基金持仓」与「我的自选」自动展示总市值与盈亏", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "持有份额（如 10000）"
            tf.keyboardType = .decimalPad
            if let existing, existing.shares > 0 { tf.text = String(format: "%.2f", existing.shares) }
        }
        alert.addTextField { tf in
            tf.placeholder = "持仓成本净值（如 \(self.bundle.quote.formattedPrice)）"
            tf.keyboardType = .decimalPad
            if let existing, existing.costPrice > 0 { tf.text = String(format: "%.4f", existing.costPrice) }
        }
        alert.addTextField { tf in
            tf.placeholder = "买入待确认金额（元，选填）"
            tf.keyboardType = .decimalPad
            if let existing, existing.pendingBuyAmount > 0 { tf.text = String(format: "%.2f", existing.pendingBuyAmount) }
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
            guard let self else { return }
            let shares = Double(alert.textFields?[0].text ?? "") ?? 0
            let pending = Double(alert.textFields?[2].text ?? "") ?? 0
            guard shares > 0 || pending > 0 else { return }
            let cost = Double(alert.textFields?[1].text ?? "") ?? max(0.0001, self.bundle.quote.price)
            let updated = MarketHolding(
                itemId: self.bundle.quote.id,
                shares: max(0, shares),
                costPrice: max(0.0001, cost),
                pendingBuyAmount: max(0, pending),
                realizedProfit: existing?.realizedProfit ?? 0,
                isAIP: existing?.isAIP ?? false,
                updatedAt: Date()
            )
            MarketStore.shared.saveHolding(updated, autoAddQuote: self.bundle.quote)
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
        let isBondTrack = !hasTrack && bundle.fundTypeText.contains("债")
        if hasTrack {
            peerTitleLbl.text = useTrackingIndex ? "跟踪指数" : "同类平均"
            peerArrow.isHidden = false
            peerCtrl.isUserInteractionEnabled = true
        } else if isBondTrack {
            peerTitleLbl.text = useTrackingIndex ? "同赛道平均" : "同类平均"
            peerArrow.isHidden = false
            peerCtrl.isUserInteractionEnabled = true
        } else {
            peerTitleLbl.text = "同类平均"
            peerArrow.isHidden = true
            peerCtrl.isUserInteractionEnabled = false
        }
        let safeIdx = min(benchmarkIndex, max(0, benchmarkOptions.count - 1))
        benchNameLbl.text = benchmarkOptions[safeIdx].name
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

        let benchSym = benchmarkOptions[min(benchmarkIndex, max(0, benchmarkOptions.count - 1))].symbol
        let benchMap = benchmarkCache[benchSym] ?? bundle.benchmarkHistory
        let series: [FundPerfPoint]
        if bundle.fullNavHistory.count >= 2 {
            let isBondTrack = bundle.fundTypeText.contains("债") && bundle.trackingIndexName == nil
            let effectiveUseTrack = isBondTrack
                ? (!useTrackingIndex && !bundle.trackingIndexHistory.isEmpty)
                : (useTrackingIndex && !bundle.trackingIndexHistory.isEmpty)
            series = MarketService.buildAlignedFundPerfSeries(
                navHistory: bundle.fullNavHistory,
                trackingMap: bundle.trackingIndexHistory,
                peerMap: bundle.peerAvgHistory,
                benchmarkMap: benchMap,
                periodKey: selectedPeriod,
                useTrackingIndex: effectiveUseTrack,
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
        let hasTrack = bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty
        let isBondTrack = !hasTrack && bundle.fundTypeText.contains("债")
        guard hasTrack || isBondTrack else { return }
        peerArrow.image = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        let items: [(String, Bool)] = {
            if let trackName = bundle.trackingIndexName, hasTrack {
                return [
                    ("跟踪指数: \(trackName)", useTrackingIndex),
                    ("同类平均: \(bundle.fundTypeText)基金平均", !useTrackingIndex),
                ]
            }
            let trackSub = bundle.fundTypeText.components(separatedBy: "-").last.flatMap { $0.isEmpty ? nil : $0 } ?? "中长债"
            return [
                ("同赛道平均：\(trackSub)基金平均", useTrackingIndex),
                ("同类平均：\(bundle.fundTypeText)基金平均", !useTrackingIndex),
            ]
        }()
        presentDropdown(
            anchor: peerCtrl,
            width: 226,
            items: items,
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

/// 基金档案「基金规模」贴底渐变圆顶柱状条（对齐图11）
private final class ScaleGradientBarView: UIView {
    private let isCurrent: Bool
    private let gradLayer = CAGradientLayer()

    init(isCurrent: Bool) {
        self.isCurrent = isCurrent
        super.init(frame: .zero)
        layer.cornerRadius = 5
        layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        clipsToBounds = true
        gradLayer.startPoint = CGPoint(x: 0.5, y: 0)
        gradLayer.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(gradLayer)
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradLayer.frame = bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateColors()
    }

    private func updateColors() {
        if isCurrent {
            gradLayer.colors = [
                MarketTheme.primaryColor.withAlphaComponent(0.75).cgColor,
                MarketTheme.primaryColor.cgColor,
            ]
        } else if traitCollection.userInterfaceStyle == .dark {
            gradLayer.colors = [
                UIColor.white.withAlphaComponent(0.18).cgColor,
                UIColor.white.withAlphaComponent(0.08).cgColor,
            ]
        } else {
            gradLayer.colors = [
                UIColor(red: 0.89, green: 0.90, blue: 0.92, alpha: 1).cgColor,
                UIColor(red: 0.94, green: 0.95, blue: 0.96, alpha: 1).cgColor,
            ]
        }
    }
}

/// QDII 基金分析「跟踪误差」三段区间标尺（对齐图7：浅暖橙/浅蓝/浅灰三段 + 垂直标针 + 底部两档刻度）
private final class FundTrackingErrorGaugeView: UIView {
    private let value: Double
    private let lowThreshold: Double
    private let highThreshold: Double

    init(value: Double, lowThreshold: Double, highThreshold: Double) {
        self.value = value
        self.lowThreshold = lowThreshold
        self.highThreshold = highThreshold
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 40 else { return }
        let barY: CGFloat = 6
        let barH: CGFloat = 18
        let w = rect.width
        let seg1W = w * 0.38
        let seg2W = w * 0.36
        let seg3W = w - seg1W - seg2W

        let c1 = UIColor(red: 0.97, green: 0.91, blue: 0.85, alpha: 1)
        let c2 = UIColor(red: 0.85, green: 0.91, blue: 0.97, alpha: 1)
        let c3 = UIColor(red: 0.90, green: 0.91, blue: 0.93, alpha: 1)

        let clipPath = UIBezierPath(roundedRect: CGRect(x: 0, y: barY, width: w, height: barH), cornerRadius: 4)
        UIGraphicsGetCurrentContext()?.saveGState()
        clipPath.addClip()
        c1.setFill(); UIRectFill(CGRect(x: 0, y: barY, width: seg1W, height: barH))
        c2.setFill(); UIRectFill(CGRect(x: seg1W, y: barY, width: seg2W, height: barH))
        c3.setFill(); UIRectFill(CGRect(x: seg1W + seg2W, y: barY, width: seg3W, height: barH))
        UIGraphicsGetCurrentContext()?.restoreGState()

        let ratio: CGFloat
        if value <= lowThreshold {
            ratio = CGFloat(max(0.08, min(0.95, value / max(0.01, lowThreshold)))) * 0.38
        } else if value <= highThreshold {
            let p = (value - lowThreshold) / max(0.01, highThreshold - lowThreshold)
            ratio = 0.38 + CGFloat(p) * 0.36
        } else {
            ratio = min(0.94, 0.74 + CGFloat(min(1.0, (value - highThreshold) / max(1.0, highThreshold))) * 0.22)
        }
        let pinX = max(8, min(w - 8, w * ratio))
        let pinColor = UIColor(red: 0.72, green: 0.45, blue: 0.38, alpha: 1)
        pinColor.setStroke()
        let line = UIBezierPath()
        line.move(to: CGPoint(x: pinX, y: barY - 3))
        line.addLine(to: CGPoint(x: pinX, y: barY + barH + 3))
        line.lineWidth = 2
        line.stroke()

        let capTop = UIBezierPath()
        capTop.move(to: CGPoint(x: pinX - 4, y: barY - 3))
        capTop.addLine(to: CGPoint(x: pinX + 4, y: barY - 3))
        capTop.lineWidth = 2
        capTop.stroke()
        let capBot = UIBezierPath()
        capBot.move(to: CGPoint(x: pinX - 4, y: barY + barH + 3))
        capBot.addLine(to: CGPoint(x: pinX + 4, y: barY + barH + 3))
        capBot.lineWidth = 2
        capBot.stroke()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        let t1 = String(format: "%.2f%%", lowThreshold) as NSString
        let t2 = String(format: "%.2f%%", highThreshold) as NSString
        let s1 = t1.size(withAttributes: attrs)
        let s2 = t2.size(withAttributes: attrs)
        t1.draw(at: CGPoint(x: seg1W - s1.width / 2, y: barY + barH + 6), withAttributes: attrs)
        t2.draw(at: CGPoint(x: seg1W + seg2W - s2.width / 2, y: barY + barH + 6), withAttributes: attrs)
    }
}
