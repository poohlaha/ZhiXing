//
//  MarketFundDesignSystem.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/29.
//

import UIKit

/// 基金模块浅色 / 深色双模式设计 Token 与可复用组件
/// 采用实体分层卡片 + 1px 细描边 + 微渐变方案，后续全局切换液态玻璃时只需替换 `FundCardContainerView` 与 `FundSurfaceTheme` 底层材质。
enum FundSurfaceTheme {
    /// 页面底色（液态玻璃态采用柔雾弥散底色；实体态：浅 #F4F5F9 / 深 #0C0E14）
    static var pageBackground: UIColor {
        UIColor { tc in
            if AppGlassTheme.isEnabled {
                return AppGlassTheme.pageBackgroundColor.resolvedColor(with: tc)
            }
            return tc.userInterfaceStyle == .dark
                ? UIColor(red: 0.047, green: 0.055, blue: 0.078, alpha: 1)
                : UIColor(red: 0.957, green: 0.961, blue: 0.976, alpha: 1)
        }
    }

    /// 卡片实体表面底色（浅：#FFFFFF / 深：#161923）
    static var cardBackground: UIColor {
        UIColor { tc in
            tc.userInterfaceStyle == .dark
                ? UIColor(red: 0.086, green: 0.098, blue: 0.137, alpha: 1)
                : .white
        }
    }

    /// 卡片 1px 细描边（浅：#E8EAF2 / 深：#242938）
    static var cardBorder: UIColor {
        UIColor { tc in
            tc.userInterfaceStyle == .dark
                ? UIColor(red: 0.141, green: 0.161, blue: 0.220, alpha: 1)
                : UIColor(red: 0.910, green: 0.918, blue: 0.949, alpha: 1)
        }
    }

    /// 胶囊 / 筛选槽位 / 浅底标签填充
    static var subtleFill: UIColor {
        UIColor { tc in
            if AppGlassTheme.isEnabled {
                return AppGlassTheme.subtleFillColor().resolvedColor(with: tc)
            }
            return tc.userInterfaceStyle == .dark
                ? UIColor(red: 0.122, green: 0.141, blue: 0.200, alpha: 1)
                : UIColor(red: 0.941, green: 0.949, blue: 0.973, alpha: 1)
        }
    }

    /// 列表内部分隔线
    static var divider: UIColor {
        AppGlassTheme.dividerColor
    }

    /// 动态主题强调色（深色模式下若为默认薰衣草紫自动微提亮，自定义主题色则原样跟随）
    static var accentColor: UIColor {
        UIColor { tc in
            if tc.userInterfaceStyle == .dark, AppTheme.currentPresetId == AppTheme.defaultPresetId {
                return UIColor(red: 0.510, green: 0.443, blue: 0.890, alpha: 1)
            }
            return AppTheme.primaryColor
        }
    }

    static var accentSoftBackground: UIColor {
        UIColor { tc in
            accentColor.resolvedColor(with: tc).withAlphaComponent(tc.userInterfaceStyle == .dark ? 0.20 : 0.12)
        }
    }

    static var accentBorderColor: UIColor {
        UIColor { tc in
            accentColor.resolvedColor(with: tc).withAlphaComponent(tc.userInterfaceStyle == .dark ? 0.48 : 0.30)
        }
    }

    /// 涨跌色（复用全局红涨绿跌 / 绿涨红跌切换）
    static var upColor: UIColor { MarketTheme.upColor }
    static var downColor: UIColor { MarketTheme.downColor }

    static func changeColor(for value: Double) -> UIColor {
        MarketTheme.changeColor(for: value)
    }

    /// 热力板块背景浓度（依据涨跌幅度动态调节）
    static func sectorTileBackground(for percent: Double, maxAbsPercent: Double = 3.5) -> UIColor {
        let strength = max(0.18, min(1.0, abs(percent) / max(0.5, maxAbsPercent)))
        return UIColor { tc in
            let isDark = tc.userInterfaceStyle == .dark
            let base = MarketTheme.changeColor(for: percent).resolvedColor(with: tc)
            if abs(percent) < 0.005 {
                return subtleFill.resolvedColor(with: tc)
            }
            let alpha = isDark ? (0.09 + strength * 0.16) : (0.05 + strength * 0.11)
            return base.withAlphaComponent(alpha)
        }
    }

    static func sectorTileBorder(for percent: Double, maxAbsPercent: Double = 3.5) -> UIColor {
        let strength = max(0.18, min(1.0, abs(percent) / max(0.5, maxAbsPercent)))
        return UIColor { tc in
            let isDark = tc.userInterfaceStyle == .dark
            if abs(percent) < 0.005 {
                return cardBorder.resolvedColor(with: tc)
            }
            let base = MarketTheme.changeColor(for: percent).resolvedColor(with: tc)
            let alpha = isDark ? (0.20 + strength * 0.22) : (0.12 + strength * 0.16)
            return base.withAlphaComponent(alpha)
        }
    }

    /// 排名徽章配色（1=金，2=银/珊瑚，3=铜/琥珀）
    static func rankAccentColor(for rank: Int) -> UIColor {
        switch rank {
        case 1: return UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1) // 金色
        case 2: return UIColor(red: 0.58, green: 0.64, blue: 0.72, alpha: 1) // 银色
        case 3: return UIColor(red: 0.85, green: 0.47, blue: 0.16, alpha: 1) // 铜色
        default: return .secondaryLabel
        }
    }

    /// 热搜序号配色（1=金，2=珊瑚，3=琥珀）
    static func hotSearchRankColor(for rank: Int) -> UIColor {
        switch rank {
        case 1: return UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1)
        case 2: return UIColor(red: 0.94, green: 0.35, blue: 0.38, alpha: 1)
        case 3: return UIColor(red: 0.92, green: 0.56, blue: 0.22, alpha: 1)
        default: return .secondaryLabel
        }
    }

    /// 基金详情页同款「PK」对比图标（带右侧小尖角框）
    static func makePKCompareIcon(size: CGSize = CGSize(width: 20, height: 18), strokeWidth: CGFloat = 1.35) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let strokeColor = UIColor.label
            strokeColor.setStroke()
            let boxW = size.width * 0.725
            let boxH = size.height * 0.833
            let boxX: CGFloat = 1.2
            let boxY = (size.height - boxH) * 0.5
            let rect = CGRect(x: boxX, y: boxY, width: boxW, height: boxH)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 3.0)
            path.lineWidth = strokeWidth
            path.stroke()

            let tip = UIBezierPath()
            let midY = rect.midY
            tip.move(to: CGPoint(x: rect.maxX, y: midY - size.height * 0.13))
            tip.addLine(to: CGPoint(x: size.width - 1.2, y: midY))
            tip.addLine(to: CGPoint(x: rect.maxX, y: midY + size.height * 0.13))
            tip.lineWidth = strokeWidth
            tip.lineJoinStyle = .round
            tip.lineCapStyle = .round
            tip.stroke()

            cg.setFillColor(UIColor.clear.cgColor)
            let fontSize = round(boxH * 0.52 * 2) / 2
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: strokeColor,
            ]
            let txt = "PK" as NSString
            let sz = txt.size(withAttributes: attrs)
            txt.draw(at: CGPoint(x: rect.midX - sz.width / 2, y: rect.midY - sz.height / 2), withAttributes: attrs)
        }.withRenderingMode(.alwaysTemplate)
    }

    /// 统一配置圆角卡片的细描边与浅色微投影
    static func applyCardChrome(
        to layer: CALayer,
        traitCollection: UITraitCollection,
        cornerRadius: CGFloat = 18,
        borderColor: UIColor? = nil,
        borderWidth: CGFloat = 1.0,
        showsShadow: Bool = true
    ) {
        let isDark = traitCollection.userInterfaceStyle == .dark
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        layer.borderWidth = borderWidth
        layer.borderColor = (borderColor ?? cardBorder).resolvedColor(with: traitCollection).cgColor
        if showsShadow && !isDark {
            layer.shadowColor = UIColor(red: 0.10, green: 0.13, blue: 0.22, alpha: 1).cgColor
            layer.shadowOpacity = 0.055
            layer.shadowRadius = 10
            layer.shadowOffset = CGSize(width: 0, height: 3)
            layer.masksToBounds = false
        } else {
            layer.shadowOpacity = 0
            layer.shadowRadius = 0
            layer.shadowOffset = .zero
        }
    }
}

// MARK: - 实体分层卡片容器（预留未来全局玻璃化替换口）

class FundCardContainerView: UIView {
    private let clipView = UIView()
    private let glassBackingView: AppGlassBackingView
    private let gradientLayer = CAGradientLayer()
    private var washColorsProvider: ((UITraitCollection) -> [UIColor])?
    private var customBorderColor: UIColor?
    private let cornerRadiusValue: CGFloat
    private let showsShadow: Bool

    /// 供子类或调用方添加内部子视图，自动按圆角裁剪
    var contentContainer: UIView { clipView }

    init(cornerRadius: CGFloat = 18, showsShadow: Bool = true) {
        self.cornerRadiusValue = cornerRadius
        self.showsShadow = showsShadow
        self.glassBackingView = AppGlassBackingView(level: .regular, cornerRadius: cornerRadius)
        super.init(frame: .zero)
        backgroundColor = FundSurfaceTheme.cardBackground

        clipView.backgroundColor = .clear
        clipView.layer.cornerRadius = cornerRadius
        clipView.layer.cornerCurve = .continuous
        clipView.clipsToBounds = true
        clipView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(clipView)

        glassBackingView.isHidden = !AppGlassTheme.isEnabled
        glassBackingView.translatesAutoresizingMaskIntoConstraints = false
        clipView.addSubview(glassBackingView)

        NSLayoutConstraint.activate([
            clipView.topAnchor.constraint(equalTo: topAnchor),
            clipView.leadingAnchor.constraint(equalTo: leadingAnchor),
            clipView.trailingAnchor.constraint(equalTo: trailingAnchor),
            clipView.bottomAnchor.constraint(equalTo: bottomAnchor),

            glassBackingView.topAnchor.constraint(equalTo: clipView.topAnchor),
            glassBackingView.leadingAnchor.constraint(equalTo: clipView.leadingAnchor),
            glassBackingView.trailingAnchor.constraint(equalTo: clipView.trailingAnchor),
            glassBackingView.bottomAnchor.constraint(equalTo: clipView.bottomAnchor),
        ])

        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        gradientLayer.isHidden = true
        clipView.layer.insertSublayer(gradientLayer, above: glassBackingView.layer)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassThemeChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        refreshChrome()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleGlassThemeChanged() {
        refreshChrome()
    }

    func setGradientWash(
        start: CGPoint = CGPoint(x: 0.0, y: 0.0),
        end: CGPoint = CGPoint(x: 1.0, y: 1.0),
        colors: @escaping (UITraitCollection) -> [UIColor]
    ) {
        gradientLayer.startPoint = start
        gradientLayer.endPoint = end
        gradientLayer.isHidden = false
        washColorsProvider = colors
        refreshChrome()
    }

    func setCustomBorderColor(_ color: UIColor?) {
        customBorderColor = color
        refreshChrome()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = clipView.bounds
        if showsShadow && (AppGlassTheme.isEnabled || traitCollection.userInterfaceStyle != .dark) {
            layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: cornerRadiusValue).cgPath
        } else {
            layer.shadowPath = nil
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshChrome()
        }
    }

    func refreshChrome() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        if AppGlassTheme.isEnabled {
            backgroundColor = .clear
            glassBackingView.isHidden = false
            glassBackingView.refresh(
                level: .regular,
                cornerRadius: cornerRadiusValue,
                maskedCorners: [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]
            )
            layer.cornerRadius = cornerRadiusValue
            layer.cornerCurve = .continuous
            layer.borderWidth = 1.0
            layer.borderColor = (customBorderColor ?? AppGlassTheme.cardBorderColor(level: .regular))
                .resolvedColor(with: traitCollection).cgColor
            if showsShadow {
                layer.shadowColor = UIColor.black.cgColor
                layer.shadowOpacity = isDark ? 0.34 : 0.075
                layer.shadowRadius = isDark ? 20 : 12
                layer.shadowOffset = CGSize(width: 0, height: isDark ? 8 : 4)
                layer.masksToBounds = false
            } else {
                layer.shadowOpacity = 0
            }
        } else {
            glassBackingView.isHidden = true
            backgroundColor = StockDetailUI.translucentCardBg
            FundSurfaceTheme.applyCardChrome(
                to: layer,
                traitCollection: traitCollection,
                cornerRadius: cornerRadiusValue,
                borderColor: customBorderColor ?? StockDetailUI.translucentCardBorder,
                showsShadow: showsShadow
            )
        }
        if let provider = washColorsProvider {
            gradientLayer.colors = provider(traitCollection).map { $0.resolvedColor(with: traitCollection).cgColor }
        }
        setNeedsLayout()
    }
}

// MARK: - 迷你 Sparkline 走势曲线

final class FundSparklineView: UIView {
    private let baselineLayer = CAShapeLayer()
    private let lineLayer = CAShapeLayer()
    private let fillMaskLayer = CAShapeLayer()
    private let fillGradient = CAGradientLayer()
    private let endDotLayer = CAShapeLayer()

    private var values: [Double] = []
    private var prevCloseRef: Double?
    private var progressRatio: CGFloat = 1.0
    private var lineColor: UIColor = FundSurfaceTheme.upColor
    private var lineWidth: CGFloat = 1.65
    private var showsAreaFill: Bool = true
    private var showsEndDot: Bool = false

    init(lineWidth: CGFloat = 1.65, showsAreaFill: Bool = true, showsEndDot: Bool = false) {
        self.lineWidth = lineWidth
        self.showsAreaFill = showsAreaFill
        self.showsEndDot = showsEndDot
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear

        baselineLayer.fillColor = UIColor.clear.cgColor
        baselineLayer.lineWidth = 1.0
        baselineLayer.lineDashPattern = [3, 3]
        baselineLayer.isHidden = true
        layer.addSublayer(baselineLayer)

        fillGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        fillGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        fillGradient.mask = fillMaskLayer
        layer.addSublayer(fillGradient)

        lineLayer.fillColor = UIColor.clear.cgColor
        lineLayer.lineWidth = lineWidth
        lineLayer.lineCap = .round
        lineLayer.lineJoin = .round
        layer.addSublayer(lineLayer)

        endDotLayer.isHidden = !showsEndDot
        layer.addSublayer(endDotLayer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(
        values: [Double],
        changePercent: Double,
        prevClose: Double? = nil,
        progressRatio: CGFloat = 1.0,
        lineWidth: CGFloat? = nil,
        showsEndDot: Bool? = nil
    ) {
        self.values = values
        self.prevCloseRef = prevClose
        self.progressRatio = max(0.05, min(1.0, progressRatio))
        self.lineColor = FundSurfaceTheme.changeColor(for: changePercent)
        if let lineWidth { self.lineWidth = lineWidth }
        if let showsEndDot { self.showsEndDot = showsEndDot }
        lineLayer.lineWidth = self.lineWidth
        endDotLayer.isHidden = !self.showsEndDot
        updateLayers()
    }

    func configure(seed: String, changePercent: Double) {
        configure(values: Self.syntheticSeries(seed: seed, changePercent: changePercent), changePercent: changePercent)
    }

    /// 依据标的 ID 与涨跌幅生成确定性平滑走势序列（避免刷新抖动）
    static func syntheticSeries(seed: String, changePercent: Double, points: Int = 14) -> [Double] {
        guard points >= 2 else { return [0, changePercent] }
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        var state = hash
        func nextUnit() -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((state >> 33) & 0xFFFF) / Double(0xFFFF)
        }

        let target = abs(changePercent) < 0.01 ? 0.0 : changePercent
        let amp = max(0.32, min(1.8, abs(target) * 0.65 + 0.25))
        var result: [Double] = [0]
        var drift = 0.0
        for i in 1 ..< points {
            let t = Double(i) / Double(points - 1)
            let noise = (nextUnit() - 0.5) * amp * 0.9
            drift = drift * 0.45 + noise * 0.55
            let base = target * pow(t, 0.92) + sin(t * .pi * 2.0 + nextUnit() * 0.5) * amp * 0.16
            let val = i == points - 1 ? target : (base + drift * (1.0 - t * 0.6))
            result.append(val)
        }
        return result
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        fillGradient.frame = bounds
        updateLayers()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateLayers()
        }
    }

    private func updateLayers() {
        guard bounds.width > 4, bounds.height > 4, values.count >= 2 else { return }
        let padX: CGFloat = showsEndDot ? 4 : 1.5
        let padTop: CGFloat = showsEndDot ? 4 : 2
        let padBottom: CGFloat = 2
        let drawW = max(1, bounds.width - padX * 2)
        let plotW = drawW * progressRatio
        let drawH = max(1, bounds.height - padTop - padBottom)

        var minVal = values.min() ?? 0
        var maxVal = values.max() ?? 1
        if let ref = prevCloseRef, ref > 0 {
            minVal = min(minVal, ref)
            maxVal = max(maxVal, ref)
        }
        let span = max(0.001, maxVal - minVal)

        if progressRatio < 0.999 {
            let refVal = prevCloseRef ?? values[0]
            let refNorm = CGFloat((refVal - minVal) / span)
            let refY = padTop + drawH * (1.0 - refNorm)
            let base = UIBezierPath()
            base.move(to: CGPoint(x: padX, y: refY))
            base.addLine(to: CGPoint(x: padX + drawW, y: refY))
            baselineLayer.path = base.cgPath
            baselineLayer.strokeColor = UIColor.secondaryLabel.withAlphaComponent(0.32).resolvedColor(with: traitCollection).cgColor
            baselineLayer.isHidden = false
        } else {
            baselineLayer.isHidden = true
        }

        let pts: [CGPoint] = values.enumerated().map { idx, val in
            let x = padX + plotW * CGFloat(idx) / CGFloat(values.count - 1)
            let norm = CGFloat((val - minVal) / span)
            let y = padTop + drawH * (1.0 - norm)
            return CGPoint(x: x, y: y)
        }

        let curve = UIBezierPath()
        curve.move(to: pts[0])
        for i in 1 ..< pts.count {
            let p0 = pts[i - 1]
            let p1 = pts[i]
            let midX = (p0.x + p1.x) * 0.5
            curve.addCurve(to: p1, controlPoint1: CGPoint(x: midX, y: p0.y), controlPoint2: CGPoint(x: midX, y: p1.y))
        }

        let resolved = lineColor.resolvedColor(with: traitCollection)
        lineLayer.path = curve.cgPath
        lineLayer.strokeColor = resolved.cgColor

        if showsAreaFill {
            let fill = UIBezierPath(cgPath: curve.cgPath)
            if let last = pts.last, let first = pts.first {
                fill.addLine(to: CGPoint(x: last.x, y: bounds.height))
                fill.addLine(to: CGPoint(x: first.x, y: bounds.height))
                fill.close()
            }
            fillMaskLayer.path = fill.cgPath
            let topAlpha: CGFloat = traitCollection.userInterfaceStyle == .dark ? 0.30 : 0.22
            fillGradient.colors = [
                resolved.withAlphaComponent(topAlpha).cgColor,
                resolved.withAlphaComponent(0.0).cgColor,
            ]
            fillGradient.isHidden = false
        } else {
            fillGradient.isHidden = true
        }

        if showsEndDot, let last = pts.last {
            let r: CGFloat = 3.2
            let dotRect = CGRect(x: last.x - r, y: last.y - r, width: r * 2, height: r * 2)
            endDotLayer.path = UIBezierPath(ovalIn: dotRect).cgPath
            endDotLayer.fillColor = resolved.cgColor
            endDotLayer.shadowColor = resolved.cgColor
            endDotLayer.shadowOpacity = 0.65
            endDotLayer.shadowRadius = 4
            endDotLayer.shadowOffset = .zero
            endDotLayer.isHidden = false
        } else {
            endDotLayer.isHidden = true
        }
    }
}

// MARK: - 涨跌幅胶囊徽章

final class FundPillBadgeView: UIView {
    enum Style {
        case solid
        case soft
    }

    private let label = UILabel()
    private var style: Style
    private var currentValue: Double = 0
    private var fixedWidthConstraint: NSLayoutConstraint?

    init(style: Style = .solid, fixedWidth: CGFloat? = nil, minWidth: CGFloat = 66, fontSize: CGFloat = 12.5, height: CGFloat = 27) {
        self.style = style
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.cornerRadius = 6
        layer.cornerCurve = .continuous
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)

        label.font = .monospacedDigitSystemFont(ofSize: fontSize, weight: .semibold)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.72
        label.lineBreakMode = .byClipping
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        var constraints: [NSLayoutConstraint] = [
            heightAnchor.constraint(equalToConstant: height),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ]
        if let fixedWidth {
            let fw = widthAnchor.constraint(equalToConstant: fixedWidth)
            fixedWidthConstraint = fw
            constraints.append(fw)
        } else {
            constraints.append(widthAnchor.constraint(greaterThanOrEqualToConstant: minWidth))
        }
        NSLayoutConstraint.activate(constraints)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(text: String, value: Double, style: Style? = nil) {
        self.currentValue = value
        if let style { self.style = style }
        label.text = text
        applyColors()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyColors()
        }
    }

    private func applyColors() {
        let isFlat = abs(currentValue) < 0.0001
        let base = isFlat ? MarketTheme.suspendedGrayColor : FundSurfaceTheme.changeColor(for: currentValue)
        switch style {
        case .solid:
            backgroundColor = base
            label.textColor = .white
        case .soft:
            backgroundColor = UIColor { tc in
                let alpha: CGFloat = tc.userInterfaceStyle == .dark ? 0.22 : 0.12
                return base.resolvedColor(with: tc).withAlphaComponent(alpha)
            }
            label.textColor = isFlat ? .secondaryLabel : base
        }
    }
}

// MARK: - 胶囊分段切换控件

final class FundSegmentedPillsView: UIView {
    enum LayoutMode {
        case compact
        case fullWidth
    }

    var onSelectionChanged: ((Int) -> Void)?
    private(set) var selectedIndex: Int = 0

    private let layoutMode: LayoutMode
    private let stack = UIStackView()
    private var buttons: [UIButton] = []

    init(items: [String], selectedIndex: Int = 0, layoutMode: LayoutMode = .compact) {
        self.selectedIndex = max(0, min(items.count - 1, selectedIndex))
        self.layoutMode = layoutMode
        super.init(frame: .zero)
        backgroundColor = FundSurfaceTheme.subtleFill
        layer.cornerRadius = layoutMode == .fullWidth ? 18 : 14
        layer.cornerCurve = .continuous
        layer.borderWidth = 1.0
        if layoutMode == .compact {
            setContentHuggingPriority(.required, for: .horizontal)
            setContentCompressionResistancePriority(.required, for: .horizontal)
        }

        stack.axis = .horizontal
        stack.alignment = .fill
        stack.distribution = layoutMode == .fullWidth ? .fillEqually : .fill
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        let pad: CGFloat = 3
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: pad),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: pad),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -pad),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -pad),
        ])

        setItems(items, selectedIndex: self.selectedIndex)
        refreshBorder()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleGlassChanged() {
        backgroundColor = FundSurfaceTheme.subtleFill
        refreshBorder()
        updateSelectionAppearance()
    }

    func setItems(_ items: [String], selectedIndex: Int) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        buttons.removeAll()
        self.selectedIndex = max(0, min(max(0, items.count - 1), selectedIndex))

        for (idx, title) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: layoutMode == .fullWidth ? 13 : 11.5, weight: .semibold)
            btn.layer.cornerRadius = layoutMode == .fullWidth ? 15 : 11
            btn.layer.cornerCurve = .continuous
            btn.applyContentInsets(
                layoutMode == .fullWidth
                    ? UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 10)
                    : UIEdgeInsets(top: 4.5, left: 10, bottom: 4.5, right: 10)
            )
            btn.tag = idx
            btn.addTarget(self, action: #selector(handleTap(_:)), for: .touchUpInside)
            buttons.append(btn)
            stack.addArrangedSubview(btn)
        }
        updateSelectionAppearance()
    }

    func select(index: Int, notify: Bool = false) {
        guard index >= 0, index < buttons.count else { return }
        selectedIndex = index
        UIView.animate(withDuration: 0.2) {
            self.updateSelectionAppearance()
        }
        if notify {
            onSelectionChanged?(index)
        }
    }

    @objc private func handleTap(_ sender: UIButton) {
        guard sender.tag != selectedIndex else { return }
        let gen = UISelectionFeedbackGenerator()
        gen.selectionChanged()
        select(index: sender.tag, notify: true)
    }

    private func updateSelectionAppearance() {
        for (idx, btn) in buttons.enumerated() {
            if idx == selectedIndex {
                btn.backgroundColor = FundSurfaceTheme.accentColor
                btn.applyForegroundColor(.white)
            } else {
                btn.backgroundColor = .clear
                btn.applyForegroundColor(.secondaryLabel)
            }
        }
    }

    private func refreshBorder() {
        layer.borderColor = (AppGlassTheme.isEnabled
            ? AppGlassTheme.cardBorderColor(level: .pill)
            : FundSurfaceTheme.cardBorder).resolvedColor(with: traitCollection).cgColor
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshBorder()
            updateSelectionAppearance()
        }
    }
}

// MARK: - 红绿涨跌分布条

final class FundBreadthBarView: UIView {
    private let upBar = UIView()
    private let downBar = UIView()
    private var upRatio: CGFloat = 0.5
    private var barHeight: CGFloat

    init(height: CGFloat = 7) {
        self.barHeight = height
        super.init(frame: .zero)
        backgroundColor = FundSurfaceTheme.subtleFill
        layer.cornerRadius = height * 0.5
        clipsToBounds = true

        upBar.backgroundColor = FundSurfaceTheme.upColor
        downBar.backgroundColor = FundSurfaceTheme.downColor
        addSubview(upBar)
        addSubview(downBar)

        heightAnchor.constraint(equalToConstant: height).isActive = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(upCount: Int, downCount: Int) {
        let total = max(1, upCount + downCount)
        upRatio = max(0.05, min(0.95, CGFloat(upCount) / CGFloat(total)))
        upBar.backgroundColor = FundSurfaceTheme.upColor
        downBar.backgroundColor = FundSurfaceTheme.downColor
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = 2
        let usableW = max(0, bounds.width - gap)
        let upW = usableW * upRatio
        upBar.frame = CGRect(x: 0, y: 0, width: upW, height: bounds.height)
        downBar.frame = CGRect(x: upW + gap, y: 0, width: max(0, usableW - upW), height: bounds.height)
        upBar.layer.cornerRadius = bounds.height * 0.5
        downBar.layer.cornerRadius = bounds.height * 0.5
    }
}

// MARK: - 横向强弱进度条

final class FundStrengthBarView: UIView {
    private let fillView = UIView()
    private var progress: CGFloat = 0.5
    private var value: Double = 0

    init(height: CGFloat = 4) {
        super.init(frame: .zero)
        backgroundColor = UIColor { tc in
            tc.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.09)
                : UIColor.black.withAlphaComponent(0.06)
        }
        layer.cornerRadius = height * 0.5
        clipsToBounds = true
        addSubview(fillView)
        heightAnchor.constraint(equalToConstant: height).isActive = true
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(value: Double, maxAbsValue: Double = 3.5) {
        self.value = value
        self.progress = max(0.10, min(1.0, CGFloat(abs(value) / max(0.5, maxAbsValue))))
        fillView.backgroundColor = FundSurfaceTheme.changeColor(for: value)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width * progress
        fillView.frame = CGRect(x: 0, y: 0, width: w, height: bounds.height)
        fillView.layer.cornerRadius = bounds.height * 0.5
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            fillView.backgroundColor = FundSurfaceTheme.changeColor(for: value)
        }
    }
}

// MARK: - 渐变圆角图标方块（快捷工具入口）

final class FundGradientIconTileView: UIView {
    private let gradLayer = CAGradientLayer()
    private let iconView = UIImageView()

    init(systemName: String, topColor: UIColor, bottomColor: UIColor, size: CGFloat = 46) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        clipsToBounds = true

        gradLayer.colors = [topColor.cgColor, bottomColor.cgColor]
        gradLayer.startPoint = CGPoint(x: 0.15, y: 0.0)
        gradLayer.endPoint = CGPoint(x: 0.85, y: 1.0)
        layer.addSublayer(gradLayer)

        iconView.image = UIImage(
            systemName: systemName,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: size * 0.44, weight: .semibold)
        )
        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: size),
            heightAnchor.constraint(equalToConstant: size),
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradLayer.frame = bounds
    }
}

// MARK: - 统一基金/股票行情列表行（排名角标 + 名称代码 + 迷你 Sparkline + 净值 + 胶囊涨跌）

final class FundModernQuoteRowView: UIControl {
    var onTap: (() -> Void)?

    private let dividerView = UIView()

    init(
        rank: Int? = nil,
        rankUseHotPalette: Bool = false,
        title: String,
        subtitle: String,
        tagText: String? = nil,
        seed: String,
        navText: String?,
        changeText: String,
        changeValue: Double,
        badgeStyle: FundPillBadgeView.Style = .solid,
        showSparkline: Bool = true,
        showDivider: Bool = true
    ) {
        super.init(frame: .zero)
        backgroundColor = .clear

        var constraints: [NSLayoutConstraint] = [
            heightAnchor.constraint(greaterThanOrEqualToConstant: 52),
        ]

        // 1. 最右侧统一固定宽高涨跌胶囊（对齐自选股票列表 72×27，靠右紧凑不拉伸）
        let pill = FundPillBadgeView(style: badgeStyle, fixedWidth: 74, fontSize: 13, height: 27)
        pill.configure(text: changeText, value: changeValue, style: badgeStyle)
        pill.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pill)
        constraints.append(contentsOf: [
            pill.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            pill.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])

        // 2. 净值 / 最新价列（固定宽度右对齐，颜色跟随涨跌，对齐自选股票列表）
        var rightEdgeAnchor: NSLayoutXAxisAnchor = pill.leadingAnchor
        if let navText, !navText.isEmpty {
            let navLbl = UILabel()
            navLbl.text = navText
            navLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
            navLbl.textColor = abs(changeValue) < 0.0001 ? .label : FundSurfaceTheme.changeColor(for: changeValue)
            navLbl.textAlignment = .right
            navLbl.adjustsFontSizeToFitWidth = true
            navLbl.minimumScaleFactor = 0.76
            navLbl.isUserInteractionEnabled = false
            navLbl.translatesAutoresizingMaskIntoConstraints = false
            addSubview(navLbl)
            constraints.append(contentsOf: [
                navLbl.trailingAnchor.constraint(equalTo: rightEdgeAnchor, constant: -10),
                navLbl.centerYAnchor.constraint(equalTo: centerYAnchor),
                navLbl.widthAnchor.constraint(equalToConstant: 66),
            ])
            rightEdgeAnchor = navLbl.leadingAnchor
        }

        // 3. 迷你分时走势线（固定 58×26，对齐自选股票列表）
        if showSparkline {
            let spark = FundSparklineView(lineWidth: 1.5, showsAreaFill: true, showsEndDot: false)
            spark.configure(seed: seed, changePercent: changeValue)
            spark.translatesAutoresizingMaskIntoConstraints = false
            addSubview(spark)
            constraints.append(contentsOf: [
                spark.trailingAnchor.constraint(equalTo: rightEdgeAnchor, constant: -10),
                spark.centerYAnchor.constraint(equalTo: centerYAnchor),
                spark.widthAnchor.constraint(equalToConstant: 58),
                spark.heightAnchor.constraint(equalToConstant: 26),
            ])
            rightEdgeAnchor = spark.leadingAnchor
        }

        // 4. 可选排名序号徽章
        var leftEdgeAnchor: NSLayoutXAxisAnchor = leadingAnchor
        var leftLeadingConstant: CGFloat = 14
        if let rank {
            let badgeWrap = UIView()
            badgeWrap.isUserInteractionEnabled = false
            badgeWrap.layer.cornerRadius = 7
            badgeWrap.layer.cornerCurve = .continuous
            let rankColor = rankUseHotPalette
                ? FundSurfaceTheme.hotSearchRankColor(for: rank)
                : FundSurfaceTheme.rankAccentColor(for: rank)
            badgeWrap.backgroundColor = rank <= 3
                ? rankColor.withAlphaComponent(0.16)
                : FundSurfaceTheme.subtleFill

            let rLbl = UILabel()
            rLbl.text = "\(rank)"
            rLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold)
            rLbl.textColor = rank <= 3 ? rankColor : .secondaryLabel
            rLbl.textAlignment = .center
            rLbl.translatesAutoresizingMaskIntoConstraints = false
            badgeWrap.addSubview(rLbl)
            badgeWrap.translatesAutoresizingMaskIntoConstraints = false
            addSubview(badgeWrap)
            constraints.append(contentsOf: [
                badgeWrap.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
                badgeWrap.centerYAnchor.constraint(equalTo: centerYAnchor),
                badgeWrap.widthAnchor.constraint(equalToConstant: 24),
                badgeWrap.heightAnchor.constraint(equalToConstant: 24),
                rLbl.centerXAnchor.constraint(equalTo: badgeWrap.centerXAnchor),
                rLbl.centerYAnchor.constraint(equalTo: badgeWrap.centerYAnchor),
            ])
            leftEdgeAnchor = badgeWrap.trailingAnchor
            leftLeadingConstant = 10
        }

        // 5. 左侧名称 + 代码/类型标签（空间不足时截断名称，绝不挤压右侧净值与涨跌列）
        let nameLbl = UILabel()
        nameLbl.text = title
        nameLbl.font = .systemFont(ofSize: 14.5, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        let subRow = UIStackView()
        subRow.axis = .horizontal
        subRow.alignment = .center
        subRow.spacing = 5

        let subLbl = UILabel()
        subLbl.text = subtitle
        subLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        subLbl.textColor = .secondaryLabel
        subLbl.lineBreakMode = .byTruncatingTail
        subRow.addArrangedSubview(subLbl)

        if let tagText, !tagText.isEmpty {
            let tagPill = UILabel()
            tagPill.text = " \(tagText) "
            tagPill.font = .systemFont(ofSize: 9.5, weight: .semibold)
            tagPill.textColor = FundSurfaceTheme.accentColor
            tagPill.backgroundColor = FundSurfaceTheme.accentSoftBackground
            tagPill.layer.cornerRadius = 4
            tagPill.clipsToBounds = true
            tagPill.setContentHuggingPriority(.required, for: .horizontal)
            tagPill.setContentCompressionResistancePriority(.required, for: .horizontal)
            tagPill.heightAnchor.constraint(equalToConstant: 16).isActive = true
            subRow.addArrangedSubview(tagPill)
        }
        subRow.addArrangedSubview(UIView())

        let leftCol = UIStackView(arrangedSubviews: [nameLbl, subRow])
        leftCol.axis = .vertical
        leftCol.spacing = 3
        leftCol.isUserInteractionEnabled = false
        leftCol.setContentHuggingPriority(.defaultLow, for: .horizontal)
        leftCol.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        leftCol.translatesAutoresizingMaskIntoConstraints = false
        addSubview(leftCol)

        constraints.append(contentsOf: [
            leftCol.leadingAnchor.constraint(equalTo: leftEdgeAnchor, constant: leftLeadingConstant),
            leftCol.trailingAnchor.constraint(lessThanOrEqualTo: rightEdgeAnchor, constant: -8),
            leftCol.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 10),
            leftCol.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),
            leftCol.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])

        NSLayoutConstraint.activate(constraints)

        if showDivider {
            dividerView.backgroundColor = FundSurfaceTheme.divider
            dividerView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(dividerView)
            NSLayoutConstraint.activate([
                dividerView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: rank == nil ? 14 : 48),
                dividerView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
                dividerView.bottomAnchor.constraint(equalTo: bottomAnchor),
                dividerView.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
            ])
        }

        addAction(UIAction { [weak self] _ in
            self?.onTap?()
        }, for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.12) {
                self.backgroundColor = self.isHighlighted ? FundSurfaceTheme.subtleFill : .clear
            }
        }
    }
}

// MARK: - 搜索无结果空状态插画卡片（城市剪影 + 暖黄小树 + 3D 蓝色放大镜 + 「前不见古人，后不见来者，看看其他结果」）

final class MarketSearchEmptyCardView: UIView {
    private let illustrationView = MarketSearchEmptyIllustrationView()
    private let messageLabel = UILabel()

    init(message: String = "前不见古人，后不见来者，看看其他结果") {
        super.init(frame: .zero)
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        clipsToBounds = true
        zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: MarketTheme.cardBackground,
            showsShadow: false
        )

        illustrationView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(illustrationView)

        messageLabel.text = message
        messageLabel.font = .systemFont(ofSize: 14.5, weight: .regular)
        messageLabel.textColor = .secondaryLabel
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(messageLabel)

        NSLayoutConstraint.activate([
            illustrationView.topAnchor.constraint(equalTo: topAnchor, constant: 32),
            illustrationView.centerXAnchor.constraint(equalTo: centerXAnchor),
            illustrationView.widthAnchor.constraint(equalToConstant: 140),
            illustrationView.heightAnchor.constraint(equalToConstant: 98),

            messageLabel.topAnchor.constraint(equalTo: illustrationView.bottomAnchor, constant: 16),
            messageLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            messageLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            messageLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -32),
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            zx_refreshGlassSurfaceIfNeeded()
        }
    }

    @objc private func handleGlassChanged() {
        zx_refreshGlassSurfaceIfNeeded()
    }

    /// 供 UITableView.backgroundView 直接挂载，顶部留出卡片边距并居中排布
    static func makeTableBackgroundContainer(
        message: String = "前不见古人，后不见来者，看看其他结果",
        topInset: CGFloat = 12,
        horizontalInset: CGFloat = 14
    ) -> UIView {
        let host = UIView()
        host.backgroundColor = .clear
        let card = MarketSearchEmptyCardView(message: message)
        card.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(card)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: host.topAnchor, constant: topInset),
            card.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: horizontalInset),
            card.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -horizontalInset),
        ])
        return host
    }
}

private final class MarketSearchEmptyIllustrationView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            setNeedsDisplay()
        }
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let isDark = traitCollection.userInterfaceStyle == .dark
        let w = rect.width
        let h = rect.height
        let space = CGColorSpaceCreateDeviceRGB()

        // 1. 背景浅蓝灰城市楼宇剪影（柔和向上凸起、底部渐隐）
        let cityTopCol = isDark
            ? UIColor(red: 0.36, green: 0.44, blue: 0.64, alpha: 0.24)
            : UIColor(red: 0.87, green: 0.90, blue: 0.96, alpha: 0.72)
        let cityBotCol = cityTopCol.withAlphaComponent(0.0)

        let skyline = UIBezierPath()
        let baseY = h * 0.86
        let buildings: [(x: CGFloat, bw: CGFloat, bh: CGFloat, r: CGFloat)] = [
            (w * 0.14, w * 0.18, h * 0.44, 4),
            (w * 0.30, w * 0.22, h * 0.68, 5),
            (w * 0.50, w * 0.20, h * 0.54, 4),
            (w * 0.68, w * 0.18, h * 0.40, 4),
        ]
        for b in buildings {
            let r = CGRect(x: b.x, y: baseY - b.bh, width: b.bw, height: b.bh)
            skyline.append(UIBezierPath(roundedRect: r, cornerRadius: b.r))
        }
        ctx.saveGState()
        skyline.addClip()
        if let grad = CGGradient(colorsSpace: space, colors: [cityTopCol.cgColor, cityBotCol.cgColor] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: h * 0.16), end: CGPoint(x: 0, y: baseY), options: [])
        }
        ctx.restoreGState()

        // 浅色楼宇小窗点缀
        let winCol = isDark ? UIColor.white.withAlphaComponent(0.10) : UIColor.white.withAlphaComponent(0.70)
        winCol.setFill()
        for row in 0 ..< 3 {
            let wy = baseY - h * 0.52 + CGFloat(row) * 7
            UIBezierPath(roundedRect: CGRect(x: w * 0.36, y: wy, width: 7, height: 3), cornerRadius: 1.5).fill()
            UIBezierPath(roundedRect: CGRect(x: w * 0.43, y: wy, width: 5, height: 3), cornerRadius: 1.5).fill()
        }

        // 2. 左右两棵暖金色小树（左小右大，水滴树冠 + 细树干）
        func drawTree(cx: CGFloat, baseY: CGFloat, crownW: CGFloat, crownH: CGFloat, trunkH: CGFloat) {
            let trunkCol = isDark
                ? UIColor(red: 0.72, green: 0.56, blue: 0.32, alpha: 0.75)
                : UIColor(red: 0.78, green: 0.62, blue: 0.34, alpha: 0.85)
            trunkCol.setStroke()
            let trunk = UIBezierPath()
            trunk.move(to: CGPoint(x: cx, y: baseY))
            trunk.addLine(to: CGPoint(x: cx, y: baseY - trunkH))
            trunk.lineWidth = 2.0
            trunk.lineCapStyle = .round
            trunk.stroke()

            let tipY = baseY - trunkH - crownH
            let bellyY = baseY - trunkH - crownW * 0.46
            let crown = UIBezierPath()
            crown.move(to: CGPoint(x: cx, y: tipY))
            crown.addCurve(
                to: CGPoint(x: cx + crownW * 0.5, y: bellyY),
                controlPoint1: CGPoint(x: cx + crownW * 0.36, y: tipY + crownH * 0.35),
                controlPoint2: CGPoint(x: cx + crownW * 0.52, y: bellyY - crownH * 0.18)
            )
            crown.addArc(withCenter: CGPoint(x: cx, y: bellyY), radius: crownW * 0.5, startAngle: 0, endAngle: .pi, clockwise: true)
            crown.addCurve(
                to: CGPoint(x: cx, y: tipY),
                controlPoint1: CGPoint(x: cx - crownW * 0.52, y: bellyY - crownH * 0.18),
                controlPoint2: CGPoint(x: cx - crownW * 0.36, y: tipY + crownH * 0.35)
            )
            crown.close()

            ctx.saveGState()
            crown.addClip()
            let c1 = UIColor(red: 1.0, green: 0.84, blue: 0.44, alpha: 1).cgColor
            let c2 = UIColor(red: 0.96, green: 0.68, blue: 0.24, alpha: 1).cgColor
            if let g = CGGradient(colorsSpace: space, colors: [c1, c2] as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(g, start: CGPoint(x: cx, y: tipY), end: CGPoint(x: cx, y: baseY - trunkH), options: [])
            }
            ctx.restoreGState()
        }

        drawTree(cx: w * 0.23, baseY: baseY - 2, crownW: 11, crownH: 18, trunkH: 6)
        drawTree(cx: w * 0.77, baseY: baseY - 4, crownW: 16, crownH: 27, trunkH: 9)

        // 3. 地面柔光阴影
        let shadowRect = CGRect(x: w * 0.25, y: baseY - 4, width: w * 0.50, height: 11)
        let shadowCol = isDark
            ? UIColor.black.withAlphaComponent(0.32)
            : UIColor(red: 0.32, green: 0.46, blue: 0.82, alpha: 0.14)
        shadowCol.setFill()
        UIBezierPath(ovalIn: shadowRect).fill()

        // 4. 前景 3D 宝蓝色斜置放大镜
        let cx = w * 0.49
        let cy = h * 0.59
        let rx: CGFloat = 25
        let ry: CGFloat = 20

        // 放大镜手柄（向右下斜出）
        ctx.saveGState()
        let handlePath = UIBezierPath()
        handlePath.move(to: CGPoint(x: cx + rx * 0.68, y: cy + ry * 0.62))
        handlePath.addLine(to: CGPoint(x: cx + rx * 1.24, y: cy + ry * 1.18))
        handlePath.lineWidth = 10.5
        handlePath.lineCapStyle = .round
        UIColor(red: 0.20, green: 0.46, blue: 0.96, alpha: 1).setStroke()
        handlePath.stroke()

        let handleHighlight = UIBezierPath()
        handleHighlight.move(to: CGPoint(x: cx + rx * 0.70, y: cy + ry * 0.56))
        handleHighlight.addLine(to: CGPoint(x: cx + rx * 1.22, y: cy + ry * 1.09))
        handleHighlight.lineWidth = 4.0
        handleHighlight.lineCapStyle = .round
        UIColor(red: 0.46, green: 0.72, blue: 1.0, alpha: 0.85).setStroke()
        handleHighlight.stroke()
        ctx.restoreGState()

        // 放大镜立体底厚阴影环
        let backOval = UIBezierPath(ovalIn: CGRect(x: cx - rx, y: cy - ry + 3.5, width: rx * 2, height: ry * 2))
        backOval.lineWidth = 8.5
        UIColor(red: 0.16, green: 0.38, blue: 0.88, alpha: 1).setStroke()
        backOval.stroke()

        // 镜片半透淡蓝白玻璃
        let lensRect = CGRect(x: cx - rx + 4, y: cy - ry + 4, width: (rx - 4) * 2, height: (ry - 4) * 2)
        let lensPath = UIBezierPath(ovalIn: lensRect)
        ctx.saveGState()
        lensPath.addClip()
        let l1 = (isDark ? UIColor(red: 0.24, green: 0.34, blue: 0.56, alpha: 0.55) : UIColor.white.withAlphaComponent(0.92)).cgColor
        let l2 = (isDark ? UIColor(red: 0.14, green: 0.22, blue: 0.40, alpha: 0.35) : UIColor(red: 0.86, green: 0.93, blue: 1.0, alpha: 0.85)).cgColor
        if let g = CGGradient(colorsSpace: space, colors: [l1, l2] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: cx - rx, y: cy - ry), end: CGPoint(x: cx + rx, y: cy + ry), options: [])
        }
        ctx.restoreGState()

        // 放大镜外框（亮宝蓝渐变厚环）
        let ringRect = CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)
        let ringPath = UIBezierPath(ovalIn: ringRect)
        ringPath.lineWidth = 8.2
        UIColor(red: 0.28, green: 0.56, blue: 1.0, alpha: 1).setStroke()
        ringPath.stroke()

        // 顶面高光细弧
        let topSheen = UIBezierPath(ovalIn: ringRect.insetBy(dx: 0.8, dy: 0.8))
        topSheen.lineWidth = 2.0
        UIColor(red: 0.62, green: 0.82, blue: 1.0, alpha: 0.72).setStroke()
        topSheen.stroke()
    }
}
