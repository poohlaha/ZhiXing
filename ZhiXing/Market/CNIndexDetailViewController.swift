//
//  CNIndexDetailViewController.swift
//  ZhiXing
//
//  A股指数详情页（上证指数 / 深证成指 / 创业板指 / 科创50 / 北证50 / 沪深300 等）
//  融合全屏天气天空背景、半透明通透卡片、0.5pt 极细淡线与主题色体系，兼容浅色 / 深色 / 液态玻璃
//

import UIKit
import SafariServices

// MARK: - 共享轻组件（A股指数页 & 板块详情页复用）

enum CNMarketUI {
    static var hairlineColor: UIColor {
        FundSurfaceTheme.divider
    }

    static var softMetricBg: UIColor {
        UIColor { trait in
            if AppGlassTheme.isEnabled {
                return trait.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.06)
                    : UIColor.white.withAlphaComponent(0.32)
            }
            return trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.055)
                : UIColor(red: 0.955, green: 0.962, blue: 0.976, alpha: 0.85)
        }
    }

    static var themeTintCardBg: UIColor {
        UIColor { trait in
            let alpha: CGFloat = trait.userInterfaceStyle == .dark ? 0.16 : 0.095
            return AppTheme.primaryColor.resolvedColor(with: trait).withAlphaComponent(alpha)
        }
    }

    static var themeTintCardActiveBg: UIColor {
        UIColor { trait in
            let alpha: CGFloat = trait.userInterfaceStyle == .dark ? 0.25 : 0.155
            return AppTheme.primaryColor.resolvedColor(with: trait).withAlphaComponent(alpha)
        }
    }

    static func makeCard(radius: CGFloat = 16) -> UIView {
        let v = UIView()
        v.backgroundColor = StockDetailUI.translucentCardBg
        v.layer.cornerRadius = radius
        v.layer.cornerCurve = .continuous
        v.layer.borderWidth = 0.5
        v.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }

    static func makeHairline() -> UIView {
        let v = UIView()
        v.backgroundColor = hairlineColor
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        return v
    }

    static func makeBadge(_ text: String, bg: UIColor, fg: UIColor, border: UIColor? = nil) -> UILabel {
        let l = PaddingTagLabel(insets: UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6))
        l.text = text
        l.font = .systemFont(ofSize: 10.5, weight: .medium)
        l.textColor = fg
        l.backgroundColor = bg
        l.layer.cornerRadius = 4.5
        l.clipsToBounds = true
        if let border {
            l.layer.borderWidth = 0.5
            l.layer.borderColor = border.cgColor
        }
        l.translatesAutoresizingMaskIntoConstraints = false
        return l
    }

    static func makeWatchToggleButton(isWatched: Bool, onTap: @escaping () -> Void) -> UIButton {
        let btn = CNWatchSquareButton(isWatched: isWatched)
        btn.addAction(UIAction { _ in onTap() }, for: .touchUpInside)
        return btn
    }

    static func presentInfoModal(from host: UIViewController, title: String, message: String) {
        let modal = StockInfoModalViewController(title: title, message: message)
        host.present(modal, animated: true)
    }
}

private final class CNWatchSquareButton: UIButton {
    private let isWatchedState: Bool
    init(isWatched: Bool) {
        self.isWatchedState = isWatched
        super.init(frame: .zero)
        let img = UIImage(
            systemName: isWatched ? "minus" : "plus",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .bold)
        )
        setImage(img, for: .normal)
        tintColor = isWatched ? AppTheme.primaryColor : .secondaryLabel
        backgroundColor = isWatched ? AppTheme.primaryColor.withAlphaComponent(0.12) : .clear
        layer.cornerRadius = 4
        layer.borderWidth = 1.0
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 18),
            heightAnchor.constraint(equalToConstant: 18),
        ])
        refreshBorderColor()
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        refreshBorderColor()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        refreshBorderColor()
    }

    private func refreshBorderColor() {
        let col: UIColor = isWatchedState
            ? AppTheme.primaryColor
            : UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.36)
                    : UIColor.black.withAlphaComponent(0.30)
            }
        layer.borderColor = col.resolvedColor(with: traitCollection).cgColor
    }
}

private final class PaddingTagLabel: UILabel {
    private let insets: UIEdgeInsets
    init(insets: UIEdgeInsets) {
        self.insets = insets
        super.init(frame: .zero)
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }
    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }
    override var intrinsicContentSize: CGSize {
        let s = super.intrinsicContentSize
        return CGSize(width: s.width + insets.left + insets.right, height: s.height + insets.top + insets.bottom)
    }
}

/// 统一上下双三角排序按钮（所有排序列通用）
final class CNVerticalSortButton: UIControl {
    private let titleLbl = UILabel()
    private let arrowsView = CNSortArrowsView()

    var direction: OverseasSortDirection = .none {
        didSet {
            arrowsView.direction = direction
            titleLbl.textColor = (direction == .none) ? .secondaryLabel : AppTheme.primaryColor
            titleLbl.font = .systemFont(ofSize: 12, weight: direction == .none ? .regular : .semibold)
        }
    }

    init(title: String, alignment: NSTextAlignment = .right) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 12, weight: .regular)
        titleLbl.textColor = .secondaryLabel
        titleLbl.isUserInteractionEnabled = false
        arrowsView.isUserInteractionEnabled = false

        let stack = UIStackView(arrangedSubviews: [titleLbl, arrowsView])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 3
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        if alignment == .left {
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: leadingAnchor),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
                stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            ])
        } else if alignment == .center {
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        } else {
            NSLayoutConstraint.activate([
                stack.trailingAnchor.constraint(equalTo: trailingAnchor),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
                stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor),
            ])
        }
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        heightAnchor.constraint(equalToConstant: 28).isActive = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }
}

final class CNSortArrowsView: UIView {
    var direction: OverseasSortDirection = .none { didSet { setNeedsDisplay() } }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 8),
            heightAnchor.constraint(equalToConstant: 12),
        ])
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let muted = UIColor.tertiaryLabel.resolvedColor(with: traitCollection)
        let active = AppTheme.primaryColor.resolvedColor(with: traitCollection)

        // 上三角
        cg.setFillColor((direction == .asc ? active : muted).cgColor)
        cg.move(to: CGPoint(x: rect.midX, y: 1))
        cg.addLine(to: CGPoint(x: rect.maxX - 0.5, y: 5))
        cg.addLine(to: CGPoint(x: 0.5, y: 5))
        cg.closePath()
        cg.fillPath()

        // 下三角
        cg.setFillColor((direction == .desc ? active : muted).cgColor)
        cg.move(to: CGPoint(x: rect.midX, y: rect.maxY - 1))
        cg.addLine(to: CGPoint(x: rect.maxX - 0.5, y: 7))
        cg.addLine(to: CGPoint(x: 0.5, y: 7))
        cg.closePath()
        cg.fillPath()
    }
}

/// 20 日主力资金红绿柱图
final class CNBarChart20View: UIView {
    var points: [CNDailyFlowPoint] = [] { didSet { setNeedsDisplay() } }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext(), !points.isEmpty else { return }
        let leftPad: CGFloat = 56
        let rightPad: CGFloat = 8
        let topPad: CGFloat = 10
        let botPad: CGFloat = 20
        let plot = CGRect(x: leftPad, y: topPad, width: rect.width - leftPad - rightPad, height: rect.height - topPad - botPad)
        let rawMax = max(10, points.map { abs($0.mainNetYi) }.max() ?? 100)
        let maxAbs = ceil(rawMax / 50.0) * 50.0
        let midY = plot.midY

        let gridCol = UIColor.label.withAlphaComponent(0.08).resolvedColor(with: traitCollection)
        let secCol = UIColor.secondaryLabel.resolvedColor(with: traitCollection)
        let font = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular)

        for frac in [CGFloat(0), 0.25, 0.5, 0.75, 1.0] {
            let y = plot.minY + plot.height * frac
            cg.saveGState()
            if frac != 0.5 { cg.setLineDash(phase: 0, lengths: [2.5, 2.5]) }
            gridCol.setStroke()
            cg.setLineWidth(frac == 0.5 ? 0.8 : 0.5)
            cg.move(to: CGPoint(x: plot.minX, y: y))
            cg.addLine(to: CGPoint(x: plot.maxX, y: y))
            cg.strokePath()
            cg.restoreGState()
        }

        let labels: [(String, CGFloat)] = [
            (String(format: "%.2f亿", maxAbs), plot.minY),
            (String(format: "%.2f亿", maxAbs * 0.5), plot.minY + plot.height * 0.25),
            ("0.00", midY),
            (String(format: "-%.2f亿", maxAbs * 0.5), plot.minY + plot.height * 0.75),
            (String(format: "-%.2f亿", maxAbs), plot.maxY),
        ]
        for (txt, y) in labels {
            let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: secCol]
            let s = (txt as NSString).size(withAttributes: attr)
            (txt as NSString).draw(at: CGPoint(x: leftPad - 4 - s.width, y: y - s.height * 0.5), withAttributes: attr)
        }

        let count = points.count
        let slotW = plot.width / CGFloat(max(1, count))
        let barW = max(3.5, min(9, slotW * 0.56))
        let upCol = MarketTheme.upColor.resolvedColor(with: traitCollection)
        let downCol = MarketTheme.downColor.resolvedColor(with: traitCollection)

        for (i, p) in points.enumerated() {
            let cx = plot.minX + (CGFloat(i) + 0.5) * slotW
            let ratio = CGFloat(abs(p.mainNetYi) / maxAbs)
            let h = max(2.5, ratio * (plot.height * 0.48))
            let y = p.mainNetYi >= 0 ? (midY - h) : midY
            let r = CGRect(x: cx - barW * 0.5, y: y, width: barW, height: h)
            (p.mainNetYi >= 0 ? upCol : downCol).setFill()
            UIBezierPath(roundedRect: r, cornerRadius: 1.5).fill()
        }

        if count >= 4 {
            let idxs = [0, count / 3, (count * 2) / 3, count - 1]
            let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: secCol]
            for (k, i) in idxs.enumerated() {
                let dStr = points[i].date as NSString
                let sz = dStr.size(withAttributes: attr)
                let x: CGFloat
                if k == 0 {
                    x = plot.minX
                } else if k == idxs.count - 1 {
                    x = plot.maxX - sz.width
                } else {
                    let frac = CGFloat(i) / CGFloat(max(1, count - 1))
                    x = plot.minX + plot.width * frac - sz.width * 0.5
                }
                dStr.draw(at: CGPoint(x: x, y: plot.maxY + 4), withAttributes: attr)
            }
        } else if let first = points.first?.date, let last = points.last?.date {
            let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: secCol]
            (first as NSString).draw(at: CGPoint(x: plot.minX, y: plot.maxY + 4), withAttributes: attr)
            let ls = (last as NSString).size(withAttributes: attr)
            (last as NSString).draw(at: CGPoint(x: plot.maxX - ls.width, y: plot.maxY + 4), withAttributes: attr)
        }
    }
}

/// 五色估值分位带折线图（指数分析 & 板块分析通用：高估区/较高区/正常区/较低区/低估区，支持点击/拖动十字线与悬浮卡片）
final class CNValuationBandChartView: UIView, UIGestureRecognizerDelegate {
    var values: [Double] = [] { didSet { selectedIndex = nil; setNeedsDisplay() } }
    var dates: [String] = [] { didSet { setNeedsDisplay() } }
    var startDateText: String = "2016-04-08"
    var midDateText: String = "2021-08-20"
    var endDateText: String = "2026-12-30"
    var metricName: String = "市盈率"
    var badgeValueText: String?
    var onCrosshairActiveChanged: ((Bool) -> Void)?

    private var selectedIndex: Int?
    private var longPressGesture: UILongPressGestureRecognizer!

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = true

        longPressGesture = UILongPressGestureRecognizer(target: self, action: #selector(handleScrub(_:)))
        longPressGesture.minimumPressDuration = 0.04
        longPressGesture.allowableMovement = 1000
        longPressGesture.delegate = self
        addGestureRecognizer(longPressGesture)
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    @objc private func handleScrub(_ gr: UILongPressGestureRecognizer) {
        guard values.count >= 2 else { return }
        let leftPad: CGFloat = 40
        let rightPad: CGFloat = 8
        let plotW = max(1, bounds.width - leftPad - rightPad)

        switch gr.state {
        case .began, .changed:
            if gr.state == .began { onCrosshairActiveChanged?(true) }
            let x = gr.location(in: self).x
            let ratio = max(0, min(1, (x - leftPad) / plotW))
            let idx = max(0, min(values.count - 1, Int(round(ratio * CGFloat(values.count - 1)))))
            if selectedIndex != idx {
                selectedIndex = idx
                setNeedsDisplay()
            }
        case .ended, .cancelled, .failed:
            selectedIndex = nil
            onCrosshairActiveChanged?(false)
            setNeedsDisplay()
        default:
            break
        }
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext(), values.count >= 2 else { return }
        let leftPad: CGFloat = 40
        let rightPad: CGFloat = 8
        let topPad: CGFloat = 8
        let botPad: CGFloat = 18
        let plot = CGRect(x: leftPad, y: topPad, width: rect.width - leftPad - rightPad, height: rect.height - topPad - botPad)

        // 5 层柔和分位色带（高估红 -> 较高淡粉 -> 正常淡黄 -> 较低浅青 -> 低估浅绿）
        let bands: [(CGFloat, CGFloat, UIColor)] = [
            (0.00, 0.22, UIColor(red: 0.96, green: 0.42, blue: 0.42, alpha: 0.22)),
            (0.22, 0.40, UIColor(red: 0.98, green: 0.65, blue: 0.65, alpha: 0.14)),
            (0.40, 0.56, UIColor(red: 0.98, green: 0.86, blue: 0.52, alpha: 0.16)),
            (0.56, 0.72, UIColor(red: 0.62, green: 0.90, blue: 0.78, alpha: 0.18)),
            (0.72, 1.00, UIColor(red: 0.36, green: 0.86, blue: 0.68, alpha: 0.26)),
        ]
        for (y0, y1, col) in bands {
            col.setFill()
            cg.fill(CGRect(x: plot.minX, y: plot.minY + plot.height * y0, width: plot.width, height: plot.height * (y1 - y0)))
        }

        let rawMin = values.min() ?? 9
        let rawMax = values.max() ?? 18
        let minV = floor(rawMin * 0.85)
        let maxV = max(minV + 3, ceil(rawMax * 1.06))
        let span = max(0.01, maxV - minV)
        let secCol = UIColor.secondaryLabel.resolvedColor(with: traitCollection)
        let font = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular)

        for i in 0...3 {
            let frac = CGFloat(i) / 3.0
            let y = plot.minY + plot.height * frac
            let v = maxV - Double(frac) * span
            let s = String(format: "%.2f", v) as NSString
            let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: secCol]
            let sz = s.size(withAttributes: attr)
            s.draw(at: CGPoint(x: leftPad - 5 - sz.width, y: y - sz.height * 0.5), withAttributes: attr)
        }

        let stepX = plot.width / CGFloat(max(1, values.count - 1))
        let path = UIBezierPath()
        var lastPt = CGPoint.zero
        for (i, v) in values.enumerated() {
            let x = plot.minX + CGFloat(i) * stepX
            let y = plot.minY + CGFloat((maxV - v) / span) * plot.height
            let pt = CGPoint(x: x, y: y)
            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            lastPt = pt
        }
        let accent = AppTheme.primaryColor.resolvedColor(with: traitCollection)
        accent.setStroke()
        path.lineWidth = 1.4
        path.lineJoinStyle = .round
        path.stroke()

        accent.setFill()
        UIBezierPath(ovalIn: CGRect(x: lastPt.x - 2.5, y: lastPt.y - 2.5, width: 5, height: 5)).fill()

        let dAttr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: secCol]
        (startDateText as NSString).draw(at: CGPoint(x: plot.minX, y: plot.maxY + 3), withAttributes: dAttr)
        let ms = (midDateText as NSString).size(withAttributes: dAttr)
        (midDateText as NSString).draw(at: CGPoint(x: plot.midX - ms.width * 0.5, y: plot.maxY + 3), withAttributes: dAttr)
        let es = (endDateText as NSString).size(withAttributes: dAttr)
        (endDateText as NSString).draw(at: CGPoint(x: plot.maxX - es.width, y: plot.maxY + 3), withAttributes: dAttr)

        // 点击/拖动十字线 + 深色悬浮气泡卡片（对齐图13）
        if let idx = selectedIndex, idx < values.count {
            let cx = plot.minX + CGFloat(idx) * stepX
            let v = values[idx]
            let cy = plot.minY + CGFloat((maxV - v) / span) * plot.height

            cg.saveGState()
            cg.setLineDash(phase: 0, lengths: [3, 3])
            accent.setStroke()
            cg.setLineWidth(1.0)
            cg.move(to: CGPoint(x: cx, y: plot.minY))
            cg.addLine(to: CGPoint(x: cx, y: plot.maxY))
            cg.move(to: CGPoint(x: plot.minX, y: cy))
            cg.addLine(to: CGPoint(x: plot.maxX, y: cy))
            cg.strokePath()
            cg.restoreGState()

            accent.setFill()
            UIBezierPath(ovalIn: CGRect(x: cx - 3.5, y: cy - 3.5, width: 7, height: 7)).fill()

            let dateStr = (idx < dates.count ? dates[idx] : endDateText)
            let valStr = String(format: "%@  %.2f", metricName, v)
            let boxW: CGFloat = 114
            let boxH: CGFloat = 46
            let bx: CGFloat = (cx > plot.midX) ? (plot.minX + 6) : (plot.maxX - boxW - 6)
            let by: CGFloat = plot.minY + 4
            let tipRect = CGRect(x: bx, y: by, width: boxW, height: boxH)
            UIColor.black.withAlphaComponent(0.76).setFill()
            UIBezierPath(roundedRect: tipRect, cornerRadius: 7).fill()

            (dateStr as NSString).draw(
                at: CGPoint(x: tipRect.minX + 10, y: tipRect.minY + 7),
                withAttributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular), .foregroundColor: UIColor.white.withAlphaComponent(0.78)]
            )
            (valStr as NSString).draw(
                at: CGPoint(x: tipRect.minX + 10, y: tipRect.minY + 24),
                withAttributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .bold), .foregroundColor: UIColor.white]
            )
        }
    }
}

/// 简洁半圆弧机会仪表盘（板块详情右上角 & 板块分析通用）
final class CNGaugeArcView: UIView {
    var progress: CGFloat = 0.76 { didSet { setNeedsDisplay() } }
    var caption: String = "有机会" { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let radius = min(rect.width * 0.40, rect.height * 0.52)
        let center = CGPoint(x: rect.midX, y: rect.height * 0.62)
        let trackPath = UIBezierPath(arcCenter: center, radius: radius, startAngle: .pi, endAngle: 0, clockwise: true)
        UIColor.label.withAlphaComponent(0.14).setStroke()
        trackPath.lineWidth = 6
        trackPath.lineCapStyle = .round
        trackPath.stroke()

        let accent = AppTheme.primaryColor.resolvedColor(with: traitCollection)
        let endAngle = CGFloat.pi + CGFloat.pi * max(0.08, min(0.96, progress))
        let fillPath = UIBezierPath(arcCenter: center, radius: radius, startAngle: .pi, endAngle: endAngle, clockwise: true)
        accent.setStroke()
        fillPath.lineWidth = 6
        fillPath.lineCapStyle = .round
        fillPath.stroke()

        // 指针
        let needleLen = radius * 0.76
        let tip = CGPoint(x: center.x + cos(endAngle) * needleLen, y: center.y + sin(endAngle) * needleLen)
        cg.setStrokeColor(accent.cgColor)
        cg.setLineWidth(2.2)
        cg.setLineCap(.round)
        cg.move(to: center)
        cg.addLine(to: tip)
        cg.strokePath()
        accent.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - 3, y: center.y - 3, width: 6, height: 6)).fill()

        let attr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10.5, weight: .bold), .foregroundColor: accent]
        let sz = (caption as NSString).size(withAttributes: attr)
        (caption as NSString).draw(at: CGPoint(x: rect.midX - sz.width * 0.5, y: center.y + 4), withAttributes: attr)
    }
}

/// 简易柱图（用于 ROE / 净利润增速 / 今日资金四柱对比，带左侧百分比刻度与虚线网格）
final class CNSimpleBarChartView: UIView {
    var bars: [(label: String, value: Double, color: UIColor)] = [] { didSet { setNeedsDisplay() } }
    var valueSuffix: String = "%"

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext(), !bars.isEmpty else { return }
        let leftPad: CGFloat = 44
        let rightPad: CGFloat = 8
        let topPad: CGFloat = 24
        let botPad: CGFloat = 38
        let plot = CGRect(x: leftPad, y: topPad, width: max(20, rect.width - leftPad - rightPad), height: max(20, rect.height - topPad - botPad))

        let minRaw = min(0, bars.map(\.value).min() ?? 0)
        let maxRaw = max(0.01, bars.map(\.value).max() ?? 1)
        let hi = maxRaw * 1.24
        let lo = minRaw < 0 ? min(-maxRaw * 0.28, minRaw * 2.15) : 0
        let span = max(0.01, hi - lo)
        let zeroY = plot.minY + CGFloat((hi - 0) / span) * plot.height

        let gridCol = UIColor.label.withAlphaComponent(0.08).resolvedColor(with: traitCollection)
        let secCol = UIColor.secondaryLabel.resolvedColor(with: traitCollection)
        let axisFont = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular)

        // 5 条横向虚线 + 左侧百分比刻度（对齐图3）
        for i in 0...4 {
            let frac = CGFloat(i) / 4.0
            let y = plot.minY + plot.height * frac
            cg.saveGState()
            cg.setLineDash(phase: 0, lengths: [2.5, 2.5])
            gridCol.setStroke()
            cg.setLineWidth(0.5)
            cg.move(to: CGPoint(x: plot.minX, y: y))
            cg.addLine(to: CGPoint(x: plot.maxX, y: y))
            cg.strokePath()
            cg.restoreGState()

            let v = hi - Double(frac) * span
            let txt = String(format: "%.2f%@", v, valueSuffix) as NSString
            let attr: [NSAttributedString.Key: Any] = [.font: axisFont, .foregroundColor: secCol]
            let sz = txt.size(withAttributes: attr)
            txt.draw(at: CGPoint(x: leftPad - 5 - sz.width, y: y - sz.height * 0.5), withAttributes: attr)
        }

        let slotW = plot.width / CGFloat(bars.count)
        let barW = min(26, slotW * 0.44)

        for (i, b) in bars.enumerated() {
            let cx = plot.minX + (CGFloat(i) + 0.5) * slotW
            let valY = plot.minY + CGFloat((hi - b.value) / span) * plot.height
            let barTop = min(zeroY, valY)
            let barH = max(3, abs(zeroY - valY))
            let r = CGRect(x: cx - barW * 0.5, y: barTop, width: barW, height: barH)
            let col = b.color.resolvedColor(with: traitCollection)
            col.setFill()
            UIBezierPath(roundedRect: r, cornerRadius: 3.5).fill()

            let valStr = String(format: "%.2f%@", b.value, valueSuffix) as NSString
            let vAttr: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold), .foregroundColor: col]
            let vs = valStr.size(withAttributes: vAttr)
            let labelY: CGFloat
            if b.value >= 0 {
                labelY = max(2, barTop - vs.height - 3)
            } else {
                labelY = min(plot.maxY - vs.height, barTop + barH + 3)
            }
            valStr.draw(at: CGPoint(x: cx - vs.width * 0.5, y: labelY), withAttributes: vAttr)

            let para = NSMutableParagraphStyle()
            para.alignment = .center
            let lAttr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 9.5), .foregroundColor: secCol, .paragraphStyle: para]
            (b.label as NSString).draw(in: CGRect(x: cx - slotW * 0.5, y: plot.maxY + 6, width: slotW, height: 28), withAttributes: lAttr)
        }
    }
}

/// 简易双折线图（用于 成交趋势 / 融资融券 / 板块趋势对比 / 景气度 / 拥挤度）
final class CNLineSeriesChartView: UIView {
    var primarySeries: [Double] = [] { didSet { setNeedsDisplay() } }
    var secondarySeries: [Double] = [] { didSet { setNeedsDisplay() } }
    var primaryColor: UIColor = AppTheme.primaryColor
    var secondaryColor: UIColor = UIColor(red: 0.78, green: 0.62, blue: 0.27, alpha: 1)
    var fillPrimaryArea: Bool = false
    var rightAxisLabels: [String] = []
    var bottomLabels: [String] = ["2026-07-01", "2026-12-30"]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext(), primarySeries.count >= 2 else { return }
        let rightPad: CGFloat = rightAxisLabels.isEmpty ? 10 : 54
        let plot = CGRect(x: 10, y: 10, width: rect.width - 10 - rightPad, height: rect.height - 28)

        let gridCol = UIColor.label.withAlphaComponent(0.08).resolvedColor(with: traitCollection)
        let secCol = UIColor.secondaryLabel.resolvedColor(with: traitCollection)
        let font = UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .regular)

        for frac in [CGFloat(0), 0.33, 0.66, 1.0] {
            let y = plot.minY + plot.height * frac
            gridCol.setStroke()
            cg.setLineWidth(0.5)
            cg.move(to: CGPoint(x: plot.minX, y: y))
            cg.addLine(to: CGPoint(x: plot.maxX, y: y))
            cg.strokePath()
        }

        func drawSeries(_ pts: [Double], color: UIColor, fill: Bool) {
            guard pts.count >= 2 else { return }
            let lo = (pts.min() ?? 0) * 0.96
            let hi = max(lo + 0.01, (pts.max() ?? 1) * 1.04)
            let span = hi - lo
            let stepX = plot.width / CGFloat(pts.count - 1)
            let path = UIBezierPath()
            let area = UIBezierPath()
            for (i, v) in pts.enumerated() {
                let x = plot.minX + CGFloat(i) * stepX
                let y = plot.minY + CGFloat((hi - v) / span) * plot.height
                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                    area.move(to: CGPoint(x: x, y: plot.maxY))
                    area.addLine(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                    area.addLine(to: CGPoint(x: x, y: y))
                }
            }
            if fill {
                area.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
                area.close()
                color.resolvedColor(with: traitCollection).withAlphaComponent(0.14).setFill()
                area.fill()
            }
            color.resolvedColor(with: traitCollection).setStroke()
            path.lineWidth = 1.7
            path.lineJoinStyle = .round
            path.stroke()
        }

        drawSeries(secondarySeries, color: secondaryColor, fill: false)
        drawSeries(primarySeries, color: primaryColor, fill: fillPrimaryArea)

        if !rightAxisLabels.isEmpty {
            let stepY = plot.height / CGFloat(max(1, rightAxisLabels.count - 1))
            for (i, txt) in rightAxisLabels.enumerated() {
                let y = plot.minY + CGFloat(i) * stepY - 5
                (txt as NSString).draw(at: CGPoint(x: plot.maxX + 4, y: y), withAttributes: [.font: font, .foregroundColor: secCol])
            }
        }
        if let first = bottomLabels.first {
            (first as NSString).draw(at: CGPoint(x: plot.minX, y: plot.maxY + 4), withAttributes: [.font: font, .foregroundColor: secCol])
        }
        if bottomLabels.count >= 2, let last = bottomLabels.last {
            let s = (last as NSString).size(withAttributes: [.font: font])
            (last as NSString).draw(at: CGPoint(x: plot.maxX - s.width, y: plot.maxY + 4), withAttributes: [.font: font, .foregroundColor: secCol])
        }
    }
}

/// 支持点击 / 长按 / 拖动十字线的趋势对比图（A股指数趋势图 & 板块趋势图共用）
final class CNInteractiveTrendChartView: UIView, UIGestureRecognizerDelegate {
    var dates: [String] = [] { didSet { selectedIndex = nil; setNeedsDisplay() } }
    var primaryValues: [Double] = [] { didSet { selectedIndex = nil; setNeedsDisplay() } }
    var secondaryValues: [Double] = [] { didSet { selectedIndex = nil; setNeedsDisplay() } }
    var primaryColor: UIColor = AppTheme.primaryColor { didSet { setNeedsDisplay() } }
    var secondaryColor: UIColor = .systemTeal { didSet { setNeedsDisplay() } }
    var fillPrimaryArea: Bool = true { didSet { setNeedsDisplay() } }
    var isIntraday: Bool = false { didSet { setNeedsDisplay() } }

    /// 十字线回调：(index, dateStr, primaryPct, secondaryPct?)
    var onCrosshairChanged: ((Int?, String?, Double?, Double?) -> Void)?
    var onCrosshairActiveChanged: ((Bool) -> Void)?

    private var selectedIndex: Int?
    private var longPressGesture: UILongPressGestureRecognizer!

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isUserInteractionEnabled = true

        longPressGesture = UILongPressGestureRecognizer(target: self, action: #selector(handleScrub(_:)))
        longPressGesture.minimumPressDuration = 0.04
        longPressGesture.allowableMovement = 1000
        longPressGesture.delegate = self
        addGestureRecognizer(longPressGesture)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    @objc private func handleScrub(_ gr: UILongPressGestureRecognizer) {
        guard primaryValues.count >= 2 else { return }
        let leftPad: CGFloat = 46
        let rightPad: CGFloat = 10
        let plotW = max(1, bounds.width - leftPad - rightPad)

        switch gr.state {
        case .began, .changed:
            if gr.state == .began { onCrosshairActiveChanged?(true) }
            let x = gr.location(in: self).x
            let ratio = max(0, min(1, (x - leftPad) / plotW))
            let idx = Int(round(ratio * CGFloat(primaryValues.count - 1)))
            let clamped = max(0, min(primaryValues.count - 1, idx))
            if selectedIndex != clamped {
                selectedIndex = clamped
                let dStr = clamped < dates.count ? dates[clamped] : ""
                let pVal = primaryValues[clamped]
                let sVal: Double? = clamped < secondaryValues.count ? secondaryValues[clamped] : nil
                onCrosshairChanged?(clamped, dStr, pVal, sVal)
                setNeedsDisplay()
            }
        case .ended, .cancelled, .failed:
            selectedIndex = nil
            onCrosshairChanged?(nil, nil, nil, nil)
            onCrosshairActiveChanged?(false)
            setNeedsDisplay()
        default:
            break
        }
    }

    override func draw(_ rect: CGRect) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        let leftPad: CGFloat = 46
        let rightPad: CGFloat = 10
        let topPad: CGFloat = 10
        let botPad: CGFloat = 22
        let plot = CGRect(x: leftPad, y: topPad, width: max(10, rect.width - leftPad - rightPad), height: max(10, rect.height - topPad - botPad))

        let gridCol = UIColor.label.withAlphaComponent(0.08).resolvedColor(with: traitCollection)
        let secCol = UIColor.secondaryLabel.resolvedColor(with: traitCollection)
        let font = UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular)

        if primaryValues.count < 2 {
            let hint = "正在加载真实行情数据..." as NSString
            let attr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: secCol]
            let sz = hint.size(withAttributes: attr)
            hint.draw(at: CGPoint(x: rect.midX - sz.width * 0.5, y: rect.midY - sz.height * 0.5), withAttributes: attr)
            return
        }

        let allVals = primaryValues + secondaryValues
        let rawMin = allVals.min() ?? -1
        let rawMax = allVals.max() ?? 1
        let pad = max(0.3, (rawMax - rawMin) * 0.12)
        let lo = rawMin - pad
        let hi = rawMax + pad
        let span = max(0.01, hi - lo)

        // 4 条横向虚线 + 左侧百分比刻度
        for i in 0...4 {
            let frac = CGFloat(i) / 4.0
            let y = plot.minY + plot.height * frac
            cg.saveGState()
            cg.setLineDash(phase: 0, lengths: [2.5, 2.5])
            gridCol.setStroke()
            cg.setLineWidth(0.5)
            cg.move(to: CGPoint(x: plot.minX, y: y))
            cg.addLine(to: CGPoint(x: plot.maxX, y: y))
            cg.strokePath()
            cg.restoreGState()

            let v = hi - Double(frac) * span
            let txt = String(format: "%.2f%%", v) as NSString
            let attr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: secCol]
            let sz = txt.size(withAttributes: attr)
            txt.draw(at: CGPoint(x: leftPad - 4 - sz.width, y: y - sz.height * 0.5), withAttributes: attr)
        }

        func drawLine(_ vals: [Double], color: UIColor, fill: Bool) {
            guard vals.count >= 2 else { return }
            let stepX = plot.width / CGFloat(vals.count - 1)
            let path = UIBezierPath()
            let area = UIBezierPath()
            for (i, v) in vals.enumerated() {
                let x = plot.minX + CGFloat(i) * stepX
                let y = plot.minY + CGFloat((hi - v) / span) * plot.height
                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                    area.move(to: CGPoint(x: x, y: plot.maxY))
                    area.addLine(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                    area.addLine(to: CGPoint(x: x, y: y))
                }
            }
            if fill {
                area.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
                area.close()
                color.resolvedColor(with: traitCollection).withAlphaComponent(0.14).setFill()
                area.fill()
            }
            color.resolvedColor(with: traitCollection).setStroke()
            path.lineWidth = 1.8
            path.lineJoinStyle = .round
            path.stroke()
        }

        drawLine(secondaryValues, color: secondaryColor, fill: false)
        drawLine(primaryValues, color: primaryColor, fill: fillPrimaryArea)

        // 底部日期轴
        let dAttr: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: secCol]
        let leftLbl = isIntraday ? "09:30" : (dates.first ?? "")
        let midLbl = isIntraday ? "11:30/13:00" : (dates.count > 2 ? dates[dates.count / 2] : "")
        let rightLbl = isIntraday ? "15:00" : (dates.last ?? "")
        (leftLbl as NSString).draw(at: CGPoint(x: plot.minX, y: plot.maxY + 4), withAttributes: dAttr)
        let mSz = (midLbl as NSString).size(withAttributes: dAttr)
        (midLbl as NSString).draw(at: CGPoint(x: plot.midX - mSz.width * 0.5, y: plot.maxY + 4), withAttributes: dAttr)
        let rSz = (rightLbl as NSString).size(withAttributes: dAttr)
        (rightLbl as NSString).draw(at: CGPoint(x: plot.maxX - rSz.width, y: plot.maxY + 4), withAttributes: dAttr)

        // 十字线 + 坐标标签胶囊
        if let idx = selectedIndex, idx < primaryValues.count {
            let stepX = plot.width / CGFloat(max(1, primaryValues.count - 1))
            let cx = plot.minX + CGFloat(idx) * stepX
            let v = primaryValues[idx]
            let cy = plot.minY + CGFloat((hi - v) / span) * plot.height
            let accent = primaryColor.resolvedColor(with: traitCollection)

            cg.saveGState()
            cg.setLineDash(phase: 0, lengths: [3, 3])
            accent.setStroke()
            cg.setLineWidth(1.0)
            cg.move(to: CGPoint(x: cx, y: plot.minY))
            cg.addLine(to: CGPoint(x: cx, y: plot.maxY))
            cg.move(to: CGPoint(x: plot.minX, y: cy))
            cg.addLine(to: CGPoint(x: plot.maxX, y: cy))
            cg.strokePath()
            cg.restoreGState()

            accent.setFill()
            UIBezierPath(ovalIn: CGRect(x: cx - 3.5, y: cy - 3.5, width: 7, height: 7)).fill()

            // 左侧 Y 轴百分比胶囊
            let yText = String(format: "%.2f%%", v) as NSString
            let pillAttr: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold), .foregroundColor: UIColor.white]
            let ySz = yText.size(withAttributes: pillAttr)
            let yRect = CGRect(x: 2, y: max(plot.minY, min(plot.maxY - 16, cy - 8)), width: min(leftPad - 4, ySz.width + 8), height: 16)
            accent.setFill()
            UIBezierPath(roundedRect: yRect, cornerRadius: 3.5).fill()
            yText.draw(at: CGPoint(x: yRect.midX - ySz.width * 0.5, y: yRect.midY - ySz.height * 0.5), withAttributes: pillAttr)

            // 底部 X 轴日期/时间胶囊
            if idx < dates.count {
                let xText = dates[idx] as NSString
                let xSz = xText.size(withAttributes: pillAttr)
                let xW = xSz.width + 10
                let xRect = CGRect(x: max(plot.minX, min(plot.maxX - xW, cx - xW * 0.5)), y: plot.maxY + 2, width: xW, height: 16)
                accent.setFill()
                UIBezierPath(roundedRect: xRect, cornerRadius: 3.5).fill()
                xText.draw(at: CGPoint(x: xRect.midX - xSz.width * 0.5, y: xRect.midY - xSz.height * 0.5), withAttributes: pillAttr)
            }
        }
    }
}

/// 带指向小三角的淡主题色卡片（投资潜力 & 板块热度专用）
final class CNPointerTintCard: UIControl {
    var isCardSelected: Bool = false {
        didSet { setNeedsDisplay() }
    }
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        translatesAutoresizingMaskIntoConstraints = false
    }
    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        let bodyRect = CGRect(x: 0, y: 0, width: rect.width, height: rect.height - 9)
        let path = UIBezierPath(roundedRect: bodyRect, cornerRadius: 12)
        if isCardSelected {
            let triW: CGFloat = 16
            let triH: CGFloat = 8
            let tri = UIBezierPath()
            tri.move(to: CGPoint(x: rect.midX - triW * 0.5, y: bodyRect.maxY - 0.5))
            tri.addLine(to: CGPoint(x: rect.midX + triW * 0.5, y: bodyRect.maxY - 0.5))
            tri.addLine(to: CGPoint(x: rect.midX, y: bodyRect.maxY + triH))
            tri.close()
            path.append(tri)
        }
        let fill = (isCardSelected ? CNMarketUI.themeTintCardActiveBg : CNMarketUI.themeTintCardBg).resolvedColor(with: traitCollection)
        fill.setFill()
        path.fill()

        if isCardSelected {
            AppTheme.primaryColor.withAlphaComponent(0.28).resolvedColor(with: traitCollection).setStroke()
            let strokePath = UIBezierPath(roundedRect: bodyRect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 12)
            strokePath.lineWidth = 0.75
            strokePath.stroke()
        }
    }
}

// MARK: - A股指数详情主控制器

final class CNIndexDetailViewController: UIViewController, UIScrollViewDelegate {
    private enum UpperChartTab: Int { case quote = 0, movement = 1, analysis = 2 }
    private enum BottomMainTab: Int, CaseIterable {
        case highlights = 0, relatedFunds, capital, constituents, news
        var title: String {
            switch self {
            case .highlights: return "看点"
            case .relatedFunds: return "关联基金"
            case .capital: return "资金"
            case .constituents: return "成分股"
            case .news: return "资讯"
            }
        }
    }

    private var quote: MarketQuote
    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()
    private let screenshotObserver = MarketScreenshotShareObserver()

    // 导航栏标题
    private let navTitleLabel = UILabel()
    private let navStatusLabel = UILabel()

    // 上部报价与盘口
    private let priceLabel = UILabel()
    private let changeLabel = UILabel()
    private let heroVolStatLabel = UILabel()
    private let heroAmtStatLabel = UILabel()
    private let heroAmpStatLabel = UILabel()
    private let pankouExtraStack = UIStackView()
    private let pankouChev = UIImageView()
    private var isPankouExpanded = false

    // 上部三态主图（行情 / 异动 / 分析）
    private var upperTab: UpperChartTab = .quote
    private var upperTabButtons: [UIButton] = []
    private let upperUnderline = UIView()
    private var upperUnderlineCenter: NSLayoutConstraint?
    private let upperBodyContainer = UIStackView()

    // 行情子态：K线图 / 趋势图
    private var isTrendChartMode = false
    private var selectedKlinePeriod = "分时"
    private var selectedTrendPeriod = "近1月"
    private var savedPeriodScrollX: CGFloat = 0
    private var intradayCandles: [MarketCandle] = []
    private var intradayPrevClose: Double = 0
    private var activeKlineCandles: [MarketCandle] = []
    private var trendDates: [String] = []
    private var trendValues: [Double] = []
    private var movementEvents: [MarketMovementEvent] = []
    private var pankouDetail: StockPankouDetail?
    private var indexBreadth: (up: Int, flat: Int, down: Int)?
    private let mainChartView = StockDetailMainChartView()
    private let subChartView = StockDetailSubChartView()
    private let trendChartView = CNInteractiveTrendChartView()
    private let crosshairBarLabel = UILabel()
    private let volReadoutLabel = UILabel()
    private let trendLegendLabel = UILabel()
    private let indexDanmakuContainer = UIView()
    private var indexDanmakuTimer: Timer?
    private var indexDanmakuCursor = 0
    private weak var minuteAnchorButton: UIButton?
    private var minuteDropdownOverlay: UIView?
    private let danmakuCircleBtn = UIControl()
    private let danmakuCharLabel = UILabel()
    private let danmakuDotBadge = UIView()

    // 分析子态：估值 / ROE / 净利润增速（ROE 与 净利润增速各自独立保存周期）
    private var analysisSubIndex = 0
    private var selectedROEPeriod = "全部"
    private var selectedProfitPeriod = "全部"
    private weak var reportPeriodAnchorButton: UIButton?
    private weak var relatedTypeAnchorButton: UIButton?

    // 底部 5 大 Tab（不带底线 + 真正吸顶 + 各自记忆滚动位置）
    private var activeBottomTab: BottomMainTab = .highlights
    private var bottomTabButtons: [UIButton] = []
    private let bottomTabUnderline = UIView()
    private var bottomUnderlineCenter: NSLayoutConstraint?
    private var tabScrollOffsets: [BottomMainTab: CGFloat] = [:]
    private let bottomTabPlaceholder = UIView()
    private let bottomTabBarHost = UIView()
    private let bottomBodyStack = UIStackView()

    // 数据状态
    private var relatedFunds: [OverseasRelatedFundItem] = []
    private var relatedCategory: OverseasRelatedFundCategory = .etf
    private var relatedTypeFilter: OverseasRelatedFundTypeFilter = .all
    private var relatedSortField: OverseasRelatedFundSortField = .none
    private var relatedSortDir: OverseasSortDirection = .none
    private var isETFTipExpanded = false

    private var capitalSummary: CNCapitalSummary = CNIndexDetailService.fallbackCapitalSummary()
    private var constituents: [CNSectorConstituentItem] = []
    private var constituentsPage = 1
    private var constituentsSortFid = "f3"
    private var constituentsAscending = false
    private var isLoadingConstituents = false
    private var hasMoreConstituents = true

    private var hotSectors: [MarketSector] = MarketService.shared.sectors(for: .stock)
    private var discussionPosts: [FundDiscussionPost] = []
    private let newsTabView = OverseasIndexNewsTabView()
    private var newsPage = 1

    // 底部悬浮栏
    private let bottomBar = UIView()
    private let watchBtn = UIButton(type: .system)
    private let discussionRedDot = UIView()
    private var latestDiscussionPostId: String?
    private var liveTimer: Timer?

    init(quote: MarketQuote) {
        self.quote = quote
        self.intradayPrevClose = quote.prevClose
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        liveTimer?.invalidate()
        indexDanmakuTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        relatedFunds = CNIndexRelatedFundCatalog.items(for: quote)

        setupSkyBackdrop()
        setupNavigationBar()
        setupLayout()
        setupBottomBar()

        screenshotObserver.start(in: self) { [weak self] in
            guard let self else { return nil }
            return (.stock(quote: self.quote, points: self.intradayCandles.map(\.close)), self.renderIndexFullPoster())
        }

        NotificationCenter.default.addObserver(self, selector: #selector(handleStoreChanged), name: MarketStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleDanmakuChanged), name: MarketDanmakuStore.didChangeNotification, object: nil)

        refreshAllData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        updateWatchButtonState()
        liveTimer?.invalidate()
        liveTimer = Timer.scheduledTimer(withTimeInterval: 8.0, repeats: true) { [weak self] _ in
            self?.fetchIntraday()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        liveTimer?.invalidate()
        liveTimer = nil
        indexDanmakuTimer?.invalidate()
        indexDanmakuTimer = nil
    }

    // MARK: - 顶部天空背景 & 导航栏

    private func setupSkyBackdrop() {
        skyBackdropView.isFullPageMode = true
        skyBackdropView.showsWeatherEffects = true
        skyBackdropView.setMood(MarketSkyMood.mood(forChangePercent: quote.changePercent))
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    private func setupNavigationBar() {
        let app = UINavigationBarAppearance()
        app.configureWithTransparentBackground()
        navigationItem.standardAppearance = app
        navigationItem.scrollEdgeAppearance = app

        navTitleLabel.text = "\(quote.name) \(quote.code)"
        navTitleLabel.font = .systemFont(ofSize: 15.5, weight: .bold)
        navTitleLabel.textColor = .label
        navTitleLabel.textAlignment = .center

        navStatusLabel.text = quote.statusText
        navStatusLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        navStatusLabel.textColor = .secondaryLabel
        navStatusLabel.textAlignment = .center

        let titleStack = UIStackView(arrangedSubviews: [navTitleLabel, navStatusLabel])
        titleStack.axis = .vertical
        titleStack.alignment = .center
        titleStack.spacing = 1
        navigationItem.titleView = titleStack

        let iconCfg = UIImage.SymbolConfiguration(pointSize: 15.5, weight: .regular)
        let shareBtn = UIButton(type: .system)
        shareBtn.setImage(UIImage(systemName: "square.and.arrow.up", withConfiguration: iconCfg), for: .normal)
        shareBtn.tintColor = .label
        shareBtn.transform = CGAffineTransform(translationX: 0, y: -1.5)
        shareBtn.addTarget(self, action: #selector(openShare), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: iconCfg), for: .normal)
        searchBtn.tintColor = .label
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let rightStack = UIStackView(arrangedSubviews: [shareBtn, searchBtn])
        rightStack.axis = .horizontal
        rightStack.spacing = 10
        rightStack.alignment = .center
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)
    }

    // MARK: - 主体布局

    private func setupLayout() {
        scrollView.backgroundColor = .clear
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.delegate = self
        scrollView.panGestureRecognizer.require(toFail: mainChartView.historyPanGesture)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 6),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 12),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -12),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -92),
        ])

        contentStack.addArrangedSubview(buildHeroQuoteCard())
        contentStack.addArrangedSubview(buildUpper3ModeChartCard())
        contentStack.addArrangedSubview(buildDanmakuAndSentimentBar())

        bottomTabPlaceholder.translatesAutoresizingMaskIntoConstraints = false
        bottomTabPlaceholder.heightAnchor.constraint(equalToConstant: 42).isActive = true
        contentStack.addArrangedSubview(bottomTabPlaceholder)

        bottomBodyStack.axis = .vertical
        bottomBodyStack.spacing = 12
        contentStack.addArrangedSubview(bottomBodyStack)

        // 独立挂载吸顶 5-Tab 栏在 scrollView 之上
        let stickyBar = buildBottom5TabsBar()
        stickyBar.translatesAutoresizingMaskIntoConstraints = true
        view.addSubview(stickyBar)

        renderUpperChartBody()
        renderBottomTabBody()
    }

    // MARK: - 1. 顶部报价 + 简介ⓘ + 可展开盘口 + ETF入口卡

    private func buildHeroQuoteCard() -> UIView {
        let card = CNMarketUI.makeCard(radius: 16)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
        ])

        // 第一行：大号点位 + 涨跌额/幅 + 简介 ⓘ
        priceLabel.font = .monospacedDigitSystemFont(ofSize: 28, weight: .heavy)
        changeLabel.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)

        let introBtn = UIButton(type: .system)
        var iCfg = UIButton.Configuration.plain()
        iCfg.attributedTitle = AttributedString("简介", attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 11.5, weight: .medium), .foregroundColor: UIColor.secondaryLabel]))
        iCfg.image = UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular))
        iCfg.imagePlacement = .trailing
        iCfg.imagePadding = 3
        iCfg.baseForegroundColor = .secondaryLabel
        iCfg.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 2)
        introBtn.configuration = iCfg
        introBtn.backgroundColor = .clear
        introBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: self.quote.name, message: CNIndexRelatedFundCatalog.introText(for: self.quote))
        }, for: .touchUpInside)

        let topRow = UIStackView(arrangedSubviews: [priceLabel, changeLabel, UIView(), introBtn])
        topRow.axis = .horizontal
        topRow.alignment = .lastBaseline
        topRow.spacing = 8
        stack.addArrangedSubview(topRow)

        // 第二行：成交量 / 成交额 / 振幅（汉字更大，后面数值加粗）
        let statsRow = UIStackView(arrangedSubviews: [heroVolStatLabel, heroAmtStatLabel, heroAmpStatLabel])
        statsRow.axis = .horizontal
        statsRow.distribution = .equalSpacing
        statsRow.alignment = .center
        stack.addArrangedSubview(statsRow)

        // 第三行：综合指数 / 估值较高 / 景气度较高 ⓘ
        let tag1 = CNMarketUI.makeBadge("综合指数", bg: AppTheme.primaryColor.withAlphaComponent(0.12), fg: AppTheme.primaryColor)
        let tag2 = CNMarketUI.makeBadge("估值较高", bg: CNMarketUI.softMetricBg, fg: .secondaryLabel)
        let tag3 = UIButton(type: .system)
        var t3Cfg = UIButton.Configuration.plain()
        t3Cfg.attributedTitle = AttributedString("景气度较高", attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 10.5, weight: .medium), .foregroundColor: UIColor.systemOrange]))
        t3Cfg.image = UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5))
        t3Cfg.imagePlacement = .trailing
        t3Cfg.imagePadding = 2
        t3Cfg.baseForegroundColor = .systemOrange
        t3Cfg.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6)
        tag3.configuration = t3Cfg
        tag3.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.12)
        tag3.layer.cornerRadius = 4.5
        tag3.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: "行业景气度", message: "采用单季度 ROE、单季度净利润率、净利润超预期、滚动一致预期 EPS 过去 3 个月的变化四个因子综合衡量景气度。")
        }, for: .touchUpInside)

        let tagsRow = UIStackView(arrangedSubviews: [tag1, tag2, tag3, UIView()])
        tagsRow.axis = .horizontal
        tagsRow.spacing = 6
        tagsRow.alignment = .center
        stack.addArrangedSubview(tagsRow)

        // 可展开盘口数据（不带上方分隔横线，每行宽松间距）
        pankouExtraStack.axis = .vertical
        pankouExtraStack.spacing = 12
        pankouExtraStack.isHidden = true
        stack.addArrangedSubview(pankouExtraStack)

        // 展开/收起箭头（单个 SF Symbol 180° 旋转）
        pankouChev.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
        pankouChev.tintColor = .tertiaryLabel
        pankouChev.contentMode = .scaleAspectFit
        let chevBtn = UIControl()
        chevBtn.heightAnchor.constraint(equalToConstant: 20).isActive = true
        pankouChev.translatesAutoresizingMaskIntoConstraints = false
        chevBtn.addSubview(pankouChev)
        NSLayoutConstraint.activate([
            pankouChev.centerXAnchor.constraint(equalTo: chevBtn.centerXAnchor),
            pankouChev.centerYAnchor.constraint(equalTo: chevBtn.centerYAnchor),
        ])
        chevBtn.addAction(UIAction { [weak self] _ in self?.togglePankou() }, for: .touchUpInside)
        stack.addArrangedSubview(chevBtn)

        // 底部 ETF 盘中实时买指数 快捷条
        stack.addArrangedSubview(CNMarketUI.makeHairline())
        let etfPill = UIButton(type: .system)
        etfPill.setTitle("ETF 盘中实时买指数", for: .normal)
        etfPill.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        etfPill.setTitleColor(AppTheme.primaryColor, for: .normal)
        etfPill.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.11)
        etfPill.layer.cornerRadius = 5
        etfPill.layer.borderWidth = 0.5
        etfPill.layer.borderColor = AppTheme.primaryColor.withAlphaComponent(0.32).cgColor
        etfPill.applyContentInsets(UIEdgeInsets(top: 3, left: 7, bottom: 3, right: 7))
        etfPill.addAction(UIAction { [weak self] _ in self?.jumpToRelatedFunds(.etf) }, for: .touchUpInside)

        let leadETF = relatedFunds.first { $0.category == .etf }
        let leadBtn = UIButton(type: .system)
        leadBtn.setTitle("\(leadETF?.name ?? "上证指数ETF富国") ›", for: .normal)
        leadBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        leadBtn.setTitleColor(.label, for: .normal)
        leadBtn.addAction(UIAction { [weak self] _ in
            guard let self, let etf = self.relatedFunds.first(where: { $0.category == .etf }) else { return }
            self.openRelatedFundDetail(etf)
        }, for: .touchUpInside)

        let etfRow = UIStackView(arrangedSubviews: [etfPill, UIView(), leadBtn])
        etfRow.axis = .horizontal
        etfRow.alignment = .center
        stack.addArrangedSubview(etfRow)

        updateHeroQuoteUI()
        return card
    }

    private func makeHeroStatAttr(_ label: String, _ value: String) -> NSAttributedString {
        let a = NSMutableAttributedString(
            string: "\(label) ",
            attributes: [.font: UIFont.systemFont(ofSize: 13, weight: .regular), .foregroundColor: UIColor.secondaryLabel]
        )
        a.append(NSAttributedString(
            string: value,
            attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .bold), .foregroundColor: UIColor.label]
        ))
        return a
    }

    private func updateHeroQuoteUI() {
        let col = MarketTheme.changeColor(for: quote.changePercent)
        priceLabel.text = quote.formattedPrice
        priceLabel.textColor = col
        changeLabel.text = String(format: "%+.2f  %@", quote.change, MarketTheme.formatPercent(quote.changePercent))
        changeLabel.textColor = col
        let amp = quote.prevClose > 0 ? ((quote.high - quote.low) / quote.prevClose * 100.0) : 0.62
        let rawVolStr = (pankouDetail?.volumeText.isEmpty == false && pankouDetail?.volumeText != "--") ? (pankouDetail?.volumeText ?? quote.volumeText) : quote.volumeText
        let volStr = (rawVolStr != "--" && !rawVolStr.hasSuffix("手")) ? "\(rawVolStr)手" : rawVolStr
        let amtStr = (pankouDetail?.amountText.isEmpty == false && pankouDetail?.amountText != "--") ? (pankouDetail?.amountText ?? "--") : "--"
        let ampStr = (pankouDetail?.amplitudeText.isEmpty == false && pankouDetail?.amplitudeText != "--") ? (pankouDetail?.amplitudeText ?? String(format: "%.2f%%", max(0, amp))) : String(format: "%.2f%%", max(0, amp))

        heroVolStatLabel.attributedText = makeHeroStatAttr("成交量", volStr)
        heroAmtStatLabel.attributedText = makeHeroStatAttr("成交额", amtStr)
        heroAmpStatLabel.attributedText = makeHeroStatAttr("振幅", ampStr)
        navStatusLabel.text = "\(quote.statusText)"

        pankouExtraStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        pankouExtraStack.isLayoutMarginsRelativeArrangement = true
        pankouExtraStack.layoutMargins = UIEdgeInsets(top: 12, left: 0, bottom: 4, right: 0)
        let pkTitle = UILabel()
        pkTitle.text = "盘口数据"
        pkTitle.font = .systemFont(ofSize: 15, weight: .bold)
        pkTitle.textColor = .label
        pankouExtraStack.addArrangedSubview(pkTitle)

        let breadth = indexBreadth ?? MarketService.shared.cachedCNIndexBreadth[quote.id]
        let upVal = pankouDetail?.indexUpCount ?? breadth?.up
        let dnVal = pankouDetail?.indexDownCount ?? breadth?.down
        let flVal = pankouDetail?.indexFlatCount ?? breadth?.flat
        let upCntStr = upVal.map { "\($0)" } ?? "--"
        let dnCntStr = dnVal.map { "\($0)" } ?? "--"
        let flCntStr = flVal.map { "\($0)" } ?? "--"

        let pairs: [(String, String, UIColor, String, String, UIColor)] = [
            ("最高", String(format: "%.2f", quote.high), MarketTheme.upColor, "今开", String(format: "%.2f", quote.open), MarketTheme.changeColor(for: quote.open - quote.prevClose)),
            ("最低", String(format: "%.2f", quote.low), MarketTheme.downColor, "昨收", String(format: "%.2f", quote.prevClose), .label),
            ("成交量", volStr, .label, "上涨", upCntStr, .label),
            ("成交额", amtStr, .label, "下跌", dnCntStr, .label),
            ("振幅", ampStr, .label, "平盘", flCntStr, .label),
        ]
        for (idx, p) in pairs.enumerated() {
            let row = UIStackView(arrangedSubviews: [makePankouKV(p.0, p.1, p.2), makePankouKV(p.3, p.4, p.5)])
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 20
            pankouExtraStack.addArrangedSubview(row)
            if idx == 1 {
                pankouExtraStack.setCustomSpacing(16, after: row)
            }
        }
    }

    private func makePankouKV(_ k: String, _ v: String, _ col: UIColor) -> UIView {
        let kl = UILabel()
        kl.text = k
        kl.font = .systemFont(ofSize: 13)
        kl.textColor = .secondaryLabel
        let vl = UILabel()
        vl.text = v
        vl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        vl.textColor = col
        vl.textAlignment = .right
        let st = UIStackView(arrangedSubviews: [kl, vl])
        st.axis = .horizontal
        return st
    }

    private func togglePankou() {
        isPankouExpanded.toggle()
        UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseInOut]) {
            self.pankouExtraStack.isHidden = !self.isPankouExpanded
            self.pankouChev.transform = self.isPankouExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
            self.view.layoutIfNeeded()
        }
    }

    // MARK: - 2. 上部三态图表卡（行情 / 异动 / 分析）

    private func buildUpper3ModeChartCard() -> UIView {
        let card = CNMarketUI.makeCard(radius: 16)
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])

        let tabWrap = UIView()
        tabWrap.heightAnchor.constraint(equalToConstant: 34).isActive = true
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        tabWrap.addSubview(row)

        upperTabButtons.removeAll()
        for (idx, t) in ["行情", "异动", "分析"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                guard let self, let target = UpperChartTab(rawValue: idx) else { return }
                self.upperTab = target
                self.updateUpperTabStyle()
                self.renderUpperChartBody()
            }, for: .touchUpInside)
            row.addArrangedSubview(b)
            upperTabButtons.append(b)
        }

        upperUnderline.backgroundColor = AppTheme.primaryColor
        upperUnderline.layer.cornerRadius = 1.5
        upperUnderline.translatesAutoresizingMaskIntoConstraints = false
        tabWrap.addSubview(upperUnderline)

        let c = upperUnderline.centerXAnchor.constraint(equalTo: upperTabButtons[0].centerXAnchor)
        upperUnderlineCenter = c
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: tabWrap.topAnchor),
            row.leadingAnchor.constraint(equalTo: tabWrap.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: tabWrap.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: tabWrap.bottomAnchor, constant: -4),
            upperUnderline.bottomAnchor.constraint(equalTo: tabWrap.bottomAnchor),
            upperUnderline.widthAnchor.constraint(equalToConstant: 22),
            upperUnderline.heightAnchor.constraint(equalToConstant: 3),
            c,
        ])
        stack.addArrangedSubview(tabWrap)

        upperBodyContainer.axis = .vertical
        upperBodyContainer.spacing = 10
        stack.addArrangedSubview(upperBodyContainer)
        updateUpperTabStyle(animated: false)
        return card
    }

    private func updateUpperTabStyle(animated: Bool = true) {
        for (i, b) in upperTabButtons.enumerated() {
            let on = (i == upperTab.rawValue)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
        }
        upperUnderlineCenter?.isActive = false
        upperUnderlineCenter = upperUnderline.centerXAnchor.constraint(equalTo: upperTabButtons[upperTab.rawValue].centerXAnchor)
        upperUnderlineCenter?.isActive = true
        if animated {
            UIView.animate(withDuration: 0.22) { self.view.layoutIfNeeded() }
        }
    }

    private func renderUpperChartBody() {
        upperBodyContainer.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch upperTab {
        case .quote:
            renderUpperQuotePane()
        case .movement:
            renderUpperMovementPane()
        case .analysis:
            renderUpperAnalysisPane()
        }
    }

    private func renderUpperQuotePane() {
        // 顶部周期横滑条 + 右侧 K线图/趋势图 切换（切换周期时保留横滑偏移，不再跳回最左侧）
        let topRow = UIStackView()
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 8

        let pScroll = UIScrollView()
        pScroll.showsHorizontalScrollIndicator = false
        pScroll.translatesAutoresizingMaskIntoConstraints = false
        pScroll.heightAnchor.constraint(equalToConstant: 26).isActive = true
        let pStack = UIStackView()
        pStack.axis = .horizontal
        pStack.spacing = 6
        pStack.alignment = .center
        pStack.translatesAutoresizingMaskIntoConstraints = false
        pScroll.addSubview(pStack)
        NSLayoutConstraint.activate([
            pStack.topAnchor.constraint(equalTo: pScroll.contentLayoutGuide.topAnchor),
            pStack.bottomAnchor.constraint(equalTo: pScroll.contentLayoutGuide.bottomAnchor),
            pStack.leadingAnchor.constraint(equalTo: pScroll.contentLayoutGuide.leadingAnchor),
            pStack.trailingAnchor.constraint(equalTo: pScroll.contentLayoutGuide.trailingAnchor),
            pStack.heightAnchor.constraint(equalTo: pScroll.frameLayoutGuide.heightAnchor),
        ])

        if !isTrendChartMode {
            let periods = ["分时", "五日", "日K", "周K", "月K", "季K", "年K"]
            for p in periods {
                let on = (p == selectedKlinePeriod)
                let btn = makePeriodChip(title: p, active: on) { [weak self] in
                    guard let self else { return }
                    self.savedPeriodScrollX = pScroll.contentOffset.x
                    self.selectedKlinePeriod = p
                    self.renderUpperChartBody()
                    self.fetchCandlesForCurrentPeriod()
                }
                pStack.addArrangedSubview(btn)
            }
            let isMin = selectedKlinePeriod.hasSuffix("分")
            let minBtn = makePeriodChip(title: isMin ? "\(selectedKlinePeriod) ▾" : "分钟 ▾", active: isMin) { [weak self] in
                guard let self else { return }
                self.savedPeriodScrollX = pScroll.contentOffset.x
                self.presentMinutePeriodDropdown()
            }
            minBtn.widthAnchor.constraint(equalToConstant: 58).isActive = true
            minuteAnchorButton = minBtn
            pStack.addArrangedSubview(minBtn)
        } else {
            let periods = ["实时", "近1月", "近3月", "近6月", "近1年", "近3年", "近5年"]
            for p in periods {
                let on = (p == selectedTrendPeriod)
                let btn = makePeriodChip(title: p, active: on) { [weak self] in
                    guard let self else { return }
                    self.savedPeriodScrollX = pScroll.contentOffset.x
                    self.selectedTrendPeriod = p
                    self.renderUpperChartBody()
                    self.fetchTrendSeriesForCurrentPeriod()
                }
                pStack.addArrangedSubview(btn)
            }
        }

        // 右侧 K线图 / 趋势图 分段开关
        let segWrap = UIStackView()
        segWrap.axis = .horizontal
        segWrap.spacing = 2
        segWrap.backgroundColor = CNMarketUI.softMetricBg
        segWrap.layer.cornerRadius = 7
        segWrap.isLayoutMarginsRelativeArrangement = true
        segWrap.layoutMargins = UIEdgeInsets(top: 2, left: 2, bottom: 2, right: 2)
        segWrap.setContentHuggingPriority(.required, for: .horizontal)

        let kBtn = makeModeToggleBtn("K线图", active: !isTrendChartMode) { [weak self] in
            guard let self else { return }
            self.savedPeriodScrollX = 0
            self.isTrendChartMode = false
            self.renderUpperChartBody()
            self.fetchCandlesForCurrentPeriod()
        }
        let tBtn = makeModeToggleBtn("趋势图", active: isTrendChartMode) { [weak self] in
            guard let self else { return }
            self.savedPeriodScrollX = 0
            self.isTrendChartMode = true
            self.renderUpperChartBody()
            self.fetchTrendSeriesForCurrentPeriod()
        }
        segWrap.addArrangedSubview(kBtn)
        segWrap.addArrangedSubview(tBtn)

        topRow.addArrangedSubview(pScroll)
        topRow.addArrangedSubview(segWrap)
        upperBodyContainer.addArrangedSubview(topRow)

        // 恢复横滑偏移量，避免点击后面周期后跳回最前面
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let maxX = max(0, pScroll.contentSize.width - pScroll.bounds.width)
            pScroll.setContentOffset(CGPoint(x: min(self.savedPeriodScrollX, maxX), y: 0), animated: false)
        }

        if !isTrendChartMode {
            // 十字线读数栏（固定预留 18pt 高度，点击/长按时淡入，绝不导致图表跳动）
            crosshairBarLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
            crosshairBarLabel.textColor = .secondaryLabel
            crosshairBarLabel.numberOfLines = 1
            crosshairBarLabel.isHidden = false
            crosshairBarLabel.alpha = 0
            crosshairBarLabel.text = " "
            crosshairBarLabel.translatesAutoresizingMaskIntoConstraints = false
            if crosshairBarLabel.constraints.filter({ $0.firstAttribute == .height }).isEmpty {
                crosshairBarLabel.heightAnchor.constraint(equalToConstant: 18).isActive = true
            }
            upperBodyContainer.addArrangedSubview(crosshairBarLabel)

            // 真实可交互分时/K线主图 + 曲线悬浮弹幕
            let chartBox = UIView()
            chartBox.heightAnchor.constraint(equalToConstant: 176).isActive = true

            let period = currentChartPeriod()
            let displayCandles = (period == .min) ? intradayCandles : activeKlineCandles
            mainChartView.removeFromSuperview()
            mainChartView.period = period
            mainChartView.prevClose = intradayPrevClose > 0 ? intradayPrevClose : quote.prevClose
            mainChartView.candles = displayCandles
            mainChartView.priceDecimals = 2
            mainChartView.translatesAutoresizingMaskIntoConstraints = false
            mainChartView.onCrosshairActiveChanged = { [weak self] active in
                self?.scrollView.isScrollEnabled = !active
            }
            mainChartView.onVisibleRangeChanged = { [weak self] range in
                self?.subChartView.visibleRange = range
            }
            mainChartView.onCrosshairChanged = { [weak self] _, candle, ratio in
                guard let self else { return }
                self.subChartView.crosshairRatio = ratio
                if let c = candle {
                    let base = (self.currentChartPeriod().isIntraday && self.intradayPrevClose > 0) ? self.intradayPrevClose : max(0.01, c.open)
                    let diff = c.close - base
                    let pct = diff / base * 100.0
                    let col = MarketTheme.changeColor(for: pct)
                    let timePart = c.date.split(separator: " ").last.map(String.init) ?? c.date
                    let volStr = self.formatVolumeHands(c.volume)
                    let attr = NSMutableAttributedString(string: "\(timePart)  价 ", attributes: [.foregroundColor: UIColor.secondaryLabel])
                    attr.append(NSAttributedString(string: String(format: "%.2f", c.close), attributes: [.foregroundColor: col, .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)]))
                    attr.append(NSAttributedString(string: "  幅 ", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                    attr.append(NSAttributedString(string: MarketTheme.formatPercent(pct), attributes: [.foregroundColor: col, .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold)]))
                    attr.append(NSAttributedString(string: "  额 ", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                    attr.append(NSAttributedString(string: String(format: "%+.2f", diff), attributes: [.foregroundColor: col]))
                    attr.append(NSAttributedString(string: "  量 \(volStr)", attributes: [.foregroundColor: UIColor.secondaryLabel]))
                    self.crosshairBarLabel.attributedText = attr
                    self.crosshairBarLabel.alpha = 1
                    self.volReadoutLabel.text = "成交量  \(volStr)"
                } else {
                    self.crosshairBarLabel.alpha = 0
                    self.volReadoutLabel.text = "成交量  \(self.quote.volumeText)"
                }
            }
            chartBox.addSubview(mainChartView)
            NSLayoutConstraint.activate([
                mainChartView.topAnchor.constraint(equalTo: chartBox.topAnchor),
                mainChartView.leadingAnchor.constraint(equalTo: chartBox.leadingAnchor),
                mainChartView.trailingAnchor.constraint(equalTo: chartBox.trailingAnchor),
                mainChartView.bottomAnchor.constraint(equalTo: chartBox.bottomAnchor),
            ])

            // 曲线滚动弹幕容器（从右向左缓慢移动，受「弹」开关控制）
            indexDanmakuContainer.removeFromSuperview()
            indexDanmakuContainer.isUserInteractionEnabled = false
            indexDanmakuContainer.clipsToBounds = true
            indexDanmakuContainer.translatesAutoresizingMaskIntoConstraints = false
            chartBox.addSubview(indexDanmakuContainer)
            NSLayoutConstraint.activate([
                indexDanmakuContainer.topAnchor.constraint(equalTo: chartBox.topAnchor, constant: 6),
                indexDanmakuContainer.leadingAnchor.constraint(equalTo: chartBox.leadingAnchor),
                indexDanmakuContainer.trailingAnchor.constraint(equalTo: chartBox.trailingAnchor),
                indexDanmakuContainer.heightAnchor.constraint(equalToConstant: 86),
            ])
            restartIndexDanmakuIfNeeded()
            upperBodyContainer.addArrangedSubview(chartBox)

            // 成交量标题行 + 全屏按钮
            let volRow = UIStackView()
            volRow.axis = .horizontal
            volReadoutLabel.text = "成交量  \(quote.volumeText)"
            volReadoutLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            volReadoutLabel.textColor = .secondaryLabel
            let fsBtn = UIButton(type: .system)
            fsBtn.setImage(UIImage(systemName: "arrow.up.left.and.arrow.down.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)), for: .normal)
            fsBtn.tintColor = .secondaryLabel
            fsBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                let vc = StockFullscreenChartViewController(
                    quote: self.quote,
                    pankou: self.pankouDetail,
                    period: self.currentChartPeriod(),
                    mainIndicator: .ma,
                    subIndicator: .volume,
                    settings: StockChartSettings()
                )
                vc.modalPresentationStyle = .fullScreen
                self.present(vc, animated: true)
            }, for: .touchUpInside)
            volRow.addArrangedSubview(volReadoutLabel)
            volRow.addArrangedSubview(UIView())
            volRow.addArrangedSubview(fsBtn)
            upperBodyContainer.addArrangedSubview(volRow)

            // 真实成交量副图
            subChartView.removeFromSuperview()
            subChartView.indicator = .volume
            subChartView.isIntradayMin = period.isIntraday
            subChartView.candles = displayCandles
            subChartView.visibleRange = mainChartView.currentVisibleRange
            subChartView.translatesAutoresizingMaskIntoConstraints = false
            subChartView.heightAnchor.constraint(equalToConstant: 54).isActive = true
            upperBodyContainer.addArrangedSubview(subChartView)
        } else {
            // 趋势图读数栏（与曲线左边缘 46pt 严格对齐，去掉重复日期）
            let latestPct = trendValues.last ?? quote.changePercent
            updateTrendLegend(pct: latestPct)
            let legendWrap = UIView()
            legendWrap.translatesAutoresizingMaskIntoConstraints = false
            trendLegendLabel.removeFromSuperview()
            trendLegendLabel.translatesAutoresizingMaskIntoConstraints = false
            legendWrap.addSubview(trendLegendLabel)
            NSLayoutConstraint.activate([
                trendLegendLabel.topAnchor.constraint(equalTo: legendWrap.topAnchor),
                trendLegendLabel.bottomAnchor.constraint(equalTo: legendWrap.bottomAnchor),
                trendLegendLabel.leadingAnchor.constraint(equalTo: legendWrap.leadingAnchor, constant: 46),
                trendLegendLabel.trailingAnchor.constraint(lessThanOrEqualTo: legendWrap.trailingAnchor),
            ])
            upperBodyContainer.addArrangedSubview(legendWrap)

            trendChartView.removeFromSuperview()
            trendChartView.isIntraday = (selectedTrendPeriod == "实时")
            trendChartView.dates = trendDates
            trendChartView.primaryValues = trendValues
            trendChartView.secondaryValues = []
            trendChartView.primaryColor = AppTheme.primaryColor
            trendChartView.fillPrimaryArea = true
            trendChartView.onCrosshairActiveChanged = { [weak self] active in
                self?.scrollView.isScrollEnabled = !active
            }
            trendChartView.onCrosshairChanged = { [weak self] _, _, val, _ in
                guard let self else { return }
                if let val {
                    self.updateTrendLegend(pct: val)
                } else {
                    self.updateTrendLegend(pct: self.trendValues.last ?? self.quote.changePercent)
                }
            }
            trendChartView.translatesAutoresizingMaskIntoConstraints = false
            trendChartView.heightAnchor.constraint(equalToConstant: 168).isActive = true
            upperBodyContainer.addArrangedSubview(trendChartView)
        }
    }

    private func updateTrendLegend(pct: Double) {
        let attr = NSMutableAttributedString(string: "— 本指数  ", attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: AppTheme.primaryColor])
        attr.append(NSAttributedString(string: MarketTheme.formatPercent(pct), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold), .foregroundColor: MarketTheme.changeColor(for: pct)]))
        trendLegendLabel.attributedText = attr
    }

    private func formatVolumeHands(_ vol: Double) -> String {
        if vol >= 1e8 { return String(format: "%.2f亿手", vol / 1e8) }
        if vol >= 1e4 { return String(format: "%.1f万手", vol / 1e4) }
        return String(format: "%.0f手", vol)
    }

    private func currentChartPeriod() -> StockDetailChartPeriod {
        switch selectedKlinePeriod {
        case "分时": return .min
        case "五日": return .fiveDay
        case "日K": return .day
        case "周K": return .week
        case "月K": return .month
        case "季K": return .quarter
        case "年K": return .year
        case "1分": return .m1
        case "5分": return .m5
        case "15分": return .m15
        case "30分": return .m30
        case "60分": return .m60
        default: return .min
        }
    }

    private func renderUpperMovementPane() {
        // 真实大盘分时 + 异动板块标注气泡图（复用 MarketMovementChartView）
        let moveChart = MarketMovementChartView()
        moveChart.showPercentInPill = false
        moveChart.shCloses = intradayCandles.map(\.close)
        moveChart.shPrevClose = intradayPrevClose > 0 ? intradayPrevClose : quote.prevClose
        moveChart.events = movementEvents
        moveChart.translatesAutoresizingMaskIntoConstraints = false
        moveChart.heightAnchor.constraint(equalToConstant: 196).isActive = true
        upperBodyContainer.addArrangedSubview(moveChart)

        let box = UIView()
        box.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.04)
                : UIColor.white.withAlphaComponent(0.28)
        }
        box.layer.cornerRadius = 11
        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 10
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
        ])

        if let latest = movementEvents.first {
            let summary = UILabel()
            let attr = NSMutableAttributedString(string: "\(latest.timeText)  ", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold), .foregroundColor: UIColor.secondaryLabel])
            attr.append(NSAttributedString(string: latest.content, attributes: [.font: UIFont.systemFont(ofSize: 12.5, weight: .regular), .foregroundColor: UIColor.label]))
            summary.attributedText = attr
            summary.numberOfLines = 2
            st.addArrangedSubview(summary)

            // 2×2 关联板块 + 异动领涨个股卡片
            var chips: [(title: String, pct: Double, action: () -> Void)] = [
                (latest.sectorName, latest.sectorChangePercent, { [weak self] in
                    let sec = MarketSector(
                        id: latest.sectorName,
                        name: latest.sectorName,
                        changePercent: latest.sectorChangePercent,
                        leadStockName: latest.stocks.first?.name ?? latest.sectorName,
                        leadStockChange: latest.stocks.first?.changePercent ?? latest.sectorChangePercent,
                        upCount: 0,
                        downCount: 0,
                        mainNetInflowYi: 0,
                        category: .stock
                    )
                    self?.navigationController?.pushViewController(CNSectorDetailViewController(sector: sec), animated: true)
                }),
            ]
            for stk in latest.stocks.prefix(3) {
                chips.append((stk.name, stk.changePercent, { [weak self] in
                    let isSH = stk.id.lowercased().hasPrefix("sh")
                    let code = String(stk.id.dropFirst(2))
                    let q = MarketQuote(
                        id: stk.id, code: code, name: stk.name, shortName: stk.name,
                        kind: .stock, region: isSH ? .cnSH : .cnSZ,
                        price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: stk.changePercent,
                        volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
                    )
                    self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
                }))
            }
            for rowStart in stride(from: 0, to: chips.count, by: 2) {
                let row = UIStackView()
                row.axis = .horizontal
                row.spacing = 8
                row.distribution = .fillEqually
                for item in chips[rowStart ..< min(rowStart + 2, chips.count)] {
                    let chip = UIControl()
                    chip.backgroundColor = UIColor { trait in
                        trait.userInterfaceStyle == .dark
                            ? UIColor.white.withAlphaComponent(0.065)
                            : UIColor.white.withAlphaComponent(0.32)
                    }
                    chip.layer.cornerRadius = 8
                    chip.addAction(UIAction { _ in item.action() }, for: .touchUpInside)
                    let hl = UIStackView()
                    hl.axis = .horizontal
                    hl.alignment = .center
                    hl.isUserInteractionEnabled = false
                    hl.translatesAutoresizingMaskIntoConstraints = false
                    let nl = UILabel()
                    nl.text = item.title
                    nl.font = .systemFont(ofSize: 12.5, weight: .medium)
                    nl.textColor = .label
                    nl.lineBreakMode = .byTruncatingTail
                    let pl = UILabel()
                    pl.text = MarketTheme.formatPercent(item.pct)
                    pl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
                    pl.textColor = MarketTheme.changeColor(for: item.pct)
                    pl.setContentCompressionResistancePriority(.required, for: .horizontal)
                    hl.addArrangedSubview(nl)
                    hl.addArrangedSubview(UIView())
                    hl.addArrangedSubview(pl)
                    chip.addSubview(hl)
                    NSLayoutConstraint.activate([
                        hl.topAnchor.constraint(equalTo: chip.topAnchor, constant: 7),
                        hl.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 10),
                        hl.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -10),
                        hl.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -7),
                    ])
                    row.addArrangedSubview(chip)
                }
                if row.arrangedSubviews.count == 1 { row.addArrangedSubview(UIView()) }
                st.addArrangedSubview(row)
            }
        } else {
            let summary = UILabel()
            summary.text = "正在加载实时盘中异动数据..."
            summary.font = .systemFont(ofSize: 12.5)
            summary.textColor = .secondaryLabel
            st.addArrangedSubview(summary)
        }

        let moreBtn = UIButton(type: .system)
        moreBtn.setTitle("查看更多异动 ›", for: .normal)
        moreBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        moreBtn.setTitleColor(AppTheme.primaryColor, for: .normal)
        moreBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            let vc = MarketMovementDetailViewController(
                events: self.movementEvents,
                shQuote: self.quote,
                shCloses: self.intradayCandles.map(\.close)
            )
            vc.hidesBottomBarWhenPushed = true
            self.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)
        st.addArrangedSubview(moreBtn)
        upperBodyContainer.addArrangedSubview(box)
    }

    private func renderUpperAnalysisPane() {
        let data = CNIndexDetailService.indexAnalysisData(for: quote)
        let pillsRow = UIStackView()
        pillsRow.axis = .horizontal
        pillsRow.distribution = .fillEqually
        pillsRow.spacing = 8
        for (i, t) in ["估值", "ROE", "净利润增速"].enumerated() {
            let on = (i == analysisSubIndex)
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? .white : .secondaryLabel, for: .normal)
            b.backgroundColor = on ? AppTheme.primaryColor : CNMarketUI.softMetricBg
            b.layer.cornerRadius = 15
            b.heightAnchor.constraint(equalToConstant: 30).isActive = true
            b.addAction(UIAction { [weak self] _ in
                self?.analysisSubIndex = i
                self?.renderUpperChartBody()
            }, for: .touchUpInside)
            pillsRow.addArrangedSubview(b)
        }
        upperBodyContainer.addArrangedSubview(pillsRow)

        if analysisSubIndex == 0 {
            let tipRow = UIStackView()
            tipRow.axis = .horizontal
            tipRow.spacing = 3
            tipRow.alignment = .center
            let lbl = UILabel()
            let lowerPctStr = String(format: "%.2f%%", 100 - data.pePercentile)
            let peAttr = NSMutableAttributedString(
                string: String(format: "当前PE %.2f，处于%@、比", data.currentPE, data.peZoneText),
                attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: UIColor.label]
            )
            peAttr.append(NSAttributedString(
                string: lowerPctStr,
                attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold), .foregroundColor: AppTheme.primaryColor]
            ))
            peAttr.append(NSAttributedString(
                string: "的时间低。",
                attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: UIColor.label]
            ))
            lbl.attributedText = peAttr
            let infoBtn = UIButton(type: .system)
            infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11)), for: .normal)
            infoBtn.tintColor = .secondaryLabel
            infoBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                CNMarketUI.presentInfoModal(
                    from: self,
                    title: "指数估值说明",
                    message: "运用 PE、PB 指标辅助了解指数估值。市盈率 PE = 指数成分股总市值 / 近一年归母净利润（适用于非周期行业）；市净率 PB = 总市值 / 净资产（适用于金融及周期行业）。图中估值区域按近 10 年历史百分位划分，分位越低估值越低。"
                )
            }, for: .touchUpInside)
            tipRow.addArrangedSubview(lbl)
            tipRow.addArrangedSubview(infoBtn)
            tipRow.addArrangedSubview(UIView())
            upperBodyContainer.addArrangedSubview(tipRow)

            // 估值区 6 项彩色图例行（● PE ● 低估区 ● 较低区 ● 正常区 ● 较高区 ● 高估区）
            let legendRow = UIStackView()
            legendRow.axis = .horizontal
            legendRow.distribution = .equalSpacing
            legendRow.alignment = .center
            let legItems: [(String, UIColor)] = [
                ("PE", AppTheme.primaryColor),
                ("低估区", UIColor(red: 0.36, green: 0.86, blue: 0.68, alpha: 0.85)),
                ("较低区", UIColor(red: 0.62, green: 0.90, blue: 0.78, alpha: 0.85)),
                ("正常区", UIColor(red: 0.98, green: 0.82, blue: 0.42, alpha: 0.9)),
                ("较高区", UIColor(red: 0.98, green: 0.65, blue: 0.65, alpha: 0.85)),
                ("高估区", UIColor(red: 0.96, green: 0.42, blue: 0.42, alpha: 0.85)),
            ]
            for (name, col) in legItems {
                let it = UIStackView()
                it.axis = .horizontal
                it.spacing = 3
                it.alignment = .center
                let dot = UIView()
                dot.backgroundColor = col
                dot.layer.cornerRadius = 3
                dot.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([dot.widthAnchor.constraint(equalToConstant: 6), dot.heightAnchor.constraint(equalToConstant: 6)])
                let tl = UILabel()
                tl.text = name
                tl.font = .systemFont(ofSize: 10.5, weight: .regular)
                tl.textColor = .secondaryLabel
                it.addArrangedSubview(dot)
                it.addArrangedSubview(tl)
                legendRow.addArrangedSubview(it)
            }
            upperBodyContainer.addArrangedSubview(legendRow)

            let bandChart = CNValuationBandChartView()
            bandChart.heightAnchor.constraint(equalToConstant: 152).isActive = true
            bandChart.values = data.peSeries
            bandChart.dates = data.peDates
            bandChart.metricName = "市盈率"
            bandChart.onCrosshairActiveChanged = { [weak self] active in
                self?.scrollView.isScrollEnabled = !active
            }
            upperBodyContainer.addArrangedSubview(bandChart)

            // 同估值水平历史业绩（带小号 ⓘ 弹窗说明 + 更宽松行高）
            let histBox = UIView()
            histBox.backgroundColor = CNMarketUI.softMetricBg
            histBox.layer.cornerRadius = 11
            let hs = UIStackView()
            hs.axis = .vertical
            hs.spacing = 9
            hs.translatesAutoresizingMaskIntoConstraints = false
            histBox.addSubview(hs)
            NSLayoutConstraint.activate([
                hs.topAnchor.constraint(equalTo: histBox.topAnchor, constant: 12),
                hs.leadingAnchor.constraint(equalTo: histBox.leadingAnchor, constant: 12),
                hs.trailingAnchor.constraint(equalTo: histBox.trailingAnchor, constant: -12),
                hs.bottomAnchor.constraint(equalTo: histBox.bottomAnchor, constant: -12),
            ])
            let hHead = UIStackView()
            hHead.axis = .horizontal
            hHead.spacing = 4
            hHead.alignment = .center
            let hTitle = UILabel()
            hTitle.text = "同估值水平历史业绩"
            hTitle.font = .systemFont(ofSize: 13, weight: .bold)
            let hInfoBtn = UIButton(type: .system)
            hInfoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11)), for: .normal)
            hInfoBtn.tintColor = .secondaryLabel
            hInfoBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                CNMarketUI.presentInfoModal(
                    from: self,
                    title: "同估值水平历史业绩",
                    message: "根据历史数据回测计算该指数处于历史同样的估值区间时，若在当前估值水平买入并持有一定期限后的平均业绩。例如该指数处于低估区间，持有1年的平均业绩，计算方法：该指数成立至今10年，10年期间据统计有300天处于低估值的区间，则统计这300天买入后持有1年的历史收益的平均值。"
                )
            }, for: .touchUpInside)
            hHead.addArrangedSubview(hTitle)
            hHead.addArrangedSubview(hInfoBtn)
            hHead.addArrangedSubview(UIView())
            hs.addArrangedSubview(hHead)
            hs.addArrangedSubview(make3ColRow("时间区间", "正收益概率", "平均业绩", isHeader: true, rightColor: .secondaryLabel))
            for item in data.holdHistory {
                let row = make3ColRow(
                    item.period,
                    String(format: "%.2f%%", item.winProb),
                    MarketTheme.formatPercent(item.avgReturn),
                    isHeader: false,
                    rightColor: MarketTheme.changeColor(for: item.avgReturn)
                )
                row.heightAnchor.constraint(equalToConstant: 26).isActive = true
                hs.addArrangedSubview(row)
            }
            upperBodyContainer.addArrangedSubview(histBox)
        } else {
            let isROE = (analysisSubIndex == 1)
            let descBox = UIView()
            descBox.backgroundColor = CNMarketUI.themeTintCardBg
            descBox.layer.cornerRadius = 10
            let dl = UILabel()
            dl.text = isROE
                ? "指数ROE(即净资产收益率) = 指数成分股净利润/成分股净资产，衡量指数的盈利能力。数值越大，表明该指数成分股的盈利能力越强。"
                : "指数净利润增速是成分股本期净利润相对去年同期的增长比例，用来衡量指数成长潜力。"
            dl.font = .systemFont(ofSize: 12)
            dl.textColor = AppTheme.primaryColor
            dl.numberOfLines = 0
            dl.translatesAutoresizingMaskIntoConstraints = false
            descBox.addSubview(dl)
            NSLayoutConstraint.activate([
                dl.topAnchor.constraint(equalTo: descBox.topAnchor, constant: 10),
                dl.leadingAnchor.constraint(equalTo: descBox.leadingAnchor, constant: 12),
                dl.trailingAnchor.constraint(equalTo: descBox.trailingAnchor, constant: -12),
                dl.bottomAnchor.constraint(equalTo: descBox.bottomAnchor, constant: -10),
            ])
            upperBodyContainer.addArrangedSubview(descBox)

            // 周期筛选下拉（全部 / 年度 / 半年 / 一季度 / 三季度，自定义锚定弹框）
            let filterRow = UIStackView()
            filterRow.axis = .horizontal
            let leg = UILabel()
            leg.text = isROE ? "■ ROE" : "■ 净利润增速"
            leg.font = .systemFont(ofSize: 12, weight: .semibold)
            leg.textColor = AppTheme.primaryColor
            let currentPeriod = isROE ? selectedROEPeriod : selectedProfitPeriod
            let periodBtn = UIButton(type: .system)
            var pCfg = UIButton.Configuration.plain()
            pCfg.attributedTitle = AttributedString(currentPeriod, attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel]))
            pCfg.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold))
            pCfg.imagePlacement = .trailing
            pCfg.imagePadding = 3
            pCfg.baseForegroundColor = .secondaryLabel
            periodBtn.configuration = pCfg
            reportPeriodAnchorButton = periodBtn
            periodBtn.addAction(UIAction { [weak self] _ in self?.presentReportPeriodDropdown() }, for: .touchUpInside)
            filterRow.addArrangedSubview(leg)
            filterRow.addArrangedSubview(UIView())
            filterRow.addArrangedSubview(periodBtn)
            upperBodyContainer.addArrangedSubview(filterRow)

            let barChart = CNSimpleBarChartView()
            barChart.heightAnchor.constraint(equalToConstant: 174).isActive = true
            let raw = isROE
                ? CNIndexDetailService.roeBars(forPeriod: currentPeriod)
                : CNIndexDetailService.profitGrowthBars(forPeriod: currentPeriod)
            barChart.bars = raw.map { ($0.label, $0.value, AppTheme.primaryColor) }
            upperBodyContainer.addArrangedSubview(barChart)
        }
    }

    // MARK: - 3. 弹幕开关 + 置灰输入框 + 看涨/看跌情绪条

    private func buildDanmakuAndSentimentBar() -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 8
        row.alignment = .center

        let dmPill = UIView()
        dmPill.backgroundColor = CNMarketUI.softMetricBg
        dmPill.layer.cornerRadius = 17
        dmPill.layer.borderWidth = 0.5
        dmPill.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        dmPill.heightAnchor.constraint(equalToConstant: 34).isActive = true
        dmPill.widthAnchor.constraint(equalToConstant: 132).isActive = true
        dmPill.setContentHuggingPriority(.required, for: .horizontal)

        // 紧凑圆形「弹」开关按钮（对齐图9：左侧圆形「弹」+ 右下角微型状态圆点）
        danmakuCircleBtn.layer.cornerRadius = 14
        danmakuCircleBtn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            danmakuCircleBtn.widthAnchor.constraint(equalToConstant: 28),
            danmakuCircleBtn.heightAnchor.constraint(equalToConstant: 28),
        ])
        danmakuCircleBtn.addTarget(self, action: #selector(danmakuSwitchChanged), for: .touchUpInside)

        danmakuCharLabel.text = "弹"
        danmakuCharLabel.font = .systemFont(ofSize: 13.5, weight: .heavy)
        danmakuCharLabel.textAlignment = .center
        danmakuCharLabel.isUserInteractionEnabled = false
        danmakuCharLabel.translatesAutoresizingMaskIntoConstraints = false
        danmakuCircleBtn.addSubview(danmakuCharLabel)

        danmakuDotBadge.layer.cornerRadius = 3.5
        danmakuDotBadge.layer.borderWidth = 1.2
        danmakuDotBadge.layer.borderColor = UIColor.systemBackground.cgColor
        danmakuDotBadge.isUserInteractionEnabled = false
        danmakuDotBadge.translatesAutoresizingMaskIntoConstraints = false
        danmakuCircleBtn.addSubview(danmakuDotBadge)

        NSLayoutConstraint.activate([
            danmakuCharLabel.centerXAnchor.constraint(equalTo: danmakuCircleBtn.centerXAnchor),
            danmakuCharLabel.centerYAnchor.constraint(equalTo: danmakuCircleBtn.centerYAnchor),
            danmakuDotBadge.widthAnchor.constraint(equalToConstant: 7),
            danmakuDotBadge.heightAnchor.constraint(equalToConstant: 7),
            danmakuDotBadge.trailingAnchor.constraint(equalTo: danmakuCircleBtn.trailingAnchor, constant: -1),
            danmakuDotBadge.bottomAnchor.constraint(equalTo: danmakuCircleBtn.bottomAnchor, constant: -1),
        ])
        updateDanmakuCircleVisual()

        let placeholder = UILabel()
        placeholder.text = "发弹幕聊股票"
        placeholder.font = .systemFont(ofSize: 12)
        placeholder.textColor = .tertiaryLabel

        let dmStack = UIStackView(arrangedSubviews: [danmakuCircleBtn, placeholder])
        dmStack.axis = .horizontal
        dmStack.alignment = .center
        dmStack.spacing = 8
        dmStack.translatesAutoresizingMaskIntoConstraints = false
        dmPill.addSubview(dmStack)
        NSLayoutConstraint.activate([
            dmStack.leadingAnchor.constraint(equalTo: dmPill.leadingAnchor, constant: 4),
            dmStack.trailingAnchor.constraint(equalTo: dmPill.trailingAnchor, constant: -10),
            dmStack.centerYAnchor.constraint(equalTo: dmPill.centerYAnchor),
        ])

        let sentiment = UIView()
        sentiment.layer.cornerRadius = 17
        sentiment.clipsToBounds = true
        sentiment.layer.borderWidth = 0.5
        sentiment.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        sentiment.heightAnchor.constraint(equalToConstant: 34).isActive = true

        let upLbl = PaddingTagLabel(insets: UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 12))
        upLbl.text = "看涨75%"
        upLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        upLbl.textColor = MarketTheme.upColor
        upLbl.backgroundColor = MarketTheme.upColor.withAlphaComponent(0.11)

        let dnLbl = PaddingTagLabel(insets: UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 10))
        dnLbl.text = "看跌25%"
        dnLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        dnLbl.textColor = MarketTheme.downColor
        dnLbl.backgroundColor = MarketTheme.downColor.withAlphaComponent(0.11)

        let sentStack = UIStackView(arrangedSubviews: [upLbl, dnLbl])
        sentStack.axis = .horizontal
        sentStack.translatesAutoresizingMaskIntoConstraints = false
        sentiment.addSubview(sentStack)
        NSLayoutConstraint.activate([
            sentStack.topAnchor.constraint(equalTo: sentiment.topAnchor),
            sentStack.bottomAnchor.constraint(equalTo: sentiment.bottomAnchor),
            sentStack.leadingAnchor.constraint(equalTo: sentiment.leadingAnchor),
            sentStack.trailingAnchor.constraint(equalTo: sentiment.trailingAnchor),
        ])

        row.addArrangedSubview(dmPill)
        row.addArrangedSubview(sentiment)
        return row
    }

    @objc private func danmakuSwitchChanged() {
        MarketDanmakuStore.shared.isEnabled.toggle()
        updateDanmakuCircleVisual()
        restartIndexDanmakuIfNeeded()
    }

    @objc private func handleDanmakuChanged() {
        updateDanmakuCircleVisual()
        restartIndexDanmakuIfNeeded()
    }

    private func updateDanmakuCircleVisual() {
        let on = MarketDanmakuStore.shared.isEnabled
        danmakuCircleBtn.backgroundColor = on
            ? UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.16) : UIColor.white.withAlphaComponent(0.88) }
            : UIColor.label.withAlphaComponent(0.06)
        danmakuCharLabel.textColor = on ? AppTheme.primaryColor : .tertiaryLabel
        danmakuDotBadge.backgroundColor = on ? AppTheme.primaryColor : .tertiaryLabel
    }

    private func restartIndexDanmakuIfNeeded() {
        indexDanmakuTimer?.invalidate()
        indexDanmakuTimer = nil
        let on = MarketDanmakuStore.shared.isEnabled
        indexDanmakuContainer.isHidden = !on
        if !on {
            indexDanmakuContainer.subviews.forEach { $0.removeFromSuperview() }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.spawnIndexDanmakuBubble()
        }
        indexDanmakuTimer = Timer.scheduledTimer(withTimeInterval: 3.4, repeats: true) { [weak self] _ in
            self?.spawnIndexDanmakuBubble()
        }
    }

    private func spawnIndexDanmakuBubble() {
        guard MarketDanmakuStore.shared.isEnabled, upperTab == .quote, !isTrendChartMode else { return }
        let width = indexDanmakuContainer.bounds.width
        let height = indexDanmakuContainer.bounds.height
        guard width > 60, height > 24 else { return }
        let samples = [
            "突破关键位！",
            "拿稳低位筹码",
            "午后承接不错，看多做多",
            "成交量稳步放大中",
            "保持耐心，逢低布局宽基",
        ]
        let text = samples[indexDanmakuCursor % samples.count]
        let lane = CGFloat(indexDanmakuCursor % 3)
        indexDanmakuCursor += 1

        let lbl = UILabel()
        lbl.text = "  \(text)  "
        lbl.font = .systemFont(ofSize: 11, weight: .medium)
        lbl.textColor = .label
        lbl.backgroundColor = StockDetailUI.translucentCardBg
        lbl.layer.cornerRadius = 10
        lbl.layer.masksToBounds = true
        lbl.sizeToFit()
        let y = 4 + lane * 26
        lbl.frame = CGRect(x: width + 12, y: y, width: lbl.bounds.width + 6, height: 21)
        indexDanmakuContainer.addSubview(lbl)

        UIView.animate(withDuration: 9.5, delay: 0, options: [.curveLinear]) {
            lbl.frame.origin.x = -lbl.bounds.width - 20
        } completion: { _ in
            lbl.removeFromSuperview()
        }
    }

    private func buildDanmakuOverlay(texts: [String]) -> UIView {
        let st = UIStackView()
        st.axis = .vertical
        st.alignment = .trailing
        st.spacing = 6
        st.isUserInteractionEnabled = false
        st.translatesAutoresizingMaskIntoConstraints = false
        for t in texts {
            let lbl = PaddingTagLabel(insets: UIEdgeInsets(top: 3, left: 9, bottom: 3, right: 9))
            lbl.text = t
            lbl.font = .systemFont(ofSize: 10.5, weight: .medium)
            lbl.textColor = .label
            lbl.backgroundColor = StockDetailUI.translucentCardBg
            lbl.layer.cornerRadius = 10
            lbl.clipsToBounds = true
            lbl.layer.borderWidth = 0.5
            lbl.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
            st.addArrangedSubview(lbl)
        }
        return st
    }

    // MARK: - 4. 底部 5 大 Tab（看点 / 关联基金 / 资金 / 成分股 / 资讯，无底线 + 保留各自滚动位置）

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateStickyBottomTabsFrame()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateStickyBottomTabsFrame()
        if activeBottomTab == .constituents,
           !isLoadingConstituents,
           hasMoreConstituents,
           scrollView.contentSize.height > scrollView.bounds.height,
           scrollView.contentOffset.y + scrollView.bounds.height >= scrollView.contentSize.height - 180
        {
            constituentsPage += 1
            fetchConstituents(append: true)
        }
    }

    private func updateStickyBottomTabsFrame() {
        let placeholderY = bottomTabPlaceholder.convert(CGPoint.zero, to: view).y
        let minY = view.safeAreaInsets.top
        let targetY = max(minY, placeholderY)
        let isPinned = (placeholderY <= minY + 1)
        bottomTabBarHost.frame = CGRect(x: 12, y: targetY, width: view.bounds.width - 24, height: 42)
        bottomTabBarHost.backgroundColor = isPinned ? StockDetailUI.translucentCardBg : .clear
        bottomTabBarHost.layer.cornerRadius = isPinned ? 12 : 0
    }

    private func buildBottom5TabsBar() -> UIView {
        bottomTabBarHost.backgroundColor = .clear

        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        bottomTabBarHost.addSubview(row)

        bottomTabButtons.removeAll()
        for tab in BottomMainTab.allCases {
            let b = UIButton(type: .system)
            b.setTitle(tab.title, for: .normal)
            b.addAction(UIAction { [weak self] _ in self?.switchBottomTab(tab) }, for: .touchUpInside)
            row.addArrangedSubview(b)
            bottomTabButtons.append(b)
        }

        bottomTabUnderline.backgroundColor = AppTheme.primaryColor
        bottomTabUnderline.layer.cornerRadius = 1.5
        bottomTabUnderline.translatesAutoresizingMaskIntoConstraints = false
        bottomTabBarHost.addSubview(bottomTabUnderline)

        let c = bottomTabUnderline.centerXAnchor.constraint(equalTo: bottomTabButtons[0].centerXAnchor)
        bottomUnderlineCenter = c
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: bottomTabBarHost.topAnchor),
            row.leadingAnchor.constraint(equalTo: bottomTabBarHost.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: bottomTabBarHost.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomTabBarHost.bottomAnchor, constant: -4),
            bottomTabUnderline.bottomAnchor.constraint(equalTo: bottomTabBarHost.bottomAnchor),
            bottomTabUnderline.widthAnchor.constraint(equalToConstant: 22),
            bottomTabUnderline.heightAnchor.constraint(equalToConstant: 3),
            c,
        ])
        updateBottomTabStyle(animated: false)
        return bottomTabBarHost
    }

    private func switchBottomTab(_ tab: BottomMainTab) {
        guard activeBottomTab != tab else { return }
        tabScrollOffsets[activeBottomTab] = scrollView.contentOffset.y
        activeBottomTab = tab
        updateBottomTabStyle(animated: true)
        renderBottomTabBody()
        if let savedY = tabScrollOffsets[tab] {
            view.layoutIfNeeded()
            let maxY = max(0, scrollView.contentSize.height - scrollView.bounds.height)
            scrollView.setContentOffset(CGPoint(x: 0, y: min(maxY, savedY)), animated: false)
        }
    }

    private func updateBottomTabStyle(animated: Bool = true) {
        for (i, b) in bottomTabButtons.enumerated() {
            let on = (i == activeBottomTab.rawValue)
            b.titleLabel?.font = .systemFont(ofSize: 14, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
        }
        bottomUnderlineCenter?.isActive = false
        bottomUnderlineCenter = bottomTabUnderline.centerXAnchor.constraint(equalTo: bottomTabButtons[activeBottomTab.rawValue].centerXAnchor)
        bottomUnderlineCenter?.isActive = true
        if animated {
            UIView.animate(withDuration: 0.22) { self.view.layoutIfNeeded() }
        }
    }

    private func jumpToRelatedFunds(_ cat: OverseasRelatedFundCategory) {
        relatedCategory = cat
        if activeBottomTab != .relatedFunds {
            switchBottomTab(.relatedFunds)
        } else {
            renderBottomTabBody()
        }
        let rect = bottomTabPlaceholder.convert(bottomTabPlaceholder.bounds, to: scrollView)
        scrollView.setContentOffset(CGPoint(x: 0, y: max(0, rect.minY - 8)), animated: true)
    }

    private func renderBottomTabBody() {
        bottomBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch activeBottomTab {
        case .highlights:
            renderHighlightsTab()
        case .relatedFunds:
            renderRelatedFundsTab()
        case .capital:
            renderCapitalTab()
        case .constituents:
            renderConstituentsTab()
        case .news:
            renderNewsTab()
        }
    }

    // MARK: - Tab 1: 看点（7 大核心模块）

    private func renderHighlightsTab() {
        // 1. 主力资金流向
        let flowCard = CNMarketUI.makeCard()
        let fStack = makeCardStack(in: flowCard)
        fStack.addArrangedSubview(makeSectionHeader("主力资金流向", trailing: "近20日 · 亿元", action: nil))
        fStack.addArrangedSubview(makeFlow4SummaryBar(summary: capitalSummary))
        let bar20 = CNBarChart20View()
        bar20.heightAnchor.constraint(equalToConstant: 184).isActive = true
        bar20.points = capitalSummary.daily20
        fStack.addArrangedSubview(bar20)
        bottomBodyStack.addArrangedSubview(flowCard)

        // 2. 关联ETF（外层卡片内嵌浅灰子卡片包住所有 ETF 项，更多无箭头）
        let etfs = Array(relatedFunds.filter { $0.category == .etf }.prefix(2))
        if !etfs.isEmpty {
            let etfCard = CNMarketUI.makeCard()
            let es = makeCardStack(in: etfCard)
            es.addArrangedSubview(makeSectionHeader("关联ETF", trailing: "更多") { [weak self] in
                self?.jumpToRelatedFunds(.etf)
            })
            let innerBox = UIView()
            innerBox.backgroundColor = UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.045)
                    : UIColor.white.withAlphaComponent(0.34)
            }
            innerBox.layer.cornerRadius = 12
            innerBox.layer.cornerCurve = .continuous
            let innerStack = makeCardStack(in: innerBox, inset: 12)
            for (idx, item) in etfs.enumerated() {
                if idx > 0 { innerStack.addArrangedSubview(CNMarketUI.makeHairline()) }
                innerStack.addArrangedSubview(makeRelatedFundRow(item, insideGroupCard: true))
            }
            es.addArrangedSubview(innerBox)
            bottomBodyStack.addArrangedSubview(etfCard)
        }

        // 3. 关联基金（外层卡片内嵌浅灰子卡片包住所有场外基金项，更多无箭头）
        let otcs = Array(relatedFunds.filter { $0.category == .otc }.prefix(2))
        if !otcs.isEmpty {
            let otcCard = CNMarketUI.makeCard()
            let os = makeCardStack(in: otcCard)
            os.addArrangedSubview(makeSectionHeader("关联基金", trailing: "更多") { [weak self] in
                self?.jumpToRelatedFunds(.otc)
            })
            let innerBox = UIView()
            innerBox.backgroundColor = UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.045)
                    : UIColor.white.withAlphaComponent(0.34)
            }
            innerBox.layer.cornerRadius = 12
            innerBox.layer.cornerCurve = .continuous
            let innerStack = makeCardStack(in: innerBox, inset: 12)
            for (idx, item) in otcs.enumerated() {
                if idx > 0 { innerStack.addArrangedSubview(CNMarketUI.makeHairline()) }
                innerStack.addArrangedSubview(makeRelatedFundRow(item, insideGroupCard: true))
            }
            os.addArrangedSubview(innerBox)
            bottomBodyStack.addArrangedSubview(otcCard)
        }

        // 4. 热门板块（更多 -> 板块排行页；点卡片 -> 板块详情页，无箭头）
        let secCard = CNMarketUI.makeCard()
        let ss = makeCardStack(in: secCard)
        ss.addArrangedSubview(makeSectionHeader("热门板块", trailing: "更多") { [weak self] in
            let vc = MarketSectorRankingViewController()
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        })
        let top4Sectors = Array(hotSectors.prefix(4))
        for r in stride(from: 0, to: top4Sectors.count, by: 2) {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 10
            for c in 0 ..< 2 where r + c < top4Sectors.count {
                let sec = top4Sectors[r + c]
                row.addArrangedSubview(makeHotSectorTile(sec))
            }
            ss.addArrangedSubview(row)
        }
        bottomBodyStack.addArrangedSubview(secCard)

        // 5. 热涨个股（显示 9 个，更多 -> 成分股 Tab，无箭头）
        let top9Stocks = Array(constituents.prefix(9))
        if !top9Stocks.isEmpty {
            let stCard = CNMarketUI.makeCard()
            let sts = makeCardStack(in: stCard)
            sts.addArrangedSubview(makeSectionHeader("热涨个股", trailing: "更多") { [weak self] in
                self?.switchBottomTab(.constituents)
            })
            for r in stride(from: 0, to: top9Stocks.count, by: 2) {
                let row = UIStackView()
                row.axis = .horizontal
                row.distribution = .fillEqually
                row.spacing = 10
                for c in 0 ..< 2 {
                    if r + c < top9Stocks.count {
                        row.addArrangedSubview(makeHotStockTile(top9Stocks[r + c].quote))
                    } else {
                        row.addArrangedSubview(UIView())
                    }
                }
                sts.addArrangedSubview(row)
            }
            bottomBodyStack.addArrangedSubview(stCard)
        }

        // 6. 指数趋势（去掉「更多」，日期边上小灰圆点不带红绿）
        let trendCard = CNMarketUI.makeCard()
        let ts = makeCardStack(in: trendCard)
        ts.addArrangedSubview(makeSectionHeader("指数趋势", trailing: nil, action: nil))
        let signals = CNIndexDetailService.indexTrendSignals(for: quote)
        for (idx, sig) in signals.enumerated() {
            ts.addArrangedSubview(makeTrendSignalRow(sig, isLast: idx == signals.count - 1))
        }
        bottomBodyStack.addArrangedSubview(trendCard)

        // 7. 股民热议（点击进曲线+弹幕讨论区）
        let discCard = CNMarketUI.makeCard()
        let ds = makeCardStack(in: discCard)
        ds.addArrangedSubview(makeSectionHeader("股民热议", trailing: "🔥 进入讨论区 ›", trailingColor: MarketTheme.upColor) { [weak self] in
            self?.openIndexDiscussion()
        })
        let previewPosts = Array(discussionPosts.prefix(3))
        if previewPosts.isEmpty {
            let empty = UILabel()
            empty.text = "正在加载实时热议..."
            empty.font = .systemFont(ofSize: 12.5)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            ds.addArrangedSubview(empty)
        } else {
            for (idx, p) in previewPosts.enumerated() {
                if idx > 0 { ds.addArrangedSubview(CNMarketUI.makeHairline()) }
                ds.addArrangedSubview(makeDiscussionPreviewRow(p))
            }
        }
        bottomBodyStack.addArrangedSubview(discCard)
    }

    // MARK: - Tab 2: 关联基金（参照 QDII 指数基金通透单卡风格）

    private func renderRelatedFundsTab() {
        let pillRow = UIStackView()
        pillRow.axis = .horizontal
        pillRow.spacing = 10
        for (cat, title) in [(OverseasRelatedFundCategory.etf, "ETF基金"), (.otc, "场外基金")] {
            let on = (cat == relatedCategory)
            let btn = UIButton(type: .system)
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13, weight: on ? .semibold : .medium)
            btn.setTitleColor(on ? .white : .label, for: .normal)
            btn.backgroundColor = on ? AppTheme.primaryColor : StockDetailUI.translucentCardBg
            btn.layer.cornerRadius = 15
            btn.layer.borderWidth = on ? 0 : 0.5
            btn.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
            btn.applyContentInsets(UIEdgeInsets(top: 6, left: 16, bottom: 6, right: 16))
            btn.addAction(UIAction { [weak self] _ in
                self?.relatedCategory = cat
                self?.renderBottomTabBody()
            }, for: .touchUpInside)
            pillRow.addArrangedSubview(btn)
        }
        pillRow.addArrangedSubview(UIView())
        bottomBodyStack.addArrangedSubview(pillRow)

        // 合并单卡：ETF 实时买卖提示行（紧贴无间隙）+ 全部类型/3排序列 + 每个基金独立淡色子卡片
        let listCard = CNMarketUI.makeCard()
        let ls = makeCardStack(in: listCard, inset: 13)

        if relatedCategory == .etf {
            let chev = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold)))
            chev.tintColor = .secondaryLabel
            chev.transform = isETFTipExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
            let tLbl = UILabel()
            tLbl.text = "ETF能实时买卖，盘中指数异动，实时价格就能成交。"
            tLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
            tLbl.textColor = .label
            let hRow = UIStackView(arrangedSubviews: [tLbl, UIView(), chev])
            hRow.axis = .horizontal
            hRow.alignment = .center
            hRow.addGestureRecognizer(ClosureTapGesture { [weak self] in
                self?.isETFTipExpanded.toggle()
                self?.renderBottomTabBody()
            })
            ls.addArrangedSubview(hRow)

            if isETFTipExpanded {
                let diagram = CNETFLiveTradeDiagramView()
                diagram.translatesAutoresizingMaskIntoConstraints = false
                diagram.heightAnchor.constraint(equalToConstant: 122).isActive = true
                ls.addArrangedSubview(diagram)
            }
            ls.addArrangedSubview(CNMarketUI.makeHairline())
        }

        let typeBtn = UIButton(type: .system)
        var tCfg = UIButton.Configuration.plain()
        tCfg.attributedTitle = AttributedString(relatedTypeFilter.rawValue, attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: UIColor.label]))
        tCfg.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold))
        tCfg.imagePlacement = .trailing
        tCfg.imagePadding = 3
        tCfg.baseForegroundColor = .secondaryLabel
        tCfg.contentInsets = .zero
        typeBtn.configuration = tCfg
        typeBtn.setContentHuggingPriority(.required, for: .horizontal)
        relatedTypeAnchorButton = typeBtn
        typeBtn.addAction(UIAction { [weak self] _ in self?.presentRelatedTypeFilterDropdown() }, for: .touchUpInside)

        let sortPct = CNVerticalSortButton(title: relatedCategory == .etf ? "日涨跌幅" : "近一年涨跌", alignment: .center)
        sortPct.direction = relatedSortField == .change ? relatedSortDir : .none
        sortPct.addAction(UIAction { [weak self] _ in self?.toggleRelatedSort(.change) }, for: .touchUpInside)

        let sortErr = CNVerticalSortButton(title: "跟踪误差", alignment: .center)
        sortErr.direction = relatedSortField == .trackingError ? relatedSortDir : .none
        sortErr.addAction(UIAction { [weak self] _ in self?.toggleRelatedSort(.trackingError) }, for: .touchUpInside)

        let sortScale = CNVerticalSortButton(title: "基金规模", alignment: .center)
        sortScale.direction = relatedSortField == .scale ? relatedSortDir : .none
        sortScale.addAction(UIAction { [weak self] _ in self?.toggleRelatedSort(.scale) }, for: .touchUpInside)

        let sortRow = UIStackView(arrangedSubviews: [typeBtn, sortPct, sortErr, sortScale])
        sortRow.axis = .horizontal
        sortRow.alignment = .center
        sortRow.distribution = .equalSpacing
        ls.addArrangedSubview(sortRow)

        var filtered = relatedFunds.filter { $0.category == relatedCategory }
        if relatedTypeFilter != .all {
            filtered = filtered.filter { $0.fundType == relatedTypeFilter }
        }
        if relatedSortDir != .none {
            filtered.sort { a, b in
                let lhs: Double
                let rhs: Double
                switch relatedSortField {
                case .change: lhs = a.changePct ?? -999; rhs = b.changePct ?? -999
                case .trackingError: lhs = a.trackingError; rhs = b.trackingError
                case .scale: lhs = a.scaleYi; rhs = b.scaleYi
                case .none: return false
                }
                return relatedSortDir == .asc ? lhs < rhs : lhs > rhs
            }
        } else {
            // 默认按基金规模从大到小排序（对齐图3：富国138亿居首）
            filtered.sort { $0.scaleYi > $1.scaleYi }
        }

        if filtered.isEmpty {
            let empty = UILabel()
            empty.text = "暂无匹配类型的关联基金"
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            empty.heightAnchor.constraint(equalToConstant: 88).isActive = true
            ls.addArrangedSubview(empty)
        } else {
            for item in filtered {
                let itemCard = UIView()
                itemCard.backgroundColor = UIColor { trait in
                    trait.userInterfaceStyle == .dark
                        ? UIColor.white.withAlphaComponent(0.045)
                        : UIColor.white.withAlphaComponent(0.36)
                }
                itemCard.layer.cornerRadius = 12
                itemCard.layer.cornerCurve = .continuous
                let itemStack = makeCardStack(in: itemCard, inset: 12)
                itemStack.addArrangedSubview(makeRelatedFundRow(item, insideGroupCard: true))
                ls.addArrangedSubview(itemCard)
            }
        }
        bottomBodyStack.addArrangedSubview(listCard)
    }

    // MARK: - Tab 3: 资金（严格按图1~图4重写：今日资金统计 + 近五日主力资金流向 + 成交趋势 + 融资融券双轴走势）

    private func renderCapitalTab() {
        let s = capitalSummary

        // 1. 今日资金统计(亿元) — 沪市 + 全市场 双向柱状图（上流入红/粉，下流出绿/浅绿）+ 4项图例
        let todayCard = CNMarketUI.makeCard()
        let ts = makeCardStack(in: todayCard)
        ts.addArrangedSubview(makeSectionHeader("今日资金统计(亿元)", trailing: nil, action: nil))
        ts.addArrangedSubview(makeMarketFlowSummaryBox(rows: [
            ("沪市", "主力净流入", s.shMainNetYi, "散户净流入", s.shRetailNetYi),
            ("全市场", "主力净流入", s.allMainNetYi, "散户净流入", s.allRetailNetYi),
        ]))
        let todayChart = CNTodayCapitalGroupedBarView()
        todayChart.heightAnchor.constraint(equalToConstant: 214).isActive = true
        todayChart.configure(
            shMainIn: s.shMainInYi, shRetailIn: s.shRetailInYi, shMainOut: s.shMainOutYi, shRetailOut: s.shRetailOutYi,
            allMainIn: s.allMainInYi, allRetailIn: s.allRetailInYi, allMainOut: s.allMainOutYi, allRetailOut: s.allRetailOutYi
        )
        ts.addArrangedSubview(todayChart)
        bottomBodyStack.addArrangedSubview(todayCard)

        // 2. 近五日主力资金流向(亿元) — 每日双柱（沪市 + 全市场）+ 数值标注 + 日期 + 4项图例
        let fiveCard = CNMarketUI.makeCard()
        let fs = makeCardStack(in: fiveCard)
        fs.addArrangedSubview(makeSectionHeaderWithInfo("近五日主力资金流向(亿元)") { [weak self] in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: "近五日主力资金流向", message: "统计最近 5 个交易日沪市与全市场主力大单每日净流入/净流出情况，便于观察短期资金趋势。")
        })
        fs.addArrangedSubview(makeMarketFlowSummaryBox(rows: [
            ("沪市", "五日净流入", s.flow5Yi, nil, nil),
            ("全市场", "五日净流入", s.allFlow5Yi, nil, nil),
        ]))
        let fiveChart = CNFiveDayPairedFlowChartView()
        fiveChart.heightAnchor.constraint(equalToConstant: 196).isActive = true
        fiveChart.points = Array(s.daily20.suffix(5))
        fs.addArrangedSubview(fiveChart)
        bottomBodyStack.addArrangedSubview(fiveCard)

        // 3. 成交趋势 — 说明文案 + 成交额(亿元) + 5档左Y轴虚线网格 + 双折线 + 起止日期 + 2项图例
        let turnCard = CNMarketUI.makeCard()
        let tus = makeCardStack(in: turnCard)
        tus.addArrangedSubview(makeSectionHeaderWithInfo("成交趋势") { [weak self] in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: "成交额", message: "指当天已成交的证券的金额。通常提到的大盘成交量指的是成交金额。")
        })
        let tDesc = UILabel()
        tDesc.text = s.turnoverSummaryText
        tDesc.font = .systemFont(ofSize: 12.5)
        tDesc.textColor = .secondaryLabel
        tDesc.numberOfLines = 0
        tus.addArrangedSubview(tDesc)

        let tUnit = UILabel()
        tUnit.text = "成交额(亿元)"
        tUnit.font = .systemFont(ofSize: 11.5)
        tUnit.textColor = .tertiaryLabel
        tus.addArrangedSubview(tUnit)

        let turnChart = CNTurnoverTrendChartView()
        turnChart.heightAnchor.constraint(equalToConstant: 186).isActive = true
        turnChart.shSeries = s.turnoverSH
        turnChart.allSeries = s.turnoverAll
        turnChart.startDate = s.turnoverDates.first ?? "2026-07-01"
        turnChart.endDate = s.turnoverDates.last ?? "2026-12-31"
        tus.addArrangedSubview(turnChart)
        bottomBodyStack.addArrangedSubview(turnCard)

        // 4. 全市场融资融券余额走势 — 真实两融文案 + 左右双Y轴（万亿 / 亿）+ 双折线 + 起止日期 + 2项图例
        let marginCard = CNMarketUI.makeCard()
        let ms = makeCardStack(in: marginCard)
        ms.addArrangedSubview(makeSectionHeaderWithInfo("全市场融资融券余额走势") { [weak self] in
            guard let self else { return }
            CNMarketUI.presentInfoModal(from: self, title: "融资融券余额", message: "融资是向券商借资金投资股票，投资完成后连同利息还给券商。融券是在高位向券商借股卖出、低位买回并归还券商。融资余额指融资买入与偿还的差额；融券余额指融券卖出与每日偿还的差额。")
        })
        let mDesc = UILabel()
        mDesc.text = "\(s.marginDate)，融资余额\(String(format: "%.2f", s.financingYi))亿元，融券余额\(String(format: "%.2f", s.securitiesYi))亿元；较上一交易日分别\(s.financingDeltaYi >= 0 ? "增加" : "减少")\(String(format: "%.2f", abs(s.financingDeltaYi)))亿元、\(s.securitiesDeltaYi >= 0 ? "增加" : "减少")\(String(format: "%.2f", abs(s.securitiesDeltaYi)))亿元。"
        mDesc.font = .systemFont(ofSize: 12.5)
        mDesc.textColor = .secondaryLabel
        mDesc.numberOfLines = 0
        ms.addArrangedSubview(mDesc)

        let marginChart = CNMarginDualAxisChartView()
        marginChart.heightAnchor.constraint(equalToConstant: 190).isActive = true
        marginChart.financingSeries = s.financingSeries
        marginChart.securitiesSeries = s.securitiesSeries
        marginChart.startDate = s.marginDates.first ?? "2026-07-06"
        marginChart.endDate = s.marginDates.last ?? "2026-12-30"
        ms.addArrangedSubview(marginChart)
        bottomBodyStack.addArrangedSubview(marginCard)
    }

    // MARK: - Tab 4: 成分股（默认按涨跌幅降序 + 触底自动分页加载 + 每行可点）

    private func renderConstituentsTab() {
        let card = CNMarketUI.makeCard()
        let st = makeCardStack(in: card, inset: 13)

        let nameLbl = UILabel()
        nameLbl.text = "名称"
        nameLbl.font = .systemFont(ofSize: 12)
        nameLbl.textColor = .secondaryLabel

        let priceSort = CNVerticalSortButton(title: "最新价", alignment: .right)
        priceSort.direction = constituentsSortFid == "f2" ? (constituentsAscending ? .asc : .desc) : .none
        priceSort.addAction(UIAction { [weak self] _ in self?.toggleConstituentsSort(fid: "f2") }, for: .touchUpInside)

        let pctSort = CNVerticalSortButton(title: "涨跌幅", alignment: .right)
        pctSort.direction = constituentsSortFid == "f3" ? (constituentsAscending ? .asc : .desc) : .none
        pctSort.addAction(UIAction { [weak self] _ in self?.toggleConstituentsSort(fid: "f3") }, for: .touchUpInside)

        let header = UIStackView(arrangedSubviews: [nameLbl, UIView(), priceSort, pctSort])
        header.axis = .horizontal
        header.alignment = .center
        header.spacing = 16
        priceSort.widthAnchor.constraint(equalToConstant: 72).isActive = true
        pctSort.widthAnchor.constraint(equalToConstant: 78).isActive = true
        st.addArrangedSubview(header)
        st.addArrangedSubview(CNMarketUI.makeHairline())

        for (idx, item) in constituents.enumerated() {
            if idx > 0 { st.addArrangedSubview(CNMarketUI.makeHairline()) }
            st.addArrangedSubview(makeConstituentRow(item.quote))
        }

        let footerLbl = UILabel()
        footerLbl.font = .systemFont(ofSize: 11.5)
        footerLbl.textColor = .tertiaryLabel
        footerLbl.textAlignment = .center
        footerLbl.text = isLoadingConstituents ? "正在加载更多..." : (hasMoreConstituents ? "上拉自动加载更多" : "已加载全部成分股")
        st.addArrangedSubview(footerLbl)
        bottomBodyStack.addArrangedSubview(card)
    }

    // MARK: - Tab 5: 资讯（复用统一通透卡片，点击打开网页）

    private func renderNewsTab() {
        newsTabView.onOpenURL = { [weak self] _, urlStr in
            guard let self, let url = URL(string: urlStr) else { return }
            let sf = SFSafariViewController(url: url)
            sf.preferredControlTintColor = AppTheme.primaryColor
            self.present(sf, animated: true)
        }
        newsTabView.onLoadMore = { [weak self] in
            guard let self else { return }
            self.newsPage += 1
            self.fetchNews(page: self.newsPage)
        }
        bottomBodyStack.addArrangedSubview(newsTabView)
    }

    // MARK: - 底部悬浮毛玻璃栏

    private func setupBottomBar() {
        bottomBar.backgroundColor = .clear
        bottomBar.layer.cornerRadius = 30
        bottomBar.layer.shadowColor = UIColor.black.cgColor
        bottomBar.layer.shadowOpacity = 0.12
        bottomBar.layer.shadowRadius = 14
        bottomBar.layer.shadowOffset = CGSize(width: 0, height: 4)
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        blur.layer.cornerRadius = 30
        blur.clipsToBounds = true
        blur.layer.borderWidth = 0.5
        blur.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        blur.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(blur)

        let discBtn = makeBottomIconButton(title: "讨论区", systemImage: "bubble.left.and.text.bubble.right") { [weak self] in
            self?.openIndexDiscussion()
        }
        discussionRedDot.backgroundColor = .systemRed
        discussionRedDot.layer.cornerRadius = 3.5
        discussionRedDot.isHidden = true
        discussionRedDot.translatesAutoresizingMaskIntoConstraints = false
        discBtn.addSubview(discussionRedDot)
        NSLayoutConstraint.activate([
            discussionRedDot.topAnchor.constraint(equalTo: discBtn.topAnchor, constant: 2),
            discussionRedDot.trailingAnchor.constraint(equalTo: discBtn.trailingAnchor, constant: -6),
            discussionRedDot.widthAnchor.constraint(equalToConstant: 7),
            discussionRedDot.heightAnchor.constraint(equalToConstant: 7),
        ])

        watchBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        watchBtn.setTitleColor(.white, for: .normal)
        watchBtn.backgroundColor = AppTheme.primaryColor
        watchBtn.layer.cornerRadius = 20
        watchBtn.heightAnchor.constraint(equalToConstant: 40).isActive = true
        watchBtn.addTarget(self, action: #selector(toggleWatch), for: .touchUpInside)

        let alertBtn = makeBottomIconButton(title: "提醒", systemImage: "bell") { [weak self] in
            guard let self else { return }
            let vc = MarketStockAlertSheetViewController(quote: self.quote)
            self.navigationController?.pushViewController(vc, animated: true)
        }
        let refreshBtn = makeBottomIconButton(title: "刷新", systemImage: "arrow.clockwise") { [weak self] in
            self?.refreshAllData()
        }

        let barStack = UIStackView(arrangedSubviews: [discBtn, watchBtn, alertBtn, refreshBtn])
        barStack.axis = .horizontal
        barStack.alignment = .center
        barStack.spacing = 10
        barStack.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(barStack)

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            bottomBar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -4),
            bottomBar.heightAnchor.constraint(equalToConstant: 60),
            blur.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            blur.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            blur.bottomAnchor.constraint(equalTo: bottomBar.bottomAnchor),
            barStack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 14),
            barStack.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -14),
            barStack.centerYAnchor.constraint(equalTo: bottomBar.centerYAnchor),
        ])
    }

    private func makeBottomIconButton(title: String, systemImage: String, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        var cfg = UIButton.Configuration.plain()
        cfg.image = UIImage(systemName: systemImage, withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .regular))
        cfg.title = title
        cfg.imagePlacement = .top
        cfg.imagePadding = 3
        cfg.contentInsets = .zero
        cfg.baseForegroundColor = .secondaryLabel
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { inc in
            var out = inc
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        b.configuration = cfg
        b.widthAnchor.constraint(equalToConstant: 44).isActive = true
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    // MARK: - 行视图构造辅助

    private func makeRelatedFundRow(_ item: OverseasRelatedFundItem, insideGroupCard: Bool = false) -> UIView {
        let box = UIControl()
        box.addAction(UIAction { [weak self] _ in self?.openRelatedFundDetail(item) }, for: .touchUpInside)

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 6
        st.isUserInteractionEnabled = false
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor, constant: 2),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -2),
        ])

        let nameLbl = UILabel()
        let titleAttr = NSMutableAttributedString(string: item.name + " ", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .bold), .foregroundColor: UIColor.label])
        titleAttr.append(NSAttributedString(string: item.displayCode, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular), .foregroundColor: UIColor.secondaryLabel]))
        nameLbl.attributedText = titleAttr
        nameLbl.lineBreakMode = .byTruncatingTail

        let isWatched = item.category == .etf
            ? MarketStore.shared.isWatched(item.id)
            : MarketStore.shared.isWatched("fund_\(item.id)")
        let watchToggle = CNMarketUI.makeWatchToggleButton(isWatched: isWatched) { [weak self] in
            self?.toggleRelatedFundWatch(item)
        }

        let topRow = UIStackView(arrangedSubviews: [nameLbl, watchToggle, UIView()])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 6

        // 让 watchToggle 独立响应点击，放在 box 上层
        let rowHost = UIView()
        rowHost.translatesAutoresizingMaskIntoConstraints = false
        rowHost.heightAnchor.constraint(equalToConstant: 20).isActive = true
        st.addArrangedSubview(rowHost)

        // 标签行
        let rTag = CNMarketUI.makeBadge(item.riskLevel, bg: UIColor.systemOrange.withAlphaComponent(0.12), fg: .systemOrange)
        let tTag = CNMarketUI.makeBadge(item.fundType.rawValue, bg: AppTheme.primaryColor.withAlphaComponent(0.12), fg: AppTheme.primaryColor)
        let tagRow = UIStackView(arrangedSubviews: [rTag, tTag, UIView()])
        tagRow.axis = .horizontal
        tagRow.spacing = 6
        st.addArrangedSubview(tagRow)
        st.setCustomSpacing(11, after: tagRow)

        // 浅灰指标条（在外层包卡模式下透明无缝融入；在列表页下使用浅灰底块）
        let metricBar = UIView()
        metricBar.backgroundColor = insideGroupCard ? .clear : UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.06)
                : UIColor(red: 0.952, green: 0.958, blue: 0.97, alpha: 0.88)
        }
        metricBar.layer.cornerRadius = insideGroupCard ? 0 : 9
        let mGrid = UIStackView()
        mGrid.axis = .horizontal
        mGrid.distribution = .fillEqually
        mGrid.translatesAutoresizingMaskIntoConstraints = false
        metricBar.addSubview(mGrid)
        NSLayoutConstraint.activate([
            mGrid.topAnchor.constraint(equalTo: metricBar.topAnchor, constant: insideGroupCard ? 4 : 10),
            mGrid.bottomAnchor.constraint(equalTo: metricBar.bottomAnchor, constant: insideGroupCard ? 2 : -10),
            mGrid.leadingAnchor.constraint(equalTo: metricBar.leadingAnchor, constant: insideGroupCard ? 0 : 10),
            mGrid.trailingAnchor.constraint(equalTo: metricBar.trailingAnchor, constant: insideGroupCard ? 0 : -10),
        ])
        let pctStr = item.changePct.map { MarketTheme.formatPercent($0) } ?? "--"
        let pctCol = item.changePct.map { MarketTheme.changeColor(for: $0) } ?? .secondaryLabel
        mGrid.addArrangedSubview(makeMetricCol(item.category == .etf ? "日涨跌幅" : "近一年涨跌幅", pctStr, pctCol, align: .left))
        mGrid.addArrangedSubview(makeMetricCol("跟踪误差 ⓘ", String(format: "%.2f%%", item.trackingError), .label, align: .center))
        mGrid.addArrangedSubview(makeMetricCol("基金规模", String(format: "%.2f亿", item.scaleYi), .label, align: .right))
        st.addArrangedSubview(metricBar)

        // 将可交互的名称行与跟踪误差按钮放在顶层
        topRow.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(topRow)
        let errInfoTap = UIButton(type: .system)
        errInfoTap.translatesAutoresizingMaskIntoConstraints = false
        errInfoTap.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            CNMarketUI.presentInfoModal(
                from: self,
                title: "跟踪误差",
                message: "衡量指数基金跟踪标的指数的偏离情况，数值越小，代表偏离度误差越小、基金对指数的跟踪越接近。此处为近一年年化跟踪误差，适用于被动跟踪型指数基金。"
            )
        }, for: .touchUpInside)
        box.addSubview(errInfoTap)

        NSLayoutConstraint.activate([
            topRow.topAnchor.constraint(equalTo: rowHost.topAnchor),
            topRow.leadingAnchor.constraint(equalTo: rowHost.leadingAnchor),
            topRow.trailingAnchor.constraint(equalTo: rowHost.trailingAnchor),
            topRow.bottomAnchor.constraint(equalTo: rowHost.bottomAnchor),

            errInfoTap.centerXAnchor.constraint(equalTo: metricBar.centerXAnchor),
            errInfoTap.topAnchor.constraint(equalTo: metricBar.topAnchor),
            errInfoTap.widthAnchor.constraint(equalToConstant: 86),
            errInfoTap.heightAnchor.constraint(equalToConstant: 24),
        ])
        return box
    }

    private func makeHotSectorTile(_ sec: MarketSector) -> UIView {
        let up = sec.changePercent >= 0
        let col = MarketTheme.changeColor(for: sec.changePercent)
        let tile = UIControl()
        tile.backgroundColor = col.withAlphaComponent(0.05)
        tile.layer.cornerRadius = 8
        tile.addAction(UIAction { [weak self] _ in
            let vc = CNSectorDetailViewController(sector: sec)
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)

        let nLbl = UILabel()
        nLbl.text = sec.name
        nLbl.font = .systemFont(ofSize: 13.5, weight: .bold)
        nLbl.textColor = .label
        nLbl.lineBreakMode = .byTruncatingTail
        let pLbl = UILabel()
        pLbl.text = MarketTheme.formatPercent(sec.changePercent)
        pLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold)
        pLbl.textColor = col
        let leftSt = UIStackView(arrangedSubviews: [nLbl, pLbl])
        leftSt.axis = .vertical
        leftSt.spacing = 4

        let spark = CNHotSectorMiniSparkView(isUp: up, seed: sec.name.hashValue)
        spark.translatesAutoresizingMaskIntoConstraints = false
        spark.widthAnchor.constraint(equalToConstant: 52).isActive = true
        spark.heightAnchor.constraint(equalToConstant: 34).isActive = true

        let row = UIStackView(arrangedSubviews: [leftSt, spark])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: tile.topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 11),
            row.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -9),
            row.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -10),
        ])
        return tile
    }

    private func makeHotStockTile(_ q: MarketQuote) -> UIView {
        let col = MarketTheme.changeColor(for: q.changePercent)
        let tile = UIControl()
        tile.backgroundColor = col.withAlphaComponent(0.05)
        tile.layer.cornerRadius = 8
        tile.addAction(UIAction { [weak self] _ in
            let vc = MarketStockDetailViewController(quote: q)
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)

        let nLbl = UILabel()
        nLbl.text = q.name
        nLbl.font = .systemFont(ofSize: 13, weight: .bold)
        nLbl.textColor = .label
        let cLbl = UILabel()
        cLbl.text = q.code
        cLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        cLbl.textColor = .secondaryLabel
        let left = UIStackView(arrangedSubviews: [nLbl, cLbl])
        left.axis = .vertical
        left.spacing = 2

        let prLbl = UILabel()
        prLbl.text = String(format: "%.2f", q.price)
        prLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        prLbl.textColor = col
        prLbl.textAlignment = .right
        let pcLbl = UILabel()
        pcLbl.text = MarketTheme.formatPercent(q.changePercent)
        pcLbl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        pcLbl.textColor = col
        pcLbl.textAlignment = .right
        let right = UIStackView(arrangedSubviews: [prLbl, pcLbl])
        right.axis = .vertical
        right.spacing = 2

        let row = UIStackView(arrangedSubviews: [left, right])
        row.axis = .horizontal
        row.alignment = .center
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: tile.topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -10),
            row.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -10),
        ])
        return tile
    }

    private func makeTrendSignalRow(_ sig: CNIndexTrendSignal, isLast: Bool) -> UIView {
        let row = UIView()
        let md = UILabel()
        md.text = sig.dateMonthDay
        md.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        md.textColor = .label
        md.textAlignment = .left
        let yr = UILabel()
        yr.text = sig.year
        yr.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
        yr.textColor = .secondaryLabel
        yr.textAlignment = .left
        let dateCol = UIStackView(arrangedSubviews: [md, yr])
        dateCol.axis = .vertical
        dateCol.spacing = 2
        dateCol.translatesAutoresizingMaskIntoConstraints = false

        // 小号淡灰圆点（不带红绿色）
        let dot = UIView()
        dot.backgroundColor = UIColor.tertiaryLabel.withAlphaComponent(0.65)
        dot.layer.cornerRadius = 3
        dot.translatesAutoresizingMaskIntoConstraints = false

        let line = UIView()
        line.backgroundColor = CNMarketUI.hairlineColor
        line.isHidden = isLast
        line.translatesAutoresizingMaskIntoConstraints = false

        let tLbl = UILabel()
        tLbl.text = sig.title
        tLbl.font = .systemFont(ofSize: 13, weight: .bold)
        tLbl.textColor = sig.isUp ? MarketTheme.upColor : MarketTheme.downColor

        let dLbl = UILabel()
        dLbl.text = sig.summary
        dLbl.font = .systemFont(ofSize: 12)
        dLbl.textColor = .secondaryLabel
        dLbl.numberOfLines = 0

        let contentCol = UIStackView(arrangedSubviews: [tLbl, dLbl])
        contentCol.axis = .vertical
        contentCol.spacing = 4
        contentCol.translatesAutoresizingMaskIntoConstraints = false

        [dateCol, dot, line, contentCol].forEach { row.addSubview($0) }
        NSLayoutConstraint.activate([
            dateCol.topAnchor.constraint(equalTo: row.topAnchor),
            dateCol.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            dateCol.widthAnchor.constraint(equalToConstant: 42),

            dot.topAnchor.constraint(equalTo: row.topAnchor, constant: 5),
            dot.leadingAnchor.constraint(equalTo: dateCol.trailingAnchor, constant: 10),
            dot.widthAnchor.constraint(equalToConstant: 6),
            dot.heightAnchor.constraint(equalToConstant: 6),

            line.topAnchor.constraint(equalTo: dot.bottomAnchor, constant: 4),
            line.centerXAnchor.constraint(equalTo: dot.centerXAnchor),
            line.widthAnchor.constraint(equalToConstant: 1),
            line.bottomAnchor.constraint(equalTo: row.bottomAnchor),

            contentCol.topAnchor.constraint(equalTo: row.topAnchor),
            contentCol.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 10),
            contentCol.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            contentCol.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: isLast ? 0 : -10),
        ])
        return row
    }

    private func makeDiscussionPreviewRow(_ post: FundDiscussionPost) -> UIView {
        let box = UIControl()
        box.addAction(UIAction { [weak self] _ in self?.openIndexDiscussion() }, for: .touchUpInside)
        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 8
        st.isUserInteractionEnabled = false
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor, constant: 6),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -6),
        ])

        // 讨论区单行作者头：头像 + 名称 + 时间 在同一行不换行（无底部点赞/评论/分享栏，无评论区）
        let avatarWrap = UIView()
        avatarWrap.backgroundColor = CNMarketUI.themeTintCardBg
        avatarWrap.layer.cornerRadius = 12
        avatarWrap.clipsToBounds = true
        avatarWrap.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            avatarWrap.widthAnchor.constraint(equalToConstant: 24),
            avatarWrap.heightAnchor.constraint(equalToConstant: 24),
        ])
        let avatarFallback = UILabel()
        avatarFallback.text = String(post.authorName.prefix(1))
        avatarFallback.font = .systemFont(ofSize: 11.5, weight: .bold)
        avatarFallback.textColor = AppTheme.primaryColor
        avatarFallback.textAlignment = .center
        avatarFallback.translatesAutoresizingMaskIntoConstraints = false
        avatarWrap.addSubview(avatarFallback)
        NSLayoutConstraint.activate([
            avatarFallback.topAnchor.constraint(equalTo: avatarWrap.topAnchor),
            avatarFallback.bottomAnchor.constraint(equalTo: avatarWrap.bottomAnchor),
            avatarFallback.leadingAnchor.constraint(equalTo: avatarWrap.leadingAnchor),
            avatarFallback.trailingAnchor.constraint(equalTo: avatarWrap.trailingAnchor),
        ])
        if let avStr = post.authorAvatarURL, let avURL = URL(string: avStr) {
            let avImg = UIImageView()
            avImg.contentMode = .scaleAspectFill
            avImg.clipsToBounds = true
            avImg.translatesAutoresizingMaskIntoConstraints = false
            avatarWrap.addSubview(avImg)
            NSLayoutConstraint.activate([
                avImg.topAnchor.constraint(equalTo: avatarWrap.topAnchor),
                avImg.bottomAnchor.constraint(equalTo: avatarWrap.bottomAnchor),
                avImg.leadingAnchor.constraint(equalTo: avatarWrap.leadingAnchor),
                avImg.trailingAnchor.constraint(equalTo: avatarWrap.trailingAnchor),
            ])
            URLSession.shared.dataTask(with: avURL) { data, _, _ in
                guard let data, let img = UIImage(data: data) else { return }
                DispatchQueue.main.async { avImg.image = img }
            }.resume()
        }

        let nameLbl = UILabel()
        nameLbl.text = post.authorName
        nameLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        nameLbl.textColor = .label
        nameLbl.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

        let timeLbl = UILabel()
        timeLbl.text = post.publishTimeText
        timeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        timeLbl.textColor = .tertiaryLabel
        timeLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

        let head = UIStackView(arrangedSubviews: [avatarWrap, nameLbl, timeLbl, UIView()])
        head.axis = .horizontal
        head.alignment = .center
        head.spacing = 7
        st.addArrangedSubview(head)

        if !post.title.isEmpty {
            let titleLbl = UILabel()
            titleLbl.text = post.title
            titleLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
            titleLbl.textColor = .label
            titleLbl.numberOfLines = 2
            st.addArrangedSubview(titleLbl)
        }
        let descText = post.excerpt.isEmpty ? post.title : post.excerpt
        if !descText.isEmpty && descText != post.title {
            let bodyLbl = UILabel()
            bodyLbl.text = descText
            bodyLbl.font = .systemFont(ofSize: 13)
            bodyLbl.textColor = .secondaryLabel
            bodyLbl.numberOfLines = 2
            st.addArrangedSubview(bodyLbl)
        }

        // 图片 / 视频预览（与讨论区一致：视频只显示 1 个占一行；图片最多 3 张，超出在第 3 张叠加 +N）
        let videoURLs = post.imageURLs.filter { u in
            let l = u.lowercased()
            return l.contains(".mp4") || l.contains(".m3u8") || l.contains("video")
        }
        let photoURLs = post.imageURLs.filter { !videoURLs.contains($0) }

        if let firstVideo = videoURLs.first {
            let vidBox = UIView()
            vidBox.backgroundColor = UIColor.black.withAlphaComponent(0.14)
            vidBox.layer.cornerRadius = 10
            vidBox.clipsToBounds = true
            vidBox.heightAnchor.constraint(equalToConstant: 154).isActive = true

            let cover = UIImageView()
            cover.contentMode = .scaleAspectFill
            cover.translatesAutoresizingMaskIntoConstraints = false
            vidBox.addSubview(cover)
            let play = UIImageView(image: UIImage(systemName: "play.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 36)))
            play.tintColor = UIColor.white.withAlphaComponent(0.9)
            play.translatesAutoresizingMaskIntoConstraints = false
            vidBox.addSubview(play)
            NSLayoutConstraint.activate([
                cover.topAnchor.constraint(equalTo: vidBox.topAnchor),
                cover.bottomAnchor.constraint(equalTo: vidBox.bottomAnchor),
                cover.leadingAnchor.constraint(equalTo: vidBox.leadingAnchor),
                cover.trailingAnchor.constraint(equalTo: vidBox.trailingAnchor),
                play.centerXAnchor.constraint(equalTo: vidBox.centerXAnchor),
                play.centerYAnchor.constraint(equalTo: vidBox.centerYAnchor),
            ])
            if let u = URL(string: firstVideo) {
                URLSession.shared.dataTask(with: u) { data, _, _ in
                    guard let data, let img = UIImage(data: data) else { return }
                    DispatchQueue.main.async { cover.image = img }
                }.resume()
            }
            st.addArrangedSubview(vidBox)
        } else if !photoURLs.isEmpty {
            let imgRow = UIStackView()
            imgRow.axis = .horizontal
            imgRow.spacing = 6
            imgRow.distribution = .fillEqually
            imgRow.heightAnchor.constraint(equalToConstant: photoURLs.count == 1 ? 132 : 88).isActive = true

            let shown = Array(photoURLs.prefix(3))
            let extra = photoURLs.count - 3
            for (idx, urlStr) in shown.enumerated() {
                let cell = UIView()
                cell.backgroundColor = CNMarketUI.softMetricBg
                cell.layer.cornerRadius = 8
                cell.clipsToBounds = true
                let iv = UIImageView()
                iv.contentMode = .scaleAspectFill
                iv.translatesAutoresizingMaskIntoConstraints = false
                cell.addSubview(iv)
                NSLayoutConstraint.activate([
                    iv.topAnchor.constraint(equalTo: cell.topAnchor),
                    iv.bottomAnchor.constraint(equalTo: cell.bottomAnchor),
                    iv.leadingAnchor.constraint(equalTo: cell.leadingAnchor),
                    iv.trailingAnchor.constraint(equalTo: cell.trailingAnchor),
                ])
                if let u = URL(string: urlStr) {
                    URLSession.shared.dataTask(with: u) { data, _, _ in
                        guard let data, let img = UIImage(data: data) else { return }
                        DispatchQueue.main.async { iv.image = img }
                    }.resume()
                }
                if idx == 2 && extra > 0 {
                    let mask = UILabel()
                    mask.text = "+\(extra)"
                    mask.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold)
                    mask.textColor = .white
                    mask.textAlignment = .center
                    mask.backgroundColor = UIColor.black.withAlphaComponent(0.48)
                    mask.translatesAutoresizingMaskIntoConstraints = false
                    cell.addSubview(mask)
                    NSLayoutConstraint.activate([
                        mask.topAnchor.constraint(equalTo: cell.topAnchor),
                        mask.bottomAnchor.constraint(equalTo: cell.bottomAnchor),
                        mask.leadingAnchor.constraint(equalTo: cell.leadingAnchor),
                        mask.trailingAnchor.constraint(equalTo: cell.trailingAnchor),
                    ])
                }
                imgRow.addArrangedSubview(cell)
            }
            st.addArrangedSubview(imgRow)
        }
        return box
    }

    private func makeConstituentRow(_ q: MarketQuote) -> UIView {
        let row = UIControl()
        row.addAction(UIAction { [weak self] _ in
            let vc = MarketStockDetailViewController(quote: q)
            vc.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(vc, animated: true)
        }, for: .touchUpInside)

        let n = UILabel()
        n.text = q.name
        n.font = .systemFont(ofSize: 14, weight: .semibold)
        n.textColor = .label
        let c = UILabel()
        c.text = q.code
        c.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        c.textColor = .secondaryLabel
        let left = UIStackView(arrangedSubviews: [n, c])
        left.axis = .vertical
        left.spacing = 2

        let pr = UILabel()
        pr.text = String(format: "%.2f", q.price)
        pr.font = .monospacedDigitSystemFont(ofSize: 14, weight: .semibold)
        pr.textColor = .label
        pr.textAlignment = .right
        pr.widthAnchor.constraint(equalToConstant: 72).isActive = true

        let pc = UILabel()
        pc.text = MarketTheme.formatPercent(q.changePercent)
        pc.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        pc.textColor = MarketTheme.changeColor(for: q.changePercent)
        pc.textAlignment = .right
        pc.widthAnchor.constraint(equalToConstant: 78).isActive = true

        let st = UIStackView(arrangedSubviews: [left, UIView(), pr, pc])
        st.axis = .horizontal
        st.alignment = .center
        st.spacing = 16
        st.isUserInteractionEnabled = false
        st.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: row.topAnchor, constant: 6),
            st.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -6),
        ])
        return row
    }

    // MARK: - 通用样式小工具

    private func makeCardStack(in card: UIView, inset: CGFloat = 14) -> UIStackView {
        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 10
        st.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: card.topAnchor, constant: inset),
            st.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: inset),
            st.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -inset),
            st.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -inset),
        ])
        return st
    }

    private func makeSectionHeader(_ title: String, trailing: String?, trailingColor: UIColor = AppTheme.primaryColor, action: (() -> Void)?) -> UIView {
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 15, weight: .bold)
        t.textColor = .label
        let row = UIStackView(arrangedSubviews: [t, UIView()])
        row.axis = .horizontal
        row.alignment = .center
        if let trailing {
            let b = UIButton(type: .system)
            b.setTitle(trailing, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            b.setTitleColor(action != nil ? trailingColor : .secondaryLabel, for: .normal)
            b.isUserInteractionEnabled = action != nil
            if let action { b.addAction(UIAction { _ in action() }, for: .touchUpInside) }
            row.addArrangedSubview(b)
        }
        return row
    }

    private func makeSectionHeaderWithInfo(_ title: String, onInfo: @escaping () -> Void) -> UIView {
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 15, weight: .bold)
        t.textColor = .label
        let b = UIButton(type: .system)
        b.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13)), for: .normal)
        b.tintColor = AppTheme.primaryColor
        b.addAction(UIAction { _ in onInfo() }, for: .touchUpInside)
        let row = UIStackView(arrangedSubviews: [t, b, UIView()])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        return row
    }

    private func makeFlow4SummaryBar(summary: CNCapitalSummary) -> UIView {
        let box = UIView()
        box.backgroundColor = CNMarketUI.softMetricBg
        box.layer.cornerRadius = 10

        func makeCompactFlowCell(_ title: String, _ val: Double) -> UIView {
            let t = UILabel()
            t.text = title
            t.font = .systemFont(ofSize: 10.5)
            t.textColor = .secondaryLabel
            t.textAlignment = .center
            let v = UILabel()
            v.text = String(format: "%+.2f亿", val)
            v.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            v.textColor = MarketTheme.changeColor(for: val)
            v.textAlignment = .center
            v.numberOfLines = 1
            v.lineBreakMode = .byClipping
            v.adjustsFontSizeToFitWidth = true
            v.minimumScaleFactor = 0.7
            let st = UIStackView(arrangedSubviews: [t, v])
            st.axis = .vertical
            st.spacing = 4
            return st
        }

        let grid = UIStackView(arrangedSubviews: [
            makeCompactFlowCell("3日净流入", summary.flow3Yi),
            makeCompactFlowCell("5日净流入", summary.flow5Yi),
            makeCompactFlowCell("10日净流入", summary.flow10Yi),
            makeCompactFlowCell("20日净流入", summary.flow20Yi),
        ])
        grid.axis = .horizontal
        grid.distribution = .fillEqually
        grid.spacing = 4
        grid.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: box.topAnchor, constant: 9),
            grid.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -9),
            grid.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 6),
            grid.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -6),
        ])
        return box
    }

    private func makeMarketFlowSummaryBox(rows: [(String, String, Double, String?, Double?)]) -> UIView {
        let box = UIView()
        box.backgroundColor = CNMarketUI.softMetricBg
        box.layer.cornerRadius = 10
        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 8
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
            st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
        ])

        for r in rows {
            // 高对比度「沪市」「全市场」徽章
            let badge = CNMarketUI.makeBadge(
                r.0,
                bg: AppTheme.primaryColor.withAlphaComponent(0.14),
                fg: AppTheme.primaryColor,
                border: AppTheme.primaryColor.withAlphaComponent(0.32)
            )
            let leftLbl = UILabel()
            let lAttr = NSMutableAttributedString(string: "\(r.1) ", attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel])
            lAttr.append(NSAttributedString(string: String(format: "%+.2f", r.2), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold), .foregroundColor: MarketTheme.changeColor(for: r.2)]))
            leftLbl.attributedText = lAttr

            let line = UIStackView(arrangedSubviews: [badge, leftLbl, UIView()])
            line.axis = .horizontal
            line.alignment = .center
            line.spacing = 6
            if let rt = r.3, let rv = r.4 {
                let rightLbl = UILabel()
                let rAttr = NSMutableAttributedString(string: "\(rt) ", attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel])
                rAttr.append(NSAttributedString(string: String(format: "%+.2f", rv), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold), .foregroundColor: MarketTheme.changeColor(for: rv)]))
                rightLbl.attributedText = rAttr
                line.addArrangedSubview(rightLbl)
            }
            st.addArrangedSubview(line)
        }
        return box
    }

    private func makeMetricCol(_ title: String, _ value: String, _ col: UIColor, align: NSTextAlignment) -> UIView {
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11)
        t.textColor = .secondaryLabel
        t.textAlignment = align
        let v = UILabel()
        v.text = value
        v.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .bold)
        v.textColor = col
        v.textAlignment = align
        let st = UIStackView(arrangedSubviews: [t, v])
        st.axis = .vertical
        st.spacing = 5
        return st
    }

    private func make3ColRow(_ c1: String, _ c2: String, _ c3: String, isHeader: Bool, rightColor: UIColor) -> UIView {
        let l1 = UILabel()
        l1.text = c1
        l1.font = .systemFont(ofSize: isHeader ? 11 : 12.5, weight: isHeader ? .regular : .medium)
        l1.textColor = isHeader ? .secondaryLabel : .label
        let l2 = UILabel()
        l2.text = c2
        l2.font = .monospacedDigitSystemFont(ofSize: isHeader ? 11 : 12.5, weight: isHeader ? .regular : .semibold)
        l2.textColor = isHeader ? .secondaryLabel : .label
        l2.textAlignment = .center
        let l3 = UILabel()
        l3.text = c3
        l3.font = .monospacedDigitSystemFont(ofSize: isHeader ? 11 : 12.5, weight: isHeader ? .regular : .bold)
        l3.textColor = rightColor
        l3.textAlignment = .right
        let st = UIStackView(arrangedSubviews: [l1, l2, l3])
        st.axis = .horizontal
        st.distribution = .fillEqually
        return st
    }

    private func makePeriodChip(title: String, active: Bool, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 11.5, weight: active ? .semibold : .regular)
        b.setTitleColor(active ? AppTheme.primaryColor : .secondaryLabel, for: .normal)
        b.backgroundColor = active ? AppTheme.primaryColor.withAlphaComponent(0.12) : .clear
        b.layer.cornerRadius = 5
        b.applyContentInsets(UIEdgeInsets(top: 3, left: 7, bottom: 3, right: 7))
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    private func makeModeToggleBtn(_ title: String, active: Bool, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 11, weight: active ? .semibold : .regular)
        b.setTitleColor(active ? .white : .secondaryLabel, for: .normal)
        b.backgroundColor = active ? AppTheme.primaryColor : .clear
        b.layer.cornerRadius = 5
        b.applyContentInsets(UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8))
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }

    // MARK: - 交互与弹窗

    private func presentMinutePeriodDropdown() {
        dismissMinuteDropdown()
        guard let anchor = minuteAnchorButton else { return }
        let anchorFrame = anchor.convert(anchor.bounds, to: view)

        let overlay = UIControl(frame: view.bounds)
        overlay.backgroundColor = .clear
        overlay.addAction(UIAction { [weak self] _ in self?.dismissMinuteDropdown() }, for: .touchUpInside)

        let menuW: CGFloat = 88
        let items = ["1分", "5分", "15分", "30分", "60分"]
        let rowH: CGFloat = 38
        let menuH = CGFloat(items.count) * rowH + 8
        let menuX = max(14, min(view.bounds.width - menuW - 14, anchorFrame.midX - menuW * 0.5))
        let menuY = anchorFrame.maxY + 6

        let card = UIView(frame: CGRect(x: menuX, y: menuY, width: menuW, height: menuH))
        card.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.14, green: 0.15, blue: 0.19, alpha: 0.96)
                : UIColor.white.withAlphaComponent(0.96)
        }
        card.layer.cornerRadius = 12
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.12
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)

        let st = UIStackView()
        st.axis = .vertical
        st.distribution = .fillEqually
        st.frame = CGRect(x: 0, y: 4, width: menuW, height: menuH - 8)
        for p in items {
            let b = UIButton(type: .system)
            let on = (p == selectedKlinePeriod)
            b.setTitle(p, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .bold : .regular)
            b.setTitleColor(on ? AppTheme.primaryColor : .label, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.dismissMinuteDropdown()
                self.selectedKlinePeriod = p
                self.renderUpperChartBody()
                self.fetchCandlesForCurrentPeriod()
            }, for: .touchUpInside)
            st.addArrangedSubview(b)
        }
        card.addSubview(st)
        overlay.addSubview(card)
        view.addSubview(overlay)
        minuteDropdownOverlay = overlay

        card.alpha = 0
        card.transform = CGAffineTransform(translationX: 0, y: -6).scaledBy(x: 0.96, y: 0.96)
        UIView.animate(withDuration: 0.18) {
            card.alpha = 1
            card.transform = .identity
        }
    }

    private func dismissMinuteDropdown() {
        minuteDropdownOverlay?.removeFromSuperview()
        minuteDropdownOverlay = nil
    }

    private func presentReportPeriodDropdown() {
        dismissMinuteDropdown()
        guard let anchor = reportPeriodAnchorButton else { return }
        let anchorFrame = anchor.convert(anchor.bounds, to: view)

        let overlay = UIControl(frame: view.bounds)
        overlay.backgroundColor = .clear
        overlay.addAction(UIAction { [weak self] _ in self?.dismissMinuteDropdown() }, for: .touchUpInside)

        let menuW: CGFloat = 96
        let items = ["全部", "年度", "半年", "一季度", "三季度"]
        let rowH: CGFloat = 38
        let menuH = CGFloat(items.count) * rowH + 8
        let menuX = max(14, min(view.bounds.width - menuW - 14, anchorFrame.maxX - menuW))
        let menuY = anchorFrame.maxY + 6

        let card = UIView(frame: CGRect(x: menuX, y: menuY, width: menuW, height: menuH))
        card.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.14, green: 0.15, blue: 0.19, alpha: 0.96)
                : UIColor.white.withAlphaComponent(0.96)
        }
        card.layer.cornerRadius = 12
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.12
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)

        let st = UIStackView()
        st.axis = .vertical
        st.distribution = .fillEqually
        st.frame = CGRect(x: 0, y: 4, width: menuW, height: menuH - 8)
        let isROE = (analysisSubIndex == 1)
        let currentSel = isROE ? selectedROEPeriod : selectedProfitPeriod
        for p in items {
            let b = UIButton(type: .system)
            let on = (p == currentSel)
            b.setTitle(p, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .bold : .regular)
            b.setTitleColor(on ? AppTheme.primaryColor : .label, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.dismissMinuteDropdown()
                if isROE {
                    self.selectedROEPeriod = p
                } else {
                    self.selectedProfitPeriod = p
                }
                self.renderUpperChartBody()
            }, for: .touchUpInside)
            st.addArrangedSubview(b)
        }
        card.addSubview(st)
        overlay.addSubview(card)
        view.addSubview(overlay)
        minuteDropdownOverlay = overlay

        card.alpha = 0
        card.transform = CGAffineTransform(translationX: 0, y: -6).scaledBy(x: 0.96, y: 0.96)
        UIView.animate(withDuration: 0.18) {
            card.alpha = 1
            card.transform = .identity
        }
    }

    private func presentRelatedTypeFilterDropdown() {
        dismissMinuteDropdown()
        guard let anchor = relatedTypeAnchorButton else { return }
        let anchorFrame = anchor.convert(anchor.bounds, to: view)

        let overlay = UIControl(frame: view.bounds)
        overlay.backgroundColor = .clear
        overlay.addAction(UIAction { [weak self] _ in self?.dismissMinuteDropdown() }, for: .touchUpInside)

        let items = OverseasRelatedFundTypeFilter.allCases
        let menuW: CGFloat = 112
        let rowH: CGFloat = 38
        let menuH = CGFloat(items.count) * rowH + 8
        let menuX = max(14, min(view.bounds.width - menuW - 14, anchorFrame.minX))
        let menuY = anchorFrame.maxY + 6

        let card = UIView(frame: CGRect(x: menuX, y: menuY, width: menuW, height: menuH))
        card.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.14, green: 0.15, blue: 0.19, alpha: 0.96)
                : UIColor.white.withAlphaComponent(0.96)
        }
        card.layer.cornerRadius = 12
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.12
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)

        let st = UIStackView()
        st.axis = .vertical
        st.distribution = .fillEqually
        st.frame = CGRect(x: 0, y: 4, width: menuW, height: menuH - 8)
        for f in items {
            let b = UIButton(type: .system)
            let on = (f == relatedTypeFilter)
            b.setTitle(f.rawValue, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .bold : .regular)
            b.setTitleColor(on ? AppTheme.primaryColor : .label, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.dismissMinuteDropdown()
                self.relatedTypeFilter = f
                self.renderBottomTabBody()
            }, for: .touchUpInside)
            st.addArrangedSubview(b)
        }
        card.addSubview(st)
        overlay.addSubview(card)
        view.addSubview(overlay)
        minuteDropdownOverlay = overlay

        card.alpha = 0
        card.transform = CGAffineTransform(translationX: 0, y: -6).scaledBy(x: 0.96, y: 0.96)
        UIView.animate(withDuration: 0.18) {
            card.alpha = 1
            card.transform = .identity
        }
    }

    private func toggleRelatedSort(_ field: OverseasRelatedFundSortField) {
        if relatedSortField == field {
            relatedSortDir.toggle()
        } else {
            relatedSortField = field
            relatedSortDir = .desc
        }
        renderBottomTabBody()
    }

    private func toggleConstituentsSort(fid: String) {
        if constituentsSortFid == fid {
            constituentsAscending.toggle()
        } else {
            constituentsSortFid = fid
            constituentsAscending = false
        }
        constituentsPage = 1
        fetchConstituents(append: false)
    }

    private func toggleRelatedFundWatch(_ item: OverseasRelatedFundItem) {
        if item.category == .etf {
            let q = makeQuoteForRelatedItem(item)
            MarketStore.shared.toggleWatch(q)
        } else {
            let q = makeQuoteForRelatedItem(item)
            MarketStore.shared.toggleWatch(q)
        }
        renderBottomTabBody()
    }

    private func openRelatedFundDetail(_ item: OverseasRelatedFundItem) {
        let q = makeQuoteForRelatedItem(item)
        if item.category == .etf {
            let vc = MarketStockDetailViewController(quote: q)
            vc.hidesBottomBarWhenPushed = true
            navigationController?.pushViewController(vc, animated: true)
        } else {
            let vc = MarketFundDetailViewController(quote: q)
            vc.hidesBottomBarWhenPushed = true
            navigationController?.pushViewController(vc, animated: true)
        }
    }

    private func makeQuoteForRelatedItem(_ item: OverseasRelatedFundItem) -> MarketQuote {
        if item.category == .etf {
            let isSH = item.id.hasPrefix("sh")
            return MarketQuote(
                id: item.id,
                code: item.id.filter(\.isNumber),
                name: item.name,
                shortName: item.name,
                kind: .stock,
                region: isSH ? .cnSH : .cnSZ,
                price: item.nav, prevClose: item.nav, open: item.nav, high: item.nav, low: item.nav,
                change: 0, changePercent: item.changePct ?? 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: String(format: "%.2f亿", item.scaleYi)
            )
        } else {
            return MarketQuote(
                id: "fund_\(item.id)",
                code: item.id,
                name: item.name,
                shortName: item.name,
                kind: .fund,
                region: .fund,
                price: item.nav, prevClose: item.nav, open: item.nav, high: item.nav, low: item.nav,
                change: 0, changePercent: item.changePct ?? 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: String(format: "%.2f亿", item.scaleYi)
            )
        }
    }

    @objc private func openIndexDiscussion() {
        if let latest = latestDiscussionPostId {
            FundDiscussionReadStore.shared.markSeen(fundCode: quote.code, latestPostId: latest)
            discussionRedDot.isHidden = true
        }
        let vc = MarketFundDiscussionViewController(
            etfQuote: quote,
            initialCandles: intradayCandles,
            initialPrevClose: intradayPrevClose > 0 ? intradayPrevClose : quote.prevClose
        )
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func toggleWatch() {
        MarketStore.shared.toggleWatch(quote)
        updateWatchButtonState()
    }

    @objc private func handleStoreChanged() {
        updateWatchButtonState()
        renderBottomTabBody()
    }

    private func updateWatchButtonState() {
        let on = MarketStore.shared.isWatched(quote.id)
        watchBtn.setTitle(on ? "✓ 已自选" : "+ 加自选", for: .normal)
    }

    @objc private func openSearch() {
        let vc = MarketSearchViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openShare() {
        MarketShareCardSheetViewController.present(
            from: self,
            payload: .stock(quote: quote, points: intradayCandles.map(\.close)),
            customPosterImage: renderIndexFullPoster()
        )
    }

    private func renderIndexFullPoster() -> UIImage? {
        view.layoutIfNeeded()
        let pageW = max(scrollView.bounds.width, view.bounds.width)
        guard pageW > 40 else { return nil }
        let headerH: CGFloat = 52
        let contentH = contentStack.bounds.height
        let footerH: CGFloat = 44
        let totalH = headerH + contentH + footerH
        let format = UIGraphicsImageRendererFormat()
        format.scale = totalH > 3200 ? 2.0 : 3.0
        format.opaque = true
        let isDark = traitCollection.userInterfaceStyle == .dark
        return UIGraphicsImageRenderer(size: CGSize(width: pageW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext
            let fallback = isDark ? UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1) : UIColor(red: 0.93, green: 0.96, blue: 0.99, alpha: 1)
            skyBackdropView.renderForLongPoster(in: cg, width: pageW, totalHeight: totalH, fallbackBottomColor: fallback)

            let titleStr = "\(quote.name) \(quote.code)" as NSString
            let tAttr: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 17, weight: .bold), .foregroundColor: UIColor.label.resolvedColor(with: traitCollection)]
            let tSz = titleStr.size(withAttributes: tAttr)
            titleStr.draw(at: CGPoint(x: (pageW - tSz.width) * 0.5, y: 16), withAttributes: tAttr)

            cg.saveGState()
            cg.translateBy(x: 12, y: headerH)
            contentStack.layer.render(in: cg)
            cg.restoreGState()

            let footY = totalH - 30
            let footCol = (isDark ? UIColor.white : UIColor.black).withAlphaComponent(0.42)
            ("知行 · \(quote.name) (\(quote.code))" as NSString).draw(at: CGPoint(x: 16, y: footY), withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: footCol])
        }
    }

    // MARK: - 网络数据拉取

    private func refreshAllData() {
        fetchIntraday()
        fetchPankou()
        MarketService.shared.fetchCNIndexBreadth { [weak self] map in
            guard let self, let b = map[self.quote.id] else { return }
            self.indexBreadth = b
            self.updateHeroQuoteUI()
        }
        fetchMovements()
        if isTrendChartMode {
            fetchTrendSeriesForCurrentPeriod()
        } else if currentChartPeriod() != .min {
            fetchCandlesForCurrentPeriod()
        }
        CNIndexDetailService.shared.fetchCapitalSummary(secId: quote.cnEastmoneySecId) { [weak self] sum in
            self?.capitalSummary = sum
            self?.renderBottomTabBody()
        }
        fetchConstituents(append: false)
        fetchRelatedFundLiveQuotes()
        fetchHotSectors()
        fetchDiscussionPreview()
        fetchNews(page: 1)
    }

    private func fetchPankou() {
        StockDetailService.shared.fetchPankouDetail(for: quote) { [weak self] pk in
            guard let self else { return }
            self.pankouDetail = pk
            if pk.high > 0 { self.quote.high = pk.high }
            if pk.low > 0 { self.quote.low = pk.low }
            if pk.open > 0 { self.quote.open = pk.open }
            if pk.prevClose > 0 { self.quote.prevClose = pk.prevClose }
            if !pk.volumeText.isEmpty, pk.volumeText != "--" { self.quote.volumeText = pk.volumeText }
            self.updateHeroQuoteUI()
        }
    }

    private func fetchMovements() {
        MarketService.shared.fetchLiveSectorMovements { [weak self] events in
            guard let self else { return }
            self.movementEvents = events
            if self.upperTab == .movement {
                self.renderUpperChartBody()
            }
        }
    }

    private func fetchCandlesForCurrentPeriod() {
        let period = currentChartPeriod()
        if period == .min {
            fetchIntraday()
            return
        }
        StockDetailService.shared.fetchChartCandles(for: quote, period: period) { [weak self] candles in
            guard let self, self.currentChartPeriod() == period else { return }
            self.activeKlineCandles = candles
            if self.upperTab == .quote && !self.isTrendChartMode {
                let targetVis = (period == .year || period == .quarter) ? min(48, max(12, candles.count)) : 48
                self.mainChartView.visibleCandleCount = targetVis
                self.subChartView.visibleCandleCount = targetVis
                self.mainChartView.period = period
                self.mainChartView.candles = candles
                self.subChartView.isIntradayMin = period.isIntraday
                self.subChartView.candles = candles
                self.subChartView.visibleRange = self.mainChartView.currentVisibleRange
            }
        }
    }

    private func fetchTrendSeriesForCurrentPeriod() {
        let selected = selectedTrendPeriod
        if selected == "实时" {
            let base = intradayPrevClose > 0 ? intradayPrevClose : max(0.01, intradayCandles.first?.close ?? quote.prevClose)
            trendDates = intradayCandles.map { $0.date.split(separator: " ").last.map(String.init) ?? $0.date }
            trendValues = intradayCandles.map { ($0.close - base) / base * 100.0 }
            if upperTab == .quote && isTrendChartMode {
                trendChartView.isIntraday = true
                trendChartView.dates = trendDates
                trendChartView.primaryValues = trendValues
                updateTrendLegend(pct: trendValues.last ?? quote.changePercent)
            }
            return
        }
        let useWeekly = (selected == "近3年" || selected == "近5年")
        let targetCount: Int = {
            switch selected {
            case "近1月": return 22
            case "近3月": return 66
            case "近6月": return 130
            case "近1年": return 250
            case "近3年": return 156
            case "近5年": return 260
            default: return 22
            }
        }()
        CNIndexDetailService.shared.fetchEastmoneyKLine(
            secId: quote.cnEastmoneySecId,
            period: useWeekly ? .week : .day,
            limit: targetCount
        ) { [weak self] candles in
            guard let self, self.selectedTrendPeriod == selected, let first = candles.first, first.close > 0 else { return }
            let base = first.close
            self.trendDates = candles.map { c in
                c.date.count >= 10 ? String(c.date.dropFirst(5)) : c.date
            }
            self.trendValues = candles.map { ($0.close - base) / base * 100.0 }
            if self.upperTab == .quote && self.isTrendChartMode {
                self.trendChartView.isIntraday = false
                self.trendChartView.dates = self.trendDates
                self.trendChartView.primaryValues = self.trendValues
                self.updateTrendLegend(pct: self.trendValues.last ?? self.quote.changePercent)
            }
        }
    }

    private func fetchIntraday() {
        StockDetailService.shared.fetchIntradaySeries(for: quote, isFiveDay: false) { [weak self] res in
            guard let self, !res.candles.isEmpty else { return }
            self.intradayCandles = res.candles
            if res.prevClose > 0 { self.intradayPrevClose = res.prevClose }
            if let last = res.candles.last, self.intradayPrevClose > 0 {
                let chg = last.close - self.intradayPrevClose
                let pct = chg / self.intradayPrevClose * 100.0
                self.quote.price = last.close
                self.quote.change = chg
                self.quote.changePercent = pct
                self.skyBackdropView.setMood(MarketSkyMood.mood(forChangePercent: pct))
                self.updateHeroQuoteUI()
            }
            if self.upperTab != .analysis {
                if self.upperTab == .quote && self.isTrendChartMode && self.selectedTrendPeriod == "实时" {
                    self.fetchTrendSeriesForCurrentPeriod()
                } else {
                    self.renderUpperChartBody()
                }
            }
        }
    }

    private func fetchConstituents(append: Bool) {
        isLoadingConstituents = true
        let fs = CNIndexDetailService.constituentsFSParam(for: quote)
        CNIndexDetailService.shared.fetchConstituents(
            fsParam: fs,
            page: constituentsPage,
            pageSize: 20,
            fid: constituentsSortFid,
            ascending: constituentsAscending
        ) { [weak self] list in
            guard let self else { return }
            self.isLoadingConstituents = false
            self.hasMoreConstituents = list.count >= 20
            if append {
                self.constituents.append(contentsOf: list)
            } else {
                self.constituents = list
            }
            if self.activeBottomTab == .constituents || self.activeBottomTab == .highlights {
                self.renderBottomTabBody()
            }
        }
    }

    private func fetchRelatedFundLiveQuotes() {
        let etfBaseQuotes: [MarketQuote] = relatedFunds
            .filter { $0.category == .etf }
            .map { item in
                let digits = item.displayCode.filter(\.isNumber)
                let isSH = item.id.lowercased().hasPrefix("sh")
                return MarketQuote(
                    id: item.id, code: digits, name: item.name, shortName: item.name,
                    kind: .stock, region: isSH ? .cnSH : .cnSZ,
                    price: 1, prevClose: 1, open: 1, high: 1, low: 1, change: 0, changePercent: 0,
                    volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
                )
            }
        if !etfBaseQuotes.isEmpty {
            MarketService.shared.fetchLiveQuotes(for: etfBaseQuotes) { [weak self] quotes in
                guard let self else { return }
                let liveMap = Dictionary(uniqueKeysWithValues: quotes.map { ($0.id.lowercased(), $0) })
                for i in self.relatedFunds.indices where self.relatedFunds[i].category == .etf {
                    if let q = liveMap[self.relatedFunds[i].id.lowercased()] {
                        self.relatedFunds[i].changePct = q.changePercent
                    }
                }
                if self.activeBottomTab == .highlights || self.activeBottomTab == .relatedFunds {
                    self.renderBottomTabBody()
                }
            }
        }
    }

    private func fetchHotSectors() {
        MarketService.shared.fetchLiveSectorRanking(category: .all) { [weak self] items in
            guard let self, !items.isEmpty else { return }
            let sorted = items.sorted { $0.changePercent > $1.changePercent }
            self.hotSectors = sorted.prefix(6).map { $0.toMarketSector() }
            if self.activeBottomTab == .highlights { self.renderBottomTabBody() }
        }
    }

    private func fetchDiscussionPreview() {
        FundDiscussionService.shared.fetchPosts(
            fundCode: quote.code,
            fundName: quote.name,
            tab: .recommended,
            managerNames: []
        ) { [weak self] posts in
            guard let self else { return }
            self.discussionPosts = posts
            if let firstId = posts.first?.id {
                self.latestDiscussionPostId = firstId
                let seen = FundDiscussionReadStore.shared.lastSeenPostId(for: self.quote.code)
                self.discussionRedDot.isHidden = (seen == firstId)
            }
            if self.activeBottomTab == .highlights { self.renderBottomTabBody() }
        }
    }

    private func fetchNews(page: Int) {
        StockDetailService.shared.fetchOverseasIndexNews(for: quote, page: page) { [weak self] items, hasMore in
            guard let self else { return }
            if page == 1 {
                self.newsTabView.configure(news: items, hasMore: hasMore)
            } else {
                self.newsTabView.append(news: items, hasMore: hasMore)
            }
        }
    }
}

// MARK: - ETF 实时买卖异动展开示意图（对齐图6：平滑曲线 + 异动/实时买入 + 异动/实时卖出）

private final class CNETFLiveTradeDiagramView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.05)
                : UIColor.white.withAlphaComponent(0.38)
        }
        layer.cornerRadius = 12
        layer.cornerCurve = .continuous
        clipsToBounds = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 120, rect.height > 60 else { return }
        let theme = AppTheme.primaryColor
        let isDark = traitCollection.userInterfaceStyle == .dark

        let buyPt = CGPoint(x: rect.width * 0.31, y: rect.height * 0.78)
        let sellPt = CGPoint(x: rect.width * 0.70, y: rect.height * 0.48)

        // 1. 底部柔和波浪填充曲线
        let wavePath = UIBezierPath()
        wavePath.move(to: CGPoint(x: 0, y: rect.height * 0.84))
        wavePath.addCurve(
            to: buyPt,
            controlPoint1: CGPoint(x: rect.width * 0.12, y: rect.height * 0.76),
            controlPoint2: CGPoint(x: rect.width * 0.22, y: rect.height * 0.82)
        )
        wavePath.addCurve(
            to: sellPt,
            controlPoint1: CGPoint(x: rect.width * 0.47, y: rect.height * 0.76),
            controlPoint2: CGPoint(x: rect.width * 0.55, y: rect.height * 0.50)
        )
        wavePath.addCurve(
            to: CGPoint(x: rect.width, y: rect.height * 0.68),
            controlPoint1: CGPoint(x: rect.width * 0.84, y: rect.height * 0.48),
            controlPoint2: CGPoint(x: rect.width * 0.92, y: rect.height * 0.64)
        )

        let areaPath = wavePath.copy() as! UIBezierPath
        areaPath.addLine(to: CGPoint(x: rect.width, y: rect.height))
        areaPath.addLine(to: CGPoint(x: 0, y: rect.height))
        areaPath.close()

        ctx.saveGState()
        areaPath.addClip()
        let gradCols = [
            theme.withAlphaComponent(isDark ? 0.22 : 0.14).cgColor,
            theme.withAlphaComponent(0.01).cgColor,
        ] as CFArray
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: gradCols, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: rect.height * 0.42), end: CGPoint(x: 0, y: rect.height), options: [])
        }
        ctx.restoreGState()

        // 2. 中间高亮实线（买 -> 卖）
        let activeLine = UIBezierPath()
        activeLine.move(to: buyPt)
        activeLine.addCurve(
            to: sellPt,
            controlPoint1: CGPoint(x: rect.width * 0.47, y: rect.height * 0.76),
            controlPoint2: CGPoint(x: rect.width * 0.55, y: rect.height * 0.50)
        )
        theme.setStroke()
        activeLine.lineWidth = 2.0
        activeLine.lineCapStyle = .round
        activeLine.stroke()

        // 3. 买 / 卖 圆点 + 外光晕 + 上方气泡胶囊
        drawNodeAndBubble(
            in: ctx,
            center: buyPt,
            badgeText: "买",
            leftTag: "异动",
            rightText: "实时买入",
            theme: theme,
            isDark: isDark
        )
        drawNodeAndBubble(
            in: ctx,
            center: sellPt,
            badgeText: "卖",
            leftTag: "异动",
            rightText: "实时卖出",
            theme: theme,
            isDark: isDark
        )
    }

    private func drawNodeAndBubble(
        in ctx: CGContext,
        center: CGPoint,
        badgeText: String,
        leftTag: String,
        rightText: String,
        theme: UIColor,
        isDark: Bool
    ) {
        // 外圈光晕
        ctx.saveGState()
        theme.withAlphaComponent(0.18).setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - 16, y: center.y - 16, width: 32, height: 32)).fill()
        // 实心圆点
        theme.setFill()
        UIBezierPath(ovalIn: CGRect(x: center.x - 10.5, y: center.y - 10.5, width: 21, height: 21)).fill()
        let badgeAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .bold),
            .foregroundColor: UIColor.white,
        ]
        let bStr = badgeText as NSString
        let bSz = bStr.size(withAttributes: badgeAttrs)
        bStr.draw(at: CGPoint(x: center.x - bSz.width / 2, y: center.y - bSz.height / 2), withAttributes: badgeAttrs)
        ctx.restoreGState()

        // 气泡胶囊尺寸
        let pillW: CGFloat = 112
        let pillH: CGFloat = 24
        let pillX = max(8, min(bounds.width - pillW - 8, center.x - pillW / 2))
        let pillY = max(8, center.y - 17 - 6 - pillH)
        let pillRect = CGRect(x: pillX, y: pillY, width: pillW, height: pillH)

        // 气泡底色 + 细描边
        let bubblePath = UIBezierPath(roundedRect: pillRect, cornerRadius: pillH / 2)
        let bubbleBg = isDark ? UIColor.secondarySystemBackground.withAlphaComponent(0.95) : UIColor.white.withAlphaComponent(0.96)
        bubbleBg.setFill()
        bubblePath.fill()

        // 右半侧淡主题色底
        ctx.saveGState()
        bubblePath.addClip()
        let rightRect = CGRect(x: pillRect.minX + 40, y: pillRect.minY, width: pillRect.width - 40, height: pillRect.height)
        theme.withAlphaComponent(isDark ? 0.22 : 0.08).setFill()
        UIRectFill(rightRect)
        ctx.restoreGState()

        theme.withAlphaComponent(0.28).setStroke()
        bubblePath.lineWidth = 0.75
        bubblePath.stroke()

        // 小倒三角指针
        let tri = UIBezierPath()
        tri.move(to: CGPoint(x: center.x - 4, y: pillRect.maxY - 0.5))
        tri.addLine(to: CGPoint(x: center.x + 4, y: pillRect.maxY - 0.5))
        tri.addLine(to: CGPoint(x: center.x, y: pillRect.maxY + 4.5))
        tri.close()
        bubbleBg.setFill()
        tri.fill()

        // 左侧「异动」 + 右侧「实时买入/卖出」文字
        let leftAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: theme,
        ]
        let rightAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold),
            .foregroundColor: UIColor.label,
        ]
        let lNS = leftTag as NSString
        let lSz = lNS.size(withAttributes: leftAttrs)
        lNS.draw(at: CGPoint(x: pillRect.minX + (40 - lSz.width) / 2, y: pillRect.midY - lSz.height / 2), withAttributes: leftAttrs)

        let rNS = rightText as NSString
        let rSz = rNS.size(withAttributes: rightAttrs)
        rNS.draw(at: CGPoint(x: pillRect.minX + 40 + (pillRect.width - 40 - rSz.width) / 2, y: pillRect.midY - rSz.height / 2), withAttributes: rightAttrs)
    }
}

// MARK: - 热门板块迷你走势曲线

private final class CNHotSectorMiniSparkView: UIView {
    private let isUp: Bool
    private let seed: Int

    init(isUp: Bool, seed: Int) {
        self.isUp = isUp
        self.seed = abs(seed)
        super.init(frame: .zero)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 12, rect.height > 8 else { return }
        let col = isUp ? MarketTheme.upColor : MarketTheme.downColor
        let count = 18
        var vals: [CGFloat] = []
        for i in 0 ..< count {
            let t = CGFloat(i) / CGFloat(count - 1)
            let trend = isUp ? (0.22 + 0.68 * pow(t, 0.72)) : (0.78 - 0.62 * pow(t, 0.78))
            let wave = sin(CGFloat(i) * 1.45 + CGFloat(seed % 11)) * 0.08 + cos(CGFloat(i) * 2.3 + CGFloat(seed % 7)) * 0.05
            vals.append(max(0.08, min(0.94, trend + wave)))
        }

        let path = UIBezierPath()
        let fill = UIBezierPath()
        for (i, v) in vals.enumerated() {
            let x = rect.width * CGFloat(i) / CGFloat(count - 1)
            let y = rect.height * (1.0 - v)
            let pt = CGPoint(x: x, y: y)
            if i == 0 {
                path.move(to: pt)
                fill.move(to: CGPoint(x: x, y: rect.height))
                fill.addLine(to: pt)
            } else {
                path.addLine(to: pt)
                fill.addLine(to: pt)
            }
        }
        fill.addLine(to: CGPoint(x: rect.width, y: rect.height))
        fill.close()

        ctx.saveGState()
        fill.addClip()
        let gradCols = [col.withAlphaComponent(0.22).cgColor, col.withAlphaComponent(0.0).cgColor] as CFArray
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: gradCols, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: rect.height), options: [])
        }
        ctx.restoreGState()

        col.setStroke()
        path.lineWidth = 1.15
        path.lineJoinStyle = .round
        path.stroke()
    }
}

// MARK: - 资金 Tab 专用图表（严格对齐图1~图4）

/// 图1：今日资金统计（沪市 + 全市场 双向柱状图：上方红/粉流入，下方绿/浅绿流出 + 顶部数值 + 4项图例）
private final class CNTodayCapitalGroupedBarView: UIView {
    private var shMainIn: Double = 0
    private var shRetailIn: Double = 0
    private var shMainOut: Double = 0
    private var shRetailOut: Double = 0
    private var allMainIn: Double = 0
    private var allRetailIn: Double = 0
    private var allMainOut: Double = 0
    private var allRetailOut: Double = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    func configure(
        shMainIn: Double, shRetailIn: Double, shMainOut: Double, shRetailOut: Double,
        allMainIn: Double, allRetailIn: Double, allMainOut: Double, allRetailOut: Double
    ) {
        self.shMainIn = shMainIn
        self.shRetailIn = shRetailIn
        self.shMainOut = shMainOut
        self.shRetailOut = shRetailOut
        self.allMainIn = allMainIn
        self.allRetailIn = allRetailIn
        self.allMainOut = allMainOut
        self.allRetailOut = allRetailOut
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 120, rect.height > 120 else { return }
        let mainRed = UIColor(red: 0.84, green: 0.24, blue: 0.24, alpha: 1)
        let retailRed = UIColor(red: 0.84, green: 0.24, blue: 0.24, alpha: 0.45)
        let mainGreen = UIColor(red: 0.23, green: 0.58, blue: 0.43, alpha: 1)
        let retailGreen = UIColor(red: 0.23, green: 0.58, blue: 0.43, alpha: 0.42)

        let titleY: CGFloat = 2
        let zeroY = rect.height * 0.50
        let maxBarH = (zeroY - 38)
        let maxVal = max(1, shMainIn, shRetailIn, shMainOut, shRetailOut, allMainIn, allRetailIn, allMainOut, allRetailOut)

        let groups: [(title: String, centerX: CGFloat, mi: Double, ri: Double, mo: Double, ro: Double)] = [
            ("沪市", rect.width * 0.25, shMainIn, shRetailIn, shMainOut, shRetailOut),
            ("全市场", rect.width * 0.75, allMainIn, allRetailIn, allMainOut, allRetailOut),
        ]

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 13, weight: .semibold),
            .foregroundColor: UIColor.label,
        ]
        let valAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]

        let barW: CGFloat = min(20, (rect.width * 0.42) / 5.4)
        let barGap: CGFloat = min(14, barW * 0.65)
        let totalGroupW = barW * 4 + barGap * 3

        for g in groups {
            let tNS = g.title as NSString
            let tSz = tNS.size(withAttributes: titleAttrs)
            tNS.draw(at: CGPoint(x: g.centerX - tSz.width / 2, y: titleY), withAttributes: titleAttrs)

            let startX = g.centerX - totalGroupW / 2
            // 零轴细线
            ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(0.6)
            ctx.move(to: CGPoint(x: startX - 6, y: zeroY))
            ctx.addLine(to: CGPoint(x: startX + totalGroupW + 6, y: zeroY))
            ctx.strokePath()

            let bars: [(val: Double, isUp: Bool, col: UIColor)] = [
                (g.mi, true, mainRed),
                (g.ri, true, retailRed),
                (g.mo, false, mainGreen),
                (g.ro, false, retailGreen),
            ]
            for (i, b) in bars.enumerated() {
                let x = startX + CGFloat(i) * (barW + barGap)
                let h = max(4, CGFloat(b.val / maxVal) * maxBarH)
                let barRect = b.isUp
                    ? CGRect(x: x, y: zeroY - h, width: barW, height: h)
                    : CGRect(x: x, y: zeroY, width: barW, height: h)
                b.col.setFill()
                UIBezierPath(roundedRect: barRect, cornerRadius: 2).fill()

                let vStr = String(format: "%.1f", b.val) as NSString
                let vSz = vStr.size(withAttributes: valAttrs)
                let vy = b.isUp ? (barRect.minY - vSz.height - 3) : (barRect.maxY + 3)
                vStr.draw(at: CGPoint(x: barRect.midX - vSz.width / 2, y: vy), withAttributes: valAttrs)
            }
        }

        // 底部 4 项图例
        CNDrawDotLegend(
            in: rect,
            y: rect.height - 16,
            items: [
                ("主力流入", mainRed),
                ("散户流入", retailRed),
                ("主力流出", mainGreen),
                ("散户流出", retailGreen),
            ]
        )
    }
}

/// 图2：近五日主力资金流向（每日双柱：沪市深色 + 全市场浅色 + 上下数值 + 日期 + 4项图例）
private final class CNFiveDayPairedFlowChartView: UIView {
    var points: [CNDailyFlowPoint] = [] { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !points.isEmpty, rect.width > 120 else { return }
        let shRed = UIColor(red: 0.84, green: 0.24, blue: 0.24, alpha: 1)
        let allRed = UIColor(red: 0.84, green: 0.24, blue: 0.24, alpha: 0.45)
        let shGreen = UIColor(red: 0.23, green: 0.58, blue: 0.43, alpha: 1)
        let allGreen = UIColor(red: 0.23, green: 0.58, blue: 0.43, alpha: 0.42)

        let zeroY = rect.height * 0.42
        let maxUpH = zeroY - 22
        let maxDnH = rect.height - 46 - zeroY - 18
        let maxUp = max(1, points.flatMap { [$0.mainNetYi, $0.allMarketNetYi] }.filter { $0 > 0 }.max() ?? 1)
        let maxDn = max(1, points.flatMap { [$0.mainNetYi, $0.allMarketNetYi] }.filter { $0 < 0 }.map { abs($0) }.max() ?? 1)
        let globalMax = max(maxUp, maxDn)

        // 零轴横线
        ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
        ctx.setLineWidth(0.6)
        ctx.move(to: CGPoint(x: 4, y: zeroY))
        ctx.addLine(to: CGPoint(x: rect.width - 4, y: zeroY))
        ctx.strokePath()

        let valAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.label.withAlphaComponent(0.82),
        ]
        let dateAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]

        let slotW = (rect.width - 8) / CGFloat(points.count)
        let barW: CGFloat = min(16, slotW * 0.28)
        let pairGap: CGFloat = min(10, slotW * 0.14)

        for (i, p) in points.enumerated() {
            let cx = 4 + slotW * (CGFloat(i) + 0.5)
            let leftX = cx - pairGap / 2 - barW
            let rightX = cx + pairGap / 2

            let pair: [(val: Double, x: CGFloat, isAll: Bool)] = [
                (p.mainNetYi, leftX, false),
                (p.allMarketNetYi, rightX, true),
            ]
            for b in pair {
                let isUp = b.val >= 0
                let col: UIColor = isUp ? (b.isAll ? allRed : shRed) : (b.isAll ? allGreen : shGreen)
                let scaleH = isUp ? maxUpH : maxDnH
                let h = max(3, CGFloat(abs(b.val) / globalMax) * scaleH)
                let barRect = isUp
                    ? CGRect(x: b.x, y: zeroY - h, width: barW, height: h)
                    : CGRect(x: b.x, y: zeroY, width: barW, height: h)
                col.setFill()
                UIBezierPath(roundedRect: barRect, cornerRadius: 1.5).fill()

                let vStr = String(format: "%.1f", abs(b.val)) as NSString
                let vSz = vStr.size(withAttributes: valAttrs)
                let vy = isUp ? max(2, barRect.minY - vSz.height - 2) : min(rect.height - 44, barRect.maxY + 2)
                vStr.draw(at: CGPoint(x: barRect.midX - vSz.width / 2, y: vy), withAttributes: valAttrs)
            }

            let dNS = p.date as NSString
            let dSz = dNS.size(withAttributes: dateAttrs)
            dNS.draw(at: CGPoint(x: cx - dSz.width / 2, y: rect.height - 36), withAttributes: dateAttrs)
        }

        CNDrawDotLegend(
            in: rect,
            y: rect.height - 15,
            items: [
                ("沪市净流入", shRed),
                ("全市场净流入", allRed),
                ("沪市净流出", shGreen),
                ("全市场净流出", allGreen),
            ]
        )
    }
}

/// 图3：成交趋势（5档左Y轴虚线网格 + 120日双折线 + 起止日期 + 沪市/全市场图例）
private final class CNTurnoverTrendChartView: UIView {
    var shSeries: [Double] = [] { didSet { setNeedsDisplay() } }
    var allSeries: [Double] = [] { didSet { setNeedsDisplay() } }
    var startDate: String = "2026-07-01" { didSet { setNeedsDisplay() } }
    var endDate: String = "2026-12-31" { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 120 else { return }
        let leftAxisW: CGFloat = 54
        let plot = CGRect(x: leftAxisW, y: 8, width: rect.width - leftAxisW - 4, height: rect.height - 52)
        let maxV = max(100, (allSeries + shSeries).max() ?? 35000)

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        // 5 档 Y 轴 + 水平淡虚线
        ctx.saveGState()
        ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.22).cgColor)
        ctx.setLineWidth(0.5)
        for i in 0 ... 4 {
            let frac = CGFloat(i) / 4.0
            let y = plot.minY + plot.height * frac
            let val = maxV * Double(1.0 - frac)
            let lbl = (i == 4 ? "0" : String(format: "%.2f", val)) as NSString
            let sz = lbl.size(withAttributes: axisAttrs)
            lbl.draw(at: CGPoint(x: leftAxisW - sz.width - 6, y: y - sz.height / 2), withAttributes: axisAttrs)
            ctx.move(to: CGPoint(x: plot.minX, y: y))
            ctx.addLine(to: CGPoint(x: plot.maxX, y: y))
        }
        ctx.strokePath()
        ctx.restoreGState()

        let shCol = UIColor(red: 0.22, green: 0.52, blue: 0.88, alpha: 1)
        let allCol = UIColor(red: 0.84, green: 0.74, blue: 0.44, alpha: 1)

        func drawLine(_ vals: [Double], color: UIColor) {
            guard vals.count >= 2 else { return }
            let path = UIBezierPath()
            for (i, v) in vals.enumerated() {
                let x = plot.minX + plot.width * CGFloat(i) / CGFloat(vals.count - 1)
                let y = plot.maxY - plot.height * CGFloat(max(0, v) / maxV)
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            color.setStroke()
            path.lineWidth = 1.35
            path.lineJoinStyle = .round
            path.stroke()
        }
        drawLine(allSeries, color: allCol)
        drawLine(shSeries, color: shCol)

        // 起止日期
        (startDate as NSString).draw(at: CGPoint(x: plot.minX, y: plot.maxY + 6), withAttributes: axisAttrs)
        let endNS = endDate as NSString
        let endSz = endNS.size(withAttributes: axisAttrs)
        endNS.draw(at: CGPoint(x: plot.maxX - endSz.width, y: plot.maxY + 6), withAttributes: axisAttrs)

        CNDrawDotLegend(in: rect, y: rect.height - 15, items: [("沪市", shCol), ("全市场", allCol)])
    }
}

/// 图4：全市场融资融券余额走势（左右双Y轴：左蓝万亿 / 右金亿 + 5档虚线 + 起止日期 + 双图例）
private final class CNMarginDualAxisChartView: UIView {
    var financingSeries: [Double] = [] { didSet { setNeedsDisplay() } }  // 单位：万亿
    var securitiesSeries: [Double] = [] { didSet { setNeedsDisplay() } } // 单位：亿
    var startDate: String = "2026-07-06" { didSet { setNeedsDisplay() } }
    var endDate: String = "2026-12-30" { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 160 else { return }
        let finCol = UIColor(red: 0.22, green: 0.52, blue: 0.88, alpha: 1)
        let secCol = UIColor(red: 0.84, green: 0.74, blue: 0.44, alpha: 1)

        let leftW: CGFloat = 52
        let rightW: CGFloat = 54
        let plot = CGRect(x: leftW, y: 10, width: rect.width - leftW - rightW, height: rect.height - 54)

        let fMinRaw = financingSeries.min() ?? 2.0
        let fMaxRaw = financingSeries.max() ?? 3.0
        let fPad = max(0.05, (fMaxRaw - fMinRaw) * 0.08)
        let fMin = fMinRaw - fPad
        let fMax = fMaxRaw + fPad

        let sMinRaw = securitiesSeries.min() ?? 180
        let sMaxRaw = securitiesSeries.max() ?? 320
        let sPad = max(5, (sMaxRaw - sMinRaw) * 0.08)
        let sMin = sMinRaw - sPad
        let sMax = sMaxRaw + sPad

        let leftAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: finCol,
        ]
        let rightAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: secCol,
        ]
        let dateAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]

        ctx.saveGState()
        ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.22).cgColor)
        ctx.setLineWidth(0.5)
        ctx.setLineDash(phase: 0, lengths: [2.5, 2.5])
        for i in 0 ... 4 {
            let frac = CGFloat(i) / 4.0
            let y = plot.minY + plot.height * frac
            let fVal = fMax - (fMax - fMin) * Double(frac)
            let sVal = sMax - (sMax - sMin) * Double(frac)

            let lStr = String(format: "%.2f万亿", fVal) as NSString
            let lSz = lStr.size(withAttributes: leftAttrs)
            lStr.draw(at: CGPoint(x: leftW - lSz.width - 5, y: y - lSz.height / 2), withAttributes: leftAttrs)

            let rStr = String(format: "%.2f亿", sVal) as NSString
            let rSz = rStr.size(withAttributes: rightAttrs)
            rStr.draw(at: CGPoint(x: plot.maxX + 5, y: y - rSz.height / 2), withAttributes: rightAttrs)

            ctx.move(to: CGPoint(x: plot.minX, y: y))
            ctx.addLine(to: CGPoint(x: plot.maxX, y: y))
        }
        ctx.strokePath()
        ctx.restoreGState()

        func drawSeries(_ vals: [Double], minV: Double, maxV: Double, color: UIColor) {
            guard vals.count >= 2 else { return }
            let span = max(0.001, maxV - minV)
            let path = UIBezierPath()
            for (i, v) in vals.enumerated() {
                let x = plot.minX + plot.width * CGFloat(i) / CGFloat(vals.count - 1)
                let y = plot.maxY - plot.height * CGFloat((v - minV) / span)
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            color.setStroke()
            path.lineWidth = 1.4
            path.lineJoinStyle = .round
            path.stroke()
        }
        drawSeries(securitiesSeries, minV: sMin, maxV: sMax, color: secCol)
        drawSeries(financingSeries, minV: fMin, maxV: fMax, color: finCol)

        (startDate as NSString).draw(at: CGPoint(x: plot.minX, y: plot.maxY + 6), withAttributes: dateAttrs)
        let endNS = endDate as NSString
        let endSz = endNS.size(withAttributes: dateAttrs)
        endNS.draw(at: CGPoint(x: plot.maxX - endSz.width, y: plot.maxY + 6), withAttributes: dateAttrs)

        CNDrawDotLegend(in: rect, y: rect.height - 15, items: [("融资余额", finCol), ("融券余额", secCol)])
    }
}

/// 居中圆点图例绘制辅助
private func CNDrawDotLegend(in rect: CGRect, y: CGFloat, items: [(String, UIColor)]) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: UIFont.systemFont(ofSize: 10.5, weight: .regular),
        .foregroundColor: UIColor.secondaryLabel,
    ]
    let dotD: CGFloat = 7
    let dotGap: CGFloat = 4
    let itemGap: CGFloat = 14
    let widths = items.map { ($0.0 as NSString).size(withAttributes: attrs).width + dotD + dotGap }
    let totalW = widths.reduce(0, +) + itemGap * CGFloat(max(0, items.count - 1))
    var curX = (rect.width - totalW) / 2
    for (idx, it) in items.enumerated() {
        let dotRect = CGRect(x: curX, y: y + 3, width: dotD, height: dotD)
        it.1.setFill()
        UIBezierPath(ovalIn: dotRect).fill()
        (it.0 as NSString).draw(at: CGPoint(x: curX + dotD + dotGap, y: y), withAttributes: attrs)
        curX += widths[idx] + itemGap
    }
}
