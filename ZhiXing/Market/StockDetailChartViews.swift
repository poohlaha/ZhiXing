//
//  StockDetailChartViews.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import UIKit

// MARK: - 1. 主图（分时 / 五日 / K线 + MA·BOLL·EMA + 主题色十字星）

final class StockDetailMainChartView: UIView, UIGestureRecognizerDelegate {
    var candles: [MarketCandle] = [] {
        didSet {
            selectedIndex = nil
            visibleEndIndex = candles.count
            notifyVisibleRange()
            setNeedsDisplay()
        }
    }

    var prevClose: Double = 0 { didSet { setNeedsDisplay() } }
    var period: StockDetailChartPeriod = .min {
        didSet {
            selectedIndex = nil
            longPressGesture.minimumPressDuration = period.isIntraday ? 0.04 : 0.16
            visibleEndIndex = candles.count
            notifyVisibleRange()
            setNeedsDisplay()
        }
    }

    var intradayTotalSlots: Int = 241 { didSet { setNeedsDisplay() } }
    var showLiveDot: Bool = true { didSet { setNeedsDisplay() } }
    var priceDecimals: Int = 2 { didSet { setNeedsDisplay() } }
    var mainIndicator: StockMainIndicator = .ma { didSet { setNeedsDisplay() } }
    var settings = StockChartSettings() { didSet { setNeedsDisplay() } }

    /// 十字星回调：(全局索引, 对应K线/分时点, 归一化X位置 0...1)
    var onCrosshairChanged: ((Int?, MarketCandle?, CGFloat?) -> Void)?
    /// 拖动十字星期间回调，用于临时锁定外层 ScrollView 防止手势冲突
    var onCrosshairActiveChanged: ((Bool) -> Void)?
    /// K线左右滑动可视区间变化回调（同步副图与底部时间轴）
    var onVisibleRangeChanged: ((Range<Int>) -> Void)?

    private(set) var selectedIndex: Int?
    var visibleCandleCount = 48 {
        didSet {
            visibleEndIndex = candles.count
            notifyVisibleRange()
            setNeedsDisplay()
        }
    }

    private var visibleEndIndex = 0
    private var panStartEndIndex = 0
    private var longPressGesture: UILongPressGestureRecognizer!
    private var panGesture: UIPanGestureRecognizer!
    var historyPanGesture: UIPanGestureRecognizer { panGesture }

    var currentVisibleRange: Range<Int> {
        guard !candles.isEmpty else { return 0 ..< 0 }
        if period.isIntraday { return 0 ..< candles.count }
        let end = max(min(visibleCandleCount, candles.count), min(candles.count, visibleEndIndex))
        let start = max(0, end - visibleCandleCount)
        return start ..< end
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = false

        longPressGesture = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPressGesture.minimumPressDuration = 0.04
        longPressGesture.allowableMovement = 1000
        longPressGesture.delegate = self
        addGestureRecognizer(longPressGesture)

        panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        panGesture.delegate = self
        addGestureRecognizer(panGesture)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func notifyVisibleRange() {
        onVisibleRangeChanged?(currentVisibleRange)
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === panGesture {
            guard !period.isIntraday, candles.count > visibleCandleCount else { return false }
            let vel = panGesture.velocity(in: self)
            return abs(vel.x) > abs(vel.y) * 1.15
        }
        return true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === panGesture, otherGestureRecognizer === longPressGesture {
            return false
        }
        return false
    }

    func clearCrosshair() {
        let wasActive = selectedIndex != nil
        selectedIndex = nil
        if wasActive {
            onCrosshairChanged?(nil, nil, nil)
            onCrosshairActiveChanged?(false)
        }
        setNeedsDisplay()
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard !period.isIntraday, candles.count > visibleCandleCount else { return }
        switch gesture.state {
        case .began:
            clearCrosshair()
            panStartEndIndex = visibleEndIndex
        case .changed:
            let dx = gesture.translation(in: self).x
            let slotW = max(1, bounds.width / CGFloat(visibleCandleCount))
            // 手指向右滑看更早数据，手指向左滑看最新数据
            let deltaBars = Int(round(dx / slotW))
            let newEnd = max(visibleCandleCount, min(candles.count, panStartEndIndex - deltaBars))
            if newEnd != visibleEndIndex {
                visibleEndIndex = newEnd
                notifyVisibleRange()
                setNeedsDisplay()
            }
        default:
            break
        }
    }

    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard !candles.isEmpty else { return }
        switch gesture.state {
        case .began:
            onCrosshairActiveChanged?(true)
            updateCrosshair(at: gesture.location(in: self).x)
        case .changed:
            updateCrosshair(at: gesture.location(in: self).x)
        case .ended, .cancelled, .failed:
            clearCrosshair()
        default:
            break
        }
    }

    private func updateCrosshair(at x: CGFloat) {
        let rawRatio = max(0, min(1, x / max(1, bounds.width)))
        if period.isIntraday {
            let totalSlots = max(intradayTotalSlots, candles.count)
            let slotIdx = Int(round(rawRatio * CGFloat(max(1, totalSlots - 1))))
            let idx = min(candles.count - 1, max(0, slotIdx))
            let snappedRatio = totalSlots > 1 ? CGFloat(idx) / CGFloat(totalSlots - 1) : 0
            selectedIndex = idx
            onCrosshairChanged?(idx, candles[idx], snappedRatio)
        } else {
            let range = currentVisibleRange
            let visCount = max(1, range.count)
            let slotCount = max(visibleCandleCount, visCount)
            let localIdx = min(visCount - 1, max(0, Int(floor(rawRatio * CGFloat(slotCount)))))
            let globalIdx = range.lowerBound + localIdx
            let snappedRatio = (CGFloat(localIdx) + 0.5) / CGFloat(slotCount)
            selectedIndex = globalIdx
            onCrosshairChanged?(globalIdx, candles[globalIdx], snappedRatio)
        }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !candles.isEmpty else { return }
        let range = currentVisibleRange
        let visibleCandles = Array(candles[range])
        guard !visibleCandles.isEmpty else { return }

        let padTop: CGFloat = 14
        let padBot: CGFloat = 14
        let chartH = max(1, rect.height - padTop - padBot)

        let validVisible = visibleCandles.filter { $0.close > 0 }
        guard !validVisible.isEmpty else { return }

        var minP = validVisible.map(\.low).min() ?? 0
        var maxP = validVisible.map(\.high).max() ?? 1
        let baseRef = prevClose > 0 ? prevClose : (validVisible.first?.open ?? (minP + maxP) / 2)

        if period.isIntraday {
            let rawDiff = max(abs(maxP - baseRef), abs(baseRef - minP))
            let minSpan = rawDiff > 0 ? max(0.0001, baseRef * 0.00015) : max(0.001, baseRef * 0.001)
            let paddedDiff = rawDiff > 0 ? rawDiff * 1.12 : minSpan
            let maxDiff = max(paddedDiff, minSpan)
            maxP = baseRef + maxDiff
            minP = baseRef - maxDiff
        } else {
            let margin = max(0.01, (maxP - minP) * 0.12)
            maxP += margin
            minP = max(0, minP - margin)
        }
        let span = max(0.0001, maxP - minP)

        func yFor(_ price: Double) -> CGFloat {
            padTop + chartH * (1 - CGFloat((price - minP) / span))
        }

        // 仅在分时/五日绘制昨收 0.00% 灰虚线与中间价位标注（顶底数字下方不画线）
        if period.isIntraday {
            let baseY = yFor(baseRef)
            ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.9).cgColor)
            ctx.setLineWidth(0.75)
            ctx.setLineDash(phase: 0, lengths: [3, 3])
            ctx.move(to: CGPoint(x: 0, y: baseY))
            ctx.addLine(to: CGPoint(x: rect.width, y: baseY))
            ctx.strokePath()
            ctx.setLineDash(phase: 0, lengths: [])
        }

        let totalSlots = period.isIntraday ? max(intradayTotalSlots, candles.count) : candles.count
        let stepX = rect.width / CGFloat(max(1, totalSlots - 1))

        if period.isIntraday {
            // 五日模式绘制 4 条纵向日期分隔线
            if period == .fiveDay {
                ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.6).cgColor)
                ctx.setLineWidth(0.5)
                for d in 1 ..< 5 {
                    let x = rect.width * CGFloat(d) / 5.0
                    ctx.move(to: CGPoint(x: x, y: padTop))
                    ctx.addLine(to: CGPoint(x: x, y: padTop + chartH))
                }
                ctx.strokePath()
            }

            // 分时线（主题色 #6E6194）+ 渐变填充 + 均价黄线（跳过首笔成交前的空槽位，避免出现假水平直线）
            let linePath = UIBezierPath()
            let avgPath = UIBezierPath()
            let fillPath = UIBezierPath()
            var cumSum = 0.0
            var validCount = 0
            var lastX: CGFloat = 0
            var lastY: CGFloat = padTop + chartH / 2
            var hasStarted = false

            for (i, c) in candles.enumerated() {
                guard c.close > 0 else { continue }
                let x = CGFloat(i) * stepX
                lastX = x
                let y = yFor(c.close)
                lastY = y
                cumSum += c.close
                validCount += 1
                let avgY = yFor(cumSum / Double(validCount))

                if !hasStarted {
                    hasStarted = true
                    linePath.move(to: CGPoint(x: x, y: y))
                    avgPath.move(to: CGPoint(x: x, y: avgY))
                    fillPath.move(to: CGPoint(x: x, y: padTop + chartH))
                    fillPath.addLine(to: CGPoint(x: x, y: y))
                } else {
                    linePath.addLine(to: CGPoint(x: x, y: y))
                    avgPath.addLine(to: CGPoint(x: x, y: avgY))
                    fillPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            fillPath.addLine(to: CGPoint(x: lastX, y: padTop + chartH))
            fillPath.close()

            ctx.saveGState()
            fillPath.addClip()
            let primary = MarketTheme.primaryColor
            let colors = [primary.withAlphaComponent(0.20).cgColor, primary.withAlphaComponent(0.01).cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: padTop), end: CGPoint(x: 0, y: padTop + chartH), options: [])
            }
            ctx.restoreGState()

            avgPath.lineWidth = 0.8
            UIColor.systemOrange.setStroke()
            avgPath.stroke()

            linePath.lineWidth = 1.0
            primary.setStroke()
            linePath.stroke()

            // 最新实时价橙黄色水平虚线 + 最新呼吸点
            ctx.setStrokeColor(UIColor.systemOrange.withAlphaComponent(0.85).cgColor)
            ctx.setLineWidth(1.0)
            ctx.setLineDash(phase: 0, lengths: [4, 3])
            ctx.move(to: CGPoint(x: 0, y: lastY))
            ctx.addLine(to: CGPoint(x: rect.width, y: lastY))
            ctx.strokePath()
            ctx.setLineDash(phase: 0, lengths: [])

            if showLiveDot {
                primary.withAlphaComponent(0.25).setFill()
                UIBezierPath(ovalIn: CGRect(x: lastX - 5, y: lastY - 5, width: 10, height: 10)).fill()
                primary.setFill()
                UIBezierPath(ovalIn: CGRect(x: lastX - 2.5, y: lastY - 2.5, width: 5, height: 5)).fill()
            }

            // 左右上/中/下三档价位与涨跌幅标注（自适应单边上涨/单边下跌/对称模式）
            let midP = (maxP + minP) / 2.0
            let topPct = baseRef > 0 ? ((maxP - baseRef) / baseRef) * 100.0 : 0
            let midPct = baseRef > 0 ? ((midP - baseRef) / baseRef) * 100.0 : 0
            let botPct = baseRef > 0 ? ((minP - baseRef) / baseRef) * 100.0 : 0
            let midY = padTop + chartH * 0.5

            func pctText(_ v: Double) -> String {
                if abs(v) < 0.005 { return "0.00%" }
                return MarketTheme.formatPercent(v)
            }
            func labelColor(_ v: Double) -> UIColor {
                if abs(v) < 0.005 { return .secondaryLabel }
                return MarketTheme.changeColor(for: v)
            }

            let fmt = "%.\(priceDecimals)f"
            drawAxisText(String(format: fmt, maxP), at: CGPoint(x: 4, y: 2), color: labelColor(topPct), alignRight: false)
            drawAxisText(pctText(topPct), at: CGPoint(x: rect.width - 4, y: 2), color: labelColor(topPct), alignRight: true)

            drawAxisText(String(format: fmt, midP), at: CGPoint(x: 4, y: midY - 13), color: labelColor(midPct), alignRight: false)
            drawAxisText(pctText(midPct), at: CGPoint(x: rect.width - 4, y: midY - 13), color: labelColor(midPct), alignRight: true)

            drawAxisText(String(format: fmt, minP), at: CGPoint(x: 4, y: rect.height - 13), color: labelColor(botPct), alignRight: false)
            drawAxisText(pctText(botPct), at: CGPoint(x: rect.width - 4, y: rect.height - 13), color: labelColor(botPct), alignRight: true)
        } else {
            // K线最新价橙黄色水平虚线（日/周/月/分钟均显示）
            if let lastClose = candles.last?.close {
                let latestY = yFor(lastClose)
                ctx.setStrokeColor(UIColor.systemOrange.withAlphaComponent(0.8).cgColor)
                ctx.setLineWidth(0.95)
                ctx.setLineDash(phase: 0, lengths: [4, 3])
                ctx.move(to: CGPoint(x: 0, y: latestY))
                ctx.addLine(to: CGPoint(x: rect.width, y: latestY))
                ctx.strokePath()
                ctx.setLineDash(phase: 0, lengths: [])
            }

            // K线蜡烛（绘制当前可视滑动窗口；数据少于一屏时固定槽位宽度靠左排列，避免少数柱子铺满全屏）
            let klineSlotCount = max(visibleCandleCount, visibleCandles.count)
            let slotW = rect.width / CGFloat(max(1, klineSlotCount))
            let bodyW = max(2.6, min(10, slotW * 0.62))
            var hiIdx = 0
            var loIdx = 0
            for (i, c) in visibleCandles.enumerated() {
                if c.high > visibleCandles[hiIdx].high { hiIdx = i }
                if c.low < visibleCandles[loIdx].low { loIdx = i }
                let cx = slotW * (CGFloat(i) + 0.5)
                let isUp = c.close >= c.open
                let col = isUp ? MarketTheme.upColor : MarketTheme.downColor

                ctx.setStrokeColor(col.cgColor)
                ctx.setLineWidth(1.1)
                ctx.move(to: CGPoint(x: cx, y: yFor(c.high)))
                ctx.addLine(to: CGPoint(x: cx, y: yFor(c.low)))
                ctx.strokePath()

                let topY = min(yFor(c.open), yFor(c.close))
                let botY = max(yFor(c.open), yFor(c.close))
                let bodyRect = CGRect(x: cx - bodyW / 2, y: topY, width: bodyW, height: max(2, botY - topY))
                if settings.candleStyle == .hollow, isUp {
                    MarketTheme.cardBackground.setFill()
                    UIBezierPath(rect: bodyRect).fill()
                    col.setStroke()
                    let strokePath = UIBezierPath(rect: bodyRect)
                    strokePath.lineWidth = 1.1
                    strokePath.stroke()
                } else {
                    col.setFill()
                    UIBezierPath(roundedRect: bodyRect, cornerRadius: 1).fill()
                }
            }

            // 叠加指标（按全量计算后切片到可视窗口，左滑历史均线连贯不断层）
            let allCloses = candles.map(\.close)
            func sliceOverlay(_ full: [Double?]) -> [Double?] {
                Array(full[range])
            }
            switch mainIndicator {
            case .ma:
                if settings.showMA5 { drawOverlaySeries(sliceOverlay(Self.sma(allCloses, period: 5)), slotW: slotW, yFor: yFor, color: UIColor.systemPink) }
                if settings.showMA10 { drawOverlaySeries(sliceOverlay(Self.sma(allCloses, period: 10)), slotW: slotW, yFor: yFor, color: UIColor.systemOrange) }
                if settings.showMA20 { drawOverlaySeries(sliceOverlay(Self.sma(allCloses, period: 20)), slotW: slotW, yFor: yFor, color: MarketTheme.primaryColor) }
            case .ema:
                drawOverlaySeries(sliceOverlay(Self.ema(allCloses, period: 5)), slotW: slotW, yFor: yFor, color: UIColor.systemPink)
                drawOverlaySeries(sliceOverlay(Self.ema(allCloses, period: 10)), slotW: slotW, yFor: yFor, color: UIColor.systemOrange)
                drawOverlaySeries(sliceOverlay(Self.ema(allCloses, period: 20)), slotW: slotW, yFor: yFor, color: MarketTheme.primaryColor)
            case .boll:
                let (upper, mid, lower) = Self.boll(allCloses, period: 20)
                drawOverlaySeries(sliceOverlay(upper), slotW: slotW, yFor: yFor, color: UIColor.systemOrange)
                drawOverlaySeries(sliceOverlay(mid), slotW: slotW, yFor: yFor, color: MarketTheme.primaryColor)
                drawOverlaySeries(sliceOverlay(lower), slotW: slotW, yFor: yFor, color: MarketTheme.downColor)
            }

            // 左侧上下价位标注 + 区间最高/最低价标注
            let kFmt = "%.\(priceDecimals)f"
            drawAxisText(String(format: kFmt, maxP), at: CGPoint(x: 4, y: 2), color: .secondaryLabel, alignRight: false)
            drawAxisText(String(format: kFmt, minP), at: CGPoint(x: 4, y: rect.height - 13), color: .secondaryLabel, alignRight: false)

            // 区间最高/最低价引线标注（细灰斜线直指影线端点，左右自动避让，底部防裁剪）
            let leaderColor = UIColor.secondaryLabel.withAlphaComponent(0.6)

            let hiX = slotW * (CGFloat(hiIdx) + 0.5)
            let hiTipY = yFor(visibleCandles[hiIdx].high)
            let hiPointLeft = hiX > rect.width * 0.65
            let hiEndX = hiPointLeft ? max(46, hiX - 18) : min(rect.width - 46, hiX + 18)
            let hiEndY = max(8, min(rect.height - 14, hiTipY - 5))
            ctx.saveGState()
            ctx.setStrokeColor(leaderColor.cgColor)
            ctx.setLineWidth(0.75)
            ctx.move(to: CGPoint(x: hiX, y: hiTipY))
            ctx.addLine(to: CGPoint(x: hiEndX, y: hiEndY))
            ctx.strokePath()
            ctx.restoreGState()
            drawAxisText(
                String(format: kFmt, visibleCandles[hiIdx].high),
                at: CGPoint(x: hiPointLeft ? hiEndX - 3 : hiEndX + 3, y: hiEndY - 5.5),
                color: .label,
                alignRight: hiPointLeft
            )

            let loX = slotW * (CGFloat(loIdx) + 0.5)
            let loTipY = yFor(visibleCandles[loIdx].low)
            let loPointLeft = loX > rect.width * 0.35
            let loEndX = loPointLeft ? max(46, loX - 18) : min(rect.width - 46, loX + 18)
            let loEndY = max(10, min(rect.height - 10, loTipY + 5))
            ctx.saveGState()
            ctx.setStrokeColor(leaderColor.cgColor)
            ctx.setLineWidth(0.75)
            ctx.move(to: CGPoint(x: loX, y: loTipY))
            ctx.addLine(to: CGPoint(x: loEndX, y: loEndY))
            ctx.strokePath()
            ctx.restoreGState()
            drawAxisText(
                String(format: kFmt, visibleCandles[loIdx].low),
                at: CGPoint(x: loPointLeft ? loEndX - 3 : loEndX + 3, y: loEndY - 5.5),
                color: .label,
                alignRight: loPointLeft
            )
        }

        // 十字星（主题色虚线 + 发光点 + 价格/涨跌幅胶囊标签）
        if let idx = selectedIndex, idx < candles.count {
            let c = candles[idx]
            let cx: CGFloat
            if period.isIntraday {
                cx = CGFloat(idx) * stepX
            } else {
                let localIdx = idx - range.lowerBound
                guard localIdx >= 0, localIdx < visibleCandles.count else { return }
                let klineSlotCount = max(visibleCandleCount, visibleCandles.count)
                cx = (rect.width / CGFloat(max(1, klineSlotCount))) * (CGFloat(localIdx) + 0.5)
            }
            let cy = yFor(c.close)
            let primary = MarketTheme.primaryColor

            ctx.setStrokeColor(primary.cgColor)
            ctx.setLineWidth(1.0)
            ctx.setLineDash(phase: 0, lengths: [3, 2.5])
            ctx.move(to: CGPoint(x: cx, y: 0))
            ctx.addLine(to: CGPoint(x: cx, y: rect.height))
            ctx.move(to: CGPoint(x: 0, y: cy))
            ctx.addLine(to: CGPoint(x: rect.width, y: cy))
            ctx.strokePath()
            ctx.setLineDash(phase: 0, lengths: [])

            primary.withAlphaComponent(0.24).setFill()
            UIBezierPath(ovalIn: CGRect(x: cx - 6, y: cy - 6, width: 12, height: 12)).fill()
            primary.setFill()
            UIBezierPath(ovalIn: CGRect(x: cx - 3, y: cy - 3, width: 6, height: 6)).fill()

            let priceText = String(format: "%.\(priceDecimals)f", c.close)
            let clampedY = max(2, min(rect.height - 18, cy - 8))
            if period.isIntraday {
                drawBadgePill(priceText, origin: CGPoint(x: 2, y: clampedY), alignRight: false)
                let pct = baseRef > 0 ? ((c.close - baseRef) / baseRef) * 100.0 : 0
                drawBadgePill(MarketTheme.formatPercent(pct), origin: CGPoint(x: rect.width - 2, y: clampedY), alignRight: true)
            } else {
                drawBadgePill(priceText, origin: CGPoint(x: rect.width - 2, y: clampedY), alignRight: true)
            }
        }
    }

    private func drawOverlaySeries(_ values: [Double?], slotW: CGFloat, yFor: (Double) -> CGFloat, color: UIColor) {
        let path = UIBezierPath()
        var started = false
        for (i, val) in values.enumerated() {
            guard let v = val else { continue }
            let pt = CGPoint(x: slotW * (CGFloat(i) + 0.5), y: yFor(v))
            if !started {
                path.move(to: pt)
                started = true
            } else {
                path.addLine(to: pt)
            }
        }
        path.lineWidth = 0.85
        color.setStroke()
        path.stroke()
    }

    private func drawAxisText(_ text: String, at point: CGPoint, color: UIColor, alignRight: Bool) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .medium),
            .foregroundColor: color,
        ]
        let ns = text as NSString
        let sz = ns.size(withAttributes: attrs)
        let x = alignRight ? (point.x - sz.width) : point.x
        ns.draw(at: CGPoint(x: x, y: point.y), withAttributes: attrs)
    }

    private func drawBadgePill(_ text: String, origin: CGPoint, alignRight: Bool) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold),
            .foregroundColor: UIColor.white,
        ]
        let ns = text as NSString
        let sz = ns.size(withAttributes: attrs)
        let w = sz.width + 10
        let h: CGFloat = 16
        let x = alignRight ? (origin.x - w) : origin.x
        let pillRect = CGRect(x: x, y: origin.y, width: w, height: h)
        MarketTheme.primaryColor.setFill()
        UIBezierPath(roundedRect: pillRect, cornerRadius: 4).fill()
        ns.draw(at: CGPoint(x: x + 5, y: origin.y + (h - sz.height) / 2), withAttributes: attrs)
    }

    // MARK: - 均线/布林带计算

    static func sma(_ values: [Double], period: Int) -> [Double?] {
        guard period > 0 else { return [] }
        return values.indices.map { i in
            guard i + 1 >= period else { return nil }
            let slice = values[(i - period + 1) ... i]
            return slice.reduce(0, +) / Double(period)
        }
    }

    static func ema(_ values: [Double], period: Int) -> [Double?] {
        guard !values.isEmpty else { return [] }
        let k = 2.0 / Double(period + 1)
        var prev = values[0]
        return values.map { v in
            prev = v * k + prev * (1 - k)
            return prev
        }
    }

    static func boll(_ values: [Double], period: Int) -> ([Double?], [Double?], [Double?]) {
        let mid = sma(values, period: period)
        var upper: [Double?] = []
        var lower: [Double?] = []
        for i in values.indices {
            guard let m = mid[i], i + 1 >= period else {
                upper.append(nil)
                lower.append(nil)
                continue
            }
            let slice = values[(i - period + 1) ... i]
            let variance = slice.reduce(0) { $0 + pow($1 - m, 2) } / Double(period)
            let std = sqrt(variance)
            upper.append(m + 2 * std)
            lower.append(m - 2 * std)
        }
        return (upper, mid, lower)
    }
}

// MARK: - 2. 副图（成交量 / 主力资金 / MACD / KDJ + 同步十字星竖线）

final class StockDetailSubChartView: UIView {
    var candles: [MarketCandle] = [] { didSet { setNeedsDisplay() } }
    var visibleRange: Range<Int>? { didSet { setNeedsDisplay() } }
    var indicator: StockSubIndicator = .volume { didSet { setNeedsDisplay() } }
    var isIntradayMin = true { didSet { setNeedsDisplay() } }
    var intradayTotalSlots = 241 { didSet { setNeedsDisplay() } }
    var visibleCandleCount = 48 { didSet { setNeedsDisplay() } }
    var crosshairRatio: CGFloat? { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !candles.isEmpty else { return }
        let drawCandles: [MarketCandle]
        if !isIntradayMin, let range = visibleRange, range.lowerBound >= 0, range.upperBound <= candles.count, !range.isEmpty {
            drawCandles = Array(candles[range])
        } else {
            drawCandles = candles
        }
        guard !drawCandles.isEmpty else { return }

        let padTop: CGFloat = 4
        let padBot: CGFloat = 2
        let h = max(1, rect.height - padTop - padBot)
        let totalSlots = isIntradayMin ? max(intradayTotalSlots, drawCandles.count) : max(visibleCandleCount, drawCandles.count)
        let slotW = rect.width / CGFloat(max(1, totalSlots))

        switch indicator {
        case .volume:
            let rawMaxV = drawCandles.map(\.volume).max() ?? 0
            let nonZeroVolCount = drawCandles.reduce(0) { $0 + ($1.volume > 0 ? 1 : 0) }
            if rawMaxV <= 0 || (isIntradayMin && drawCandles.count >= 15 && nonZeroVolCount <= 1) {
                let hint = "当前时段暂未提供分时成交量" as NSString
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 11),
                    .foregroundColor: UIColor.tertiaryLabel,
                ]
                let sz = hint.size(withAttributes: attrs)
                hint.draw(
                    at: CGPoint(x: (rect.width - sz.width) / 2, y: (rect.height - sz.height) / 2),
                    withAttributes: attrs
                )
                break
            }
            let barW: CGFloat = isIntradayMin
                ? max(0.85, min(1.35, slotW * 0.55))
                : max(2.0, min(6.5, slotW * 0.58))
            for (i, c) in drawCandles.enumerated() {
                guard c.volume > 0 else { continue }
                let bh = max(1.5, h * CGFloat(c.volume / rawMaxV))
                let x = slotW * (CGFloat(i) + 0.5) - barW / 2
                let col = c.close >= c.open ? MarketTheme.upColor : MarketTheme.downColor
                col.setFill()
                UIRectFill(CGRect(x: x, y: padTop + h - bh, width: barW, height: bh))
            }

        case .mainFlow, .macd, .kdj, .rsi, .wr, .dmi, .cci, .bias:
            let closes = drawCandles.map(\.close)
            let pFast = (indicator == .rsi || indicator == .wr) ? 6 : (indicator == .bias ? 6 : 12)
            let pSlow = (indicator == .rsi || indicator == .wr) ? 14 : (indicator == .bias ? 12 : 26)
            let ema12 = StockDetailMainChartView.ema(closes, period: pFast).compactMap { $0 }
            let ema26 = StockDetailMainChartView.ema(closes, period: pSlow).compactMap { $0 }
            let dif = zip(ema12, ema26).map { $0 - $1 }
            let dea = StockDetailMainChartView.ema(dif, period: 9).compactMap { $0 }
            let maxAbs = max(0.001, (dif + dea).map { abs($0) }.max() ?? 1)
            let midY = padTop + h / 2

            ctx.setStrokeColor(UIColor.separator.cgColor)
            ctx.setLineWidth(0.5)
            ctx.move(to: CGPoint(x: 0, y: midY))
            ctx.addLine(to: CGPoint(x: rect.width, y: midY))
            ctx.strokePath()

            if indicator == .macd {
                let barW = max(1.8, min(6, slotW * 0.55))
                for i in 0 ..< min(dif.count, dea.count) {
                    let v = (dif[i] - dea[i]) * 2
                    let bh = min(h / 2, abs(CGFloat(v / maxAbs)) * (h / 2))
                    let x = slotW * (CGFloat(i) + 0.5) - barW / 2
                    let y = v >= 0 ? (midY - bh) : midY
                    (v >= 0 ? MarketTheme.upColor : MarketTheme.downColor).setFill()
                    UIBezierPath(roundedRect: CGRect(x: x, y: y, width: barW, height: max(1.5, bh)), cornerRadius: 0.8).fill()
                }
            }

            let line1 = UIBezierPath()
            let line2 = UIBezierPath()
            for i in 0 ..< min(dif.count, dea.count) {
                let x = slotW * (CGFloat(i) + 0.5)
                let y1 = midY - CGFloat(dif[i] / maxAbs) * (h * 0.44)
                let y2 = midY - CGFloat(dea[i] / maxAbs) * (h * 0.44)
                if i == 0 {
                    line1.move(to: CGPoint(x: x, y: y1))
                    line2.move(to: CGPoint(x: x, y: y2))
                } else {
                    line1.addLine(to: CGPoint(x: x, y: y1))
                    line2.addLine(to: CGPoint(x: x, y: y2))
                }
            }
            line1.lineWidth = 1.25
            MarketTheme.primaryColor.setStroke()
            line1.stroke()

            line2.lineWidth = 1.15
            UIColor.systemOrange.setStroke()
            line2.stroke()
        }

        // 同步十字星竖线
        if let ratio = crosshairRatio {
            let cx = ratio * rect.width
            ctx.setStrokeColor(MarketTheme.primaryColor.cgColor)
            ctx.setLineWidth(1.0)
            ctx.setLineDash(phase: 0, lengths: [3, 2.5])
            ctx.move(to: CGPoint(x: cx, y: 0))
            ctx.addLine(to: CGPoint(x: cx, y: rect.height))
            ctx.strokePath()
        }
    }
}

// MARK: - 3. 环形图（主力散户博弈 / 主营构成）

final class StockDonutChartView: UIView {
    struct Segment {
        let value: Double
        let color: UIColor
    }

    var segments: [Segment] = [] { didSet { setNeedsDisplay() } }
    var centerText: String? { didSet { setNeedsDisplay() } }
    var ringWidth: CGFloat = 15

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let total = segments.reduce(0) { $0 + max(0, $1.value) }
        guard total > 0 else { return }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2 - ringWidth / 2 - 2
        var startAngle = -CGFloat.pi / 2

        for seg in segments where seg.value > 0 {
            let sweep = CGFloat(seg.value / total) * CGFloat.pi * 2
            let path = UIBezierPath(arcCenter: center, radius: radius, startAngle: startAngle, endAngle: startAngle + max(0.04, sweep - 0.03), clockwise: true)
            path.lineWidth = ringWidth
            seg.color.setStroke()
            path.stroke()
            startAngle += sweep
        }

        if let text = centerText {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 10.5, weight: .medium),
                .foregroundColor: UIColor.secondaryLabel,
            ]
            let ns = text as NSString
            let sz = ns.size(withAttributes: attrs)
            ns.draw(at: CGPoint(x: center.x - sz.width / 2, y: center.y - sz.height / 2), withAttributes: attrs)
        }
    }
}

// MARK: - 4. 柱状趋势图（20日主力资金 / 关键指标 / 股东人数）

final class StockSignedBarChartView: UIView {
    var values: [Double] = [] { didSet { setNeedsDisplay() } }
    var overlayLine: [Double] = [] { didSet { setNeedsDisplay() } }
    var positiveOnly = false { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !values.isEmpty else { return }
        let padTop: CGFloat = 10
        let padBot: CGFloat = 10
        let h = max(1, rect.height - padTop - padBot)
        let slotW = rect.width / CGFloat(values.count)
        let barW = max(5, min(22, slotW * 0.52))

        if positiveOnly {
            let maxV = max(0.001, values.map { abs($0) }.max() ?? 1)
            for (i, v) in values.enumerated() {
                let bh = max(4, h * CGFloat(abs(v) / maxV))
                let x = slotW * (CGFloat(i) + 0.5) - barW / 2
                MarketTheme.upColor.setFill()
                UIBezierPath(roundedRect: CGRect(x: x, y: padTop + h - bh, width: barW, height: bh), cornerRadius: 3).fill()
            }
        } else {
            let maxAbs = max(0.001, values.map { abs($0) }.max() ?? 1)
            let zeroY = padTop + h / 2
            ctx.setStrokeColor(UIColor.separator.cgColor)
            ctx.setLineWidth(0.7)
            ctx.move(to: CGPoint(x: 0, y: zeroY))
            ctx.addLine(to: CGPoint(x: rect.width, y: zeroY))
            ctx.strokePath()

            for (i, v) in values.enumerated() {
                let bh = max(2, (h / 2) * CGFloat(abs(v) / maxAbs))
                let x = slotW * (CGFloat(i) + 0.5) - barW / 2
                let y = v >= 0 ? (zeroY - bh) : zeroY
                (v >= 0 ? MarketTheme.upColor : MarketTheme.downColor).setFill()
                UIBezierPath(roundedRect: CGRect(x: x, y: y, width: barW, height: bh), cornerRadius: 2).fill()
            }
        }

        if overlayLine.count >= 2 {
            let minL = overlayLine.min() ?? 0
            let maxL = overlayLine.max() ?? 1
            let span = max(0.001, maxL - minL)
            let step = rect.width / CGFloat(max(1, overlayLine.count - 1))
            let path = UIBezierPath()
            for (i, v) in overlayLine.enumerated() {
                let pt = CGPoint(x: CGFloat(i) * step, y: padTop + h * (1 - CGFloat((v - minL) / span)))
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
            path.lineWidth = 1.6
            UIColor.systemOrange.setStroke()
            path.stroke()
        }
    }
}

// MARK: - 5. 估值三色带折线图（高估 / 正常 / 低估）

final class StockValuationBandChartView: UIView {
    var values: [Double] = [] { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let bandH = rect.height / 3.0
        MarketTheme.upColor.withAlphaComponent(0.11).setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: rect.width, height: bandH))
        UIColor.systemYellow.withAlphaComponent(0.13).setFill()
        UIRectFill(CGRect(x: 0, y: bandH, width: rect.width, height: bandH))
        MarketTheme.downColor.withAlphaComponent(0.11).setFill()
        UIRectFill(CGRect(x: 0, y: bandH * 2, width: rect.width, height: bandH))

        guard values.count >= 2 else { return }
        let minV = values.min() ?? 0
        let maxV = values.max() ?? 1
        let span = max(0.001, maxV - minV)
        let step = rect.width / CGFloat(values.count - 1)
        let path = UIBezierPath()
        for (i, v) in values.enumerated() {
            let y = 10 + (rect.height - 20) * (1 - CGFloat((v - minV) / span))
            let pt = CGPoint(x: CGFloat(i) * step, y: y)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.lineWidth = 1.65
        MarketTheme.primaryColor.setStroke()
        path.stroke()
    }
}

// MARK: - 6. 双曲线对比图（分时主力资金 / 大盘相似度）

final class StockDualLineChartView: UIView {
    var primaryValues: [Double] = [] { didSet { setNeedsDisplay() } }
    var secondaryValues: [Double] = [] { didSet { setNeedsDisplay() } }
    var primaryColor: UIColor = .systemOrange
    var secondaryColor: UIColor = MarketTheme.primaryColor

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.setStrokeColor(UIColor.separator.cgColor)
        ctx.setLineWidth(0.6)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        ctx.move(to: CGPoint(x: 0, y: rect.midY))
        ctx.addLine(to: CGPoint(x: rect.width, y: rect.midY))
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        drawSeries(primaryValues, in: rect, color: primaryColor)
        drawSeries(secondaryValues, in: rect, color: secondaryColor)
    }

    private func drawSeries(_ arr: [Double], in rect: CGRect, color: UIColor) {
        guard arr.count >= 2 else { return }
        let minV = arr.min() ?? 0
        let maxV = arr.max() ?? 1
        let span = max(0.001, maxV - minV)
        let step = rect.width / CGFloat(arr.count - 1)
        let path = UIBezierPath()
        for (i, v) in arr.enumerated() {
            let y = 10 + (rect.height - 20) * (1 - CGFloat((v - minV) / span))
            let pt = CGPoint(x: CGFloat(i) * step, y: y)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.lineWidth = 1.65
        color.setStroke()
        path.stroke()
    }
}

// MARK: - 7. 1图看懂：四象限扫光渐变罗盘

final class StockOneChartCompassView: UIView {
    var strengths: [Int] = [2, 2, 2, 3] { didSet { setNeedsDisplay() } }
    var selectedQuadrant: Int = 0 { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let cx = rect.midX
        let cy = rect.midY
        let outerR = min(rect.width, rect.height) * 0.42

        // 白色立体底盘
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 4), blur: 12, color: UIColor.black.withAlphaComponent(0.09).cgColor)
        MarketTheme.cardBackground.setFill()
        UIBezierPath(ovalIn: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2)).fill()
        ctx.restoreGState()

        let quadConfigs: [(start: CGFloat, end: CGFloat, color: UIColor)] = [
            (.pi, .pi * 1.5, UIColor(red: 0.94, green: 0.11, blue: 0.27, alpha: 1)), // 左上 公司经营
            (.pi * 1.5, .pi * 2.0, UIColor(red: 0.92, green: 0.32, blue: 0.78, alpha: 1)), // 右上 行业动向
            (.pi * 0.5, .pi, UIColor(red: 0.21, green: 0.64, blue: 0.96, alpha: 1)), // 左下 题材热点
            (0, .pi * 0.5, UIColor(red: 0.13, green: 0.78, blue: 0.84, alpha: 1)), // 右下 行情推动
        ]

        for (i, cfg) in quadConfigs.enumerated() {
            let level = i < strengths.count ? max(1, min(3, strengths[i])) : 2
            let r = outerR * (level == 3 ? 1.0 : (level == 2 ? 0.76 : 0.54))

            // 扫光扇形渐变填充
            let wedge = UIBezierPath()
            wedge.move(to: CGPoint(x: cx, y: cy))
            wedge.addArc(withCenter: CGPoint(x: cx, y: cy), radius: r, startAngle: cfg.start, endAngle: cfg.end, clockwise: true)
            wedge.close()
            cfg.color.withAlphaComponent(i == selectedQuadrant ? 0.20 : 0.11).setFill()
            wedge.fill()

            // 分段渐变弧线
            let steps = 16
            for s in 0 ..< steps {
                let t0 = CGFloat(s) / CGFloat(steps)
                let t1 = CGFloat(s + 1) / CGFloat(steps)
                let a0 = cfg.start + (cfg.end - cfg.start) * t0
                let a1 = cfg.start + (cfg.end - cfg.start) * t1
                let arc = UIBezierPath(arcCenter: CGPoint(x: cx, y: cy), radius: r, startAngle: a0, endAngle: a1, clockwise: true)
                arc.lineWidth = 4.5
                cfg.color.withAlphaComponent(0.15 + 0.85 * t1).setStroke()
                arc.stroke()
            }
        }

        // 四色十字坐标轴
        let axisLen = outerR + 12
        let axes: [(CGPoint, UIColor)] = [
            (CGPoint(x: cx, y: cy - axisLen), quadConfigs[0].color),
            (CGPoint(x: cx + axisLen, y: cy), quadConfigs[1].color),
            (CGPoint(x: cx - axisLen, y: cy), quadConfigs[2].color),
            (CGPoint(x: cx, y: cy + axisLen), quadConfigs[3].color),
        ]
        for (endPt, col) in axes {
            ctx.setStrokeColor(col.withAlphaComponent(0.65).cgColor)
            ctx.setLineWidth(0.9)
            ctx.move(to: CGPoint(x: cx, y: cy))
            ctx.addLine(to: endPt)
            ctx.strokePath()
        }

        // 选中象限靶心圆点
        let angles: [CGFloat] = [.pi * 1.25, .pi * 1.75, .pi * 0.75, .pi * 0.25]
        let ang = angles[min(selectedQuadrant, 3)]
        let dotR = outerR * 0.56
        let dx = cx + cos(ang) * dotR
        let dy = cy + sin(ang) * dotR
        UIColor.label.setStroke()
        let ring = UIBezierPath(ovalIn: CGRect(x: dx - 7, y: dy - 7, width: 14, height: 14))
        ring.lineWidth = 1.0
        ring.stroke()
        UIColor.label.setFill()
        UIBezierPath(ovalIn: CGRect(x: dx - 2.5, y: dy - 2.5, width: 5, height: 5)).fill()
    }
}

// MARK: - 8. 五维财务雷达图

final class StockRadarPentagonView: UIView {
    var scores: [Double] = [0.9, 0.84, 0.92, 0.80, 0.86] { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let cx = rect.midX
        let cy = rect.midY
        let maxR = min(rect.width, rect.height) * 0.44

        func polygon(radiusScale: [CGFloat]) -> UIBezierPath {
            let p = UIBezierPath()
            for i in 0 ..< 5 {
                let angle = -CGFloat.pi / 2 + CGFloat(i) * (CGFloat.pi * 2 / 5)
                let r = maxR * radiusScale[i % radiusScale.count]
                let pt = CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.close()
            return p
        }

        UIColor.separator.setStroke()
        for scale: CGFloat in [1.0, 0.68, 0.36] {
            let grid = polygon(radiusScale: [scale])
            grid.lineWidth = 0.8
            grid.stroke()
        }

        let norm = (0 ..< 5).map { i -> CGFloat in
            CGFloat(max(0.2, min(1.0, i < scores.count ? scores[i] : 0.75)))
        }
        let dataPoly = polygon(radiusScale: norm)
        MarketTheme.primaryColor.withAlphaComponent(0.32).setFill()
        dataPoly.fill()
        MarketTheme.primaryColor.setStroke()
        dataPoly.lineWidth = 1.4
        dataPoly.stroke()
    }
}

// MARK: - 分时右侧五档 / 逐笔明细折叠面板（图2 & 图3，无升级L2与查看逐笔明细按钮）

final class StockOrderBookPanelView: UIView {
    var onTabChanged: ((Int) -> Void)?

    private(set) var selectedTab: Int = 0 // 0=五档, 1=明细
    private let tab5Btn = UIButton(type: .system)
    private let tabTickBtn = UIButton(type: .system)
    private let tabIndicator = UIView()
    private var indicatorCenterX: NSLayoutConstraint!

    private let fiveLevelStack = UIStackView()
    private let fiveLevelSpinner = UIActivityIndicatorView(style: .medium)
    private let tickScroll = UIScrollView()
    private let tickStack = UIStackView()
    private let tickSpinner = UIActivityIndicatorView(style: .medium)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear

        let tabBar = UIStackView(arrangedSubviews: [tab5Btn, tabTickBtn])
        tabBar.axis = .horizontal
        tabBar.distribution = .fillEqually
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tabBar)

        tab5Btn.setTitle("五档", for: .normal)
        tab5Btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        tab5Btn.addAction(UIAction { [weak self] _ in self?.selectTab(0) }, for: .touchUpInside)

        tabTickBtn.setTitle("明细", for: .normal)
        tabTickBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .regular)
        tabTickBtn.addAction(UIAction { [weak self] _ in self?.selectTab(1) }, for: .touchUpInside)

        tabIndicator.backgroundColor = .label
        tabIndicator.layer.cornerRadius = 1
        tabIndicator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tabIndicator)
        indicatorCenterX = tabIndicator.centerXAnchor.constraint(equalTo: tab5Btn.centerXAnchor)

        let tabSep = UIView()
        tabSep.backgroundColor = .separator.withAlphaComponent(0.45)
        tabSep.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tabSep)

        fiveLevelStack.axis = .vertical
        fiveLevelStack.distribution = .fill
        fiveLevelStack.spacing = 4
        fiveLevelStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fiveLevelStack)

        fiveLevelSpinner.color = MarketTheme.primaryColor
        fiveLevelSpinner.hidesWhenStopped = true
        fiveLevelSpinner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fiveLevelSpinner)

        tickScroll.showsVerticalScrollIndicator = false
        tickScroll.isHidden = true
        tickScroll.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tickScroll)

        tickStack.axis = .vertical
        tickStack.spacing = 4
        tickStack.translatesAutoresizingMaskIntoConstraints = false
        tickScroll.addSubview(tickStack)

        tickSpinner.color = MarketTheme.primaryColor
        tickSpinner.hidesWhenStopped = true
        tickSpinner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tickSpinner)

        NSLayoutConstraint.activate([
            tabBar.topAnchor.constraint(equalTo: topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 26),

            indicatorCenterX,
            tabIndicator.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: -2),
            tabIndicator.widthAnchor.constraint(equalToConstant: 22),
            tabIndicator.heightAnchor.constraint(equalToConstant: 2),

            tabSep.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            tabSep.leadingAnchor.constraint(equalTo: leadingAnchor),
            tabSep.trailingAnchor.constraint(equalTo: trailingAnchor),
            tabSep.heightAnchor.constraint(equalToConstant: 0.5),

            fiveLevelStack.topAnchor.constraint(equalTo: tabSep.bottomAnchor, constant: 6),
            fiveLevelStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            fiveLevelStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            fiveLevelStack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor),

            fiveLevelSpinner.centerXAnchor.constraint(equalTo: fiveLevelStack.centerXAnchor),
            fiveLevelSpinner.centerYAnchor.constraint(equalTo: tickScroll.centerYAnchor),

            tickScroll.topAnchor.constraint(equalTo: tabSep.bottomAnchor, constant: 4),
            tickScroll.leadingAnchor.constraint(equalTo: leadingAnchor),
            tickScroll.trailingAnchor.constraint(equalTo: trailingAnchor),
            tickScroll.bottomAnchor.constraint(equalTo: bottomAnchor),

            tickStack.topAnchor.constraint(equalTo: tickScroll.contentLayoutGuide.topAnchor),
            tickStack.leadingAnchor.constraint(equalTo: tickScroll.frameLayoutGuide.leadingAnchor),
            tickStack.trailingAnchor.constraint(equalTo: tickScroll.frameLayoutGuide.trailingAnchor),
            tickStack.bottomAnchor.constraint(equalTo: tickScroll.contentLayoutGuide.bottomAnchor),

            tickSpinner.centerXAnchor.constraint(equalTo: tickScroll.centerXAnchor),
            tickSpinner.centerYAnchor.constraint(equalTo: tickScroll.centerYAnchor),
        ])

        updateTabStyles()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func selectTab(_ index: Int) {
        selectedTab = index
        fiveLevelStack.isHidden = (index != 0)
        tickScroll.isHidden = (index != 1)
        indicatorCenterX.isActive = false
        indicatorCenterX = tabIndicator.centerXAnchor.constraint(equalTo: index == 0 ? tab5Btn.centerXAnchor : tabTickBtn.centerXAnchor)
        indicatorCenterX.isActive = true
        updateTabStyles()
        onTabChanged?(index)
    }

    private func updateTabStyles() {
        tab5Btn.setTitleColor(selectedTab == 0 ? .label : .secondaryLabel, for: .normal)
        tab5Btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: selectedTab == 0 ? .semibold : .regular)
        tabTickBtn.setTitleColor(selectedTab == 1 ? .label : .secondaryLabel, for: .normal)
        tabTickBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: selectedTab == 1 ? .semibold : .regular)
    }

    private func formatHands(_ h: Int) -> String {
        if h <= 0 { return "--" }
        if h >= 10000 { return String(format: "%.2f万", Double(h) / 10000.0) }
        return "\(h)"
    }

    func setFiveLevelsLoading(_ loading: Bool) {
        if loading {
            fiveLevelSpinner.startAnimating()
        } else {
            fiveLevelSpinner.stopAnimating()
        }
    }

    func configureFiveLevels(asks: [StockOrderBookLevel], bids: [StockOrderBookLevel], prevClose: Double, decimals: Int) {
        fiveLevelSpinner.stopAnimating()
        fiveLevelStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let fmt = "%.\(decimals)f"

        func makeRow(tag: String, level: StockOrderBookLevel?) -> UIView {
            let r = UIStackView()
            r.axis = .horizontal
            r.alignment = .center
            r.spacing = 2
            r.heightAnchor.constraint(equalToConstant: 23).isActive = true

            let tl = UILabel()
            tl.text = tag
            tl.font = .systemFont(ofSize: 11)
            tl.textColor = .secondaryLabel
            tl.widthAnchor.constraint(equalToConstant: 24).isActive = true

            let pl = UILabel()
            pl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
            pl.textAlignment = .center
            if let lv = level, lv.price > 0 {
                pl.text = String(format: fmt, lv.price)
                pl.textColor = MarketTheme.changeColor(for: lv.price - prevClose)
            } else {
                pl.text = "--"
                pl.textColor = .secondaryLabel
            }

            let vl = UILabel()
            vl.text = level.map { formatHands($0.hands) } ?? "--"
            vl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            vl.textColor = .label
            vl.textAlignment = .right
            vl.adjustsFontSizeToFitWidth = true
            vl.minimumScaleFactor = 0.72
            vl.widthAnchor.constraint(equalToConstant: 42).isActive = true

            r.addArrangedSubview(tl)
            r.addArrangedSubview(pl)
            r.addArrangedSubview(vl)
            return r
        }

        // 卖5 -> 卖1
        for i in stride(from: 4, through: 0, by: -1) {
            let lv = i < asks.count ? asks[i] : nil
            fiveLevelStack.addArrangedSubview(makeRow(tag: "卖\(i + 1)", level: lv))
        }

        let sepWrap = UIView()
        sepWrap.heightAnchor.constraint(equalToConstant: 8).isActive = true
        let sep = UIView()
        sep.backgroundColor = .separator.withAlphaComponent(0.45)
        sep.translatesAutoresizingMaskIntoConstraints = false
        sepWrap.addSubview(sep)
        NSLayoutConstraint.activate([
            sep.centerYAnchor.constraint(equalTo: sepWrap.centerYAnchor),
            sep.leadingAnchor.constraint(equalTo: sepWrap.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: sepWrap.trailingAnchor),
            sep.heightAnchor.constraint(equalToConstant: 0.5),
        ])
        fiveLevelStack.addArrangedSubview(sepWrap)

        // 买1 -> 买5
        for i in 0 ..< 5 {
            let lv = i < bids.count ? bids[i] : nil
            fiveLevelStack.addArrangedSubview(makeRow(tag: "买\(i + 1)", level: lv))
        }
    }

    func setTicksLoading(_ loading: Bool) {
        if loading {
            tickSpinner.startAnimating()
        } else {
            tickSpinner.stopAnimating()
        }
    }

    func configureTicks(_ ticks: [StockTickItem], prevClose: Double, decimals: Int) {
        tickSpinner.stopAnimating()
        tickStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let fmt = "%.\(decimals)f"
        if ticks.isEmpty {
            let empty = UILabel()
            empty.text = "暂无明细"
            empty.font = .systemFont(ofSize: 11.5)
            empty.textColor = .tertiaryLabel
            empty.textAlignment = .center
            empty.heightAnchor.constraint(equalToConstant: 60).isActive = true
            tickStack.addArrangedSubview(empty)
            return
        }
        for t in ticks {
            let r = UIStackView()
            r.axis = .horizontal
            r.alignment = .center
            r.spacing = 2
            r.heightAnchor.constraint(equalToConstant: 19).isActive = true

            let tl = UILabel()
            tl.text = t.time
            tl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            tl.textColor = .secondaryLabel
            tl.textAlignment = .left
            tl.widthAnchor.constraint(equalToConstant: 34).isActive = true

            let pl = UILabel()
            pl.text = String(format: fmt, t.price)
            pl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            pl.textColor = MarketTheme.changeColor(for: t.price - prevClose)
            pl.textAlignment = .center

            let vl = UILabel()
            vl.text = formatHands(t.hands)
            vl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            if t.direction == "B" {
                vl.textColor = MarketTheme.upColor
            } else if t.direction == "S" {
                vl.textColor = MarketTheme.downColor
            } else {
                vl.textColor = .secondaryLabel
            }
            vl.textAlignment = .right
            vl.adjustsFontSizeToFitWidth = true
            vl.minimumScaleFactor = 0.72
            vl.widthAnchor.constraint(equalToConstant: 38).isActive = true

            r.addArrangedSubview(tl)
            r.addArrangedSubview(pl)
            r.addArrangedSubview(vl)
            tickStack.addArrangedSubview(r)
        }
    }
}
