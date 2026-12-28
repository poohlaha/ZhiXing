import UIKit

/// 共享的下拉刷新动效视图（支持「水滴下拉：拉细+断开分离小水珠」与「弹性下拉：主题色弧形顶边回弹」）
final class WaterDropShapeView: UIView {
    private let primaryLayer = CAShapeLayer()
    private let detachDotLayer = CAShapeLayer()
    private let arcLayer = CAShapeLayer()
    private var isSpinning = false
    private var didBreakDrop = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear

        primaryLayer.fillColor = AppTheme.primaryColor.cgColor
        primaryLayer.shadowColor = AppTheme.primaryColor.cgColor
        primaryLayer.shadowOpacity = 0.20
        primaryLayer.shadowRadius = 4
        primaryLayer.shadowOffset = CGSize(width: 0, height: 2)
        layer.addSublayer(primaryLayer)

        detachDotLayer.fillColor = AppTheme.primaryColor.cgColor
        detachDotLayer.opacity = 0
        layer.addSublayer(detachDotLayer)

        arcLayer.fillColor = UIColor.clear.cgColor
        arcLayer.strokeColor = UIColor.white.cgColor
        arcLayer.lineWidth = 2.0
        arcLayer.lineCap = .round
        arcLayer.strokeStart = 0
        arcLayer.strokeEnd = 0
        layer.addSublayer(arcLayer)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateThemeColor),
            name: AppTheme.didChangeNotification,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func updateThemeColor() {
        primaryLayer.fillColor = AppTheme.primaryColor.cgColor
        primaryLayer.shadowColor = AppTheme.primaryColor.cgColor
        detachDotLayer.fillColor = AppTheme.primaryColor.cgColor
    }

    /// 实时跟手更新拉伸进度（0.0 = 隐藏, 0.0~1.0 = 拉动形变）
    func setPullProgress(_ raw: CGFloat) {
        let p = min(max(raw, 0), 1.0)
        let style = AppInteractionStyleManager.shared.refreshStyle
        if isSpinning { stopSpinning() }

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        guard bounds.width > 10, bounds.height > 10, p > 0.02 else {
            primaryLayer.path = nil
            detachDotLayer.path = nil
            detachDotLayer.opacity = 0
            arcLayer.path = nil
            arcLayer.strokeEnd = 0
            didBreakDrop = false
            CATransaction.commit()
            return
        }

        if style == .elastic {
            renderElasticPull(progress: p)
        } else {
            renderWaterDropPull(progress: p)
        }
        CATransaction.commit()
    }

    // MARK: - 样式 A：水滴下拉（精细小水滴 → 越拉越细 → 拉断瞬间分离小水珠落下）

    private func renderWaterDropPull(progress p: CGFloat) {
        let cx = bounds.width / 2
        let topR: CGFloat = 11.2 - 1.2 * p
        let topCy = max(topR + 6, bounds.height * 0.34)
        primaryLayer.shadowOpacity = 0.22

        if p >= 0.94 {
            // 到达阈值：水滴断开，顶部恢复精致小圆球 + 触发小水珠分离坠落
            let circle = UIBezierPath(arcCenter: CGPoint(x: cx, y: topCy), radius: topR, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            primaryLayer.path = circle.cgPath
            if !didBreakDrop {
                didBreakDrop = true
                spawnDetachedDroplet(cx: cx, startY: topCy + 30)
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        } else {
            didBreakDrop = false
            let norm = p / 0.94
            let bottomR: CGFloat = max(2.0, 9.8 - 7.8 * norm)
            let stretch = norm * min(38, max(22, bounds.height - topCy - 10))
            let bottomCy = topCy + stretch
            let waistW: CGFloat = max(1.4, bottomR * (0.85 - 0.30 * norm))
            let midY = topCy + (bottomCy - topCy) * 0.56

            let path = UIBezierPath()
            path.addArc(withCenter: CGPoint(x: cx, y: topCy), radius: topR, startAngle: .pi, endAngle: 0, clockwise: true)
            path.addQuadCurve(
                to: CGPoint(x: cx + bottomR, y: bottomCy),
                controlPoint: CGPoint(x: cx + waistW, y: midY)
            )
            path.addArc(withCenter: CGPoint(x: cx, y: bottomCy), radius: bottomR, startAngle: 0, endAngle: .pi, clockwise: true)
            path.addQuadCurve(
                to: CGPoint(x: cx - topR, y: topCy),
                controlPoint: CGPoint(x: cx - waistW, y: midY)
            )
            path.close()
            primaryLayer.path = path.cgPath
        }

        positionArc(center: CGPoint(x: cx, y: topCy), radius: topR * 0.54, strokeEnd: 0.16 + 0.64 * p)
    }

    private func spawnDetachedDroplet(cx: CGFloat, startY: CGFloat) {
        let dotR: CGFloat = 2.6
        detachDotLayer.path = UIBezierPath(arcCenter: CGPoint(x: cx, y: startY), radius: dotR, startAngle: 0, endAngle: .pi * 2, clockwise: true).cgPath
        detachDotLayer.opacity = 1
        detachDotLayer.removeAllAnimations()

        let move = CABasicAnimation(keyPath: "transform.translation.y")
        move.fromValue = 0
        move.toValue = 26
        move.duration = 0.32
        move.timingFunction = CAMediaTimingFunction(name: .easeIn)

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1.0
        fade.toValue = 0.0
        fade.duration = 0.32
        fade.timingFunction = CAMediaTimingFunction(name: .easeIn)

        let grp = CAAnimationGroup()
        grp.animations = [move, fade]
        grp.duration = 0.32
        grp.isRemovedOnCompletion = true
        detachDotLayer.add(grp, forKey: "waterdrop.detach")
        detachDotLayer.opacity = 0
    }

    // MARK: - 样式 B：弹性下拉（主题色顶边拉出平滑弧线，松手回弹平坦并旋转白圈）

    private func renderElasticPull(progress p: CGFloat) {
        let w = bounds.width
        let h = bounds.height
        let sideH = max(0, h * (0.42 + 0.36 * p))
        let sag = p * 26.0
        primaryLayer.shadowOpacity = 0

        let path = UIBezierPath()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: w, y: 0))
        path.addLine(to: CGPoint(x: w, y: sideH))
        path.addQuadCurve(to: CGPoint(x: 0, y: sideH), controlPoint: CGPoint(x: w / 2, y: min(h + 8, sideH + sag)))
        path.close()
        primaryLayer.path = path.cgPath

        let cy = min(h - 14, sideH * 0.56 + sag * 0.16)
        positionArc(center: CGPoint(x: w / 2, y: max(14, cy)), radius: 10.5, strokeEnd: 0.18 + 0.62 * p)
    }

    private func positionArc(center: CGPoint, radius: CGFloat, strokeEnd: CGFloat) {
        let side = radius * 2 + 6
        arcLayer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        arcLayer.position = center
        arcLayer.path = UIBezierPath(
            arcCenter: CGPoint(x: side / 2, y: side / 2),
            radius: radius,
            startAngle: -.pi / 2,
            endAngle: .pi * 1.5,
            clockwise: true
        ).cgPath
        arcLayer.strokeEnd = strokeEnd
    }

    /// 触发刷新状态：水滴回弹成圆球 / 弹性顶边弹回水平矩形 + 白色圆环旋转
    func startRefreshingAnimation() {
        let style = AppInteractionStyleManager.shared.refreshStyle
        let w = bounds.width
        let h = bounds.height
        let cx = w / 2

        let targetPath: CGPath
        let arcCenter: CGPoint
        let arcRadius: CGFloat

        if style == .elastic {
            let flatH = max(48, h)
            targetPath = UIBezierPath(rect: CGRect(x: 0, y: 0, width: w, height: flatH)).cgPath
            arcCenter = CGPoint(x: cx, y: flatH / 2)
            arcRadius = 11.0
            primaryLayer.shadowOpacity = 0
        } else {
            let r: CGFloat = 11.2
            let cy = h / 2
            targetPath = UIBezierPath(arcCenter: CGPoint(x: cx, y: cy), radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true).cgPath
            arcCenter = CGPoint(x: cx, y: cy)
            arcRadius = r * 0.54
            primaryLayer.shadowOpacity = 0.22
        }

        if let prevPath = primaryLayer.path {
            let snap = CABasicAnimation(keyPath: "path")
            snap.fromValue = prevPath
            snap.toValue = targetPath
            snap.duration = 0.22
            snap.timingFunction = style == .elastic
                ? CAMediaTimingFunction(controlPoints: 0.22, 1.35, 0.36, 1.0)
                : CAMediaTimingFunction(name: .easeOut)
            primaryLayer.add(snap, forKey: "refresh.snap")
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        primaryLayer.path = targetPath
        positionArc(center: arcCenter, radius: arcRadius, strokeEnd: 0.78)
        CATransaction.commit()

        if !isSpinning {
            isSpinning = true
            let rot = CABasicAnimation(keyPath: "transform.rotation.z")
            rot.fromValue = 0
            rot.toValue = Double.pi * 2
            rot.duration = 0.78
            rot.repeatCount = .infinity
            rot.timingFunction = CAMediaTimingFunction(name: .linear)
            rot.isRemovedOnCompletion = false
            arcLayer.add(rot, forKey: "refresh.spin")
        }
    }

    func stopSpinning() {
        isSpinning = false
        arcLayer.removeAnimation(forKey: "refresh.spin")
        primaryLayer.removeAnimation(forKey: "refresh.snap")
    }

    func reset() {
        stopSpinning()
        didBreakDrop = false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        primaryLayer.path = nil
        detachDotLayer.path = nil
        detachDotLayer.opacity = 0
        arcLayer.path = nil
        arcLayer.strokeEnd = 0
        CATransaction.commit()
    }
}

/// 自定义下拉刷新控件（直接继承 UIRefreshControl，无缝兼容水滴下拉 / 弹性下拉 / 系统默认）
final class WaterDropRefreshControl: UIRefreshControl {
    private let shapeView = WaterDropShapeView()
    private var didTriggerHaptic = false
    private var wasRefreshing = false

    override init() {
        super.init()
        addSubview(shapeView)
        applyCurrentStyle()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStyleChanged),
            name: .appInteractionStyleDidChange,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleStyleChanged() {
        applyCurrentStyle()
        setNeedsLayout()
    }

    private func applyCurrentStyle() {
        let custom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        tintColor = custom ? .clear : nil
        for v in subviews {
            if v !== shapeView { v.alpha = custom ? 0 : 1 }
        }
        shapeView.isHidden = !custom
        if !custom { shapeView.reset() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let custom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        guard custom else {
            shapeView.isHidden = true
            return
        }
        for v in subviews {
            if v !== shapeView { v.alpha = 0 }
        }
        shapeView.isHidden = false
        shapeView.frame = bounds

        if isRefreshing {
            if !wasRefreshing {
                wasRefreshing = true
                if !didTriggerHaptic {
                    didTriggerHaptic = true
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                shapeView.startRefreshingAnimation()
            }
        } else {
            wasRefreshing = false
            didTriggerHaptic = false
            let progress = min(max((bounds.height - 10) / 56.0, 0), 1.0)
            shapeView.setPullProgress(progress)
        }
    }

    override func endRefreshing() {
        wasRefreshing = false
        didTriggerHaptic = false
        shapeView.reset()
        super.endRefreshing()
    }
}
