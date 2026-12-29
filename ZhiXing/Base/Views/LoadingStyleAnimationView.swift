import UIKit

/// 6 款高质感百分比加载动效视图（真实 0%→100% 进度驱动，满进度触发完成演出后平滑展现页面，绝不循环重置；全面适配浅色/深色模式）
final class LoadingStyleAnimationView: UIView {
    private var style: LoadingStyle = .bouncingDots
    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0
    private var lastFrameTime: CFTimeInterval = 0

    // 真实进度状态机（0.0 ~ 1.0，单调推进）
    private var targetProgress: CGFloat = 0
    private var displayProgress: CGFloat = 0
    private var isFinishing = false
    private var isPreviewSimulating = false
    private var completionLatchTime: CFTimeInterval?
    private var didInvokeFinishCallback = false
    private var onFinishComplete: (() -> Void)?

    private let stage = UIView()
    private let stageSize = CGSize(width: 180, height: 152)

    // 通用底部百分比标签（弹跳三点 / 果冻吞球 / 火箭发射）
    private let bottomPercentLabel = UILabel()

    // 01 弹跳三点（凹槽 + 3D 球体渐变 + 高光点）
    private let dotTrack = UIView()
    private var dotHoles: [UIView] = []
    private var bouncingBalls: [UIView] = []

    // 02 流光圆环（外圈刻度 + 顺时针 0→100% 发光渐变进度弧 + 前端流光火花 + 中心百分比）
    private let tickLayer = CAShapeLayer()
    private let ringTrackLayer = CAShapeLayer()
    private let ringGlowUnderlay = CAShapeLayer()
    private let ringGradientLayer = CAGradientLayer()
    private let ringProgressMask = CAShapeLayer()
    private let ringSparkDot = UIView()
    private let ringInnerLabel = UILabel()

    // 03 果冻吞球（珊瑚粉 Q 弹果冻 + 糖球从正上方垂直下落被果冻顶凹吞并 + 张嘴闭嘴表情）
    private let jellyContainer = UIView()
    private let jellyGradient = CAGradientLayer()
    private let jellyMask = CAShapeLayer()
    private let jellyGloss = CAShapeLayer()
    private let jellyLeftEye = UIView()
    private let jellyRightEye = UIView()
    private let jellyLeftCheek = UIView()
    private let jellyRightCheek = UIView()
    private let jellyMouthLayer = CAShapeLayer()
    private let candyBall = UIView()

    // 06 水滴注满（立体 3D 玻璃水球 + 正上方悬垂滴落水滴 + 入水溅射双水花 + 渐变波浪液面 0→100% 充满）
    private let jarShadowHost = UIView()
    private let jarView = UIView()
    private let waveBackGradient = CAGradientLayer()
    private let waveBackMask = CAShapeLayer()
    private let waveFrontGradient = CAGradientLayer()
    private let waveFrontMask = CAShapeLayer()
    private let jarSpecularLayer = CAShapeLayer()
    private var bubbles: [UIView] = []
    private let fallingDrop = CAShapeLayer()
    private let dropHighlight = CAShapeLayer()
    private let splashLeftDot = UIView()
    private let splashRightDot = UIView()
    private let waterPercentLabel = UILabel()

    // 09 花瓣绽放（6 瓣水滴形渐变花瓣按进度一瓣一瓣弹性绽放 + 中心圆环百分比）
    private let petalsContainer = UIView()
    private var petalLayers: [CAGradientLayer] = []
    private let petalCenter = UIView()
    private let petalPercentLabel = UILabel()

    // 10 火箭发射（红白立体火箭 + 3 段逐格蓄满进度条；3 条全部 100% 满格后点火烟雾喷射直冲升空）
    private let rocketClipStage = UIView()
    private let rocketContainer = UIView()
    private let rocketFlameOuter = CAShapeLayer()
    private let rocketFlameInner = CAShapeLayer()
    private let rocketBody = CAShapeLayer()
    private let rocketNose = CAShapeLayer()
    private let rocketWindow = CAShapeLayer()
    private let rocketWindowGloss = CAShapeLayer()
    private let rocketLeftFin = CAShapeLayer()
    private let rocketRightFin = CAShapeLayer()
    private var rocketRivets: [UIView] = []
    private var launchSmokePuffs: [UIView] = []
    private var launchSegmentTracks: [UIView] = []
    private var launchSegmentFills: [UIView] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupHierarchy()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        displayLink?.invalidate()
    }

    func configure(style: LoadingStyle) {
        self.style = style
        dotTrack.isHidden = style != .bouncingDots
        bouncingBalls.forEach { $0.isHidden = style != .bouncingDots }

        tickLayer.isHidden = style != .glowingRing
        ringTrackLayer.isHidden = style != .glowingRing
        ringGlowUnderlay.isHidden = style != .glowingRing
        ringGradientLayer.isHidden = style != .glowingRing
        ringSparkDot.isHidden = style != .glowingRing
        ringInnerLabel.isHidden = style != .glowingRing

        jellyContainer.isHidden = style != .jellyBlob
        candyBall.isHidden = style != .jellyBlob

        jarShadowHost.isHidden = style != .waterDropFill
        fallingDrop.isHidden = style != .waterDropFill
        dropHighlight.isHidden = style != .waterDropFill
        splashLeftDot.isHidden = style != .waterDropFill
        splashRightDot.isHidden = style != .waterDropFill
        waterPercentLabel.isHidden = style != .waterDropFill

        petalsContainer.isHidden = style != .bloomingPetals
        petalCenter.isHidden = style != .bloomingPetals

        rocketClipStage.isHidden = style != .rocketLaunch
        launchSegmentTracks.forEach { $0.isHidden = style != .rocketLaunch }

        bottomPercentLabel.isHidden = !(style == .bouncingDots || style == .jellyBlob || style == .rocketLaunch)

        updateColors()
        setNeedsLayout()
    }

    /// 真实网页加载启动（从 0% 开始，由 `setProgress(_:)` 与 `finish(completion:)` 驱动）
    func start() {
        resetProgressState()
        isPreviewSimulating = false
        targetProgress = 0.08
        startDisplayLink()
    }

    /// 设置页预览模式：流畅演示一次完整 0% → 100% 加载与满格完成演出，完成后回调关闭，不循环重复
    func startPreview(onComplete: @escaping () -> Void) {
        resetProgressState()
        isPreviewSimulating = true
        onFinishComplete = onComplete
        targetProgress = 0.0
        startDisplayLink()
    }

    /// 同步真实加载进度（0.0 ~ 1.0，单调不回退）
    func setProgress(_ progress: CGFloat) {
        guard !isPreviewSimulating else { return }
        let clamped = max(0.0, min(1.0, progress))
        if clamped >= 1.0 {
            targetProgress = 1.0
        } else {
            // 尚未最终完成前，最多平滑推进至 0.96，等待 didFinish / finish() 触达 100%
            targetProgress = max(targetProgress, min(0.96, clamped))
        }
    }

    /// 页面加载完毕：平滑冲刺到 100% 并播放满进度完成演出（如火箭满条发射），随后触发 completion 展现页面
    func finish(completion: (() -> Void)? = nil) {
        if let completion {
            onFinishComplete = completion
        }
        isFinishing = true
        targetProgress = 1.0
        if displayLink == nil {
            didInvokeFinishCallback = true
            let cb = onFinishComplete
            onFinishComplete = nil
            cb?()
        }
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        onFinishComplete = nil
    }

    private func resetProgressState() {
        targetProgress = 0
        displayProgress = 0
        isFinishing = false
        completionLatchTime = nil
        didInvokeFinishCallback = false
        onFinishComplete = nil
        rocketContainer.transform = .identity
        rocketContainer.alpha = 1
        launchSmokePuffs.forEach { $0.alpha = 0 }
        splashLeftDot.alpha = 0
        splashRightDot.alpha = 0
    }

    private func startDisplayLink() {
        let now = CACurrentMediaTime()
        startTime = now
        lastFrameTime = now
        displayLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        displayLink = link
        step()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateColors()
        }
    }

    // MARK: - 视图层级搭建

    private func setupHierarchy() {
        isUserInteractionEnabled = false
        stage.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stage)
        NSLayoutConstraint.activate([
            stage.centerXAnchor.constraint(equalTo: centerXAnchor),
            stage.centerYAnchor.constraint(equalTo: centerYAnchor),
            stage.widthAnchor.constraint(equalToConstant: stageSize.width),
            stage.heightAnchor.constraint(equalToConstant: stageSize.height),
        ])

        setupBouncingDots()
        setupGlowingRing()
        setupJellyBlob()
        setupWaterDropFill()
        setupBloomingPetals()
        setupRocketLaunch()

        bottomPercentLabel.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        bottomPercentLabel.textAlignment = .center
        bottomPercentLabel.frame = CGRect(x: 20, y: 128, width: 140, height: 20)
        stage.addSubview(bottomPercentLabel)

        updateColors()
        layoutStaticShapes()
    }

    private func setupBouncingDots() {
        dotTrack.frame = CGRect(x: 22, y: 50, width: 136, height: 48)
        dotTrack.layer.cornerRadius = 24
        dotTrack.layer.borderWidth = 1.0
        dotTrack.layer.shadowColor = UIColor.black.cgColor
        dotTrack.layer.shadowOpacity = 0.14
        dotTrack.layer.shadowRadius = 10
        dotTrack.layer.shadowOffset = CGSize(width: 0, height: 5)
        stage.addSubview(dotTrack)

        let ballPairs: [(UIColor, UIColor)] = [
            (UIColor(red: 0.36, green: 0.90, blue: 0.64, alpha: 1), UIColor(red: 0.06, green: 0.60, blue: 0.36, alpha: 1)),
            (UIColor(red: 0.36, green: 0.90, blue: 0.64, alpha: 1), UIColor(red: 0.06, green: 0.60, blue: 0.36, alpha: 1)),
            (UIColor(red: 0.42, green: 0.66, blue: 1.00, alpha: 1), UIColor(red: 0.08, green: 0.28, blue: 0.88, alpha: 1)),
        ]
        for i in 0 ..< 3 {
            let hole = UIView()
            hole.frame = CGRect(x: 24 + CGFloat(i) * 34, y: 12, width: 24, height: 24)
            hole.layer.cornerRadius = 12
            hole.layer.borderWidth = 0.8
            dotTrack.addSubview(hole)
            dotHoles.append(hole)

            let ball = UIView()
            ball.bounds = CGRect(x: 0, y: 0, width: 22, height: 22)
            ball.layer.cornerRadius = 11
            let g = CAGradientLayer()
            g.frame = ball.bounds
            g.cornerRadius = 11
            g.type = .radial
            g.startPoint = CGPoint(x: 0.32, y: 0.28)
            g.endPoint = CGPoint(x: 1.0, y: 1.0)
            g.colors = [ballPairs[i].0.cgColor, ballPairs[i].1.cgColor]
            ball.layer.addSublayer(g)

            let spec = UIView(frame: CGRect(x: 5, y: 4, width: 5, height: 4))
            spec.backgroundColor = UIColor.white.withAlphaComponent(0.75)
            spec.layer.cornerRadius = 2
            ball.addSubview(spec)

            ball.layer.shadowColor = ballPairs[i].1.cgColor
            ball.layer.shadowOpacity = 0.35
            ball.layer.shadowRadius = 4
            ball.layer.shadowOffset = CGSize(width: 0, height: 2)
            stage.addSubview(ball)
            bouncingBalls.append(ball)
        }
    }

    private func setupGlowingRing() {
        ringTrackLayer.fillColor = UIColor.clear.cgColor
        ringTrackLayer.lineWidth = 7.0
        stage.layer.addSublayer(ringTrackLayer)

        tickLayer.fillColor = UIColor.clear.cgColor
        tickLayer.lineWidth = 1.15
        stage.layer.addSublayer(tickLayer)

        // 发光底层弧线（随进度从 0% 顺时针填满至 100%）
        ringGlowUnderlay.fillColor = UIColor.clear.cgColor
        ringGlowUnderlay.lineWidth = 7.0
        ringGlowUnderlay.lineCap = .round
        ringGlowUnderlay.strokeColor = UIColor(red: 1.0, green: 0.62, blue: 0.16, alpha: 0.92).cgColor
        ringGlowUnderlay.shadowColor = UIColor(red: 1.0, green: 0.50, blue: 0.08, alpha: 1).cgColor
        ringGlowUnderlay.shadowOpacity = 0.95
        ringGlowUnderlay.shadowRadius = 10
        ringGlowUnderlay.shadowOffset = .zero
        ringGlowUnderlay.strokeStart = 0
        ringGlowUnderlay.strokeEnd = 0
        stage.layer.addSublayer(ringGlowUnderlay)

        // 渐变流光进度环（由 ringProgressMask 控制 0→1 顺时针充满）
        ringGradientLayer.frame = CGRect(x: 34, y: 20, width: 112, height: 112)
        ringGradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        ringGradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        ringGradientLayer.colors = [
            UIColor(red: 1.0, green: 0.86, blue: 0.36, alpha: 1).cgColor,
            UIColor(red: 1.0, green: 0.60, blue: 0.14, alpha: 1).cgColor,
            UIColor(red: 0.98, green: 0.38, blue: 0.22, alpha: 1).cgColor,
        ]
        ringProgressMask.fillColor = UIColor.clear.cgColor
        ringProgressMask.strokeColor = UIColor.black.cgColor
        ringProgressMask.lineWidth = 7.0
        ringProgressMask.lineCap = .round
        ringProgressMask.strokeStart = 0
        ringProgressMask.strokeEnd = 0
        ringProgressMask.path = UIBezierPath(
            arcCenter: CGPoint(x: 56, y: 56),
            radius: 43,
            startAngle: -.pi / 2,
            endAngle: 1.5 * .pi,
            clockwise: true
        ).cgPath
        ringGradientLayer.mask = ringProgressMask
        stage.layer.addSublayer(ringGradientLayer)

        // 进度前端流光火星点
        ringSparkDot.bounds = CGRect(x: 0, y: 0, width: 10, height: 10)
        ringSparkDot.layer.cornerRadius = 5
        ringSparkDot.backgroundColor = .white
        ringSparkDot.layer.shadowColor = UIColor(red: 1.0, green: 0.62, blue: 0.12, alpha: 1).cgColor
        ringSparkDot.layer.shadowOpacity = 1.0
        ringSparkDot.layer.shadowRadius = 8
        ringSparkDot.layer.shadowOffset = .zero
        stage.addSubview(ringSparkDot)

        ringInnerLabel.font = .monospacedDigitSystemFont(ofSize: 23, weight: .bold)
        ringInnerLabel.textAlignment = .center
        ringInnerLabel.frame = CGRect(x: 40, y: 62, width: 100, height: 28)
        stage.addSubview(ringInnerLabel)
    }

    private func setupJellyBlob() {
        // 从正上方垂直落下的 3D 糖球（置于果冻下方图层或入肚时淡出）
        candyBall.bounds = CGRect(x: 0, y: 0, width: 16, height: 16)
        candyBall.layer.cornerRadius = 8
        let cg = CAGradientLayer()
        cg.frame = candyBall.bounds
        cg.cornerRadius = 8
        cg.type = .radial
        cg.startPoint = CGPoint(x: 0.32, y: 0.28)
        cg.endPoint = CGPoint(x: 1.0, y: 1.0)
        cg.colors = [
            UIColor(red: 1.0, green: 0.94, blue: 0.56, alpha: 1).cgColor,
            UIColor(red: 1.0, green: 0.68, blue: 0.16, alpha: 1).cgColor,
        ]
        candyBall.layer.addSublayer(cg)
        let cSpec = UIView(frame: CGRect(x: 3.5, y: 3, width: 4, height: 3))
        cSpec.backgroundColor = UIColor.white.withAlphaComponent(0.85)
        cSpec.layer.cornerRadius = 1.5
        candyBall.addSubview(cSpec)
        candyBall.layer.shadowColor = UIColor.orange.cgColor
        candyBall.layer.shadowOpacity = 0.50
        candyBall.layer.shadowRadius = 5
        candyBall.layer.shadowOffset = CGSize(width: 0, height: 2)
        stage.addSubview(candyBall)

        // 果冻主体置于下半区居中，正上方留出清晰落球空间
        jellyContainer.frame = CGRect(x: 46, y: 46, width: 88, height: 74)
        jellyGradient.frame = jellyContainer.bounds
        jellyGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        jellyGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        jellyGradient.colors = [
            UIColor(red: 1.0, green: 0.56, blue: 0.54, alpha: 0.96).cgColor,
            UIColor(red: 0.98, green: 0.32, blue: 0.32, alpha: 0.98).cgColor,
            UIColor(red: 1.0, green: 0.58, blue: 0.36, alpha: 0.96).cgColor,
        ]
        jellyGradient.mask = jellyMask
        jellyContainer.layer.addSublayer(jellyGradient)
        jellyContainer.layer.shadowColor = UIColor(red: 0.96, green: 0.32, blue: 0.28, alpha: 1).cgColor
        jellyContainer.layer.shadowOpacity = 0.30
        jellyContainer.layer.shadowRadius = 10
        jellyContainer.layer.shadowOffset = CGSize(width: 0, height: 6)

        jellyGloss.fillColor = UIColor.white.withAlphaComponent(0.52).cgColor
        jellyContainer.layer.addSublayer(jellyGloss)

        for cheek in [jellyLeftCheek, jellyRightCheek] {
            cheek.backgroundColor = UIColor(red: 1.0, green: 0.34, blue: 0.48, alpha: 0.50)
            cheek.layer.cornerRadius = 4.5
            jellyContainer.addSubview(cheek)
        }
        jellyLeftCheek.frame = CGRect(x: 16, y: 44, width: 12, height: 7)
        jellyRightCheek.frame = CGRect(x: 60, y: 44, width: 12, height: 7)

        for eye in [jellyLeftEye, jellyRightEye] {
            eye.backgroundColor = UIColor(red: 0.16, green: 0.10, blue: 0.10, alpha: 1)
            eye.layer.cornerRadius = 3.8
            let dot = UIView(frame: CGRect(x: 1.8, y: 1.2, width: 2.3, height: 2.3))
            dot.backgroundColor = .white
            dot.layer.cornerRadius = 1.15
            eye.addSubview(dot)
            jellyContainer.addSubview(eye)
        }
        jellyLeftEye.frame = CGRect(x: 25, y: 36, width: 7.6, height: 7.6)
        jellyRightEye.frame = CGRect(x: 55.4, y: 36, width: 7.6, height: 7.6)

        jellyMouthLayer.lineCap = .round
        jellyMouthLayer.lineWidth = 2.2
        jellyContainer.layer.addSublayer(jellyMouthLayer)
        stage.addSubview(jellyContainer)
    }

    private func setupWaterDropFill() {
        // 立体发光球体容器（96×96，带外发光阴影、内高光月牙与饱满渐变液体）
        jarShadowHost.frame = CGRect(x: 42, y: 36, width: 96, height: 96)
        jarShadowHost.layer.cornerRadius = 48
        jarShadowHost.layer.shadowColor = UIColor(red: 0.08, green: 0.56, blue: 1.0, alpha: 1).cgColor
        jarShadowHost.layer.shadowOpacity = 0.34
        jarShadowHost.layer.shadowRadius = 14
        jarShadowHost.layer.shadowOffset = CGSize(width: 0, height: 6)
        jarShadowHost.layer.shadowPath = UIBezierPath(ovalIn: jarShadowHost.bounds).cgPath
        stage.addSubview(jarShadowHost)

        jarView.frame = jarShadowHost.bounds
        jarView.layer.cornerRadius = 48
        jarView.layer.borderWidth = 2.6
        jarView.clipsToBounds = true
        jarShadowHost.addSubview(jarView)

        waveBackGradient.frame = jarView.bounds
        waveBackGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        waveBackGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        waveBackGradient.colors = [
            UIColor(red: 0.34, green: 0.80, blue: 1.0, alpha: 0.72).cgColor,
            UIColor(red: 0.10, green: 0.54, blue: 0.98, alpha: 0.82).cgColor,
        ]
        waveBackGradient.mask = waveBackMask
        jarView.layer.addSublayer(waveBackGradient)

        waveFrontGradient.frame = jarView.bounds
        waveFrontGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        waveFrontGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        waveFrontGradient.colors = [
            UIColor(red: 0.16, green: 0.68, blue: 1.0, alpha: 0.94).cgColor,
            UIColor(red: 0.04, green: 0.38, blue: 0.94, alpha: 0.98).cgColor,
        ]
        waveFrontGradient.mask = waveFrontMask
        jarView.layer.addSublayer(waveFrontGradient)

        for _ in 0 ..< 5 {
            let b = UIView()
            b.backgroundColor = UIColor.white.withAlphaComponent(0.68)
            b.layer.cornerRadius = 2.5
            jarView.addSubview(b)
            bubbles.append(b)
        }

        // 3D 玻璃球左上角立体弧面反光
        let specPath = UIBezierPath(
            arcCenter: CGPoint(x: 48, y: 48),
            radius: 38,
            startAngle: .pi * 1.08,
            endAngle: .pi * 1.40,
            clockwise: true
        )
        jarSpecularLayer.path = specPath.cgPath
        jarSpecularLayer.fillColor = UIColor.clear.cgColor
        jarSpecularLayer.strokeColor = UIColor.white.withAlphaComponent(0.62).cgColor
        jarSpecularLayer.lineWidth = 4.2
        jarSpecularLayer.lineCap = .round
        jarView.layer.addSublayer(jarSpecularLayer)

        // 正中央（x=90）立体水滴落下 + 溅起双水花
        fallingDrop.fillColor = UIColor(red: 0.18, green: 0.68, blue: 1.0, alpha: 1).cgColor
        fallingDrop.shadowColor = UIColor(red: 0.08, green: 0.52, blue: 1.0, alpha: 1).cgColor
        fallingDrop.shadowOpacity = 0.55
        fallingDrop.shadowRadius = 6
        fallingDrop.shadowOffset = CGSize(width: 0, height: 2)
        let dropPath = UIBezierPath()
        dropPath.move(to: CGPoint(x: 0, y: -12))
        dropPath.addCurve(to: CGPoint(x: 7.8, y: 3.5), controlPoint1: CGPoint(x: 4.4, y: -5), controlPoint2: CGPoint(x: 7.8, y: 0))
        dropPath.addArc(withCenter: CGPoint(x: 0, y: 3.5), radius: 7.8, startAngle: 0, endAngle: .pi, clockwise: true)
        dropPath.addCurve(to: CGPoint(x: 0, y: -12), controlPoint1: CGPoint(x: -7.8, y: 0), controlPoint2: CGPoint(x: -4.4, y: -5))
        fallingDrop.path = dropPath.cgPath
        stage.layer.addSublayer(fallingDrop)

        dropHighlight.fillColor = UIColor.white.withAlphaComponent(0.82).cgColor
        dropHighlight.path = UIBezierPath(ovalIn: CGRect(x: -3.6, y: -0.5, width: 3.0, height: 4.8)).cgPath
        fallingDrop.addSublayer(dropHighlight)

        for dot in [splashLeftDot, splashRightDot] {
            dot.bounds = CGRect(x: 0, y: 0, width: 6, height: 6)
            dot.layer.cornerRadius = 3
            dot.backgroundColor = UIColor(red: 0.36, green: 0.82, blue: 1.0, alpha: 1)
            dot.alpha = 0
            stage.addSubview(dot)
        }

        waterPercentLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .bold)
        waterPercentLabel.textAlignment = .center
        waterPercentLabel.frame = CGRect(x: 42, y: 71, width: 96, height: 28)
        waterPercentLabel.layer.shadowColor = UIColor.black.cgColor
        waterPercentLabel.layer.shadowOpacity = 0.26
        waterPercentLabel.layer.shadowRadius = 3
        waterPercentLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        stage.addSubview(waterPercentLabel)
    }

    private func setupBloomingPetals() {
        petalsContainer.frame = CGRect(x: 34, y: 20, width: 112, height: 112)
        // 真实柔和花瓣轮廓（水滴叶瓣形）
        let petalW: CGFloat = 32
        let petalH: CGFloat = 46
        let petalShape = UIBezierPath()
        petalShape.move(to: CGPoint(x: petalW / 2, y: petalH))
        petalShape.addCurve(
            to: CGPoint(x: petalW / 2, y: 0),
            controlPoint1: CGPoint(x: -2, y: petalH * 0.64),
            controlPoint2: CGPoint(x: 2, y: petalH * 0.18)
        )
        petalShape.addCurve(
            to: CGPoint(x: petalW / 2, y: petalH),
            controlPoint1: CGPoint(x: petalW - 2, y: petalH * 0.18),
            controlPoint2: CGPoint(x: petalW + 2, y: petalH * 0.64)
        )
        petalShape.close()

        let palette: [(UIColor, UIColor)] = [
            (UIColor(red: 0.72, green: 0.50, blue: 1.00, alpha: 0.88), UIColor(red: 0.56, green: 0.38, blue: 0.96, alpha: 0.40)),
            (UIColor(red: 0.86, green: 0.50, blue: 0.98, alpha: 0.88), UIColor(red: 0.70, green: 0.38, blue: 0.92, alpha: 0.40)),
            (UIColor(red: 0.96, green: 0.54, blue: 0.86, alpha: 0.88), UIColor(red: 0.82, green: 0.40, blue: 0.78, alpha: 0.40)),
            (UIColor(red: 0.76, green: 0.54, blue: 1.00, alpha: 0.88), UIColor(red: 0.58, green: 0.40, blue: 0.96, alpha: 0.40)),
            (UIColor(red: 0.64, green: 0.58, blue: 1.00, alpha: 0.88), UIColor(red: 0.48, green: 0.42, blue: 0.96, alpha: 0.40)),
            (UIColor(red: 0.90, green: 0.52, blue: 0.94, alpha: 0.88), UIColor(red: 0.74, green: 0.38, blue: 0.88, alpha: 0.40)),
        ]

        for i in 0 ..< 6 {
            let g = CAGradientLayer()
            g.bounds = CGRect(x: 0, y: 0, width: petalW, height: petalH)
            g.anchorPoint = CGPoint(x: 0.5, y: 0.94)
            g.position = CGPoint(x: 56, y: 56)
            g.startPoint = CGPoint(x: 0.5, y: 0)
            g.endPoint = CGPoint(x: 0.5, y: 1)
            g.colors = [palette[i].0.cgColor, palette[i].1.cgColor]

            let mask = CAShapeLayer()
            mask.path = petalShape.cgPath
            g.mask = mask

            let rim = CAShapeLayer()
            rim.path = petalShape.cgPath
            rim.fillColor = UIColor.clear.cgColor
            rim.strokeColor = UIColor.white.withAlphaComponent(0.55).cgColor
            rim.lineWidth = 1.0
            g.addSublayer(rim)

            g.opacity = 0
            petalsContainer.layer.addSublayer(g)
            petalLayers.append(g)
        }
        stage.addSubview(petalsContainer)

        petalCenter.frame = CGRect(x: 67, y: 53, width: 46, height: 46)
        petalCenter.layer.cornerRadius = 23
        petalCenter.layer.borderWidth = 1.0
        petalCenter.layer.shadowColor = UIColor(red: 0.52, green: 0.34, blue: 0.92, alpha: 1).cgColor
        petalCenter.layer.shadowOpacity = 0.22
        petalCenter.layer.shadowRadius = 8
        petalCenter.layer.shadowOffset = CGSize(width: 0, height: 3)
        petalPercentLabel.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        petalPercentLabel.textAlignment = .center
        petalPercentLabel.frame = petalCenter.bounds
        petalCenter.addSubview(petalPercentLabel)
        stage.addSubview(petalCenter)
    }

    private func setupRocketLaunch() {
        // 火箭升空裁剪窗（底部对齐发射台，火箭满格后向上冲出窗外）
        rocketClipStage.frame = CGRect(x: 20, y: 0, width: 140, height: 108)
        rocketClipStage.clipsToBounds = true
        stage.addSubview(rocketClipStage)

        // 点火升空时的发射台烟雾团
        for _ in 0 ..< 4 {
            let puff = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 16))
            puff.layer.cornerRadius = 8
            puff.backgroundColor = UIColor.white.withAlphaComponent(0.85)
            puff.alpha = 0
            rocketClipStage.addSubview(puff)
            launchSmokePuffs.append(puff)
        }

        // 3 段底部蓄力槽（每格内部包含平滑向右填满的橙金进度填充条）
        for i in 0 ..< 3 {
            let track = UIView(frame: CGRect(x: 34 + CGFloat(i) * 38, y: 112, width: 34, height: 7))
            track.layer.cornerRadius = 3.5
            track.layer.borderWidth = 0.8
            track.clipsToBounds = true

            let fill = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 7))
            fill.layer.cornerRadius = 3.5
            fill.backgroundColor = UIColor(red: 1.0, green: 0.48, blue: 0.14, alpha: 1)
            track.addSubview(fill)

            stage.addSubview(track)
            launchSegmentTracks.append(track)
            launchSegmentFills.append(fill)
        }

        rocketContainer.frame = CGRect(x: 46, y: 24, width: 48, height: 76)
        rocketFlameOuter.fillColor = UIColor(red: 1.0, green: 0.42, blue: 0.10, alpha: 0.95).cgColor
        rocketFlameInner.fillColor = UIColor(red: 1.0, green: 0.92, blue: 0.36, alpha: 0.98).cgColor
        rocketLeftFin.fillColor = UIColor(red: 0.94, green: 0.22, blue: 0.16, alpha: 1).cgColor
        rocketRightFin.fillColor = UIColor(red: 0.94, green: 0.22, blue: 0.16, alpha: 1).cgColor
        rocketBody.fillColor = UIColor(white: 0.96, alpha: 1).cgColor
        rocketBody.strokeColor = UIColor.black.withAlphaComponent(0.14).cgColor
        rocketBody.lineWidth = 1.0
        rocketNose.fillColor = UIColor(red: 0.94, green: 0.22, blue: 0.16, alpha: 1).cgColor
        rocketWindow.fillColor = UIColor(red: 0.18, green: 0.58, blue: 0.98, alpha: 1).cgColor
        rocketWindow.strokeColor = UIColor.white.cgColor
        rocketWindow.lineWidth = 1.8
        rocketWindowGloss.fillColor = UIColor.white.withAlphaComponent(0.68).cgColor
        rocketWindowGloss.path = UIBezierPath(ovalIn: CGRect(x: 20, y: 26, width: 5, height: 3.5)).cgPath

        let bodyPath = UIBezierPath()
        bodyPath.move(to: CGPoint(x: 24, y: 3))
        bodyPath.addCurve(to: CGPoint(x: 36, y: 38), controlPoint1: CGPoint(x: 35, y: 14), controlPoint2: CGPoint(x: 36, y: 26))
        bodyPath.addLine(to: CGPoint(x: 33, y: 54))
        bodyPath.addLine(to: CGPoint(x: 15, y: 54))
        bodyPath.addLine(to: CGPoint(x: 12, y: 38))
        bodyPath.addCurve(to: CGPoint(x: 24, y: 3), controlPoint1: CGPoint(x: 12, y: 26), controlPoint2: CGPoint(x: 13, y: 14))
        rocketBody.path = bodyPath.cgPath

        let nosePath = UIBezierPath()
        nosePath.move(to: CGPoint(x: 24, y: 3))
        nosePath.addCurve(to: CGPoint(x: 33, y: 19), controlPoint1: CGPoint(x: 29, y: 8), controlPoint2: CGPoint(x: 32, y: 13))
        nosePath.addLine(to: CGPoint(x: 15, y: 19))
        nosePath.addCurve(to: CGPoint(x: 24, y: 3), controlPoint1: CGPoint(x: 16, y: 13), controlPoint2: CGPoint(x: 19, y: 8))
        rocketNose.path = nosePath.cgPath

        let lf = UIBezierPath()
        lf.move(to: CGPoint(x: 13, y: 40))
        lf.addLine(to: CGPoint(x: 3, y: 57))
        lf.addLine(to: CGPoint(x: 15, y: 53))
        lf.close()
        rocketLeftFin.path = lf.cgPath

        let rf = UIBezierPath()
        rf.move(to: CGPoint(x: 35, y: 40))
        rf.addLine(to: CGPoint(x: 45, y: 57))
        rf.addLine(to: CGPoint(x: 33, y: 53))
        rf.close()
        rocketRightFin.path = rf.cgPath

        rocketWindow.path = UIBezierPath(ovalIn: CGRect(x: 17, y: 24, width: 14, height: 14)).cgPath

        for l in [rocketFlameOuter, rocketFlameInner, rocketLeftFin, rocketRightFin, rocketBody, rocketNose, rocketWindow, rocketWindowGloss] {
            rocketContainer.layer.addSublayer(l)
        }
        for i in 0 ..< 3 {
            let rv = UIView(frame: CGRect(x: 19 + CGFloat(i) * 4, y: 43, width: 2.5, height: 2.5))
            rv.backgroundColor = UIColor(white: 0.35, alpha: 1)
            rv.layer.cornerRadius = 1.25
            rocketContainer.addSubview(rv)
            rocketRivets.append(rv)
        }
        rocketClipStage.addSubview(rocketContainer)
    }

    private func layoutStaticShapes() {
        let center = CGPoint(x: 90, y: 76)
        let ringPath = UIBezierPath(
            arcCenter: center,
            radius: 43,
            startAngle: -.pi / 2,
            endAngle: 1.5 * .pi,
            clockwise: true
        ).cgPath
        ringTrackLayer.path = ringPath
        ringGlowUnderlay.path = ringPath

        let ticks = UIBezierPath()
        for i in 0 ..< 32 {
            let a = CGFloat(i) / 32.0 * .pi * 2
            let p1 = CGPoint(x: center.x + cos(a) * 51, y: center.y + sin(a) * 51)
            let p2 = CGPoint(x: center.x + cos(a) * 55, y: center.y + sin(a) * 55)
            ticks.move(to: p1)
            ticks.addLine(to: p2)
        }
        tickLayer.path = ticks.cgPath
    }

    private func updateColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        dotTrack.backgroundColor = isDark ? UIColor(white: 0.16, alpha: 1) : .white
        dotTrack.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.14) : UIColor.black.withAlphaComponent(0.08)).cgColor
        for h in dotHoles {
            h.backgroundColor = isDark ? UIColor(white: 0.10, alpha: 1) : UIColor(white: 0.93, alpha: 1)
            h.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.10) : UIColor.black.withAlphaComponent(0.08)).cgColor
        }
        ringTrackLayer.strokeColor = (isDark ? UIColor.white.withAlphaComponent(0.14) : UIColor.black.withAlphaComponent(0.08)).cgColor
        tickLayer.strokeColor = (isDark ? UIColor.white.withAlphaComponent(0.28) : UIColor.black.withAlphaComponent(0.20)).cgColor
        ringInnerLabel.textColor = isDark ? .white : .label
        bottomPercentLabel.textColor = .secondaryLabel
        jarView.layer.borderColor = (isDark ? UIColor(red: 0.45, green: 0.80, blue: 1.0, alpha: 0.55) : UIColor(red: 0.16, green: 0.56, blue: 0.98, alpha: 0.55)).cgColor
        jarView.backgroundColor = isDark ? UIColor(red: 0.06, green: 0.11, blue: 0.20, alpha: 0.88) : UIColor(red: 0.91, green: 0.97, blue: 1.0, alpha: 0.96)
        petalCenter.backgroundColor = isDark ? UIColor(white: 0.16, alpha: 0.96) : UIColor.white.withAlphaComponent(0.96)
        petalCenter.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.22) : UIColor(red: 0.72, green: 0.56, blue: 0.96, alpha: 0.35)).cgColor
        petalPercentLabel.textColor = isDark ? .white : .label
        for seg in launchSegmentTracks {
            seg.backgroundColor = isDark ? UIColor(white: 0.16, alpha: 1) : UIColor(white: 0.90, alpha: 1)
            seg.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.18) : UIColor.black.withAlphaComponent(0.10)).cgColor
        }
        for puff in launchSmokePuffs {
            puff.backgroundColor = isDark
                ? UIColor.white.withAlphaComponent(0.55)
                : UIColor(red: 0.90, green: 0.92, blue: 0.96, alpha: 0.95)
        }
    }

    // MARK: - 帧驱动（真实 0%→100% 进度推进 + 满格完成演出）

    private func advanceProgress(now: CFTimeInterval, dt: Double) {
        let elapsed = now - startTime
        if isPreviewSimulating {
            // 预览单次模拟：2.1 秒内从 0% 自然增速到 100%，到 100% 立即触发满格演出并结束（不循环重置）
            let simDur = 2.15
            let raw = min(1.0, max(0.0, elapsed / simDur))
            // 拟真网页加载节奏（前快、中稳、末冲刺）
            let eased = 1.0 - pow(1.0 - raw, 1.55)
            targetProgress = CGFloat(eased)
            if raw >= 1.0 {
                isFinishing = true
                targetProgress = 1.0
            }
        } else if !isFinishing {
            // 实际加载时若网络略慢，缓步渐进逼近上限 0.88，绝不倒退、绝不提前假满
            let creepTarget = min(0.88, max(targetProgress, CGFloat(1.0 - exp(-elapsed * 0.42)) * 0.86))
            if creepTarget > targetProgress {
                targetProgress = creepTarget
            }
        }

        let speed: Double = isFinishing ? 10.5 : 5.5
        let factor = CGFloat(min(1.0, dt * speed))
        displayProgress += (targetProgress - displayProgress) * factor
        if isFinishing, displayProgress >= 0.992 {
            displayProgress = 1.0
        }

        if isFinishing, displayProgress >= 1.0 {
            if completionLatchTime == nil {
                completionLatchTime = now
            }
            let holdDuration: Double = (style == .rocketLaunch) ? 0.62 : 0.36
            if let latch = completionLatchTime, (now - latch) >= holdDuration, !didInvokeFinishCallback {
                didInvokeFinishCallback = true
                let cb = onFinishComplete
                onFinishComplete = nil
                DispatchQueue.main.async {
                    cb?()
                }
            }
        }
    }

    private func backOut(_ x: CGFloat) -> CGFloat {
        let t = max(0, min(1, x))
        let c1: CGFloat = 1.70158
        let c3 = c1 + 1
        return 1 + c3 * pow(t - 1, 3) + c1 * pow(t - 1, 2)
    }

    @objc private func step() {
        let now = CACurrentMediaTime()
        let dt = min(0.05, max(0.001, now - lastFrameTime))
        lastFrameTime = now
        let t = now - startTime

        advanceProgress(now: now, dt: dt)

        let p = max(0, min(1, displayProgress))
        let pctInt = Int(round(p * 100))
        let postCompleteElapsed = completionLatchTime.map { now - $0 } ?? 0

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        switch style {
        case .bouncingDots:
            let baseY: CGFloat = 74
            for i in 0 ..< bouncingBalls.count {
                let cx = 58 + CGFloat(i) * 34
                let jump: CGFloat
                if p >= 1.0 {
                    // 满 100% 时三球齐跃收尾
                    let cP = min(1.0, CGFloat(postCompleteElapsed / 0.32))
                    jump = sin(cP * .pi) * 0.75
                } else {
                    let phase = fmod(t * 1.45 - Double(i) * 0.22 + 10, 1.0)
                    jump = phase < 0.50 ? CGFloat(sin(phase / 0.50 * .pi)) : 0
                }
                let cy = baseY - jump * 32
                let stretchY = 1.0 + jump * 0.24
                let squashX = 1.0 / stretchY
                bouncingBalls[i].center = CGPoint(x: cx, y: cy)
                bouncingBalls[i].transform = CGAffineTransform(scaleX: squashX, y: stretchY)
            }
            bottomPercentLabel.text = "\(pctInt)%"

        case .glowingRing:
            // 从 12 点钟方向按真实百分比 0% → 100% 顺时针充满整个发光圆环
            ringGlowUnderlay.strokeEnd = p
            ringProgressMask.strokeEnd = p

            let center = CGPoint(x: 90, y: 76)
            let tipAngle = -.pi / 2 + p * .pi * 2
            ringSparkDot.center = CGPoint(x: center.x + cos(tipAngle) * 43, y: center.y + sin(tipAngle) * 43)
            let sparkPulse: CGFloat = p >= 1.0
                ? (1.0 + sin(CGFloat(postCompleteElapsed) * 14) * 0.28)
                : (0.92 + CGFloat(sin(t * 10)) * 0.14)
            ringSparkDot.transform = CGAffineTransform(scaleX: sparkPulse, y: sparkPulse)
            ringSparkDot.alpha = p > 0.01 ? 1 : 0.45

            ringGlowUnderlay.shadowRadius = p >= 1.0 ? 15 : 9
            ringInnerLabel.text = "\(pctInt)%"

        case .jellyBlob:
            // 糖球从正上方垂直向下掉落，果冻顶凹变形并张嘴将球吞并
            let cycle = fmod(t * 1.05, 1.0)
            let centerX: CGFloat = 90
            var topIndent: CGFloat = 0
            var squashX: CGFloat = 1.0
            var squashY: CGFloat = 1.0
            var mouthOpen: CGFloat = 0.0
            var eyeLookUp: CGFloat = 0.0

            if p >= 1.0 {
                // 满 100% 时停止落球，果冻满足弹跳
                candyBall.alpha = 0
                let cP = min(1.0, CGFloat(postCompleteElapsed / 0.34))
                let bounce = sin(cP * .pi)
                squashX = 1.06 - bounce * 0.10
                squashY = 0.96 + bounce * 0.12
            } else {
                if cycle < 0.50 {
                    // 糖球从正上方加速垂直下落到果冻头顶
                    let fallP = CGFloat(cycle / 0.50)
                    let easedFall = fallP * fallP
                    candyBall.center = CGPoint(x: centerX, y: 12 + easedFall * 48)
                    candyBall.transform = CGAffineTransform(scaleX: 1.0 - easedFall * 0.08, y: 1.0 + easedFall * 0.14)
                    candyBall.alpha = min(1.0, fallP * 4.0)
                    eyeLookUp = -2.2 * fallP
                    mouthOpen = max(0, (fallP - 0.35) / 0.65)
                } else if cycle < 0.74 {
                    // 糖球压入果冻顶部并被吞并进肚内
                    let gulpP = CGFloat((cycle - 0.50) / 0.24)
                    candyBall.center = CGPoint(x: centerX, y: 60 + gulpP * 26)
                    let s = max(0.15, 1.0 - gulpP * 0.85)
                    candyBall.transform = CGAffineTransform(scaleX: s, y: s)
                    candyBall.alpha = max(0, 1.0 - gulpP * 1.15)
                    topIndent = sin(gulpP * .pi) * 14.0
                    squashX = 1.0 + sin(gulpP * .pi) * 0.18
                    squashY = 1.0 - sin(gulpP * .pi) * 0.16
                    mouthOpen = 1.0 - gulpP
                } else {
                    // 吞并完毕，果冻 Q 弹回弹微笑
                    let rebP = CGFloat((cycle - 0.74) / 0.26)
                    candyBall.alpha = 0
                    let spring = sin(rebP * .pi * 2) * (1.0 - rebP) * 0.10
                    squashX = 1.0 - spring
                    squashY = 1.0 + spring
                }
            }

            // 果冻随加载进度逐渐饱满一点点，显得吞球有成长感
            let growth = 0.94 + p * 0.10
            let body = UIBezierPath()
            body.move(to: CGPoint(x: 6, y: 62))
            body.addCurve(
                to: CGPoint(x: 44, y: 12 + topIndent),
                controlPoint1: CGPoint(x: 4, y: 26),
                controlPoint2: CGPoint(x: 20, y: 10 + topIndent * 0.45)
            )
            body.addCurve(
                to: CGPoint(x: 82, y: 62),
                controlPoint1: CGPoint(x: 68, y: 10 + topIndent * 0.45),
                controlPoint2: CGPoint(x: 84, y: 26)
            )
            body.addQuadCurve(to: CGPoint(x: 6, y: 62), controlPoint: CGPoint(x: 44, y: 71))
            jellyMask.path = body.cgPath
            jellyGloss.path = UIBezierPath(ovalIn: CGRect(x: 20, y: 19 + topIndent * 0.45, width: 22, height: 7.5)).cgPath

            jellyLeftEye.frame.origin.y = 36 + eyeLookUp + topIndent * 0.28
            jellyRightEye.frame.origin.y = 36 + eyeLookUp + topIndent * 0.28

            // 张嘴接球（O 形）↔ 吞完满足微笑
            if mouthOpen > 0.25 {
                let r = 3.2 + mouthOpen * 3.2
                jellyMouthLayer.fillColor = UIColor(red: 0.36, green: 0.08, blue: 0.12, alpha: 0.90).cgColor
                jellyMouthLayer.strokeColor = UIColor.clear.cgColor
                jellyMouthLayer.path = UIBezierPath(ovalIn: CGRect(x: 44 - r, y: 45 - r * 0.5 + topIndent * 0.25, width: r * 2, height: r * 1.7)).cgPath
            } else {
                jellyMouthLayer.fillColor = UIColor.clear.cgColor
                jellyMouthLayer.strokeColor = UIColor(red: 0.18, green: 0.10, blue: 0.10, alpha: 1).cgColor
                let smile = UIBezierPath()
                smile.move(to: CGPoint(x: 37, y: 46))
                smile.addQuadCurve(to: CGPoint(x: 51, y: 46), controlPoint: CGPoint(x: 44, y: 52))
                jellyMouthLayer.path = smile.cgPath
            }

            let sway = CGFloat(sin(t * 2.8)) * 2.2
            jellyContainer.transform = CGAffineTransform(translationX: sway, y: (1.0 - squashY) * 10)
                .scaledBy(x: squashX * growth, y: squashY * growth)
            bottomPercentLabel.text = "\(pctInt)%"

        case .waterDropFill:
            // 水面严格按真实百分比 0% → 100% 充满整个 3D 玻璃水球
            let jarH: CGFloat = 96
            let waterY = jarH - p * jarH
            waterPercentLabel.text = "\(pctInt)%"
            let isDark = traitCollection.userInterfaceStyle == .dark
            waterPercentLabel.textColor = (isDark || p >= 0.44)
                ? .white
                : UIColor(red: 0.08, green: 0.32, blue: 0.68, alpha: 1)

            // 正上方（x=90）立体悬垂水滴下落并在入水瞬间激起双水花与波峰突起
            let dropCycle = fmod(t * 1.18, 1.0)
            var splashCrest: CGFloat = 0
            if p >= 0.99 {
                fallingDrop.opacity = 0
                splashLeftDot.alpha = 0
                splashRightDot.alpha = 0
                // 满 100% 立体外发光脉冲
                let pulse = 0.45 + sin(CGFloat(postCompleteElapsed) * 12) * 0.18
                jarShadowHost.layer.shadowOpacity = Float(pulse)
            } else {
                jarShadowHost.layer.shadowOpacity = Float(0.28 + p * 0.24)
                let impactY = 36 + max(6, waterY)
                if dropCycle < 0.28 {
                    // 顶部悬垂凝聚拉长
                    let formP = CGFloat(dropCycle / 0.28)
                    let scale = 0.35 + formP * 0.72
                    fallingDrop.position = CGPoint(x: 90, y: 12 + formP * 5)
                    fallingDrop.transform = CATransform3DMakeScale(scale * 0.92, scale * 1.15, 1)
                    fallingDrop.opacity = Float(min(1.0, formP * 2.5))
                    splashLeftDot.alpha = 0
                    splashRightDot.alpha = 0
                } else if dropCycle < 0.70 {
                    // 垂直加速落入液面中心
                    let fallP = CGFloat((dropCycle - 0.28) / 0.42)
                    let eased = fallP * fallP
                    let curY = 17 + eased * max(16, impactY - 17)
                    fallingDrop.position = CGPoint(x: 90, y: curY)
                    fallingDrop.transform = CATransform3DMakeScale(0.92, 1.18, 1)
                    fallingDrop.opacity = fallP > 0.92 ? Float((1.0 - fallP) / 0.08) : 1.0
                    splashLeftDot.alpha = 0
                    splashRightDot.alpha = 0
                } else {
                    // 入水瞬间：水滴融入，左右弹出立体小水花 + 中央波峰向上突起
                    let sp = CGFloat((dropCycle - 0.70) / 0.30)
                    fallingDrop.opacity = 0
                    splashCrest = sin(sp * .pi) * 9.5
                    let dx = 6 + sp * 18
                    let dy = sin(sp * .pi) * 16
                    splashLeftDot.center = CGPoint(x: 90 - dx, y: impactY - dy)
                    splashRightDot.center = CGPoint(x: 90 + dx, y: impactY - dy)
                    let sScale = max(0.2, 1.0 - sp * 0.7)
                    splashLeftDot.transform = CGAffineTransform(scaleX: sScale, y: sScale)
                    splashRightDot.transform = CGAffineTransform(scaleX: sScale, y: sScale)
                    splashLeftDot.alpha = 1.0 - sp
                    splashRightDot.alpha = 1.0 - sp
                }
            }

            // 双层渐变正弦波浪 + 中心落滴突起波峰
            let waveAmpScale: CGFloat = p >= 0.98 ? (1.0 - (p - 0.98) / 0.02) : 1.0
            for (idx, maskLayer) in [waveBackMask, waveFrontMask].enumerated() {
                let path = UIBezierPath()
                let amp: CGFloat = (idx == 0 ? 4.8 : 3.6) * waveAmpScale
                let speed = idx == 0 ? 3.8 : 5.4
                let phase = idx == 0 ? 0.0 : 1.6
                path.move(to: CGPoint(x: 0, y: jarH + 4))
                for x in stride(from: CGFloat(0), through: jarH, by: 3) {
                    let distCenter = abs(x - jarH / 2)
                    let centerBump = idx == 1 ? splashCrest * exp(-(distCenter * distCenter) / 140.0) : 0
                    let y = waterY + sin(x * 0.11 + CGFloat(t * speed + phase)) * amp - centerBump
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                path.addLine(to: CGPoint(x: jarH, y: jarH + 4))
                path.close()
                maskLayer.path = path.cgPath
            }

            for (i, b) in bubbles.enumerated() {
                let bp = CGFloat(fmod(t * 0.72 + Double(i) * 0.23, 1.0))
                let bx: CGFloat = 20 + CGFloat(i) * 14 + sin(bp * .pi * 2) * 3.5
                let by = jarH - bp * max(6, p * (jarH - 12))
                let sz: CGFloat = 3 + CGFloat(i % 2) * 2
                b.frame = CGRect(x: bx, y: by, width: sz, height: sz)
                b.layer.cornerRadius = sz / 2
                b.alpha = p > 0.12 ? (1.0 - bp) * 0.78 : 0
            }

        case .bloomingPetals:
            // 6 瓣花瓣按 0% → 100% 一瓣一瓣弹性绽放出来
            let petalCount = petalLayers.count
            let staggerSpan: CGFloat = 0.80 / CGFloat(max(1, petalCount))
            let petalWindow: CGFloat = 0.26
            let gentleSpin = CGFloat(t * 0.18)

            for (i, layer) in petalLayers.enumerated() {
                let startP = CGFloat(i) * staggerSpan
                let localRaw = (p - startP) / petalWindow
                let localP = max(0, min(1, localRaw))

                if localP <= 0.001 {
                    layer.opacity = 0
                    layer.transform = CATransform3DMakeScale(0.05, 0.05, 1)
                } else {
                    let popScale = backOut(localP)
                    let breathe = localP >= 1.0 ? (1.0 + CGFloat(sin(t * 2.6 + Double(i) * 0.7)) * 0.03) : 1.0
                    let finalScale = max(0.05, popScale * breathe)
                    let baseAngle = -.pi / 2 + CGFloat(i) / CGFloat(petalCount) * .pi * 2 + gentleSpin
                    // 绽放瞬间轻微舒展旋转
                    let unfurlTwist = (1.0 - localP) * -0.28
                    layer.opacity = Float(min(1.0, localP * 1.45))
                    layer.transform = CATransform3DConcat(
                        CATransform3DMakeScale(finalScale, finalScale, 1),
                        CATransform3DMakeRotation(baseAngle + unfurlTwist, 0, 0, 1)
                    )
                }
            }
            if p >= 1.0 {
                let bloomGlow = 1.0 + sin(CGFloat(postCompleteElapsed) * 11) * 0.06
                petalsContainer.transform = CGAffineTransform(scaleX: bloomGlow, y: bloomGlow)
            } else {
                petalsContainer.transform = .identity
            }
            petalPercentLabel.text = "\(pctInt)%"

        case .rocketLaunch:
            // 3 段蓄力条严格按 0% → 100% 依次充满，全部 3 条满格后火箭才点火升空！
            for (i, fill) in launchSegmentFills.enumerated() {
                let segStart = CGFloat(i) / 3.0
                let segP = max(0, min(1, (p - segStart) * 3.0))
                fill.frame = CGRect(x: 0, y: 0, width: 34 * segP, height: 7)
                fill.backgroundColor = segP >= 1.0
                    ? UIColor(red: 1.0, green: 0.44, blue: 0.12, alpha: 1)
                    : UIColor(red: 1.0, green: 0.64, blue: 0.22, alpha: 0.92)
            }

            if p < 1.0 {
                // 蓄力阶段：稳停发射台，随进度增加蓄力抖动与尾焰逐渐增强
                let shakeAmp = 0.4 + p * 1.8
                let shakeX = CGFloat(sin(t * 28)) * shakeAmp
                let shakeY = CGFloat(cos(t * 22)) * (0.4 + p * 0.8)
                rocketContainer.transform = CGAffineTransform(translationX: shakeX, y: shakeY)
                rocketContainer.alpha = 1

                let flameH = 5 + p * 14 + CGFloat(sin(t * 32)) * (1.5 + p * 2.5)
                updateRocketFlame(height: flameH)
                launchSmokePuffs.forEach { $0.alpha = 0 }
                bottomPercentLabel.text = "\(pctInt)%"
            } else {
                // 3 条全部满格（100%）→ 点火发射直冲升空！
                let launchT = min(1.0, CGFloat(postCompleteElapsed / 0.56))
                let tx: CGFloat
                let ty: CGFloat
                let sx: CGFloat
                let sy: CGFloat
                if launchT < 0.16 {
                    // 下蹲蓄能瞬间
                    let sq = launchT / 0.16
                    tx = CGFloat(sin(t * 46)) * 1.5
                    ty = sq * 4.5
                    sx = 1.0 + sq * 0.06
                    sy = 1.0 - sq * 0.06
                } else {
                    // 全力喷射直冲升空
                    let fly = (launchT - 0.16) / 0.84
                    let accel = fly * fly * fly
                    tx = 0
                    ty = 4.5 - accel * 140.0
                    sx = 1.0 - fly * 0.08
                    sy = 1.0 + fly * 0.12
                }
                rocketContainer.transform = CGAffineTransform(translationX: tx, y: ty).scaledBy(x: sx, y: sy)
                rocketContainer.alpha = launchT > 0.78 ? max(0, 1.0 - (launchT - 0.78) / 0.22) : 1.0

                let roarH: CGFloat = 24 + launchT * 22 + CGFloat(sin(t * 42)) * 4
                updateRocketFlame(height: roarH)

                // 发射台两侧烟雾团散开
                let smokeCenters: [(CGFloat, CGFloat)] = [(-18, -2), (-8, 2), (8, 2), (18, -2)]
                for (i, puff) in launchSmokePuffs.enumerated() {
                    let spread = launchT * (22 + CGFloat(i % 2) * 10)
                    let dir: CGFloat = i < 2 ? -1 : 1
                    puff.center = CGPoint(x: 70 + smokeCenters[i].0 + dir * spread, y: 94 + smokeCenters[i].1 - launchT * 8)
                    let s = 0.6 + launchT * 1.4
                    puff.transform = CGAffineTransform(scaleX: s, y: s)
                    puff.alpha = max(0, (1.0 - launchT * 1.15) * 0.85)
                }
                bottomPercentLabel.text = "100%"
            }

        case .brandShimmer:
            break
        }
        CATransaction.commit()
    }

    private func updateRocketFlame(height flameH: CGFloat) {
        let outer = UIBezierPath()
        outer.move(to: CGPoint(x: 17, y: 54))
        outer.addLine(to: CGPoint(x: 31, y: 54))
        outer.addLine(to: CGPoint(x: 24, y: 54 + flameH))
        outer.close()
        rocketFlameOuter.path = outer.cgPath

        let inner = UIBezierPath()
        inner.move(to: CGPoint(x: 20, y: 54))
        inner.addLine(to: CGPoint(x: 28, y: 54))
        inner.addLine(to: CGPoint(x: 24, y: 54 + flameH * 0.62))
        inner.close()
        rocketFlameInner.path = inner.cgPath
    }
}
