import UIKit

/// 自定义底部悬浮导航容器（支持除「翻面选中」外的全部 9 种动效样式，全面自适应浅/深色与全局主题色）
final class CustomTabBarContainerView: UIView {
    struct Item {
        let title: String
        let icon: String
        let selectedIcon: String
    }

    var onSelectIndex: ((Int) -> Void)?

    private let items: [Item]
    private var style: TabBarStyle
    private var selectedIndex: Int

    private let bgCard = UIView()
    private let bgInnerGroove = UIView() // 凹槽内阴影边框（磁吸样式用）
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
    private let indicatorView = UIView()
    private let indicatorGradient = CAGradientLayer() // 凸起渐变层（磁吸 / 双岛 / 磨砂透镜）
    private let indicatorRim = CALayer() // 高光内描边
    private let outerHaloRing = UIView() // 双岛外圈玻璃光环（一圈圈阴影）
    private let innerHaloRing = UIView() // 双岛内圈玻璃光环

    // 弹线落点
    private let elasticTrackLayer = CAShapeLayer()
    private let elasticActiveLayer = CAShapeLayer()
    private let elasticLeftDot = UIView()
    private let elasticRightDot = UIView()
    private let indicatorDot = UIView()

    // 聚光追踪
    private let beamLayer = CAGradientLayer()
    private let beamMask = CAShapeLayer()
    private let topHaloLayer = CAGradientLayer() // 顶部灯带周围柔光晕
    private let topGlowBar = UIView()

    // 墨滴相连（Metaball 液态连接动画层）
    private let inkBlobLayer = CAShapeLayer()
    private var inkDisplayLink: CADisplayLink?
    private var inkAnimStartTime: CFTimeInterval = 0
    private var inkAnimDuration: CFTimeInterval = 0.28
    private var inkFromX: CGFloat = 0
    private var inkToX: CGFloat = 0
    private var inkCenterY: CGFloat = 0
    private var inkRadius: CGFloat = 25

    // 双岛开合
    private let splitLeftPill = UIView()
    private let splitRightPill = UIView()

    // 抽屉书签
    private let drawerTrayView = UIView() // 外层托盘底框
    private let drawerLipView = UIView() // 前景白/深色压条
    private let drawerLipHandle = UIView() // 压条中央小横槽
    private var slotBackgrounds: [UIView] = []
    private var slotNotches: [UIView] = []
    private var slotGlossLayers: [CAGradientLayer] = []

    private var itemButtons: [UIControl] = []
    private var iconViews: [UIImageView] = []
    private var titleLabels: [UILabel] = []

    private let pastelColors: [UIColor] = [
        UIColor(red: 0.62, green: 0.85, blue: 0.78, alpha: 1),
        UIColor(red: 0.96, green: 0.80, blue: 0.60, alpha: 1),
        UIColor(red: 0.62, green: 0.72, blue: 0.96, alpha: 1),
        UIColor(red: 0.96, green: 0.66, blue: 0.64, alpha: 1),
        UIColor(red: 0.76, green: 0.66, blue: 0.95, alpha: 1),
    ]

    init(items: [Item], style: TabBarStyle, selectedIndex: Int) {
        self.items = items
        self.style = style
        self.selectedIndex = selectedIndex
        super.init(frame: .zero)
        setupHierarchy()
        applyStyleAndColors()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassDidChange),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        inkDisplayLink?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleGlassDidChange() {
        refreshTheme()
    }

    func update(style: TabBarStyle, selectedIndex: Int, animated: Bool) {
        let styleChanged = self.style != style
        let prevIndex = self.selectedIndex
        self.style = style
        self.selectedIndex = min(max(selectedIndex, 0), max(items.count - 1, 0))
        if styleChanged {
            applyStyleAndColors()
        }
        if style == .inkDrop, animated, !styleChanged, prevIndex != self.selectedIndex, bounds.width > 40 {
            startInkDropAnimation(from: prevIndex, to: self.selectedIndex)
            UIView.animate(withDuration: 0.28, delay: 0.12, options: [.curveEaseOut, .beginFromCurrentState]) {
                self.layoutAllItems()
            }
            return
        }
        if animated {
            UIView.animate(
                withDuration: 0.36,
                delay: 0,
                usingSpringWithDamping: 0.76,
                initialSpringVelocity: 0.4,
                options: [.curveEaseOut, .beginFromCurrentState]
            ) {
                self.layoutAllItems()
            }
        } else {
            layoutAllItems()
        }
    }

    private func startInkDropAnimation(from prev: Int, to next: Int) {
        let count = max(items.count, 1)
        let slotW = bounds.width / CGFloat(count)
        let barH: CGFloat = 58
        let barY = bounds.height - barH - 4

        inkBlobLayer.frame = bounds
        inkFromX = slotW * CGFloat(prev) + slotW / 2
        inkToX = slotW * CGFloat(next) + slotW / 2
        inkCenterY = barY + barH / 2
        inkRadius = 25
        inkAnimStartTime = CACurrentMediaTime()

        inkDisplayLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(stepInkDropAnimation))
        link.add(to: .main, forMode: .common)
        inkDisplayLink = link
    }

    @objc private func stepInkDropAnimation() {
        let elapsed = CACurrentMediaTime() - inkAnimStartTime
        let rawT = min(max(elapsed / inkAnimDuration, 0), 1)
        let isDark = traitCollection.userInterfaceStyle == .dark

        // 禁用隐式动画，确保每一帧液态连接精准渲染
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        // 先导球快速冲出，尾部球紧随收缩融合（干脆利落，不拖沓）
        let headP = easeOutCubic(min(1.0, rawT / 0.46))
        let tailP = easeInOutCubic(max(0.0, (rawT - 0.12) / 0.88))

        let headX = inkFromX + (inkToX - inkFromX) * headP
        let tailX = inkFromX + (inkToX - inkFromX) * tailP

        let dist = abs(headX - tailX)
        let stretchFactor = min(1.0, dist / max(1.0, bounds.width * 0.45))

        let headR = inkRadius * (0.86 + 0.14 * headP)
        let tailR = inkRadius * max(0.58, 1.0 - stretchFactor * 0.34) * (1.0 - pow(tailP, 3) * 0.18)

        inkBlobLayer.frame = bounds
        inkBlobLayer.path = makeMetaballPath(
            c1: CGPoint(x: tailX, y: inkCenterY),
            r1: tailR,
            c2: CGPoint(x: headX, y: inkCenterY),
            r2: headR
        ).cgPath

        // 墨滴覆盖到哪个图标，哪个图标实时反白
        let minBlobX = min(tailX, headX)
        let maxBlobX = max(tailX, headX)
        let slotW = bounds.width / CGFloat(max(items.count, 1))
        for i in 0 ..< iconViews.count {
            let cx = slotW * CGFloat(i) + slotW / 2
            let covered = (abs(cx - tailX) < tailR * 0.82) || (abs(cx - headX) < headR * 0.82)
            let inBridge = (cx > minBlobX && cx < maxBlobX) && (dist < inkRadius * 4.5)
            iconViews[i].tintColor = (covered || inBridge)
                ? .white
                : (isDark ? .white.withAlphaComponent(0.72) : .label.withAlphaComponent(0.82))
        }

        if rawT >= 1.0 {
            inkDisplayLink?.invalidate()
            inkDisplayLink = nil
            inkBlobLayer.path = UIBezierPath(
                ovalIn: CGRect(x: inkToX - inkRadius, y: inkCenterY - inkRadius, width: inkRadius * 2, height: inkRadius * 2)
            ).cgPath
            layoutAllItems()
        }
        CATransaction.commit()
    }

    private func easeOutCubic(_ x: Double) -> CGFloat {
        CGFloat(1 - pow(1 - x, 3))
    }

    private func easeInOutCubic(_ x: Double) -> CGFloat {
        CGFloat(x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2)
    }

    /// 标准 2D Metaball 切线贝塞尔算法：精准复刻视频中「花生 → 沙漏 → 细丝」的无缝液态融合物理感
    private func makeMetaballPath(c1: CGPoint, r1: CGFloat, c2: CGPoint, r2: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        let dx = c2.x - c1.x
        let dy = c2.y - c1.y
        let d = hypot(dx, dy)
        let maxDist = (r1 + r2) * 5.6

        if r1 <= 0.5 {
            return UIBezierPath(ovalIn: CGRect(x: c2.x - r2, y: c2.y - r2, width: r2 * 2, height: r2 * 2))
        }
        if r2 <= 0.5 {
            return UIBezierPath(ovalIn: CGRect(x: c1.x - r1, y: c1.y - r1, width: r1 * 2, height: r1 * 2))
        }

        path.append(UIBezierPath(ovalIn: CGRect(x: c1.x - r1, y: c1.y - r1, width: r1 * 2, height: r1 * 2)))
        path.append(UIBezierPath(ovalIn: CGRect(x: c2.x - r2, y: c2.y - r2, width: r2 * 2, height: r2 * 2)))

        if d <= abs(r1 - r2) + 0.5 || d > maxDist {
            return path
        }

        let dirAngle = atan2(dy, dx)
        let v: CGFloat = 0.50
        let u1: CGFloat
        let u2: CGFloat
        if d < r1 + r2 {
            u1 = acos(max(-1, min(1, (r1 * r1 + d * d - r2 * r2) / (2 * r1 * d))))
            u2 = acos(max(-1, min(1, (r2 * r2 + d * d - r1 * r1) / (2 * r2 * d))))
        } else {
            u1 = 0
            u2 = 0
        }

        let angleBetween = acos(max(-1, min(1, (r1 - r2) / d)))
        let spread: CGFloat = .pi / 2

        let a1 = dirAngle + u1 + (angleBetween - u1) * v
        let a2 = dirAngle - u1 - (angleBetween - u1) * v
        let a3 = dirAngle + .pi - u2 - (.pi - u2 - angleBetween) * v
        let a4 = dirAngle - .pi + u2 + (.pi - u2 - angleBetween) * v

        let p1 = CGPoint(x: c1.x + cos(a1) * r1, y: c1.y + sin(a1) * r1)
        let p2 = CGPoint(x: c1.x + cos(a2) * r1, y: c1.y + sin(a2) * r1)
        let p3 = CGPoint(x: c2.x + cos(a3) * r2, y: c2.y + sin(a3) * r2)
        let p4 = CGPoint(x: c2.x + cos(a4) * r2, y: c2.y + sin(a4) * r2)

        let totalR = r1 + r2
        let d2 = min(v * 2.4, hypot(p1.x - p3.x, p1.y - p3.y) / totalR)
        let scale = d2 * min(1, d * 2 / totalR)
        let h1 = r1 * scale
        let h2 = r2 * scale

        let c1Out = CGPoint(x: p1.x + cos(a1 - spread) * h1, y: p1.y + sin(a1 - spread) * h1)
        let c3In = CGPoint(x: p3.x + cos(a3 + spread) * h2, y: p3.y + sin(a3 + spread) * h2)
        let c4Out = CGPoint(x: p4.x + cos(a4 - spread) * h2, y: p4.y + sin(a4 - spread) * h2)
        let c2In = CGPoint(x: p2.x + cos(a2 + spread) * h1, y: p2.y + sin(a2 + spread) * h1)

        let bridge = UIBezierPath()
        bridge.move(to: p1)
        bridge.addCurve(to: p3, controlPoint1: c1Out, controlPoint2: c3In)
        bridge.addLine(to: p4)
        bridge.addCurve(to: p2, controlPoint1: c4Out, controlPoint2: c2In)
        bridge.close()
        path.append(bridge)
        return path
    }

    func refreshTheme() {
        applyStyleAndColors()
        layoutAllItems()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applyStyleAndColors()
            layoutAllItems()
        }
    }

    private func setupHierarchy() {
        backgroundColor = .clear

        // 抽屉外层托盘
        drawerTrayView.layer.cornerRadius = 22
        drawerTrayView.layer.shadowColor = UIColor.black.cgColor
        drawerTrayView.layer.shadowOffset = CGSize(width: 0, height: 6)
        drawerTrayView.layer.shadowRadius = 14
        drawerTrayView.layer.shadowOpacity = 0.16
        addSubview(drawerTrayView)

        for v in [splitLeftPill, splitRightPill, bgCard] {
            v.layer.shadowColor = UIColor.black.cgColor
            v.layer.shadowOffset = CGSize(width: 0, height: 6)
            v.layer.shadowRadius = 14
            v.layer.shadowOpacity = 0.14
            addSubview(v)
        }

        bgInnerGroove.isUserInteractionEnabled = false
        bgCard.addSubview(bgInnerGroove)

        blurView.clipsToBounds = true
        blurView.isUserInteractionEnabled = false
        bgCard.addSubview(blurView)

        // 聚光光束
        beamLayer.startPoint = CGPoint(x: 0.5, y: 0)
        beamLayer.endPoint = CGPoint(x: 0.5, y: 1)
        beamLayer.mask = beamMask
        bgCard.layer.addSublayer(beamLayer)

        // 聚光顶部灯带周围柔光晕
        topHaloLayer.type = .radial
        topHaloLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        topHaloLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        layer.addSublayer(topHaloLayer)

        // 聚光顶部灯带（居中干净单条发光灯带，无两侧多余圆点）
        topGlowBar.layer.cornerRadius = 2.25
        topGlowBar.isUserInteractionEnabled = false
        bgCard.addSubview(topGlowBar)

        // 弹线曲线层
        elasticTrackLayer.fillColor = UIColor.clear.cgColor
        elasticTrackLayer.lineWidth = 1.5
        elasticTrackLayer.lineCap = .round
        bgCard.layer.addSublayer(elasticTrackLayer)

        elasticActiveLayer.fillColor = UIColor.clear.cgColor
        elasticActiveLayer.lineWidth = 2.2
        elasticActiveLayer.lineCap = .round
        bgCard.layer.addSublayer(elasticActiveLayer)

        for dot in [elasticLeftDot, elasticRightDot] {
            dot.isUserInteractionEnabled = false
            dot.layer.cornerRadius = 2.5
            bgCard.addSubview(dot)
        }

        // 双岛外圈玻璃光环
        for ring in [outerHaloRing, innerHaloRing] {
            ring.isUserInteractionEnabled = false
            addSubview(ring)
        }

        // 通用指示器（附带渐变与高光描边）
        indicatorView.isUserInteractionEnabled = false
        indicatorGradient.startPoint = CGPoint(x: 0.15, y: 0.0)
        indicatorGradient.endPoint = CGPoint(x: 0.85, y: 1.0)
        indicatorView.layer.addSublayer(indicatorGradient)
        indicatorRim.backgroundColor = UIColor.clear.cgColor
        indicatorView.layer.addSublayer(indicatorRim)
        addSubview(indicatorView)

        // 墨滴相连液态层
        inkBlobLayer.shadowOffset = CGSize(width: 0, height: 3)
        inkBlobLayer.shadowRadius = 6
        inkBlobLayer.shadowOpacity = 0.22
        layer.addSublayer(inkBlobLayer)

        indicatorDot.isUserInteractionEnabled = false
        addSubview(indicatorDot)

        // 抽屉卡片层（置于前景压条下方）
        for _ in 0 ..< items.count {
            let slotBg = UIView()
            slotBg.isUserInteractionEnabled = false
            slotBg.layer.cornerRadius = 12
            slotBg.layer.borderWidth = 0.8
            slotBg.layer.borderColor = UIColor.white.withAlphaComponent(0.55).cgColor
            slotBg.clipsToBounds = true

            let gloss = CAGradientLayer()
            gloss.startPoint = CGPoint(x: 0.0, y: 0.0)
            gloss.endPoint = CGPoint(x: 1.0, y: 1.0)
            gloss.colors = [
                UIColor.white.withAlphaComponent(0.36).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor,
                UIColor.black.withAlphaComponent(0.06).cgColor,
            ]
            slotBg.layer.addSublayer(gloss)
            slotGlossLayers.append(gloss)

            let notch = UIView()
            notch.layer.cornerRadius = 1.25
            notch.backgroundColor = UIColor.black.withAlphaComponent(0.14)
            slotBg.addSubview(notch)
            slotNotches.append(notch)

            addSubview(slotBg)
            slotBackgrounds.append(slotBg)
        }

        // 按钮（图标 + 文字）
        for (i, item) in items.enumerated() {
            let btn = UIControl()
            btn.addAction(UIAction { [weak self] _ in
                self?.onSelectIndex?(i)
            }, for: .touchUpInside)

            let iv = UIImageView()
            iv.contentMode = .scaleAspectFit
            iv.isUserInteractionEnabled = false
            btn.addSubview(iv)

            let lbl = UILabel()
            lbl.text = item.title
            lbl.font = .systemFont(ofSize: 11, weight: .semibold)
            lbl.textAlignment = .center
            lbl.isUserInteractionEnabled = false
            btn.addSubview(lbl)

            addSubview(btn)
            itemButtons.append(btn)
            iconViews.append(iv)
            titleLabels.append(lbl)
        }

        // 抽屉前景压条（放在卡片前面，底部压住书签卡片，露出小把手）
        drawerLipView.isUserInteractionEnabled = false
        drawerLipView.layer.cornerRadius = 9
        drawerLipView.layer.shadowColor = UIColor.black.cgColor
        drawerLipView.layer.shadowOffset = CGSize(width: 0, height: -2)
        drawerLipView.layer.shadowRadius = 4
        drawerLipView.layer.shadowOpacity = 0.08
        drawerLipHandle.layer.cornerRadius = 2
        drawerLipHandle.isUserInteractionEnabled = false
        drawerLipView.addSubview(drawerLipHandle)
        addSubview(drawerLipView)
    }

    private func applyStyleAndColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let accent = AppTheme.primaryColor
        let glassOn = AppGlassTheme.isEnabled

        blurView.isHidden = !glassOn && style != .frostedLens && !(style == .spotlight && !isDark)
        bgInnerGroove.isHidden = style != .orbitCenter
        topGlowBar.isHidden = style != .spotlight
        topHaloLayer.isHidden = style != .spotlight
        beamLayer.isHidden = style != .spotlight
        inkBlobLayer.isHidden = style != .inkDrop
        elasticTrackLayer.isHidden = style != .elasticLine
        elasticActiveLayer.isHidden = style != .elasticLine
        elasticLeftDot.isHidden = style != .elasticLine
        elasticRightDot.isHidden = style != .elasticLine
        indicatorDot.isHidden = style != .elasticLine
        splitLeftPill.isHidden = style != .splitIslands
        splitRightPill.isHidden = style != .splitIslands
        outerHaloRing.isHidden = style != .splitIslands
        innerHaloRing.isHidden = true
        bgCard.isHidden = style == .splitIslands || style == .drawerBookmark
        drawerTrayView.isHidden = style != .drawerBookmark
        drawerLipView.isHidden = style != .drawerBookmark

        let cardLight = UIColor.white.withAlphaComponent(0.96)
        let cardDark = UIColor(red: 0.12, green: 0.13, blue: 0.17, alpha: 0.96)
        let glassTint = AppGlassTheme.cardTintColor(level: .elevated)
        let glassBorder = AppGlassTheme.cardBorderColor(level: .elevated).resolvedColor(with: traitCollection).cgColor

        if glassOn {
            blurView.effect = AppGlassTheme.blurEffect(level: .elevated)
        }

        switch style {
        case .floatingIsland:
            bgCard.backgroundColor = glassOn ? glassTint : (isDark ? cardDark : cardLight)
            bgCard.layer.borderColor = glassOn ? glassBorder : (isDark ? UIColor.white.withAlphaComponent(0.12) : UIColor.black.withAlphaComponent(0.08)).cgColor
            bgCard.layer.borderWidth = glassOn ? 1.0 : 0.8
            bgCard.layer.shadowOpacity = isDark ? 0.35 : 0.12

        case .orbitCenter:
            // 磁吸：浅色模式下为浅灰凹槽，深色模式下为深黑凹槽；玻璃态叠加毛玻璃凹槽
            bgCard.backgroundColor = glassOn
                ? glassTint
                : (isDark
                    ? UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 0.98)
                    : UIColor(red: 0.90, green: 0.91, blue: 0.94, alpha: 0.96))
            bgCard.layer.borderColor = glassOn ? glassBorder : (isDark
                ? UIColor.white.withAlphaComponent(0.10)
                : UIColor.black.withAlphaComponent(0.08)).cgColor
            bgCard.layer.borderWidth = 1.0
            bgCard.layer.shadowOpacity = isDark ? 0.42 : 0.14

            // 凹陷内阴影槽描边
            bgInnerGroove.backgroundColor = .clear
            bgInnerGroove.layer.borderWidth = 1.2
            bgInnerGroove.layer.borderColor = (isDark
                ? UIColor.black.withAlphaComponent(0.48)
                : UIColor.white.withAlphaComponent(0.75)).cgColor

        case .spotlight:
            // 聚光：浅色模式浅灰磨砂带边框，深色模式深黑带细边框
            if isDark {
                bgCard.backgroundColor = glassOn
                    ? UIColor(red: 0.07, green: 0.09, blue: 0.14, alpha: 0.68)
                    : UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 0.95)
                bgCard.layer.borderColor = glassOn ? glassBorder : UIColor.white.withAlphaComponent(0.18).cgColor
                bgCard.layer.borderWidth = 1.0
                bgCard.layer.shadowOpacity = 0.42
            } else {
                bgCard.backgroundColor = glassOn ? glassTint : UIColor.white.withAlphaComponent(0.86)
                blurView.effect = glassOn ? AppGlassTheme.blurEffect(level: .elevated) : UIBlurEffect(style: .systemThinMaterialLight)
                bgCard.layer.borderColor = glassOn ? glassBorder : UIColor.black.withAlphaComponent(0.10).cgColor
                bgCard.layer.borderWidth = 1.0
                bgCard.layer.shadowOpacity = 0.14
            }

        case .frostedLens:
            bgCard.backgroundColor = glassOn
                ? glassTint
                : (isDark ? UIColor.white.withAlphaComponent(0.06) : UIColor.white.withAlphaComponent(0.28))
            bgCard.layer.borderColor = glassOn ? glassBorder : UIColor.white.withAlphaComponent(isDark ? 0.24 : 0.72).cgColor
            bgCard.layer.borderWidth = 1.0
            bgCard.layer.shadowOpacity = isDark ? 0.34 : 0.14
            blurView.effect = glassOn
                ? AppGlassTheme.blurEffect(level: .elevated)
                : UIBlurEffect(style: isDark ? .systemThinMaterialDark : .systemThinMaterialLight)

        case .drawerBookmark:
            drawerTrayView.backgroundColor = glassOn
                ? (isDark ? UIColor(red: 0.10, green: 0.12, blue: 0.18, alpha: 0.76) : UIColor(red: 0.24, green: 0.27, blue: 0.36, alpha: 0.72))
                : (isDark ? UIColor(red: 0.13, green: 0.14, blue: 0.18, alpha: 0.96) : UIColor(red: 0.28, green: 0.30, blue: 0.34, alpha: 0.90))
            drawerTrayView.layer.borderColor = glassOn ? glassBorder : UIColor.white.withAlphaComponent(isDark ? 0.10 : 0.28).cgColor
            drawerTrayView.layer.borderWidth = 0.9
            drawerLipView.backgroundColor = glassOn
                ? glassTint
                : (isDark ? UIColor(red: 0.20, green: 0.21, blue: 0.26, alpha: 1.0) : UIColor.white.withAlphaComponent(0.98))
            drawerLipHandle.backgroundColor = isDark
                ? UIColor.white.withAlphaComponent(0.28)
                : UIColor.black.withAlphaComponent(0.22)

        case .splitIslands:
            for pill in [splitLeftPill, splitRightPill] {
                pill.backgroundColor = glassOn ? glassTint : (isDark ? cardDark : cardLight)
                pill.layer.borderColor = glassOn ? glassBorder : (isDark
                    ? UIColor.white.withAlphaComponent(0.14)
                    : UIColor.black.withAlphaComponent(0.06)).cgColor
                pill.layer.borderWidth = glassOn ? 1.0 : 0.8
                pill.layer.shadowOpacity = isDark ? 0.36 : 0.14
            }
            // 双岛外圈：只要极淡一层，稍微看得见就行（无实心白底、无内圈硬边）
            outerHaloRing.backgroundColor = .clear
            outerHaloRing.layer.borderColor = (isDark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.black.withAlphaComponent(0.04)).cgColor
            outerHaloRing.layer.borderWidth = 0.6
            outerHaloRing.layer.shadowColor = accent.cgColor
            outerHaloRing.layer.shadowOpacity = isDark ? 0.06 : 0.04
            outerHaloRing.layer.shadowRadius = 4
            outerHaloRing.layer.shadowOffset = CGSize(width: 0, height: 1)

        default:
            bgCard.backgroundColor = glassOn ? glassTint : (isDark ? cardDark : cardLight)
            bgCard.layer.borderColor = glassOn ? glassBorder : (isDark
                ? UIColor.white.withAlphaComponent(0.12)
                : UIColor.black.withAlphaComponent(0.07)).cgColor
            bgCard.layer.borderWidth = glassOn ? 1.0 : 0.7
            bgCard.layer.shadowOpacity = isDark ? 0.36 : 0.12
        }

        // 聚光顶部单条灯带 + 顶部外溢柔光晕
        topGlowBar.backgroundColor = isDark ? UIColor(white: 0.98, alpha: 1) : accent
        topGlowBar.layer.shadowColor = (isDark ? UIColor.white : accent).cgColor
        topGlowBar.layer.shadowOpacity = isDark ? 0.95 : 0.60
        topGlowBar.layer.shadowRadius = 10
        topGlowBar.layer.shadowOffset = CGSize(width: 0, height: 1)

        topHaloLayer.colors = isDark
            ? [
                UIColor.white.withAlphaComponent(0.36).cgColor,
                accent.withAlphaComponent(0.22).cgColor,
                UIColor.clear.cgColor,
            ]
            : [
                accent.withAlphaComponent(0.26).cgColor,
                accent.withAlphaComponent(0.08).cgColor,
                UIColor.clear.cgColor,
            ]
        topHaloLayer.locations = [0, 0.45, 1]

        inkBlobLayer.fillColor = accent.cgColor
        inkBlobLayer.shadowColor = accent.cgColor

        beamLayer.colors = isDark
            ? [
                UIColor.white.withAlphaComponent(0.30).cgColor,
                accent.withAlphaComponent(0.50).cgColor,
                accent.withAlphaComponent(0.16).cgColor,
                accent.withAlphaComponent(0.0).cgColor,
            ]
            : [
                accent.withAlphaComponent(0.28).cgColor,
                accent.withAlphaComponent(0.16).cgColor,
                accent.withAlphaComponent(0.05).cgColor,
                accent.withAlphaComponent(0.0).cgColor,
            ]
        beamLayer.locations = [0, 0.25, 0.72, 1]

        // 弹线颜色
        elasticTrackLayer.strokeColor = (isDark
            ? UIColor.white.withAlphaComponent(0.16)
            : accent.withAlphaComponent(0.22)).cgColor
        elasticActiveLayer.strokeColor = accent.cgColor
        elasticLeftDot.backgroundColor = (isDark
            ? UIColor.white.withAlphaComponent(0.28)
            : accent.withAlphaComponent(0.38))
        elasticRightDot.backgroundColor = elasticLeftDot.backgroundColor
        indicatorDot.backgroundColor = accent
        indicatorDot.layer.cornerRadius = 3.5

        indicatorView.layer.shadowColor = accent.cgColor
        indicatorView.layer.shadowOpacity = 0.35
        indicatorView.layer.shadowRadius = 8
        indicatorView.layer.shadowOffset = CGSize(width: 0, height: 4)

        for (i, sb) in slotBackgrounds.enumerated() {
            sb.isHidden = style != .drawerBookmark
            let base = pastelColors[i % pastelColors.count]
            sb.backgroundColor = isDark ? base.withAlphaComponent(0.88) : base
            sb.layer.borderColor = UIColor.white.withAlphaComponent(isDark ? 0.32 : 0.68).cgColor
        }
    }

    /// 根据主题色生成高亮与深色两端，打造立体凸起渐变
    private func gradientPair(for color: UIColor) -> (light: UIColor, dark: UIColor) {
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if color.getHue(&h, saturation: &s, brightness: &b, alpha: &a) {
            let light = UIColor(hue: h, saturation: max(0, s * 0.78), brightness: min(1, b * 1.18), alpha: a)
            let dark = UIColor(hue: h, saturation: min(1, s * 1.08), brightness: max(0, b * 0.78), alpha: a)
            return (light, dark)
        }
        return (color, color)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutAllItems()
    }

    private func layoutAllItems() {
        let count = items.count
        guard count > 0, bounds.width > 40, bounds.height > 20 else { return }

        let isDark = traitCollection.userInterfaceStyle == .dark
        let accent = AppTheme.primaryColor
        let barH: CGFloat = style == .drawerBookmark ? 54 : 58
        let barY = bounds.height - barH - 4
        let barRect = CGRect(x: 0, y: barY, width: bounds.width, height: barH)

        bgCard.frame = barRect
        bgCard.layer.cornerRadius = barH / 2
        bgInnerGroove.frame = bgCard.bounds.insetBy(dx: 3.5, dy: 3.5)
        bgInnerGroove.layer.cornerRadius = bgInnerGroove.bounds.height / 2
        blurView.frame = bgCard.bounds
        blurView.layer.cornerRadius = bgCard.layer.cornerRadius
        beamLayer.frame = bgCard.bounds

        // 抽屉外层托盘 & 前景压条
        if style == .drawerBookmark {
            drawerTrayView.frame = CGRect(x: 0, y: barY - 2, width: bounds.width, height: barH + 2)
            drawerLipView.frame = CGRect(x: 4, y: barY + barH - 18, width: bounds.width - 8, height: 18)
            drawerLipHandle.frame = CGRect(x: (drawerLipView.bounds.width - 36) / 2, y: (drawerLipView.bounds.height - 4) / 2, width: 36, height: 4)
        }

        let slotW = bounds.width / CGFloat(count)
        let activeX = slotW * CGFloat(selectedIndex)
        let activeCenterX = activeX + slotW / 2

        // 默认重置渐变与描边
        indicatorView.isHidden = false
        indicatorView.alpha = 1
        indicatorView.layer.borderWidth = 0
        indicatorGradient.isHidden = true
        indicatorRim.borderWidth = 0
        indicatorDot.isHidden = style != .elasticLine

        for i in 0 ..< count {
            let isSel = (i == selectedIndex)
            let item = items[i]
            let iv = iconViews[i]
            let lbl = titleLabels[i]
            let btn = itemButtons[i]
            let sb = slotBackgrounds[i]

            let symCfg = UIImage.SymbolConfiguration(pointSize: isSel ? 19 : 18, weight: isSel ? .semibold : .regular)
            iv.image = UIImage(systemName: isSel ? item.selectedIcon : item.icon, withConfiguration: symCfg)

            var frame = CGRect(x: CGFloat(i) * slotW, y: barY, width: slotW, height: barH)
            var iconFrame = CGRect(x: (slotW - 24) / 2, y: (barH - 24) / 2, width: 24, height: 24)
            var lblFrame = CGRect(x: 2, y: barH - 16, width: slotW - 4, height: 13)
            var lblAlpha: CGFloat = 0
            var iconTint: UIColor = isDark ? .white.withAlphaComponent(0.70) : .secondaryLabel
            var textTint: UIColor = accent

            switch style {
            case .stretchPill:
                // 01 伸缩标签：选中项拉宽显示图标+文字，内容在胶囊内水平居中
                let selW = bounds.width * 0.30
                let unselW = (bounds.width - selW) / CGFloat(max(count - 1, 1))
                var curX: CGFloat = 0
                if i < selectedIndex {
                    curX = CGFloat(i) * unselW
                } else if i == selectedIndex {
                    curX = CGFloat(i) * unselW
                } else {
                    curX = CGFloat(i - 1) * unselW + selW
                }
                let w = isSel ? selW : unselW
                frame = CGRect(x: curX, y: barY, width: w, height: barH)
                if isSel {
                    let pillRect = frame.insetBy(dx: 5, dy: 7)
                    indicatorView.frame = pillRect
                    indicatorView.layer.cornerRadius = pillRect.height / 2
                    indicatorView.backgroundColor = isDark ? accent : UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1)
                    indicatorView.layer.shadowColor = (isDark ? accent : UIColor.black).cgColor
                    indicatorView.layer.shadowOpacity = isDark ? 0.38 : 0.20

                    // 计算「图标 + 间距 + 文字」实际宽度，在胶囊内严格居中
                    let iconSize: CGFloat = 20
                    let gap: CGFloat = 5
                    let textW = ceil(lbl.intrinsicContentSize.width)
                    let maxTextW = max(20, pillRect.width - 16 - iconSize - gap)
                    let clampedTextW = min(textW, maxTextW)
                    let groupW = iconSize + gap + clampedTextW
                    let startX = (w - groupW) / 2
                    iconFrame = CGRect(x: startX, y: (barH - iconSize) / 2, width: iconSize, height: iconSize)
                    lblFrame = CGRect(x: startX + iconSize + gap, y: (barH - 16) / 2, width: clampedTextW, height: 16)
                    lbl.textAlignment = .left
                    lblAlpha = 1
                    iconTint = .white
                    textTint = .white
                } else {
                    lblAlpha = 0
                    iconFrame = CGRect(x: (w - 22) / 2, y: (barH - 22) / 2, width: 22, height: 22)
                }

            case .floatingIsland:
                // 02 浮岛让位：选中项向上弹出圆岛，支持浅/深色
                iconTint = isSel ? .white : (isDark ? .white.withAlphaComponent(0.68) : .secondaryLabel)
                textTint = accent
                if isSel {
                    let orbSize: CGFloat = 48
                    indicatorView.frame = CGRect(x: activeCenterX - orbSize / 2, y: barY - 22, width: orbSize, height: orbSize)
                    indicatorView.layer.cornerRadius = orbSize / 2
                    indicatorView.backgroundColor = accent
                    iconFrame = CGRect(x: (slotW - 24) / 2, y: -10, width: 24, height: 24)
                    lblFrame = CGRect(x: 2, y: barH - 22, width: slotW - 4, height: 14)
                    lbl.textAlignment = .center
                    lblAlpha = 1
                }

            case .elasticLine:
                // 03 弹线落点：底部细线贴底，圆点落在波峰之上且与上方文字保留充足间距，不遮挡文字
                indicatorView.isHidden = true
                let lineY = barH - 4.5
                let leftX: CGFloat = 18
                let rightX = bounds.width - 18
                elasticLeftDot.frame = CGRect(x: leftX - 2.2, y: lineY - 2.2, width: 4.4, height: 4.4)
                elasticRightDot.frame = CGRect(x: rightX - 2.2, y: lineY - 2.2, width: 4.4, height: 4.4)

                let archHalfW: CGFloat = 32
                let archHeight: CGFloat = 4.2
                let peakX = min(max(activeCenterX, leftX + archHalfW * 0.5), rightX - archHalfW * 0.5)
                let startArchX = max(leftX, peakX - archHalfW)
                let endArchX = min(rightX, peakX + archHalfW)

                let trackPath = UIBezierPath()
                trackPath.move(to: CGPoint(x: leftX, y: lineY))
                if startArchX > leftX {
                    trackPath.addLine(to: CGPoint(x: startArchX, y: lineY))
                }
                trackPath.addCurve(
                    to: CGPoint(x: peakX, y: lineY - archHeight),
                    controlPoint1: CGPoint(x: startArchX + (peakX - startArchX) * 0.48, y: lineY),
                    controlPoint2: CGPoint(x: peakX - (peakX - startArchX) * 0.45, y: lineY - archHeight)
                )
                trackPath.addCurve(
                    to: CGPoint(x: endArchX, y: lineY),
                    controlPoint1: CGPoint(x: peakX + (endArchX - peakX) * 0.45, y: lineY - archHeight),
                    controlPoint2: CGPoint(x: endArchX - (endArchX - peakX) * 0.48, y: lineY)
                )
                if endArchX < rightX {
                    trackPath.addLine(to: CGPoint(x: rightX, y: lineY))
                }
                elasticTrackLayer.path = trackPath.cgPath

                let activePath = UIBezierPath()
                activePath.move(to: CGPoint(x: startArchX, y: lineY))
                activePath.addCurve(
                    to: CGPoint(x: peakX, y: lineY - archHeight),
                    controlPoint1: CGPoint(x: startArchX + (peakX - startArchX) * 0.48, y: lineY),
                    controlPoint2: CGPoint(x: peakX - (peakX - startArchX) * 0.45, y: lineY - archHeight)
                )
                activePath.addCurve(
                    to: CGPoint(x: endArchX, y: lineY),
                    controlPoint1: CGPoint(x: peakX + (endArchX - peakX) * 0.45, y: lineY - archHeight),
                    controlPoint2: CGPoint(x: endArchX - (endArchX - peakX) * 0.48, y: lineY)
                )
                elasticActiveLayer.path = activePath.cgPath

                // 小圆点稳稳落在波峰上（y ≈ 43.3），上方文字 bottom = 40，留出清晰间距
                indicatorDot.frame = CGRect(x: peakX - 2.75, y: barY + lineY - archHeight - 6.8, width: 5.5, height: 5.5)
                indicatorDot.layer.cornerRadius = 2.75

                iconTint = isSel ? accent : (isDark ? .white.withAlphaComponent(0.65) : .secondaryLabel)
                textTint = accent
                if isSel {
                    iconFrame = CGRect(x: (slotW - 21) / 2, y: 5, width: 21, height: 21)
                    lblFrame = CGRect(x: 2, y: 27, width: slotW - 4, height: 13)
                    lbl.textAlignment = .center
                    lblAlpha = 1
                } else {
                    iconFrame = CGRect(x: (slotW - 22) / 2, y: (barH - 22) / 2 - 2, width: 22, height: 22)
                }

            case .frostedLens:
                // 04 磨砂透镜：凸起玻璃球透镜（略高于胶囊），带高光渐变与玻璃亮边
                let lens: CGFloat = 62
                let lensFrame = CGRect(x: activeCenterX - lens / 2, y: barY + (barH - lens) / 2, width: lens, height: lens)
                indicatorView.frame = lensFrame
                indicatorView.layer.cornerRadius = lens / 2
                indicatorView.backgroundColor = .clear
                indicatorView.layer.borderWidth = 1.2
                indicatorView.layer.borderColor = UIColor.white.withAlphaComponent(isDark ? 0.65 : 0.92).cgColor
                indicatorView.layer.shadowColor = (isDark ? UIColor.black : accent).cgColor
                indicatorView.layer.shadowOpacity = isDark ? 0.45 : 0.22
                indicatorView.layer.shadowRadius = 10
                indicatorView.layer.shadowOffset = CGSize(width: 0, height: 4)

                indicatorGradient.isHidden = false
                indicatorGradient.frame = indicatorView.bounds
                indicatorGradient.cornerRadius = lens / 2
                indicatorGradient.colors = isDark
                    ? [
                        UIColor.white.withAlphaComponent(0.42).cgColor,
                        UIColor.white.withAlphaComponent(0.16).cgColor,
                        accent.withAlphaComponent(0.24).cgColor,
                    ]
                    : [
                        UIColor.white.withAlphaComponent(0.95).cgColor,
                        accent.withAlphaComponent(0.16).cgColor,
                        accent.withAlphaComponent(0.32).cgColor,
                    ]

                indicatorRim.frame = indicatorView.bounds.insetBy(dx: 1.8, dy: 1.8)
                indicatorRim.cornerRadius = indicatorRim.bounds.height / 2
                indicatorRim.borderWidth = 1.0
                indicatorRim.borderColor = UIColor.white.withAlphaComponent(isDark ? 0.35 : 0.85).cgColor

                iconTint = isSel ? (isDark ? .white : accent) : (isDark ? .white.withAlphaComponent(0.76) : .label.withAlphaComponent(0.72))
                lblAlpha = 0

            case .orbitCenter:
                // 06 环轨居中：参考图2 — 凹槽轨道内嵌入柔光渐变圆角方卡（图标 + 文字），不突兀
                let cardW = min(max(slotW * 0.90, 56), 68)
                let cardH: CGFloat = barH - 6
                let sqFrame = CGRect(x: activeCenterX - cardW / 2, y: barY + (barH - cardH) / 2, width: cardW, height: cardH)
                indicatorView.frame = sqFrame
                indicatorView.layer.cornerRadius = 15
                indicatorView.backgroundColor = .clear
                indicatorView.layer.borderWidth = 0.8
                indicatorView.layer.borderColor = UIColor.white.withAlphaComponent(isDark ? 0.55 : 0.85).cgColor
                indicatorView.layer.shadowColor = (isDark ? UIColor.black : accent).cgColor
                indicatorView.layer.shadowOpacity = isDark ? 0.30 : 0.14
                indicatorView.layer.shadowRadius = 7
                indicatorView.layer.shadowOffset = CGSize(width: 0, height: 2)

                indicatorGradient.isHidden = false
                indicatorGradient.frame = indicatorView.bounds
                indicatorGradient.cornerRadius = 15
                indicatorGradient.colors = isDark
                    ? [
                        UIColor.white.withAlphaComponent(0.95).cgColor,
                        accent.withAlphaComponent(0.38).cgColor,
                    ]
                    : [
                        UIColor.white.cgColor,
                        accent.withAlphaComponent(0.24).cgColor,
                    ]

                indicatorRim.borderWidth = 0

                if isSel {
                    iconFrame = CGRect(x: (slotW - 22) / 2, y: 8, width: 22, height: 22)
                    lblFrame = CGRect(x: 2, y: 33, width: slotW - 4, height: 14)
                    lbl.textAlignment = .center
                    lblAlpha = 1
                    iconTint = UIColor(red: 0.14, green: 0.15, blue: 0.20, alpha: 1)
                    textTint = UIColor(red: 0.14, green: 0.15, blue: 0.20, alpha: 1)
                } else {
                    iconTint = isDark ? .white.withAlphaComponent(0.68) : .secondaryLabel
                    lblAlpha = 0
                }

            case .drawerBookmark:
                // 07 抽屉书签：托盘内 5 张光泽文件夹卡片，选中项向上抽出显示图标+标题，底部被前景压条压住
                indicatorView.isHidden = true
                let insetX: CGFloat = 10
                let gap: CGFloat = 4
                let usableW = bounds.width - insetX * 2 - gap * CGFloat(max(count - 1, 1))
                let cardW = usableW / CGFloat(count)
                let cardX = insetX + CGFloat(i) * (cardW + gap)
                let baseBottom = barY + barH - 12
                let cardH: CGFloat = isSel ? 72 : 46
                let cardY = baseBottom - cardH
                sb.frame = CGRect(x: cardX, y: cardY, width: cardW, height: cardH)
                sb.layer.cornerRadius = 12
                sb.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
                sb.layer.shadowColor = UIColor.black.cgColor
                sb.layer.shadowOpacity = isSel ? 0.22 : 0.08
                sb.layer.shadowRadius = isSel ? 6 : 2
                sb.layer.shadowOffset = CGSize(width: 0, height: -2)
                slotGlossLayers[i].frame = sb.bounds
                slotNotches[i].isHidden = isSel
                slotNotches[i].frame = CGRect(x: (cardW - 18) / 2, y: 6, width: 18, height: 2.5)

                frame = sb.frame
                iconTint = UIColor(red: 0.14, green: 0.15, blue: 0.20, alpha: 1)
                textTint = UIColor(red: 0.14, green: 0.15, blue: 0.20, alpha: 1)
                if isSel {
                    iconFrame = CGRect(x: (cardW - 22) / 2, y: 12, width: 22, height: 22)
                    lblFrame = CGRect(x: 2, y: 37, width: cardW - 4, height: 14)
                    lbl.textAlignment = .center
                    lblAlpha = 1
                } else {
                    iconFrame = CGRect(x: (cardW - 20) / 2, y: 16, width: 20, height: 20)
                }

            case .spotlight:
                // 08 聚光追踪：细边框胶囊 + 顶部灯带及外溢柔光晕 + 明亮梯形光束
                indicatorView.isHidden = true
                let lampW: CGFloat = 36
                let lampH: CGFloat = 4.5
                topGlowBar.frame = CGRect(x: activeCenterX - lampW / 2, y: -1.5, width: lampW, height: lampH)
                topGlowBar.layer.cornerRadius = lampH / 2
                topHaloLayer.frame = CGRect(x: activeCenterX - 42, y: barY - 14, width: 84, height: 34)

                let beam = UIBezierPath()
                beam.move(to: CGPoint(x: activeCenterX - lampW / 2, y: 1.0))
                beam.addLine(to: CGPoint(x: activeCenterX + lampW / 2, y: 1.0))
                beam.addLine(to: CGPoint(x: activeCenterX + 42, y: barH))
                beam.addLine(to: CGPoint(x: activeCenterX - 42, y: barH))
                beam.close()
                beamMask.path = beam.cgPath

                iconTint = isSel ? (isDark ? .white : accent) : (isDark ? .white.withAlphaComponent(0.56) : .secondaryLabel)
                textTint = isDark ? .white : accent
                if isSel {
                    iconFrame = CGRect(x: (slotW - 22) / 2, y: 11, width: 22, height: 22)
                    lblFrame = CGRect(x: 2, y: 35, width: slotW - 4, height: 13)
                    lbl.textAlignment = .center
                    lblAlpha = 1
                }

            case .splitIslands:
                // 09 双岛开合：选中圆岛与主胶囊上下严格对齐，仅保留极淡一层光环轮廓
                let orb: CGFloat = barH
                let outerSize: CGFloat = orb + 4
                let gap: CGFloat = 10
                let orbX = min(max(activeCenterX - orb / 2, 0), bounds.width - orb)
                let orbCenter = CGPoint(x: orbX + orb / 2, y: barY + barH / 2)

                outerHaloRing.frame = CGRect(x: orbCenter.x - outerSize / 2, y: orbCenter.y - outerSize / 2, width: outerSize, height: outerSize)
                outerHaloRing.layer.cornerRadius = outerSize / 2

                let buttonSize: CGFloat = orb - 4
                indicatorView.frame = CGRect(x: orbCenter.x - buttonSize / 2, y: orbCenter.y - buttonSize / 2, width: buttonSize, height: buttonSize)
                indicatorView.layer.cornerRadius = buttonSize / 2
                indicatorView.backgroundColor = .clear
                indicatorView.layer.borderWidth = 0
                indicatorView.layer.shadowColor = accent.cgColor
                indicatorView.layer.shadowOpacity = 0.08
                indicatorView.layer.shadowRadius = 4
                indicatorView.layer.shadowOffset = CGSize(width: 0, height: 1)

                let pair = gradientPair(for: accent)
                indicatorGradient.isHidden = false
                indicatorGradient.frame = indicatorView.bounds
                indicatorGradient.cornerRadius = buttonSize / 2
                indicatorGradient.colors = [pair.light.cgColor, pair.dark.cgColor]

                indicatorRim.borderWidth = 0

                if selectedIndex == 0 {
                    splitLeftPill.isHidden = true
                } else {
                    splitLeftPill.isHidden = false
                    splitLeftPill.frame = CGRect(x: 0, y: barY, width: max(0, orbX - gap), height: barH)
                    splitLeftPill.layer.cornerRadius = barH / 2
                }
                if selectedIndex == count - 1 {
                    splitRightPill.isHidden = true
                } else {
                    splitRightPill.isHidden = false
                    let rx = orbX + orb + gap
                    splitRightPill.frame = CGRect(x: rx, y: barY, width: max(0, bounds.width - rx), height: barH)
                    splitRightPill.layer.cornerRadius = barH / 2
                }

                iconTint = isSel ? .white : (isDark ? .white.withAlphaComponent(0.75) : .label.withAlphaComponent(0.75))
                if isSel {
                    frame = CGRect(x: orbX, y: barY, width: orb, height: barH)
                    iconFrame = CGRect(x: (orb - 24) / 2, y: (barH - 24) / 2, width: 24, height: 24)
                }
                lblAlpha = 0

            case .inkDrop:
                // 10 墨滴相连：切换时通过标准 Metaball 切线贝塞尔绘制「花生 -> 沙漏 -> 细丝」液态融合动画
                indicatorView.isHidden = true
                if inkDisplayLink == nil {
                    let r: CGFloat = 25
                    inkBlobLayer.frame = bounds
                    inkBlobLayer.path = UIBezierPath(
                        ovalIn: CGRect(x: activeCenterX - r, y: barY + barH / 2 - r, width: r * 2, height: r * 2)
                    ).cgPath
                }
                iconTint = isSel ? .white : (isDark ? .white.withAlphaComponent(0.72) : .label.withAlphaComponent(0.82))
                lblAlpha = 0

            case .system:
                break
            }

            btn.frame = frame
            iv.frame = iconFrame
            iv.tintColor = iconTint
            lbl.frame = lblFrame
            lbl.textColor = textTint
            lbl.alpha = lblAlpha
        }
    }
}
