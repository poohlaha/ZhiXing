import UIKit

/// 6 款视频同款加载动效视图（高质感 3D 渐变、阴影与实时百分比，支持浅/深色自适应）
final class LoadingStyleAnimationView: UIView {
    private var style: LoadingStyle = .bouncingDots
    private var displayLink: CADisplayLink?
    private var startTime: CFTimeInterval = 0

    private let stage = UIView()
    private let percentLabel = UILabel()

    // 01 弹跳三点（凹槽 + 3D 球体渐变 + 高光点）
    private let dotTrack = UIView()
    private var dotHoles: [UIView] = []
    private var bouncingBalls: [UIView] = []

    // 02 流光圆环（完整发光琥珀金圆环 + 外圈刻度 + 旋转亮点火花）
    private let tickLayer = CAShapeLayer()
    private let ringTrackLayer = CAShapeLayer()
    private let ringGlowContainer = UIView()
    private let ringFullGlow = CAShapeLayer()
    private let ringSparkDot = UIView()
    private let ringInnerLabel = UILabel()

    // 03 果冻吞球（珊瑚粉渐变果冻 + 腮红 + 高光眼眸 + 吞食糖球）
    private let jellyContainer = UIView()
    private let jellyGradient = CAGradientLayer()
    private let jellyMask = CAShapeLayer()
    private let jellyGloss = CAShapeLayer()
    private let jellyLeftEye = UIView()
    private let jellyRightEye = UIView()
    private let jellyLeftCheek = UIView()
    private let jellyRightCheek = UIView()
    private let jellySmile = CAShapeLayer()
    private let candyBall = UIView()

    // 06 水滴注满（玻璃圆窗 + 双层正弦波浪 + 上升气泡 + 3D 水滴）
    private let jarView = UIView()
    private let waveBackLayer = CAShapeLayer()
    private let waveFrontLayer = CAShapeLayer()
    private var bubbles: [UIView] = []
    private let fallingDrop = CAShapeLayer()
    private let dropHighlight = CAShapeLayer()

    // 09 花瓣绽放（紫色渐变半透明花瓣 + 中心白圆百分比徽章）
    private let petalsContainer = UIView()
    private var petalLayers: [CAGradientLayer] = []
    private let petalCenter = UIView()
    private let petalPercentLabel = UILabel()

    // 10 火箭发射（红白立体火箭 + 3 颗铆钉 + 喷射火焰 + 3 段蓄力条）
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
    private var launchSegments: [UIView] = []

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

        ringGlowContainer.isHidden = style != .glowingRing
        tickLayer.isHidden = style != .glowingRing
        ringTrackLayer.isHidden = style != .glowingRing
        ringSparkDot.isHidden = style != .glowingRing
        ringInnerLabel.isHidden = style != .glowingRing

        jellyContainer.isHidden = style != .jellyBlob
        candyBall.isHidden = style != .jellyBlob

        jarView.isHidden = style != .waterDropFill
        fallingDrop.isHidden = style != .waterDropFill
        dropHighlight.isHidden = style != .waterDropFill
        percentLabel.isHidden = style != .waterDropFill

        petalsContainer.isHidden = style != .bloomingPetals
        petalCenter.isHidden = style != .bloomingPetals

        rocketContainer.isHidden = style != .rocketLaunch
        launchSegments.forEach { $0.isHidden = style != .rocketLaunch }

        updateColors()
        setNeedsLayout()
    }

    func start() {
        startTime = CACurrentMediaTime()
        displayLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateColors()
        }
    }

    private func setupHierarchy() {
        isUserInteractionEnabled = false
        stage.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stage)
        NSLayoutConstraint.activate([
            stage.centerXAnchor.constraint(equalTo: centerXAnchor),
            stage.centerYAnchor.constraint(equalTo: centerYAnchor),
            stage.widthAnchor.constraint(equalToConstant: 160),
            stage.heightAnchor.constraint(equalToConstant: 120),
        ])

        // 01 弹跳三点（参考 f_03）
        dotTrack.frame = CGRect(x: 12, y: 40, width: 136, height: 48)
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

        // 02 流光圆环（参考 f_05：完整发光琥珀金圆环 + 外圈刻度 + 旋转亮点）
        ringTrackLayer.fillColor = UIColor.clear.cgColor
        ringTrackLayer.lineWidth = 6.5
        stage.layer.addSublayer(ringTrackLayer)

        tickLayer.fillColor = UIColor.clear.cgColor
        tickLayer.lineWidth = 1.1
        stage.layer.addSublayer(tickLayer)

        ringGlowContainer.frame = CGRect(x: 34, y: 14, width: 92, height: 92)
        ringFullGlow.fillColor = UIColor.clear.cgColor
        ringFullGlow.lineWidth = 6.5
        ringFullGlow.strokeColor = UIColor(red: 1.0, green: 0.72, blue: 0.22, alpha: 1).cgColor
        ringFullGlow.shadowColor = UIColor(red: 1.0, green: 0.52, blue: 0.10, alpha: 1).cgColor
        ringFullGlow.shadowOpacity = 0.95
        ringFullGlow.shadowRadius = 9
        ringFullGlow.shadowOffset = .zero
        ringFullGlow.path = UIBezierPath(arcCenter: CGPoint(x: 46, y: 46), radius: 39, startAngle: 0, endAngle: .pi * 2, clockwise: true).cgPath
        ringGlowContainer.layer.addSublayer(ringFullGlow)
        stage.addSubview(ringGlowContainer)

        ringSparkDot.bounds = CGRect(x: 0, y: 0, width: 9, height: 9)
        ringSparkDot.layer.cornerRadius = 4.5
        ringSparkDot.backgroundColor = .white
        ringSparkDot.layer.shadowColor = UIColor(red: 1.0, green: 0.62, blue: 0.12, alpha: 1).cgColor
        ringSparkDot.layer.shadowOpacity = 1.0
        ringSparkDot.layer.shadowRadius = 8
        ringSparkDot.layer.shadowOffset = .zero
        stage.addSubview(ringSparkDot)

        ringInnerLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .bold)
        ringInnerLabel.textAlignment = .center
        ringInnerLabel.frame = CGRect(x: 34, y: 46, width: 92, height: 28)
        stage.addSubview(ringInnerLabel)

        // 03 果冻吞球（参考 f_07：珊瑚粉果冻圆穹 + 腮红 + 闪亮大眼 + 糖球）
        candyBall.frame = CGRect(x: 118, y: 66, width: 12, height: 12)
        candyBall.layer.cornerRadius = 6
        candyBall.backgroundColor = UIColor(red: 1.0, green: 0.78, blue: 0.24, alpha: 1)
        candyBall.layer.shadowColor = UIColor.orange.cgColor
        candyBall.layer.shadowOpacity = 0.45
        candyBall.layer.shadowRadius = 4
        stage.addSubview(candyBall)

        jellyContainer.frame = CGRect(x: 38, y: 24, width: 84, height: 74)
        jellyGradient.frame = jellyContainer.bounds
        jellyGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        jellyGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        jellyGradient.colors = [
            UIColor(red: 1.0, green: 0.52, blue: 0.50, alpha: 0.96).cgColor,
            UIColor(red: 0.98, green: 0.30, blue: 0.28, alpha: 0.98).cgColor,
            UIColor(red: 1.0, green: 0.58, blue: 0.34, alpha: 0.96).cgColor,
        ]
        jellyGradient.mask = jellyMask
        jellyContainer.layer.addSublayer(jellyGradient)
        jellyContainer.layer.shadowColor = UIColor(red: 0.96, green: 0.32, blue: 0.28, alpha: 1).cgColor
        jellyContainer.layer.shadowOpacity = 0.28
        jellyContainer.layer.shadowRadius = 10
        jellyContainer.layer.shadowOffset = CGSize(width: 0, height: 6)

        jellyGloss.fillColor = UIColor.white.withAlphaComponent(0.52).cgColor
        jellyContainer.layer.addSublayer(jellyGloss)

        for cheek in [jellyLeftCheek, jellyRightCheek] {
            cheek.backgroundColor = UIColor(red: 1.0, green: 0.38, blue: 0.48, alpha: 0.45)
            cheek.layer.cornerRadius = 5
            jellyContainer.addSubview(cheek)
        }
        jellyLeftCheek.frame = CGRect(x: 16, y: 40, width: 12, height: 7)
        jellyRightCheek.frame = CGRect(x: 56, y: 40, width: 12, height: 7)

        for eye in [jellyLeftEye, jellyRightEye] {
            eye.backgroundColor = UIColor(red: 0.16, green: 0.10, blue: 0.10, alpha: 1)
            eye.layer.cornerRadius = 3.5
            let dot = UIView(frame: CGRect(x: 1.5, y: 1, width: 2.2, height: 2.2))
            dot.backgroundColor = .white
            dot.layer.cornerRadius = 1.1
            eye.addSubview(dot)
            jellyContainer.addSubview(eye)
        }
        jellyLeftEye.frame = CGRect(x: 24, y: 34, width: 7, height: 7)
        jellyRightEye.frame = CGRect(x: 53, y: 34, width: 7, height: 7)

        jellySmile.fillColor = UIColor.clear.cgColor
        jellySmile.strokeColor = UIColor(red: 0.18, green: 0.10, blue: 0.10, alpha: 1).cgColor
        jellySmile.lineWidth = 2.2
        jellySmile.lineCap = .round
        let smile = UIBezierPath()
        smile.move(to: CGPoint(x: 36, y: 42))
        smile.addQuadCurve(to: CGPoint(x: 48, y: 42), controlPoint: CGPoint(x: 42, y: 48))
        jellySmile.path = smile.cgPath
        jellyContainer.layer.addSublayer(jellySmile)
        stage.addSubview(jellyContainer)

        // 06 水滴注满（参考 f_12）
        jarView.frame = CGRect(x: 38, y: 20, width: 84, height: 84)
        jarView.layer.cornerRadius = 42
        jarView.layer.borderWidth = 2.2
        jarView.clipsToBounds = true
        waveBackLayer.fillColor = UIColor(red: 0.18, green: 0.62, blue: 1.0, alpha: 0.58).cgColor
        waveFrontLayer.fillColor = UIColor(red: 0.08, green: 0.44, blue: 0.96, alpha: 0.92).cgColor
        jarView.layer.addSublayer(waveBackLayer)
        jarView.layer.addSublayer(waveFrontLayer)
        for _ in 0 ..< 4 {
            let b = UIView()
            b.backgroundColor = UIColor.white.withAlphaComponent(0.55)
            b.layer.cornerRadius = 2.5
            jarView.addSubview(b)
            bubbles.append(b)
        }
        stage.addSubview(jarView)

        fallingDrop.fillColor = UIColor(red: 0.24, green: 0.68, blue: 1.0, alpha: 1).cgColor
        let dropPath = UIBezierPath()
        dropPath.move(to: CGPoint(x: 0, y: -10))
        dropPath.addCurve(to: CGPoint(x: 6.5, y: 3), controlPoint1: CGPoint(x: 3.5, y: -4), controlPoint2: CGPoint(x: 6.5, y: 0))
        dropPath.addArc(withCenter: CGPoint(x: 0, y: 3), radius: 6.5, startAngle: 0, endAngle: .pi, clockwise: true)
        dropPath.addCurve(to: CGPoint(x: 0, y: -10), controlPoint1: CGPoint(x: -6.5, y: 0), controlPoint2: CGPoint(x: -3.5, y: -4))
        fallingDrop.path = dropPath.cgPath
        stage.layer.addSublayer(fallingDrop)

        dropHighlight.fillColor = UIColor.white.withAlphaComponent(0.75).cgColor
        dropHighlight.path = UIBezierPath(ovalIn: CGRect(x: -3, y: -1, width: 2.5, height: 4)).cgPath
        fallingDrop.addSublayer(dropHighlight)

        percentLabel.font = .monospacedDigitSystemFont(ofSize: 20, weight: .bold)
        percentLabel.textAlignment = .center
        percentLabel.frame = CGRect(x: 38, y: 49, width: 84, height: 26)
        percentLabel.layer.shadowColor = UIColor.black.cgColor
        percentLabel.layer.shadowOpacity = 0.25
        percentLabel.layer.shadowRadius = 2
        percentLabel.layer.shadowOffset = CGSize(width: 0, height: 1)
        stage.addSubview(percentLabel)

        // 09 花瓣绽放（参考 f_17：紫色渐变半透明花瓣 + 中心白圆百分比）
        petalsContainer.frame = CGRect(x: 30, y: 12, width: 100, height: 100)
        for i in 0 ..< 6 {
            let g = CAGradientLayer()
            g.bounds = CGRect(x: 0, y: 0, width: 28, height: 42)
            g.anchorPoint = CGPoint(x: 0.5, y: 0.92)
            g.position = CGPoint(x: 50, y: 50)
            g.startPoint = CGPoint(x: 0.5, y: 0)
            g.endPoint = CGPoint(x: 0.5, y: 1)
            let hueShift = CGFloat(i % 2) * 0.05
            g.colors = [
                UIColor(hue: 0.74 + hueShift, saturation: 0.58, brightness: 0.98, alpha: 0.78).cgColor,
                UIColor(hue: 0.78 + hueShift, saturation: 0.42, brightness: 0.92, alpha: 0.35).cgColor,
            ]
            g.cornerRadius = 14
            g.borderColor = UIColor.white.withAlphaComponent(0.55).cgColor
            g.borderWidth = 0.8
            petalsContainer.layer.addSublayer(g)
            petalLayers.append(g)
        }
        stage.addSubview(petalsContainer)

        petalCenter.frame = CGRect(x: 58, y: 40, width: 44, height: 44)
        petalCenter.layer.cornerRadius = 22
        petalCenter.layer.shadowColor = UIColor.black.cgColor
        petalCenter.layer.shadowOpacity = 0.14
        petalCenter.layer.shadowRadius = 8
        petalCenter.layer.shadowOffset = CGSize(width: 0, height: 3)
        petalPercentLabel.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        petalPercentLabel.textAlignment = .center
        petalPercentLabel.frame = petalCenter.bounds
        petalCenter.addSubview(petalPercentLabel)
        stage.addSubview(petalCenter)

        // 10 火箭发射（参考 f_19：红白火箭 + 3 颗铆钉 + 3 段底部进度槽）
        for i in 0 ..< 3 {
            let seg = UIView(frame: CGRect(x: 34 + CGFloat(i) * 32, y: 94, width: 28, height: 6))
            seg.layer.cornerRadius = 3
            seg.layer.borderWidth = 0.8
            stage.addSubview(seg)
            launchSegments.append(seg)
        }

        rocketContainer.frame = CGRect(x: 56, y: 12, width: 48, height: 74)
        rocketFlameOuter.fillColor = UIColor(red: 1.0, green: 0.42, blue: 0.10, alpha: 0.95).cgColor
        rocketFlameInner.fillColor = UIColor(red: 1.0, green: 0.90, blue: 0.34, alpha: 0.98).cgColor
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
        // 3 颗小铆钉
        for i in 0 ..< 3 {
            let rv = UIView(frame: CGRect(x: 19 + CGFloat(i) * 4, y: 43, width: 2.5, height: 2.5))
            rv.backgroundColor = UIColor(white: 0.35, alpha: 1)
            rv.layer.cornerRadius = 1.25
            rocketContainer.addSubview(rv)
            rocketRivets.append(rv)
        }
        stage.addSubview(rocketContainer)

        updateColors()
        layoutStaticShapes()
    }

    private func layoutStaticShapes() {
        let center = CGPoint(x: 80, y: 60)
        ringTrackLayer.path = UIBezierPath(arcCenter: center, radius: 39, startAngle: 0, endAngle: .pi * 2, clockwise: true).cgPath
        let ticks = UIBezierPath()
        for i in 0 ..< 32 {
            let a = CGFloat(i) / 32.0 * .pi * 2
            let p1 = CGPoint(x: center.x + cos(a) * 47, y: center.y + sin(a) * 47)
            let p2 = CGPoint(x: center.x + cos(a) * 51, y: center.y + sin(a) * 51)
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
        tickLayer.strokeColor = (isDark ? UIColor.white.withAlphaComponent(0.28) : UIColor.black.withAlphaComponent(0.22)).cgColor
        ringInnerLabel.textColor = isDark ? .white : .label
        jarView.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.35) : UIColor(red: 0.18, green: 0.50, blue: 0.92, alpha: 0.45)).cgColor
        jarView.backgroundColor = isDark ? UIColor(white: 0.10, alpha: 0.85) : UIColor(red: 0.92, green: 0.97, blue: 1.0, alpha: 0.95)
        percentLabel.textColor = isDark ? .white : UIColor(red: 0.10, green: 0.24, blue: 0.48, alpha: 1)
        petalCenter.backgroundColor = isDark ? UIColor(white: 0.18, alpha: 1) : .white
        petalPercentLabel.textColor = isDark ? .white : .label
        for seg in launchSegments {
            seg.backgroundColor = isDark ? UIColor(white: 0.16, alpha: 1) : UIColor(white: 0.90, alpha: 1)
            seg.layer.borderColor = (isDark ? UIColor.white.withAlphaComponent(0.16) : UIColor.black.withAlphaComponent(0.10)).cgColor
        }
    }

    @objc private func step() {
        let t = CACurrentMediaTime() - startTime
        CATransaction.begin()
        CATransaction.setDisableActions(true)

        switch style {
        case .bouncingDots:
            let baseY: CGFloat = 64
            for i in 0 ..< bouncingBalls.count {
                let phase = fmod(t * 1.4 - Double(i) * 0.22 + 10, 1.0)
                let jump = phase < 0.50 ? sin(phase / 0.50 * .pi) : 0
                let cx = 48 + CGFloat(i) * 34
                let cy = baseY - CGFloat(jump) * 32
                let stretchY = 1.0 + CGFloat(jump) * 0.24
                let squashX = 1.0 / stretchY
                bouncingBalls[i].center = CGPoint(x: cx, y: cy)
                bouncingBalls[i].transform = CGAffineTransform(scaleX: squashX, y: stretchY)
            }

        case .glowingRing:
            let angle = CGFloat(t * 3.0) - .pi / 2
            let center = CGPoint(x: 80, y: 60)
            ringSparkDot.center = CGPoint(x: center.x + cos(angle) * 39, y: center.y + sin(angle) * 39)
            let pct = Int(fmod(t * 0.26, 1.0) * 99) + 1
            ringInnerLabel.text = "\(pct)%"

        case .jellyBlob:
            let sway = sin(t * 3.4)
            let breathe = sin(t * 5.0)
            let sx = 1.0 + CGFloat(breathe) * 0.06
            let sy = 1.0 - CGFloat(breathe) * 0.07
            let body = UIBezierPath()
            body.move(to: CGPoint(x: 6, y: 60))
            body.addCurve(to: CGPoint(x: 42, y: 12), controlPoint1: CGPoint(x: 4, y: 24), controlPoint2: CGPoint(x: 18, y: 12))
            body.addCurve(to: CGPoint(x: 78, y: 60), controlPoint1: CGPoint(x: 66, y: 12), controlPoint2: CGPoint(x: 80, y: 24))
            body.addQuadCurve(to: CGPoint(x: 6, y: 60), controlPoint: CGPoint(x: 42, y: 68))
            jellyMask.path = body.cgPath
            jellyGloss.path = UIBezierPath(ovalIn: CGRect(x: 20, y: 18, width: 22, height: 8)).cgPath
            jellyContainer.transform = CGAffineTransform(translationX: CGFloat(sway) * 4, y: -abs(CGFloat(breathe)) * 4).scaledBy(x: sx, y: sy)

            let eatP = fmod(t * 1.1, 1.0)
            candyBall.center = CGPoint(x: 134 - CGFloat(eatP) * 60, y: 64 - sin(CGFloat(eatP) * .pi) * 14)
            candyBall.alpha = eatP > 0.85 ? 0 : 1

        case .waterDropFill:
            let fillP = CGFloat(fmod(t * 0.24, 1.0))
            let pct = Int(fillP * 99) + 1
            percentLabel.text = "\(pct)%"
            let waterY = 84 - fillP * 68
            for (idx, layer) in [waveBackLayer, waveFrontLayer].enumerated() {
                let path = UIBezierPath()
                let amp: CGFloat = idx == 0 ? 4.5 : 3.5
                let speed = idx == 0 ? 3.8 : 5.2
                let phase = idx == 0 ? 0.0 : 1.4
                path.move(to: CGPoint(x: 0, y: 84))
                for x in stride(from: CGFloat(0), through: 84, by: 3) {
                    let y = waterY + sin(x * 0.12 + CGFloat(t * speed + phase)) * amp
                    path.addLine(to: CGPoint(x: x, y: y))
                }
                path.addLine(to: CGPoint(x: 84, y: 84))
                path.close()
                layer.path = path.cgPath
            }
            for (i, b) in bubbles.enumerated() {
                let bp = CGFloat(fmod(t * 0.65 + Double(i) * 0.27, 1.0))
                let bx: CGFloat = 18 + CGFloat(i) * 16 + sin(bp * .pi * 2) * 3
                let by = 84 - bp * max(8, fillP * 60)
                let sz: CGFloat = 3 + CGFloat(i % 2) * 2
                b.frame = CGRect(x: bx, y: by, width: sz, height: sz)
                b.layer.cornerRadius = sz / 2
                b.alpha = fillP > 0.12 ? (1.0 - bp) * 0.7 : 0
            }
            let dropP = CGFloat(fmod(t * 1.15, 1.0))
            fallingDrop.position = CGPoint(x: 92, y: 12 + dropP * max(16, waterY + 10))
            fallingDrop.opacity = dropP < 0.85 ? 1 : Float((1 - dropP) / 0.15)

        case .bloomingPetals:
            let spin = CGFloat(t * 0.85)
            let bloom = 0.78 + 0.22 * CGFloat(sin(t * 2.4))
            for (i, p) in petalLayers.enumerated() {
                let angle = spin + CGFloat(i) / 6.0 * .pi * 2
                p.transform = CATransform3DConcat(
                    CATransform3DMakeScale(bloom, bloom, 1),
                    CATransform3DMakeRotation(angle, 0, 0, 1)
                )
            }
            let pct = Int(fmod(t * 0.26, 1.0) * 99) + 1
            petalPercentLabel.text = "\(pct)%"

        case .rocketLaunch:
            let shakeX = CGFloat(sin(t * 18)) * 1.2
            let hoverY = CGFloat(sin(t * 4.2)) * 3.0
            rocketContainer.transform = CGAffineTransform(translationX: shakeX, y: hoverY)
            let flameH = 14 + CGFloat(sin(t * 26)) * 4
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

            let activeIdx = Int(fmod(t * 2.2, 3.0))
            let isDark = traitCollection.userInterfaceStyle == .dark
            for (i, seg) in launchSegments.enumerated() {
                seg.backgroundColor = i <= activeIdx
                    ? UIColor(red: 1.0, green: 0.48, blue: 0.16, alpha: 0.92)
                    : (isDark ? UIColor(white: 0.16, alpha: 1) : UIColor(white: 0.90, alpha: 1))
            }

        case .brandShimmer:
            break
        }
        CATransaction.commit()
    }
}
