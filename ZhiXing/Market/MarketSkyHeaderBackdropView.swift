//
//  MarketSkyHeaderBackdropView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/30.
//

import UIKit

/// 行情晴雨表 5 档盘面天气状态
enum MarketSkyMood: String, Equatable {
    case sunny       // 艳阳高照（涨幅 >= +1.0% 或普涨）
    case partlySunny // 多云转晴（+0.15% ~ +1.0%）
    case cloudy      // 阴天多云（-0.15% ~ +0.15% 或休市）
    case lightRain   // 细雨绵绵（-1.0% ~ -0.15%）
    case stormRain   // 雷阵雨（涨幅 <= -1.0% 或普跌）

    var shortBadge: String {
        switch self {
        case .sunny: return "☀️ 艳阳强势"
        case .partlySunny: return "⛅ 多云转晴"
        case .cloudy: return "☁️ 震荡多云"
        case .lightRain: return "🌧️ 细雨回调"
        case .stormRain: return "⛈️ 雷雨承压"
        }
    }

    static func mood(forChangePercent pct: Double, isClosed: Bool = false) -> MarketSkyMood {
        if isClosed && abs(pct) < 0.05 { return .cloudy }
        if pct >= 1.0 { return .sunny }
        if pct >= 0.15 { return .partlySunny }
        if pct > -0.15 { return .cloudy }
        if pct > -1.0 { return .lightRain }
        return .stormRain
    }
}

/// 股票首页与指数/个股详情页共用的「行情晴雨表动态天空」视图（纯 GPU CoreAnimation 渲染）
/// - 写实多八度分形噪声体积云（亮白向阳云顶 + 柔和云底，双层视差缓慢流过，对齐支付宝云层质感）
/// - 自然大气阳光与柔和丁达尔光束（右上角天际柔和散射光晕 + 无硬边高斯柔焦斜向光束，浅色清透、深色克制自然）
/// - 双层景深斜向雨丝 + 雷阵雨远景柔光微闪
/// - 底部自然羽化蒙版，无缝兼容浅色 / 深色 / 液态玻璃模式与红涨绿跌配色
final class MarketSkyHeaderBackdropView: UIView {
    private let bgGradient = CAGradientLayer()
    private let fadeMask = CAGradientLayer()

    // 右上角自然大气阳光与柔焦光束容器
    private let sunContainer = CALayer()
    private var sunAtmosphereLayer: CAGradientLayer?
    private var sunShaftLayerA: CALayer?
    private var sunShaftLayerB: CALayer?
    private var sunCoreLayer: CAGradientLayer?

    // 双层写实视差体积云容器（每层两张无缝首尾拼接的 tile，实现无限平滑循环滚动）
    private let cloudsContainer = CALayer()
    private let cloudFarTrack = CALayer()
    private let cloudNearTrack = CALayer()

    // 双层斜向雨丝 + 雷阵雨微闪柔光层
    private let rainContainer = CALayer()
    private let lightningGlow = CAGradientLayer()

    private(set) var mood: MarketSkyMood = .partlySunny
    /// 是否展示太阳/写实云层/雨丝等动态天气特效（关闭时仅展示与基金首页一致的干净柔和顶部渐变背景）
    var showsWeatherEffects: Bool = true {
        didSet {
            guard showsWeatherEffects != oldValue else { return }
            applySkyGradient()
            rebuildEffectsIfNeeded(force: true)
        }
    }
    private var lastBuiltSignature: String = ""

    // 离线缓存已生成好的写实云层与柔焦光束纹理（零主线程卡顿）
    private static let textureLock = NSLock()
    private static var cloudTileCache: [String: (far: CGImage, near: CGImage)] = [:]
    private static var softShaftCache: [String: CGImage] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true

        bgGradient.startPoint = CGPoint(x: 0.5, y: 0.0)
        bgGradient.endPoint = CGPoint(x: 0.5, y: 1.0)
        bgGradient.locations = [0.0, 0.52, 1.0]
        layer.addSublayer(bgGradient)

        layer.addSublayer(sunContainer)

        cloudsContainer.addSublayer(cloudFarTrack)
        cloudsContainer.addSublayer(cloudNearTrack)
        layer.addSublayer(cloudsContainer)

        layer.addSublayer(rainContainer)

        lightningGlow.type = .radial
        lightningGlow.startPoint = CGPoint(x: 0.5, y: 0.3)
        lightningGlow.endPoint = CGPoint(x: 1.0, y: 1.0)
        lightningGlow.colors = [
            UIColor.white.withAlphaComponent(0.30).cgColor,
            UIColor.white.withAlphaComponent(0.0).cgColor,
        ]
        lightningGlow.opacity = 0
        layer.addSublayer(lightningGlow)

        // 底部平滑羽化蒙版，让天空背景自然融进下方内容区或液态玻璃 L0 光斑
        fadeMask.startPoint = CGPoint(x: 0.5, y: 0.0)
        fadeMask.endPoint = CGPoint(x: 0.5, y: 1.0)
        fadeMask.colors = [
            UIColor.black.cgColor,
            UIColor.black.withAlphaComponent(0.95).cgColor,
            UIColor.black.withAlphaComponent(0.42).cgColor,
            UIColor.black.withAlphaComponent(0.0).cgColor,
        ]
        fadeMask.locations = [0.0, 0.48, 0.76, 1.0]
        layer.mask = fadeMask

        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: AppGlassTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: MarketStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppActive), name: UIApplication.didBecomeActiveNotification, object: nil)

        applySkyGradient()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func setMood(_ newMood: MarketSkyMood) {
        guard mood != newMood else { return }
        mood = newMood
        applySkyGradient()
        rebuildEffectsIfNeeded(force: true)
    }

    @objc private func handleAppearanceChanged() {
        applySkyGradient()
        rebuildEffectsIfNeeded(force: true)
    }

    @objc private func handleAppActive() {
        guard window != nil else { return }
        rebuildEffectsIfNeeded(force: true)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            rebuildEffectsIfNeeded(force: true)
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            applySkyGradient()
            rebuildEffectsIfNeeded(force: true)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bgGradient.frame = bounds
        fadeMask.frame = bounds
        sunContainer.frame = bounds
        cloudsContainer.frame = bounds
        rainContainer.frame = bounds
        lightningGlow.frame = CGRect(x: bounds.width * 0.25, y: -24, width: bounds.width * 0.85, height: min(220, bounds.height))
        CATransaction.commit()

        rebuildEffectsIfNeeded(force: false)
    }

    // MARK: - 天空底色渐变

    private func applySkyGradient() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glass = AppGlassTheme.isEnabled
        let alphaScale: CGFloat = glass ? 0.72 : 1.0

        let (cTop, cMid): (UIColor, UIColor) = {
            if !showsWeatherEffects {
                return isDark
                    ? (UIColor(red: 0.14, green: 0.24, blue: 0.42, alpha: 0.84 * alphaScale),
                       UIColor(red: 0.10, green: 0.16, blue: 0.28, alpha: 0.42 * alphaScale))
                    : (UIColor(red: 0.72, green: 0.86, blue: 1.00, alpha: 0.92 * alphaScale),
                       UIColor(red: 0.88, green: 0.94, blue: 1.00, alpha: 0.56 * alphaScale))
            }
            switch mood {
            case .sunny:
                return isDark
                    ? (UIColor(red: 0.14, green: 0.30, blue: 0.54, alpha: 0.90 * alphaScale),
                       UIColor(red: 0.19, green: 0.26, blue: 0.44, alpha: 0.52 * alphaScale))
                    : (UIColor(red: 0.49, green: 0.74, blue: 0.97, alpha: 0.96 * alphaScale),
                       UIColor(red: 0.77, green: 0.89, blue: 1.00, alpha: 0.76 * alphaScale))
            case .partlySunny:
                return isDark
                    ? (UIColor(red: 0.12, green: 0.26, blue: 0.46, alpha: 0.88 * alphaScale),
                       UIColor(red: 0.09, green: 0.18, blue: 0.31, alpha: 0.48 * alphaScale))
                    : (UIColor(red: 0.54, green: 0.77, blue: 0.98, alpha: 0.96 * alphaScale),
                       UIColor(red: 0.81, green: 0.91, blue: 1.00, alpha: 0.74 * alphaScale))
            case .cloudy:
                return isDark
                    ? (UIColor(red: 0.20, green: 0.25, blue: 0.32, alpha: 0.86 * alphaScale),
                       UIColor(red: 0.13, green: 0.16, blue: 0.22, alpha: 0.46 * alphaScale))
                    : (UIColor(red: 0.69, green: 0.76, blue: 0.84, alpha: 0.96 * alphaScale),
                       UIColor(red: 0.85, green: 0.89, blue: 0.93, alpha: 0.72 * alphaScale))
            case .lightRain:
                return isDark
                    ? (UIColor(red: 0.12, green: 0.20, blue: 0.26, alpha: 0.90 * alphaScale),
                       UIColor(red: 0.09, green: 0.14, blue: 0.19, alpha: 0.50 * alphaScale))
                    : (UIColor(red: 0.58, green: 0.69, blue: 0.77, alpha: 0.96 * alphaScale),
                       UIColor(red: 0.80, green: 0.86, blue: 0.90, alpha: 0.72 * alphaScale))
            case .stormRain:
                return isDark
                    ? (UIColor(red: 0.09, green: 0.13, blue: 0.19, alpha: 0.94 * alphaScale),
                       UIColor(red: 0.07, green: 0.11, blue: 0.16, alpha: 0.56 * alphaScale))
                    : (UIColor(red: 0.45, green: 0.56, blue: 0.66, alpha: 0.96 * alphaScale),
                       UIColor(red: 0.70, green: 0.77, blue: 0.83, alpha: 0.74 * alphaScale))
            }
        }()

        CATransaction.begin()
        CATransaction.setAnimationDuration(0.35)
        bgGradient.colors = [cTop.cgColor, cMid.cgColor, cMid.withAlphaComponent(0).cgColor]
        CATransaction.commit()
    }

    // MARK: - 重建太阳 / 写实云层 / 雨丝动效

    private func rebuildEffectsIfNeeded(force: Bool) {
        guard bounds.width > 10, bounds.height > 10, window != nil else { return }
        let isDark = traitCollection.userInterfaceStyle == .dark
        let sig = "\(showsWeatherEffects)_\(mood.rawValue)_\(isDark)_\(AppGlassTheme.isEnabled)_\(Int(bounds.width))x\(Int(bounds.height))"
        guard force || sig != lastBuiltSignature else { return }
        lastBuiltSignature = sig

        // 清理旧图层
        sunContainer.sublayers?.forEach { $0.removeFromSuperlayer() }
        sunAtmosphereLayer = nil
        sunShaftLayerA = nil
        sunShaftLayerB = nil
        sunCoreLayer = nil
        cloudFarTrack.sublayers?.forEach { $0.removeFromSuperlayer() }
        cloudNearTrack.sublayers?.forEach { $0.removeFromSuperlayer() }
        cloudFarTrack.removeAllAnimations()
        cloudNearTrack.removeAllAnimations()
        rainContainer.sublayers?.forEach { $0.removeFromSuperlayer() }
        lightningGlow.removeAllAnimations()
        lightningGlow.opacity = 0

        guard showsWeatherEffects else { return }

        // 1. 自然大气阳光与柔焦丁达尔光束（艳阳高照清透温暖，多云转晴柔和透光）
        if mood == .sunny || mood == .partlySunny {
            addBigWeatherSun(isStrong: mood == .sunny, isDark: isDark)
        }

        // 2. 写实多八度体积云（后台生成并缓存，主线程零卡顿）
        loadAndAnimateVolumetricClouds(mood: mood, isDark: isDark, expectedSignature: sig)

        // 3. 双层斜向雨丝与雷阵雨远景柔光微闪
        if mood == .lightRain || mood == .stormRain {
            addSlantedRain(isStorm: mood == .stormRain, isDark: isDark)
        }
    }

    // MARK: - 1. 自然发光大太阳（零灰边纯暖色光晕 + 清晰高亮太阳核 + 柔和羽化光芒）

    private func addBigWeatherSun(isStrong: Bool, isDark: Bool) {
        let sunOrigin = CGPoint(x: bounds.width - 44, y: 46)
        let moodFactor: CGFloat = isStrong ? 1.0 : 0.65

        // 1) 纯净暖光大气晕染（所有色标均用同色系 alpha=0 收尾，绝不用 UIColor.clear 避免插值出灰黑脏边）
        let atmoSize = max(bounds.width * 1.05, 360)
        let atmo = CAGradientLayer()
        atmo.type = .radial
        atmo.bounds = CGRect(x: 0, y: 0, width: atmoSize, height: atmoSize)
        atmo.position = sunOrigin
        atmo.startPoint = CGPoint(x: 0.5, y: 0.5)
        atmo.endPoint = CGPoint(x: 1.0, y: 1.0)
        if isDark {
            atmo.colors = [
                UIColor(red: 1.00, green: 0.88, blue: 0.62, alpha: 0.36 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.82, blue: 0.50, alpha: 0.16 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.80, blue: 0.50, alpha: 0.04 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.80, blue: 0.50, alpha: 0.0).cgColor,
            ]
        } else {
            atmo.colors = [
                UIColor(red: 1.00, green: 0.97, blue: 0.86, alpha: 0.58 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.95, blue: 0.80, alpha: 0.26 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.94, blue: 0.78, alpha: 0.07 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.94, blue: 0.78, alpha: 0.0).cgColor,
            ]
        }
        atmo.locations = [0.0, 0.32, 0.66, 1.0]
        sunContainer.addSublayer(atmo)
        sunAtmosphereLayer = atmo

        // 2) 柔焦丁达尔斜向光束（像素级余弦平滑羽化，无几何硬边、无灰边）
        let shaftSize = max(bounds.width * 0.95, 340)
        if let imgA = Self.sharedSoftShaftImage(variant: "A", isDark: isDark) {
            let layerA = CALayer()
            layerA.bounds = CGRect(x: 0, y: 0, width: shaftSize, height: shaftSize)
            layerA.position = sunOrigin
            layerA.contents = imgA
            layerA.contentsGravity = .resize
            let baseAlpha: Float = isDark
                ? (isStrong ? 0.36 : 0.18)
                : (isStrong ? 0.55 : 0.30)
            layerA.opacity = baseAlpha

            let swayA = CABasicAnimation(keyPath: "transform.rotation.z")
            swayA.fromValue = -0.04
            swayA.toValue = 0.04
            swayA.duration = 9.0
            swayA.autoreverses = true
            swayA.repeatCount = .infinity
            swayA.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            swayA.isRemovedOnCompletion = false
            layerA.add(swayA, forKey: "shaftSwayA")

            sunContainer.addSublayer(layerA)
            sunShaftLayerA = layerA
        }

        if let imgB = Self.sharedSoftShaftImage(variant: "B", isDark: isDark) {
            let layerB = CALayer()
            layerB.bounds = CGRect(x: 0, y: 0, width: shaftSize * 0.85, height: shaftSize * 0.85)
            layerB.position = sunOrigin
            layerB.contents = imgB
            layerB.contentsGravity = .resize
            let baseAlpha: Float = isDark
                ? (isStrong ? 0.24 : 0.12)
                : (isStrong ? 0.38 : 0.20)
            layerB.opacity = baseAlpha

            let swayB = CABasicAnimation(keyPath: "transform.rotation.z")
            swayB.fromValue = 0.035
            swayB.toValue = -0.045
            swayB.duration = 12.5
            swayB.autoreverses = true
            swayB.repeatCount = .infinity
            swayB.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            swayB.isRemovedOnCompletion = false
            layerB.add(swayB, forKey: "shaftSwayB")

            sunContainer.addSublayer(layerB)
            sunShaftLayerB = layerB
        }

        // 3) 天气页同款高亮大太阳核心 + 暖金日冕（全暖色通道 alpha=0 收尾，绝无灰边）
        let coreSize: CGFloat = isStrong ? 148 : 116
        let core = CAGradientLayer()
        core.type = .radial
        core.bounds = CGRect(x: 0, y: 0, width: coreSize, height: coreSize)
        core.position = sunOrigin
        core.startPoint = CGPoint(x: 0.5, y: 0.5)
        core.endPoint = CGPoint(x: 1.0, y: 1.0)
        if isDark {
            core.colors = [
                UIColor(red: 1.00, green: 0.99, blue: 0.93, alpha: 0.92 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.94, blue: 0.76, alpha: 0.74 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.86, blue: 0.58, alpha: 0.30 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.86, blue: 0.58, alpha: 0.0).cgColor,
            ]
        } else {
            core.colors = [
                UIColor(red: 1.00, green: 0.996, blue: 0.95, alpha: 0.99 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.965, blue: 0.84, alpha: 0.86 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.925, blue: 0.70, alpha: 0.34 * moodFactor).cgColor,
                UIColor(red: 1.00, green: 0.925, blue: 0.70, alpha: 0.0).cgColor,
            ]
        }
        core.locations = [0.0, 0.28, 0.58, 1.0]

        let pulse = CABasicAnimation(keyPath: "transform.scale")
        pulse.fromValue = 0.97
        pulse.toValue = 1.04
        pulse.duration = 5.4
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.isRemovedOnCompletion = false
        core.add(pulse, forKey: "sunPulse")

        sunContainer.addSublayer(core)
        sunCoreLayer = core
    }

    /// 逐像素生成零硬边的柔焦丁达尔斜向光束纹理（仅向屏幕左下方天空自然散射）
    private static func sharedSoftShaftImage(variant: String, isDark: Bool) -> CGImage? {
        let key = "\(variant)_\(isDark)"
        textureLock.lock()
        if let cached = softShaftCache[key] {
            textureLock.unlock()
            return cached
        }
        textureLock.unlock()

        let dim = 220
        var bytes = [UInt8](repeating: 0, count: dim * dim * 4)
        let half = Double(dim) * 0.5
        let invHalf = 1.0 / half

        // 浅色：温暖通透日光；深色：柔和暮光香槟色
        let tint: (Double, Double, Double) = isDark
            ? (255.0, 224.0, 178.0)
            : (255.0, 249.0, 228.0)

        let phaseShift = (variant == "A") ? 0.35 : 1.75
        let freq1 = (variant == "A") ? 5.0 : 4.0
        let freq2 = (variant == "A") ? 9.0 : 7.0

        for y in 0 ..< dim {
            let dy = (Double(y) - half) * invHalf
            for x in 0 ..< dim {
                let dx = (Double(x) - half) * invHalf
                let r = sqrt(dx * dx + dy * dy)
                if r >= 1.0 || r < 0.01 { continue }

                // 仅在左下象限（角度 ~105° ~ 185°，即从右上太阳斜射向天空）柔和显现
                let angle = atan2(dy, dx) // [-pi, pi], 左下象限为 [pi/2, pi]
                let deg = angle * 180.0 / .pi
                // 以 142° 为中心的高斯角度包络，两侧完全柔化消失
                let angleDelta = deg - 142.0
                let sectorEnv = exp(-(angleDelta * angleDelta) / (2.0 * 32.0 * 32.0))
                if sectorEnv < 0.004 { continue }

                // 柔和余弦波叠加形成宽窄不一的柔焦光带，完全没有几何三角形硬边
                let w1 = pow(0.5 + 0.5 * cos(angle * freq1 + phaseShift), 3.2)
                let w2 = pow(0.5 + 0.5 * cos(angle * freq2 - phaseShift * 0.8), 4.0)
                let beam = (w1 * 0.68 + w2 * 0.32)

                // 径向平滑指数衰减：近太阳处柔和起辉，远端完全羽化
                let innerFade = min(1.0, r / 0.14)
                let outerFade = pow(max(0.0, 1.0 - r), 2.15)
                let alpha = min(1.0, beam * sectorEnv * innerFade * outerFade * 0.95)
                if alpha <= 0.003 { continue }

                let idx = (y * dim + x) * 4
                bytes[idx] = UInt8(max(0, min(255, tint.0 * alpha)))
                bytes[idx + 1] = UInt8(max(0, min(255, tint.1 * alpha)))
                bytes[idx + 2] = UInt8(max(0, min(255, tint.2 * alpha)))
                bytes[idx + 3] = UInt8(max(0, min(255, alpha * 255.0)))
            }
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let img = CGImage(
                  width: dim,
                  height: dim,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: dim * 4,
                  space: cs,
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: true,
                  intent: .defaultIntent
              )
        else { return nil }

        textureLock.lock()
        softShaftCache[key] = img
        textureLock.unlock()
        return img
    }

    // MARK: - 2. 写实多八度分形噪声体积云（对齐支付宝云层质感）

    private func loadAndAnimateVolumetricClouds(mood: MarketSkyMood, isDark: Bool, expectedSignature: String) {
        let cacheKey = "\(mood.rawValue)_\(isDark)"
        Self.textureLock.lock()
        let cached = Self.cloudTileCache[cacheKey]
        Self.textureLock.unlock()

        if let cached {
            attachVolumetricCloudTracks(far: cached.far, near: cached.near, mood: mood, isDark: isDark)
            return
        }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let isStorm = (mood == .stormRain)
            let isRain = (mood == .lightRain || isStorm)
            let isCloudy = (mood == .cloudy)

            let biasFar: Double = isStorm ? 0.30 : (isRain ? 0.34 : (isCloudy ? 0.36 : 0.45))
            let biasNear: Double = isStorm ? 0.35 : (isRain ? 0.40 : (isCloudy ? 0.42 : 0.51))

            let lightTint: (Double, Double, Double) = isDark
                ? (isStorm ? (130, 148, 170) : (188, 206, 232))
                : (isStorm ? (216, 224, 234) : (255, 255, 255))
            let shadowTint: (Double, Double, Double) = isDark
                ? (isStorm ? (36, 46, 62) : (64, 82, 108))
                : (isStorm ? (126, 146, 168) : (isRain ? (168, 186, 204) : (208, 226, 246)))

            guard let farImg = Self.generateVolumetricCloudTile(width: 210, height: 112, seedShift: 0.0, densityBias: biasFar, shadowTint: shadowTint, lightTint: lightTint),
                  let nearImg = Self.generateVolumetricCloudTile(width: 210, height: 106, seedShift: 2.3, densityBias: biasNear, shadowTint: shadowTint, lightTint: lightTint)
            else { return }

            Self.textureLock.lock()
            Self.cloudTileCache[cacheKey] = (farImg, nearImg)
            Self.textureLock.unlock()

            DispatchQueue.main.async {
                guard let self, self.lastBuiltSignature == expectedSignature else { return }
                self.attachVolumetricCloudTracks(far: farImg, near: nearImg, mood: mood, isDark: isDark)
            }
        }
    }

    private func attachVolumetricCloudTracks(far: CGImage, near: CGImage, mood: MarketSkyMood, isDark: Bool) {
        let tileW = max(bounds.width * 1.12, 420)
        let farH: CGFloat = min(215, bounds.height * 0.78)
        let nearH: CGFloat = min(225, bounds.height * 0.80)

        let farAlpha: Float = {
            switch mood {
            case .sunny: return isDark ? 0.14 : 0.34
            case .partlySunny: return isDark ? 0.28 : 0.84
            case .cloudy: return isDark ? 0.38 : 0.90
            case .lightRain, .stormRain: return isDark ? 0.42 : 0.88
            }
        }()
        let nearAlpha: Float = {
            switch mood {
            case .sunny: return isDark ? 0.08 : 0.18
            case .partlySunny: return isDark ? 0.20 : 0.64
            case .cloudy: return isDark ? 0.30 : 0.76
            case .lightRain, .stormRain: return isDark ? 0.36 : 0.80
            }
        }()

        let speedFactor: CFTimeInterval = (mood == .stormRain) ? 0.65 : ((mood == .lightRain) ? 0.82 : 1.0)

        func configureLoopingTrack(_ track: CALayer, image: CGImage, y: CGFloat, height: CGFloat, alpha: Float, duration: CFTimeInterval, moveRight: Bool) {
            track.sublayers?.forEach { $0.removeFromSuperlayer() }
            track.removeAllAnimations()
            track.frame = CGRect(x: 0, y: y, width: tileW * 2, height: height)
            track.opacity = alpha

            for i in 0 ..< 2 {
                let seg = CALayer()
                seg.frame = CGRect(x: CGFloat(i) * tileW, y: 0, width: tileW, height: height)
                seg.contents = image
                seg.contentsGravity = .resize
                track.addSublayer(seg)
            }

            let anim = CABasicAnimation(keyPath: "position.x")
            if moveRight {
                anim.fromValue = 0
                anim.toValue = tileW
            } else {
                anim.fromValue = tileW
                anim.toValue = 0
            }
            anim.duration = duration * speedFactor
            anim.repeatCount = .infinity
            anim.isRemovedOnCompletion = false
            track.add(anim, forKey: "cloudLoop")
        }

        configureLoopingTrack(cloudFarTrack, image: far, y: -12, height: farH, alpha: farAlpha, duration: 54, moveRight: true)
        configureLoopingTrack(cloudNearTrack, image: near, y: 14, height: nearH, alpha: nearAlpha, duration: 42, moveRight: false)
    }

    private static func generateVolumetricCloudTile(
        width tw: Int,
        height th: Int,
        seedShift: Double,
        densityBias: Double,
        shadowTint: (Double, Double, Double),
        lightTint: (Double, Double, Double)
    ) -> CGImage? {
        let periodX = 5
        let periodY = 4

        @inline(__always)
        func hash2(_ x: Int, _ y: Int, _ px: Int, _ py: Int) -> Double {
            let xx = ((x % px) + px) % px
            let yy = ((y % py) + py) % py
            let n = sin(Double(xx) * 127.1 + Double(yy) * 311.7) * 43758.5453123
            return n - floor(n)
        }

        @inline(__always)
        func smoothNoise(_ x: Double, _ y: Double, _ px: Int, _ py: Int) -> Double {
            let ix = Int(floor(x))
            let iy = Int(floor(y))
            let fx = x - Double(ix)
            let fy = y - Double(iy)
            let ux = fx * fx * (3.0 - 2.0 * fx)
            let uy = fy * fy * (3.0 - 2.0 * fy)
            let a = hash2(ix, iy, px, py)
            let b = hash2(ix + 1, iy, px, py)
            let c = hash2(ix, iy + 1, px, py)
            let d = hash2(ix + 1, iy + 1, px, py)
            return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy
        }

        @inline(__always)
        func fbm(_ x: Double, _ y: Double) -> Double {
            var v = 0.0
            var amp = 0.52
            var freq = 1
            for _ in 0 ..< 5 {
                v += amp * smoothNoise(x * Double(freq), y * Double(freq), periodX * freq, periodY * freq)
                freq <<= 1
                amp *= 0.5
            }
            return v
        }

        var bytes = [UInt8](repeating: 0, count: tw * th * 4)
        let invW = 1.0 / Double(tw)
        let invH = 1.0 / Double(th)

        for y in 0 ..< th {
            let vNorm = Double(y) * invH
            let vMask = sin(min(1.0, vNorm * 1.15) * .pi) * (1.0 - vNorm * 0.55)
            let ny = vNorm * Double(periodY)
            for x in 0 ..< tw {
                let nx = Double(x) * invW * Double(periodX) + seedShift
                let n = fbm(nx, ny)
                let nAbove = fbm(nx, ny - 0.14)
                var d = (n - densityBias) * 2.55 * vMask
                if d <= 0.002 { continue }
                if d > 1.0 { d = 1.0 }
                d = d * d * (3.0 - 2.0 * d)

                var sunlit = 0.55 + (n - nAbove) * 2.6 + (1.0 - vNorm) * 0.25
                if sunlit < 0 { sunlit = 0 } else if sunlit > 1 { sunlit = 1 }

                let r = shadowTint.0 + (lightTint.0 - shadowTint.0) * sunlit
                let g = shadowTint.1 + (lightTint.1 - shadowTint.1) * sunlit
                let b = shadowTint.2 + (lightTint.2 - shadowTint.2) * sunlit

                // Premultiplied alpha RGBA
                let idx = (y * tw + x) * 4
                bytes[idx] = UInt8(max(0, min(255, r * d)))
                bytes[idx + 1] = UInt8(max(0, min(255, g * d)))
                bytes[idx + 2] = UInt8(max(0, min(255, b * d)))
                bytes[idx + 3] = UInt8(max(0, min(255, d * 255.0)))
            }
        }

        let cs = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: tw,
            height: th,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: tw * 4,
            space: cs,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    // MARK: - 3. 双层斜向雨丝与微闪雷光（复刻 WeatherAtmosphereView 质感）

    private func addSlantedRain(isStorm: Bool, isDark: Bool) {
        let now = CACurrentMediaTime()
        let fgCount = isStorm ? 26 : 13
        let bgCount = isStorm ? 30 : 15

        let rainTint: UIColor = isDark
            ? UIColor(red: 0.78, green: 0.89, blue: 0.96, alpha: 1)
            : UIColor(red: 0.34, green: 0.49, blue: 0.62, alpha: 1)

        let fgImg = Self.makeRainDropImage(width: 1.35, height: isStorm ? 24 : 18, color: rainTint.withAlphaComponent(isStorm ? 0.36 : 0.24))
        let bgImg = Self.makeRainDropImage(width: 0.9, height: isStorm ? 15 : 12, color: rainTint.withAlphaComponent(isStorm ? 0.20 : 0.14))

        spawnRainBatch(count: bgCount, image: bgImg, size: CGSize(width: 0.9, height: isStorm ? 15 : 12), minDur: isStorm ? 1.05 : 1.45, maxDur: isStorm ? 1.55 : 2.05, windX: -22, now: now)
        spawnRainBatch(count: fgCount, image: fgImg, size: CGSize(width: 1.35, height: isStorm ? 24 : 18), minDur: isStorm ? 0.68 : 0.92, maxDur: isStorm ? 0.98 : 1.32, windX: -34, now: now)

        if isStorm {
            let flash = CAKeyframeAnimation(keyPath: "opacity")
            flash.values = [0.0, 0.0, 0.92, 0.0, 0.50, 0.0, 0.0]
            flash.keyTimes = [0.0, 0.84, 0.86, 0.88, 0.90, 0.93, 1.0]
            flash.duration = 8.5
            flash.repeatCount = .infinity
            flash.isRemovedOnCompletion = false
            lightningGlow.add(flash, forKey: "stormFlash")
        }
    }

    private func spawnRainBatch(count: Int, image: CGImage?, size: CGSize, minDur: Double, maxDur: Double, windX: CGFloat, now: CFTimeInterval) {
        let w = bounds.width
        let h = min(bounds.height, 290)
        let tilt = atan2(-windX, h + 60)

        for i in 0 ..< count {
            let drop = CALayer()
            drop.bounds = CGRect(origin: .zero, size: size)
            drop.contents = image
            drop.contentsScale = UIScreen.main.scale
            drop.transform = CATransform3DMakeRotation(tilt, 0, 0, 1)

            let ratio = (CGFloat(i) + CGFloat.random(in: 0.05 ... 0.95)) / CGFloat(count)
            let startX = ratio * (w + abs(windX) * 2) - abs(windX) * 0.5
            let startPt = CGPoint(x: startX, y: -30)
            let endPt = CGPoint(x: startX + windX, y: h + 30)
            drop.position = startPt

            let dur = Double.random(in: minDur ... maxDur)
            let anim = CABasicAnimation(keyPath: "position")
            anim.fromValue = NSValue(cgPoint: startPt)
            anim.toValue = NSValue(cgPoint: endPt)
            anim.duration = dur
            anim.beginTime = now - Double.random(in: 0 ... dur)
            anim.repeatCount = .infinity
            anim.isRemovedOnCompletion = false
            drop.add(anim, forKey: "rainFall")

            rainContainer.addSublayer(drop)
        }
    }

    private static func makeRainDropImage(width: CGFloat, height: CGFloat, color: UIColor) -> CGImage? {
        UIGraphicsImageRenderer(size: CGSize(width: max(2, width), height: height)).image { ctx in
            let cg = ctx.cgContext
            let colors = [color.withAlphaComponent(0).cgColor, color.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(grad, start: CGPoint(x: width / 2, y: 0), end: CGPoint(x: width / 2, y: height), options: [])
            }
        }.cgImage
    }
}
