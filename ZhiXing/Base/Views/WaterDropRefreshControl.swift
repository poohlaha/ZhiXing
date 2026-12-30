import UIKit

/// 共享的下拉刷新动效视图（支持「水滴下拉：顶部小水滴向下拉长并逐步膨大为饱满大水滴，松手才旋转加载」与「弹性下拉：主题色弧形顶边回弹」）
final class WaterDropShapeView: UIView {
    private let primaryLayer = CAShapeLayer()
    private let specularLayer = CAShapeLayer()
    private let arcLayer = CAShapeLayer()
    private var isSpinning = false
    private var didHitReadyThreshold = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear

        primaryLayer.fillColor = AppTheme.primaryColor.cgColor
        primaryLayer.shadowColor = AppTheme.primaryColor.cgColor
        primaryLayer.shadowOpacity = 0.24
        primaryLayer.shadowRadius = 6
        primaryLayer.shadowOffset = CGSize(width: 0, height: 3)
        layer.addSublayer(primaryLayer)

        specularLayer.fillColor = UIColor.clear.cgColor
        specularLayer.strokeColor = UIColor.white.withAlphaComponent(0.55).cgColor
        specularLayer.lineCap = .round
        specularLayer.lineWidth = 2.0
        layer.addSublayer(specularLayer)

        arcLayer.fillColor = UIColor.clear.cgColor
        arcLayer.strokeColor = UIColor.white.cgColor
        arcLayer.lineWidth = 2.1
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
    }

    /// 实时跟手更新拉伸进度（0.0 = 隐藏, 0.0~1.0 = 小水滴向下拉并逐步膨大成大水滴，待松手触发加载）
    func setPullProgress(_ raw: CGFloat) {
        let p = min(max(raw, 0), 1.0)
        let style = AppInteractionStyleManager.shared.refreshStyle
        if isSpinning { stopSpinning() }

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        guard bounds.width > 10, bounds.height > 10, p > 0.02 else {
            primaryLayer.path = nil
            specularLayer.path = nil
            arcLayer.path = nil
            arcLayer.strokeEnd = 0
            didHitReadyThreshold = false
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

    // MARK: - 样式 A：水滴下拉（小水滴从上方垂落向下拉 → 随下拉高度不断膨大为饱满大水滴 → 松开后才变圆旋转加载）

    private func renderWaterDropPull(progress p: CGFloat) {
        let cx = bounds.width / 2
        let eased = 1.0 - pow(1.0 - p, 1.35)

        // 下方水滴球体半径：从小水滴 (4.8pt) 随下拉逐步胀大成饱满大水滴 (14.6pt)
        let dropR: CGFloat = 4.8 + 9.8 * eased
        // 顶部尖端随下拉从顶部边缘被拉长成经典正立水滴轮廓（尖端在上、饱满大水滴在下）
        let topTipY: CGFloat = max(4.0, bounds.height * 0.14)
        let maxDropCy = max(topTipY + dropR * 1.45, bounds.height - dropR - 6.0)
        let stretch = dropR * 1.35 + p * min(22.0, max(8.0, maxDropCy - topTipY - dropR * 1.35))
        let dropCy = min(maxDropCy, topTipY + stretch)

        primaryLayer.shadowOpacity = Float(0.18 + 0.16 * p)
        primaryLayer.shadowRadius = 4.0 + 4.0 * p

        // 正立水滴贝塞尔轮廓：顶部微圆水滴尖 + 两侧向内收束的水滴腰线 + 底部饱满大圆肚
        let neckHeight = max(dropR * 0.9, dropCy - topTipY)
        let tipR: CGFloat = max(1.3, 2.2 - 0.8 * p)
        let ctrlTopY = topTipY + neckHeight * 0.42
        let ctrlBotY = dropCy - dropR * 0.56
        let sideOffset = dropR * 0.98

        let path = UIBezierPath()
        // 顶部柔和微尖
        path.addArc(
            withCenter: CGPoint(x: cx, y: topTipY + tipR),
            radius: tipR,
            startAngle: .pi * 1.15,
            endAngle: -.pi * 0.15,
            clockwise: true
        )
        // 右侧柔和 S 曲线连到下方大圆右侧
        path.addCurve(
            to: CGPoint(x: cx + sideOffset, y: dropCy),
            controlPoint1: CGPoint(x: cx + tipR + dropR * 0.16, y: ctrlTopY),
            controlPoint2: CGPoint(x: cx + dropR * 1.04, y: ctrlBotY)
        )
        // 下方饱满大圆肚（顺时针 0 → π）
        path.addArc(
            withCenter: CGPoint(x: cx, y: dropCy),
            radius: dropR,
            startAngle: 0,
            endAngle: .pi,
            clockwise: true
        )
        // 左侧柔和 S 曲线回到顶部微尖
        path.addCurve(
            to: CGPoint(x: cx - tipR * 0.88, y: topTipY + tipR * 0.55),
            controlPoint1: CGPoint(x: cx - dropR * 1.04, y: ctrlBotY),
            controlPoint2: CGPoint(x: cx - tipR - dropR * 0.16, y: ctrlTopY)
        )
        path.close()
        primaryLayer.path = path.cgPath

        // 左上角立体水滴高光弧，增强通透质感
        let specR = max(2.2, dropR * 0.62)
        let specPath = UIBezierPath(
            arcCenter: CGPoint(x: cx, y: dropCy),
            radius: specR,
            startAngle: .pi * 0.95,
            endAngle: .pi * 1.32,
            clockwise: true
        )
        specularLayer.path = specPath.cgPath
        specularLayer.lineWidth = max(1.4, dropR * 0.15)

        // 拉动过程中不旋转，仅在接近满格阈值时轻提示一次触感，等待用户松手才进入加载态
        arcLayer.path = nil
        arcLayer.strokeEnd = 0
        if p >= 0.96 {
            if !didHitReadyThreshold {
                didHitReadyThreshold = true
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
        } else {
            didHitReadyThreshold = false
        }
    }

    // MARK: - 样式 B：弹性下拉（主题色顶边拉出平滑弧线，松手回弹平坦并旋转白圈）

    private func renderElasticPull(progress p: CGFloat) {
        let w = bounds.width
        let h = bounds.height
        let sideH = max(0, h * (0.42 + 0.36 * p))
        let sag = p * 26.0
        primaryLayer.shadowOpacity = 0
        specularLayer.path = nil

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

    /// 松手触发加载：大水滴收束回弹为圆润水珠 + 白色圆环旋转加载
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
            let r: CGFloat = 13.8
            let cy = h / 2
            targetPath = UIBezierPath(arcCenter: CGPoint(x: cx, y: cy), radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true).cgPath
            arcCenter = CGPoint(x: cx, y: cy)
            arcRadius = r * 0.54
            primaryLayer.shadowOpacity = 0.28
        }

        if let prevPath = primaryLayer.path {
            let snap = CABasicAnimation(keyPath: "path")
            snap.fromValue = prevPath
            snap.toValue = targetPath
            snap.duration = 0.22
            snap.timingFunction = style == .elastic
                ? CAMediaTimingFunction(controlPoints: 0.22, 1.35, 0.36, 1.0)
                : CAMediaTimingFunction(controlPoints: 0.25, 1.25, 0.4, 1.0)
            primaryLayer.add(snap, forKey: "refresh.snap")
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        primaryLayer.path = targetPath
        specularLayer.path = nil
        positionArc(center: arcCenter, radius: arcRadius, strokeEnd: 0.76)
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
        didHitReadyThreshold = false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        primaryLayer.path = nil
        specularLayer.path = nil
        arcLayer.path = nil
        arcLayer.strokeEnd = 0
        CATransaction.commit()
    }
}

/// 自定义下拉刷新控件（继承 UIRefreshControl，兼容水滴下拉 / 弹性下拉 / 系统默认，严格实现「拉满成大水滴，松开才开始加载」）
final class WaterDropRefreshControl: UIRefreshControl {
    private let shapeView = WaterDropShapeView()
    private weak var observedScrollView: UIScrollView?
    private var offsetObservation: NSKeyValueObservation?
    private var pendingRefreshOnRelease = false
    private var isDispatchingDeferredRefresh = false
    private var wasRefreshing = false

    override init() {
        super.init()
        clipsToBounds = false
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
        offsetObservation?.invalidate()
        observedScrollView?.panGestureRecognizer.removeTarget(self, action: #selector(handleScrollPan(_:)))
        NotificationCenter.default.removeObserver(self)
    }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        if observedScrollView !== superview as? UIScrollView {
            offsetObservation?.invalidate()
            observedScrollView?.panGestureRecognizer.removeTarget(self, action: #selector(handleScrollPan(_:)))
            observedScrollView = superview as? UIScrollView
            observedScrollView?.panGestureRecognizer.addTarget(self, action: #selector(handleScrollPan(_:)))
            offsetObservation = observedScrollView?.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in
                self?.updateFromScrollOffset()
            }
        }
    }

    /// 拦截系统 UIRefreshControl 在手指未松开时就提前触发的刷新事件（同时覆盖 sendActions 与底层 sendAction 分发），严格延迟到松手才加载
    override func sendActions(for controlEvents: UIControl.Event) {
        let custom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        if custom,
           !isDispatchingDeferredRefresh,
           controlEvents.contains(.valueChanged),
           let sv = observedScrollView ?? (superview as? UIScrollView),
           sv.isDragging
        {
            pendingRefreshOnRelease = true
            updateFromScrollOffset()
            return
        }
        super.sendActions(for: controlEvents)
    }

    override func sendAction(_ action: Selector, to target: Any?, for event: UIEvent?) {
        let custom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        if custom,
           !isDispatchingDeferredRefresh,
           controlEvents(for: action, target: target),
           let sv = observedScrollView ?? (superview as? UIScrollView),
           sv.isDragging
        {
            pendingRefreshOnRelease = true
            updateFromScrollOffset()
            return
        }
        super.sendAction(action, to: target, for: event)
    }

    private func controlEvents(for _: Selector, target _: Any?) -> Bool {
        return true
    }

    @objc private func handleScrollPan(_ pan: UIPanGestureRecognizer) {
        guard pan.state == .ended || pan.state == .cancelled || pan.state == .failed else { return }
        let custom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        guard custom else { return }

        if pendingRefreshOnRelease {
            pendingRefreshOnRelease = false
            let pull = currentPullDistance()
            if pull < 44, bounds.height < 44 {
                wasRefreshing = false
                shapeView.reset()
                super.endRefreshing()
                return
            }
            wasRefreshing = true
            shapeView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: max(bounds.height, 60))
            shapeView.startRefreshingAnimation()
            isDispatchingDeferredRefresh = true
            super.sendActions(for: .valueChanged)
            isDispatchingDeferredRefresh = false
        } else if isRefreshing, !wasRefreshing {
            wasRefreshing = true
            shapeView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: max(bounds.height, 60))
            shapeView.startRefreshingAnimation()
        }
    }

    @objc private func handleStyleChanged() {
        applyCurrentStyle()
        updateFromScrollOffset()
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

    private func currentPullDistance() -> CGFloat {
        guard let sv = observedScrollView ?? (superview as? UIScrollView) else {
            return bounds.height
        }
        // adjustedContentInset.top 在刷新态包含 UIRefreshControl 自身高度，下拉时用 contentOffset 计算真实拉伸高度
        let baseInsetTop = isRefreshing ? max(0, sv.adjustedContentInset.top - bounds.height) : sv.adjustedContentInset.top
        return max(0, -(sv.contentOffset.y + baseInsetTop))
    }

    private func updateFromScrollOffset() {
        let custom = AppInteractionStyleManager.shared.refreshStyle.usesCustomShape
        guard custom else {
            shapeView.isHidden = true
            return
        }
        for v in subviews {
            if v !== shapeView { v.alpha = 0 }
        }
        shapeView.isHidden = false

        let sv = observedScrollView ?? (superview as? UIScrollView)
        let isDragging = sv?.isDragging ?? false
        let pull = currentPullDistance()

        if wasRefreshing {
            shapeView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: max(bounds.height, 60))
            return
        }

        if isRefreshing, !pendingRefreshOnRelease, !isDragging {
            wasRefreshing = true
            shapeView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: max(bounds.height, 60))
            shapeView.startRefreshingAnimation()
            return
        }

        // 实时跟手拉伸：从 0pt -> 84pt 平滑从小水滴膨大为饱满大水滴
        let displayH = max(pull, bounds.height)
        shapeView.frame = CGRect(x: 0, y: 0, width: bounds.width, height: displayH)
        let rawProgress = min(max((pull - 4.0) / 76.0, 0), 1.0)
        shapeView.setPullProgress(pendingRefreshOnRelease ? max(rawProgress, 0.98) : rawProgress)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateFromScrollOffset()
    }

    override func endRefreshing() {
        pendingRefreshOnRelease = false
        isDispatchingDeferredRefresh = false
        wasRefreshing = false
        shapeView.reset()
        super.endRefreshing()
    }
}
