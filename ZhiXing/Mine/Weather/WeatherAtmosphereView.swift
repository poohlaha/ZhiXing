//
//  WeatherAtmosphereView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 全屏沉浸式动态天气背景视图（纯 GPU CoreAnimation 驱动，兼容真机与模拟器）
/// - 下雨 / 雷阵雨：双层斜向雨丝全屏连续飘落 + 阴云缓慢飘移
/// - 下雪：柔和雪花全屏飘落（带轻微摇摆） + 阴云
/// - 晴天：通透蓝天渐变 + 右上角呼吸太阳光晕
/// - 夜间：深邃夜空 + 闪烁微星
final class WeatherAtmosphereView: UIView {
    /// 紧凑卡片模式（用于首页问候卡，适当减小粒子密度与尺寸，不遮挡文字）
    var isCompactCard: Bool = false

    private let gradientLayer = CAGradientLayer()
    private let cloudContainerLayer = CALayer()
    private let particleContainerLayer = CALayer()
    private var sunGlowLayer: CALayer?

    private var currentCode: Int = 0
    private var currentIsDay: Bool = true
    private var currentIsDark: Bool = false
    private var lastEffectSignature: String = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true

        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        layer.addSublayer(gradientLayer)
        layer.addSublayer(cloudContainerLayer)
        layer.addSublayer(particleContainerLayer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        cloudContainerLayer.frame = bounds
        particleContainerLayer.frame = bounds
        rebuildEffectsIfNeeded()
    }

    func update(weatherCode: Int, isDay: Bool, isDark: Bool) {
        currentCode = weatherCode
        currentIsDay = isDay
        currentIsDark = isDark
        applySkyGradient()
        rebuildEffectsIfNeeded()
    }

    // MARK: - 天空渐变

    private func applySkyGradient() {
        let colors: [UIColor]
        if !currentIsDay {
            colors = currentIsDark
                ? [UIColor(red: 0.07, green: 0.09, blue: 0.16, alpha: 1), UIColor(red: 0.12, green: 0.15, blue: 0.25, alpha: 1)]
                : [UIColor(red: 0.10, green: 0.14, blue: 0.26, alpha: 1), UIColor(red: 0.18, green: 0.23, blue: 0.38, alpha: 1)]
        } else if WeatherCodeHelper.isRainy(currentCode) {
            colors = currentIsDark
                ? [UIColor(red: 0.18, green: 0.22, blue: 0.28, alpha: 1), UIColor(red: 0.24, green: 0.30, blue: 0.38, alpha: 1)]
                : [UIColor(red: 0.35, green: 0.42, blue: 0.50, alpha: 1), UIColor(red: 0.44, green: 0.52, blue: 0.62, alpha: 1)]
        } else if WeatherCodeHelper.isSnowy(currentCode) {
            colors = currentIsDark
                ? [UIColor(red: 0.22, green: 0.28, blue: 0.36, alpha: 1), UIColor(red: 0.30, green: 0.37, blue: 0.46, alpha: 1)]
                : [UIColor(red: 0.44, green: 0.54, blue: 0.65, alpha: 1), UIColor(red: 0.58, green: 0.67, blue: 0.76, alpha: 1)]
        } else if currentCode == 0 || currentCode == 1 {
            colors = currentIsDark
                ? [UIColor(red: 0.14, green: 0.26, blue: 0.46, alpha: 1), UIColor(red: 0.24, green: 0.36, blue: 0.56, alpha: 1)]
                : [UIColor(red: 0.18, green: 0.48, blue: 0.84, alpha: 1), UIColor(red: 0.38, green: 0.66, blue: 0.92, alpha: 1)]
        } else {
            colors = currentIsDark
                ? [UIColor(red: 0.22, green: 0.27, blue: 0.35, alpha: 1), UIColor(red: 0.30, green: 0.35, blue: 0.44, alpha: 1)]
                : [UIColor(red: 0.38, green: 0.48, blue: 0.60, alpha: 1), UIColor(red: 0.50, green: 0.59, blue: 0.69, alpha: 1)]
        }
        gradientLayer.colors = colors.map(\.cgColor)
    }

    // MARK: - 粒子与云层特效

    private func rebuildEffectsIfNeeded() {
        guard bounds.width > 0, bounds.height > 0 else { return }

        let signature = "\(currentCode)_\(currentIsDay)_\(currentIsDark)_\(Int(bounds.width))x\(Int(bounds.height))"
        guard signature != lastEffectSignature else { return }
        lastEffectSignature = signature

        sunGlowLayer?.removeFromSuperlayer()
        sunGlowLayer = nil
        cloudContainerLayer.sublayers?.forEach { $0.removeFromSuperlayer() }
        particleContainerLayer.sublayers?.forEach { $0.removeFromSuperlayer() }

        if WeatherCodeHelper.isRainy(currentCode) {
            addDriftingClouds(count: isCompactCard ? 2 : 4, alpha: isCompactCard ? 0.14 : 0.20)
            addFullScreenRain(isHeavy: [65, 81, 82, 95, 96, 99].contains(currentCode))
        } else if WeatherCodeHelper.isSnowy(currentCode) {
            addDriftingClouds(count: isCompactCard ? 2 : 3, alpha: isCompactCard ? 0.12 : 0.16)
            addFullScreenSnow()
        } else if !currentIsDay {
            addTwinklingStars()
            if currentCode >= 2 {
                addDriftingClouds(count: isCompactCard ? 1 : 2, alpha: 0.10)
            }
        } else if currentCode == 0 || currentCode == 1 {
            addSunGlow()
            if currentCode == 1 {
                addDriftingClouds(count: isCompactCard ? 1 : 2, alpha: 0.12)
            }
        } else {
            addDriftingClouds(count: isCompactCard ? 2 : 4, alpha: isCompactCard ? 0.14 : 0.18)
        }
    }

    /// 全屏双层斜向雨丝动画
    private func addFullScreenRain(isHeavy: Bool) {
        let fgCount = isCompactCard ? (isHeavy ? 18 : 12) : (isHeavy ? 42 : 26)
        let bgCount = isCompactCard ? (isHeavy ? 22 : 16) : (isHeavy ? 52 : 34)
        let now = CACurrentMediaTime()

        let fgHeight: CGFloat = isCompactCard ? 18 : 28
        let bgHeight: CGFloat = isCompactCard ? 12 : 18
        let fgAlpha: CGFloat = isCompactCard ? 0.34 : 0.42
        let bgAlpha: CGFloat = isCompactCard ? 0.18 : 0.22

        let fgImage = makeRainDropImage(width: 1.4, height: fgHeight, alpha: fgAlpha).cgImage
        let bgImage = makeRainDropImage(width: 0.9, height: bgHeight, alpha: bgAlpha).cgImage

        spawnRainLayerBatch(
            count: bgCount,
            image: bgImage,
            size: CGSize(width: 0.9, height: bgHeight),
            minDuration: isCompactCard ? 0.75 : (isHeavy ? 1.15 : 1.55),
            maxDuration: isCompactCard ? 1.15 : (isHeavy ? 1.65 : 2.15),
            windDriftX: isCompactCard ? -16 : -28,
            now: now
        )
        spawnRainLayerBatch(
            count: fgCount,
            image: fgImage,
            size: CGSize(width: 1.4, height: fgHeight),
            minDuration: isCompactCard ? 0.48 : (isHeavy ? 0.72 : 0.95),
            maxDuration: isCompactCard ? 0.75 : (isHeavy ? 1.05 : 1.35),
            windDriftX: isCompactCard ? -24 : -42,
            now: now
        )
    }

    private func spawnRainLayerBatch(
        count: Int,
        image: CGImage?,
        size: CGSize,
        minDuration: Double,
        maxDuration: Double,
        windDriftX: CGFloat,
        now: CFTimeInterval
    ) {
        let width = bounds.width
        let height = bounds.height
        let tiltAngle = atan2(-windDriftX, height + 80)

        for index in 0 ..< count {
            let drop = CALayer()
            drop.bounds = CGRect(origin: .zero, size: size)
            drop.contents = image
            drop.contentsScale = UIScreen.main.scale
            drop.transform = CATransform3DMakeRotation(tiltAngle, 0, 0, 1)

            // 均匀分布 + 轻微随机扰动，避免雨丝扎堆
            let baseRatio = (CGFloat(index) + CGFloat.random(in: 0.05 ... 0.95)) / CGFloat(count)
            let startX = baseRatio * (width + abs(windDriftX) * 2) - abs(windDriftX) * 0.5
            let startPoint = CGPoint(x: startX, y: -40)
            let endPoint = CGPoint(x: startX + windDriftX, y: height + 40)
            drop.position = startPoint

            let duration = Double.random(in: minDuration ... maxDuration)
            let anim = CABasicAnimation(keyPath: "position")
            anim.fromValue = NSValue(cgPoint: startPoint)
            anim.toValue = NSValue(cgPoint: endPoint)
            anim.duration = duration
            anim.beginTime = now - Double.random(in: 0 ... duration)
            anim.repeatCount = .infinity
            anim.isRemovedOnCompletion = false
            drop.add(anim, forKey: "rainFall")

            particleContainerLayer.addSublayer(drop)
        }
    }

    /// 全屏柔和雪花飘落动画
    private func addFullScreenSnow() {
        let count = isCompactCard ? 18 : 38
        let now = CACurrentMediaTime()
        let flakeImage = makeSoftCircleImage(diameter: 10, alpha: 0.85).cgImage
        let width = bounds.width
        let height = bounds.height

        for index in 0 ..< count {
            let diameter = isCompactCard ? CGFloat.random(in: 2.8 ... 5.5) : CGFloat.random(in: 3.5 ... 8.0)
            let flake = CALayer()
            flake.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
            flake.contents = flakeImage
            flake.contentsScale = UIScreen.main.scale
            flake.opacity = Float.random(in: 0.45 ... 0.85)

            let startX = (CGFloat(index) + CGFloat.random(in: 0 ... 1)) / CGFloat(count) * width
            let startY: CGFloat = -16
            let endY: CGFloat = height + 16
            flake.position = CGPoint(x: startX, y: startY)

            let duration = isCompactCard ? Double.random(in: 2.8 ... 4.8) : Double.random(in: 6.5 ... 11.5)
            let offset = Double.random(in: 0 ... duration)

            let fallAnim = CABasicAnimation(keyPath: "position.y")
            fallAnim.fromValue = startY
            fallAnim.toValue = endY
            fallAnim.duration = duration
            fallAnim.beginTime = now - offset
            fallAnim.repeatCount = .infinity
            fallAnim.isRemovedOnCompletion = false
            flake.add(fallAnim, forKey: "snowFall")

            let sway = CABasicAnimation(keyPath: "position.x")
            sway.fromValue = startX - CGFloat.random(in: 12 ... 28)
            sway.toValue = startX + CGFloat.random(in: 12 ... 28)
            sway.duration = Double.random(in: 2.2 ... 3.8)
            sway.autoreverses = true
            sway.repeatCount = .infinity
            sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            sway.isRemovedOnCompletion = false
            flake.add(sway, forKey: "snowSway")

            particleContainerLayer.addSublayer(flake)
        }
    }

    /// 夜间微星闪烁动画
    private func addTwinklingStars() {
        let count = isCompactCard ? 14 : 28
        let starImage = makeSoftCircleImage(diameter: 6, alpha: 0.95).cgImage
        let width = bounds.width
        let maxY = isCompactCard ? bounds.height * 0.85 : bounds.height * 0.46

        for _ in 0 ..< count {
            let size = CGFloat.random(in: 2.0 ... 4.5)
            let star = CALayer()
            star.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            star.position = CGPoint(
                x: CGFloat.random(in: 12 ... max(20, width - 12)),
                y: CGFloat.random(in: 20 ... max(40, maxY))
            )
            star.contents = starImage
            star.contentsScale = UIScreen.main.scale

            let twinkle = CABasicAnimation(keyPath: "opacity")
            twinkle.fromValue = Float.random(in: 0.15 ... 0.35)
            twinkle.toValue = Float.random(in: 0.75 ... 1.0)
            twinkle.duration = Double.random(in: 1.6 ... 3.6)
            twinkle.beginTime = CACurrentMediaTime() - Double.random(in: 0 ... 3.0)
            twinkle.autoreverses = true
            twinkle.repeatCount = .infinity
            twinkle.isRemovedOnCompletion = false
            star.add(twinkle, forKey: "starTwinkle")

            particleContainerLayer.addSublayer(star)
        }
    }

    private func addSunGlow() {
        let container = CALayer()
        container.frame = bounds

        let sunCenter = isCompactCard
            ? CGPoint(x: bounds.width * 0.88, y: bounds.height * 0.24)
            : CGPoint(x: bounds.width * 0.78, y: bounds.height * 0.125)

        // 1. 柔和彩虹大气光环（苹果天气晴天同款镜头光晕）
        if !isCompactCard {
            let haloSize = max(bounds.width * 1.15, 420)
            let haloLayer = CALayer()
            haloLayer.bounds = CGRect(x: 0, y: 0, width: haloSize, height: haloSize)
            haloLayer.position = sunCenter
            haloLayer.contents = makeSunHaloImage(size: haloSize).cgImage
            haloLayer.contentsScale = UIScreen.main.scale
            haloLayer.opacity = currentIsDark ? 0.35 : 0.65
            container.addSublayer(haloLayer)
        }

        // 2. 缓慢旋转的太阳星芒光线
        let raysSize: CGFloat = isCompactCard ? 110 : 240
        let raysLayer = CALayer()
        raysLayer.bounds = CGRect(x: 0, y: 0, width: raysSize, height: raysSize)
        raysLayer.position = sunCenter
        raysLayer.contents = makeSunRaysImage(size: raysSize).cgImage
        raysLayer.contentsScale = UIScreen.main.scale
        raysLayer.opacity = currentIsDark ? 0.45 : 0.75

        let rotate = CABasicAnimation(keyPath: "transform.rotation.z")
        rotate.fromValue = 0
        rotate.toValue = CGFloat.pi * 2
        rotate.duration = 48
        rotate.repeatCount = .infinity
        rotate.isRemovedOnCompletion = false
        raysLayer.add(rotate, forKey: "sunRaysRotate")
        container.addSublayer(raysLayer)

        // 3. 明亮大太阳核心 + 暖白光晕（呼吸脉动）
        let coreSize: CGFloat = isCompactCard ? 88 : 180
        let coreLayer = CAGradientLayer()
        coreLayer.type = .radial
        coreLayer.bounds = CGRect(x: 0, y: 0, width: coreSize, height: coreSize)
        coreLayer.position = sunCenter
        coreLayer.colors = [
            UIColor(red: 1.0, green: 0.99, blue: 0.94, alpha: 0.98).cgColor,
            UIColor(red: 1.0, green: 0.96, blue: 0.84, alpha: 0.82).cgColor,
            UIColor(red: 1.0, green: 0.93, blue: 0.74, alpha: 0.30).cgColor,
            UIColor.clear.cgColor,
        ]
        coreLayer.locations = [0.0, 0.24, 0.56, 1.0]
        coreLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        coreLayer.endPoint = CGPoint(x: 1.0, y: 1.0)

        let pulse = CABasicAnimation(keyPath: "transform.scale")
        pulse.fromValue = 0.96
        pulse.toValue = 1.06
        pulse.duration = 4.2
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.isRemovedOnCompletion = false
        coreLayer.add(pulse, forKey: "sunPulse")
        container.addSublayer(coreLayer)

        layer.insertSublayer(container, above: gradientLayer)
        sunGlowLayer = container
    }

    private func makeSunRaysImage(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let center = CGPoint(x: size / 2, y: size / 2)
            let rayCount = 12
            let outerRadius = size * 0.48

            for i in 0 ..< rayCount {
                let angle = (CGFloat(i) / CGFloat(rayCount)) * .pi * 2
                let spread: CGFloat = (i % 2 == 0) ? 0.14 : 0.09
                let length = (i % 2 == 0) ? outerRadius : outerRadius * 0.78

                cg.saveGState()
                let path = CGMutablePath()
                path.move(to: center)
                path.addLine(to: CGPoint(
                    x: center.x + cos(angle - spread) * length,
                    y: center.y + sin(angle - spread) * length
                ))
                path.addLine(to: CGPoint(
                    x: center.x + cos(angle + spread) * length,
                    y: center.y + sin(angle + spread) * length
                ))
                path.closeSubpath()
                cg.addPath(path)
                cg.clip()

                let colors = [
                    UIColor(red: 1.0, green: 0.98, blue: 0.88, alpha: 0.42).cgColor,
                    UIColor(red: 1.0, green: 0.95, blue: 0.80, alpha: 0.0).cgColor,
                ] as CFArray
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
                    cg.drawRadialGradient(
                        grad,
                        startCenter: center,
                        startRadius: 0,
                        endCenter: center,
                        endRadius: length,
                        options: []
                    )
                }
                cg.restoreGState()
            }
        }
    }

    private func makeSunHaloImage(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let center = CGPoint(x: size / 2, y: size / 2)
            let radius = size / 2
            let colors = [
                UIColor.clear.cgColor,
                UIColor(red: 1.0, green: 0.96, blue: 0.82, alpha: 0.16).cgColor,
                UIColor(red: 0.65, green: 0.92, blue: 1.0, alpha: 0.12).cgColor,
                UIColor(red: 1.0, green: 0.82, blue: 0.65, alpha: 0.14).cgColor,
                UIColor.clear.cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0.44, 0.58, 0.68, 0.78, 0.92]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
                cg.drawRadialGradient(
                    grad,
                    startCenter: center,
                    startRadius: 0,
                    endCenter: center,
                    endRadius: radius,
                    options: []
                )
            }
        }
    }

    private func addDriftingClouds(count: Int, alpha: CGFloat) {
        let cloudImg = makeSoftCloudImage(alpha: alpha).cgImage
        for i in 0 ..< count {
            let cloud = CALayer()
            let width = bounds.width * CGFloat(0.75 + Double(i % 3) * 0.22)
            let height = width * 0.42
            let yPos = CGFloat(i) * 58 - 24
            cloud.frame = CGRect(x: -width * 0.3, y: yPos, width: width, height: height)
            cloud.contents = cloudImg
            cloud.contentsGravity = .resizeAspectFill

            let drift = CABasicAnimation(keyPath: "position.x")
            drift.fromValue = -width * 0.25
            drift.toValue = bounds.width + width * 0.35
            drift.duration = CFTimeInterval(26 + i * 9)
            drift.beginTime = CACurrentMediaTime() - CFTimeInterval(i * 6)
            drift.repeatCount = .infinity
            drift.isRemovedOnCompletion = false
            cloud.add(drift, forKey: "cloudDrift")

            cloudContainerLayer.addSublayer(cloud)
        }
    }

    // MARK: - 纹理绘制

    private func makeRainDropImage(width: CGFloat, height: CGFloat, alpha: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
        return renderer.image { ctx in
            let rect = CGRect(x: 0, y: 0, width: width, height: height)
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [
                    UIColor.white.withAlphaComponent(0.0).cgColor,
                    UIColor.white.withAlphaComponent(alpha).cgColor,
                ] as CFArray,
                locations: [0.0, 1.0]
            )!
            ctx.cgContext.drawLinearGradient(
                gradient,
                start: CGPoint(x: rect.midX, y: 0),
                end: CGPoint(x: rect.midX, y: rect.height),
                options: []
            )
        }
    }

    private func makeSoftCircleImage(diameter: CGFloat, alpha: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: diameter, height: diameter))
        return renderer.image { ctx in
            let center = CGPoint(x: diameter / 2, y: diameter / 2)
            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [
                    UIColor.white.withAlphaComponent(alpha).cgColor,
                    UIColor.white.withAlphaComponent(0.0).cgColor,
                ] as CFArray,
                locations: [0.0, 1.0]
            )!
            ctx.cgContext.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: diameter / 2,
                options: []
            )
        }
    }

    private func makeSoftCloudImage(alpha: CGFloat) -> UIImage {
        let size = CGSize(width: 240, height: 110)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let circles: [(CGPoint, CGFloat)] = [
                (CGPoint(x: 75, y: 65), 55),
                (CGPoint(x: 125, y: 50), 65),
                (CGPoint(x: 175, y: 68), 48),
            ]
            for (center, radius) in circles {
                let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: [
                        UIColor.white.withAlphaComponent(alpha).cgColor,
                        UIColor.white.withAlphaComponent(0.0).cgColor,
                    ] as CFArray,
                    locations: [0.0, 1.0]
                )!
                ctx.cgContext.drawRadialGradient(
                    gradient,
                    startCenter: center,
                    startRadius: 0,
                    endCenter: center,
                    endRadius: radius,
                    options: []
                )
            }
        }
    }
}
