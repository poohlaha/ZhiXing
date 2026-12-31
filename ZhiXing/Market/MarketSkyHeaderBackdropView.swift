//
//  MarketSkyHeaderBackdropView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/30.
//

import UIKit

/// 非天气类行情页面（商品、基金首页、股票自选、基金自选等）可选的柔和渐变背景预设
enum MarketCalmBackdropStyle: String, CaseIterable {
    case skyBlue       // 晴空浅蓝（默认）
    case morningLilac  // 晨曦淡紫
    case mintBreeze    // 薄荷微风
    case warmApricot   // 暖阳杏金
    case minimalFrost  // 极简素雅

    var displayName: String {
        switch self {
        case .skyBlue: return "晴空浅蓝"
        case .morningLilac: return "晨曦淡紫"
        case .mintBreeze: return "薄荷微风"
        case .warmApricot: return "暖阳杏金"
        case .minimalFrost: return "极简素雅"
        }
    }

    var subtitle: String {
        switch self {
        case .skyBlue: return "清透天际浅蓝，默认经典"
        case .morningLilac: return "柔和雾紫晨光，优雅沉静"
        case .mintBreeze: return "淡雅薄荷青绿，清新护眼"
        case .warmApricot: return "暖调香槟杏金，温润质感"
        case .minimalFrost: return "极简银灰浅雾，纯粹克制"
        }
    }

    /// 返回 (top, mid, fullPageBottom) 浅色/深色渐变色值（轻盈浅淡高明度柔和色阶，耐看不压抑）
    func gradientColors(isDark: Bool, alphaScale: CGFloat) -> (top: UIColor, mid: UIColor, bottom: UIColor) {
        switch self {
        case .skyBlue:
            return isDark
                ? (UIColor(red: 0.12, green: 0.20, blue: 0.34, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.09, green: 0.14, blue: 0.24, alpha: 0.46 * alphaScale),
                   UIColor(red: 0.07, green: 0.10, blue: 0.17, alpha: 1.0))
                : (UIColor(red: 0.85, green: 0.92, blue: 1.00, alpha: 0.96 * alphaScale),
                   UIColor(red: 0.93, green: 0.96, blue: 1.00, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.95, green: 0.97, blue: 1.00, alpha: 1.0))
        case .morningLilac:
            return isDark
                ? (UIColor(red: 0.19, green: 0.15, blue: 0.31, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.13, green: 0.11, blue: 0.22, alpha: 0.46 * alphaScale),
                   UIColor(red: 0.09, green: 0.08, blue: 0.16, alpha: 1.0))
                : (UIColor(red: 0.91, green: 0.89, blue: 0.99, alpha: 0.96 * alphaScale),
                   UIColor(red: 0.96, green: 0.95, blue: 1.00, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.97, green: 0.96, blue: 0.99, alpha: 1.0))
        case .mintBreeze:
            return isDark
                ? (UIColor(red: 0.09, green: 0.22, blue: 0.21, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.07, green: 0.15, blue: 0.15, alpha: 0.46 * alphaScale),
                   UIColor(red: 0.06, green: 0.11, blue: 0.12, alpha: 1.0))
                : (UIColor(red: 0.86, green: 0.96, blue: 0.94, alpha: 0.96 * alphaScale),
                   UIColor(red: 0.94, green: 0.98, blue: 0.97, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.96, green: 0.99, blue: 0.98, alpha: 1.0))
        case .warmApricot:
            return isDark
                ? (UIColor(red: 0.26, green: 0.18, blue: 0.12, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.17, green: 0.13, blue: 0.09, alpha: 0.46 * alphaScale),
                   UIColor(red: 0.12, green: 0.09, blue: 0.07, alpha: 1.0))
                : (UIColor(red: 0.99, green: 0.93, blue: 0.86, alpha: 0.96 * alphaScale),
                   UIColor(red: 0.99, green: 0.97, blue: 0.93, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.99, green: 0.97, blue: 0.95, alpha: 1.0))
        case .minimalFrost:
            return isDark
                ? (UIColor(red: 0.16, green: 0.18, blue: 0.21, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.11, green: 0.13, blue: 0.15, alpha: 0.46 * alphaScale),
                   UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0))
                : (UIColor(red: 0.91, green: 0.93, blue: 0.96, alpha: 0.96 * alphaScale),
                   UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 0.82 * alphaScale),
                   UIColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1.0))
        }
    }
}

final class MarketBackdropStyleStore {
    static let shared = MarketBackdropStyleStore()
    static let didChangeNotification = Notification.Name("MarketBackdropStyleStoreDidChange")
    private let storageKey = "zhixing.market.calmBackdropStyle.v1"

    var currentStyle: MarketCalmBackdropStyle {
        get {
            if let raw = UserDefaults.standard.string(forKey: storageKey),
               let style = MarketCalmBackdropStyle(rawValue: raw)
            {
                return style
            }
            return .skyBlue
        }
        set {
            guard newValue != currentStyle else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: storageKey)
            NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
        }
    }
}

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
    /// 最近一次股票首页的盘面天气状态（供股票二级页面自动同步一致的天气背景）
    static var currentStockMood: MarketSkyMood = .partlySunny

    /// 为独立 push 打开的股票二级页面一键安装全屏动态天气背景 + 透明导航栏
    @discardableResult
    static func installFullPageWeatherBackdrop(in vc: UIViewController, mood: MarketSkyMood? = nil) -> MarketSkyHeaderBackdropView {
        vc.view.backgroundColor = MarketTheme.pageBackground
        let sky = MarketSkyHeaderBackdropView()
        sky.isFullPageMode = true
        sky.showsWeatherEffects = true
        sky.setMood(mood ?? currentStockMood)
        sky.translatesAutoresizingMaskIntoConstraints = false
        vc.view.insertSubview(sky, at: 0)
        NSLayoutConstraint.activate([
            sky.topAnchor.constraint(equalTo: vc.view.topAnchor),
            sky.leadingAnchor.constraint(equalTo: vc.view.leadingAnchor),
            sky.trailingAnchor.constraint(equalTo: vc.view.trailingAnchor),
            sky.bottomAnchor.constraint(equalTo: vc.view.bottomAnchor),
        ])
        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithTransparentBackground()
        vc.navigationItem.standardAppearance = navAppearance
        vc.navigationItem.scrollEdgeAppearance = navAppearance
        return sky
    }

    private let bgGradient = CAGradientLayer()
    private let fadeMask = CAGradientLayer()

    // 右上角自然大气阳光与柔焦光束容器
    private let sunContainer = CALayer()
    private var sunAtmosphereLayer: CALayer?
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
    /// 全屏沉浸式天气背景模式（用于详情页：天空底色贯通整页，云/雨在上半区柔和羽化，与下方卡片/盘口/吸顶Tab浑然一体）
    var isFullPageMode: Bool = false {
        didSet {
            guard isFullPageMode != oldValue else { return }
            updateMaskMode()
            applySkyGradient()
            rebuildEffectsIfNeeded(force: true)
        }
    }
    /// 是否强制不透明底色（用于盘口信息/AH/自选指数展开面板，完全遮挡下方内容同时无缝衔接顶部背景）
    var isOpaqueBackdrop: Bool = false {
        didSet {
            guard isOpaqueBackdrop != oldValue else { return }
            applySkyGradient()
        }
    }
    /// 当 showsWeatherEffects == false 时，是否强制使用天气 mood 色阶而非柔和预设色（用于个股盘口/AH 面板衔接个股天气）
    var forceMoodGradient: Bool = false {
        didSet {
            guard forceMoodGradient != oldValue else { return }
            applySkyGradient()
        }
    }
    private let weatherOverlayFadeMask = CAGradientLayer()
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

        // 底部平滑羽化蒙版（首页局部头部模式用于渐隐进下方内容；全屏模式仅作用于云/雨图层）
        fadeMask.startPoint = CGPoint(x: 0.5, y: 0.0)
        fadeMask.endPoint = CGPoint(x: 0.5, y: 1.0)
        fadeMask.colors = [
            UIColor.black.cgColor,
            UIColor.black.withAlphaComponent(0.95).cgColor,
            UIColor.black.withAlphaComponent(0.42).cgColor,
            UIColor.black.withAlphaComponent(0.0).cgColor,
        ]
        fadeMask.locations = [0.0, 0.48, 0.76, 1.0]

        weatherOverlayFadeMask.startPoint = CGPoint(x: 0.5, y: 0.0)
        weatherOverlayFadeMask.endPoint = CGPoint(x: 0.5, y: 1.0)
        weatherOverlayFadeMask.colors = [
            UIColor.black.cgColor,
            UIColor.black.withAlphaComponent(0.92).cgColor,
            UIColor.black.withAlphaComponent(0.32).cgColor,
            UIColor.black.withAlphaComponent(0.0).cgColor,
        ]
        weatherOverlayFadeMask.locations = [0.0, 0.24, 0.42, 0.56]

        updateMaskMode()

        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: AppGlassTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: MarketStore.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppearanceChanged), name: MarketBackdropStyleStore.didChangeNotification, object: nil)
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

    private func updateMaskMode() {
        if isFullPageMode {
            layer.mask = nil
            cloudsContainer.mask = weatherOverlayFadeMask
            bgGradient.locations = [0.0, 0.34, 1.0]
        } else {
            layer.mask = fadeMask
            cloudsContainer.mask = nil
            bgGradient.locations = [0.0, 0.52, 1.0]
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bgGradient.frame = bounds
        fadeMask.frame = bounds
        weatherOverlayFadeMask.frame = bounds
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

        if !showsWeatherEffects && !forceMoodGradient {
            let preset = MarketBackdropStyleStore.shared.currentStyle.gradientColors(isDark: isDark, alphaScale: isOpaqueBackdrop ? 1.0 : alphaScale)
            let cBottom: UIColor = isFullPageMode
                ? (glass && !isOpaqueBackdrop ? preset.mid.withAlphaComponent(0.24) : preset.bottom)
                : preset.mid.withAlphaComponent(0)
            CATransaction.begin()
            CATransaction.setAnimationDuration(0.35)
            if isOpaqueBackdrop {
                bgGradient.colors = [
                    preset.top.withAlphaComponent(1.0).cgColor,
                    preset.mid.withAlphaComponent(1.0).cgColor,
                    preset.bottom.withAlphaComponent(1.0).cgColor,
                ]
            } else {
                bgGradient.colors = [preset.top.cgColor, preset.mid.cgColor, cBottom.cgColor]
            }
            CATransaction.commit()
            return
        }

        let (cTop, cMid): (UIColor, UIColor) = {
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

        let cBottom: UIColor = {
            if isFullPageMode {
                if AppGlassTheme.isEnabled { return cMid.withAlphaComponent(0.24) }
                if isDark {
                    switch mood {
                    case .sunny, .partlySunny:
                        return UIColor(red: 0.08, green: 0.13, blue: 0.24, alpha: 1.0)
                    case .cloudy:
                        return UIColor(red: 0.10, green: 0.12, blue: 0.17, alpha: 1.0)
                    case .lightRain, .stormRain:
                        return UIColor(red: 0.07, green: 0.11, blue: 0.16, alpha: 1.0)
                    }
                } else {
                    switch mood {
                    case .sunny, .partlySunny:
                        return UIColor(red: 0.84, green: 0.91, blue: 0.98, alpha: 1.0)
                    case .cloudy:
                        return UIColor(red: 0.87, green: 0.90, blue: 0.94, alpha: 1.0)
                    case .lightRain, .stormRain:
                        return UIColor(red: 0.82, green: 0.87, blue: 0.92, alpha: 1.0)
                    }
                }
            }
            return cMid.withAlphaComponent(0)
        }()

        CATransaction.begin()
        CATransaction.setAnimationDuration(0.35)
        if isOpaqueBackdrop {
            bgGradient.colors = [
                cTop.withAlphaComponent(1.0).cgColor,
                cMid.withAlphaComponent(1.0).cgColor,
                cBottom.withAlphaComponent(1.0).cgColor,
            ]
        } else {
            bgGradient.colors = [cTop.cgColor, cMid.cgColor, cBottom.cgColor]
        }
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

    /// 将天空/行情背景按 1:1 比例绘制到长图画布（绝不纵向拉伸太阳/云层），下方自然平滑延续到底色
    func renderForLongPoster(in cg: CGContext, width: CGFloat, totalHeight: CGFloat, fallbackBottomColor: UIColor) {
        let bottomCGColor = (bgGradient.colors?.last).map { ($0 as! CGColor) }
        if let bottomCGColor {
            cg.setFillColor(bottomCGColor)
        } else {
            fallbackBottomColor.setFill()
        }
        cg.fill(CGRect(x: 0, y: 0, width: width, height: totalHeight))

        guard bounds.width > 10, bounds.height > 10 else { return }
        cg.saveGState()
        cg.scaleBy(x: width / bounds.width, y: 1.0)
        layer.render(in: cg)
        cg.restoreGState()
    }

    // MARK: - 1. 自然大气发光太阳（柔和纯净光学晕染 + 澄澈高亮太阳核，无生硬几何射线）

    private func addBigWeatherSun(isStrong: Bool, isDark: Bool) {
        let sunOrigin = CGPoint(x: bounds.width - 52, y: 54)
        let f: CGFloat = isStrong ? 1.0 : 0.65

        // 1) 柔和宽域大气散射光晕（平滑径向衰减，无锯齿射线、无灰边）
        let atmoSize = max(bounds.width * 0.78, 280)
        let atmo = CAGradientLayer()
        atmo.type = .radial
        atmo.bounds = CGRect(x: 0, y: 0, width: atmoSize, height: atmoSize)
        atmo.position = sunOrigin
        atmo.startPoint = CGPoint(x: 0.5, y: 0.5)
        atmo.endPoint = CGPoint(x: 1.0, y: 1.0)
        if isDark {
            atmo.colors = [
                UIColor(red: 1.00, green: 0.94, blue: 0.78, alpha: 0.24 * f).cgColor,
                UIColor(red: 1.00, green: 0.89, blue: 0.68, alpha: 0.11 * f).cgColor,
                UIColor(red: 1.00, green: 0.86, blue: 0.64, alpha: 0.03 * f).cgColor,
                UIColor(red: 1.00, green: 0.86, blue: 0.64, alpha: 0.0).cgColor,
            ]
        } else {
            atmo.colors = [
                UIColor(red: 1.00, green: 0.99, blue: 0.93, alpha: 0.42 * f).cgColor,
                UIColor(red: 1.00, green: 0.97, blue: 0.87, alpha: 0.18 * f).cgColor,
                UIColor(red: 1.00, green: 0.96, blue: 0.84, alpha: 0.04 * f).cgColor,
                UIColor(red: 1.00, green: 0.96, blue: 0.84, alpha: 0.0).cgColor,
            ]
        }
        atmo.locations = [0.0, 0.34, 0.68, 1.0]
        sunContainer.addSublayer(atmo)
        sunAtmosphereLayer = atmo

        // 2) 极淡彩虹大气光环（苹果天气晴天微弱镜头晕环，不抢眼）
        let haloSize = max(bounds.width * 0.82, 300)
        let haloLayer = CALayer()
        haloLayer.bounds = CGRect(x: 0, y: 0, width: haloSize, height: haloSize)
        haloLayer.position = sunOrigin
        haloLayer.contents = Self.makeWeatherSunHaloImage(size: haloSize).cgImage
        haloLayer.contentsScale = UIScreen.main.scale
        haloLayer.opacity = Float((isDark ? 0.16 : 0.32) * f)
        sunContainer.addSublayer(haloLayer)
        sunShaftLayerA = haloLayer

        // 3) 澄澈高亮太阳核心 + 紧致柔光日冕（呼吸脉动）
        let coreSize: CGFloat = isStrong ? 90 : 72
        let core = CAGradientLayer()
        core.type = .radial
        core.bounds = CGRect(x: 0, y: 0, width: coreSize, height: coreSize)
        core.position = sunOrigin
        core.startPoint = CGPoint(x: 0.5, y: 0.5)
        core.endPoint = CGPoint(x: 1.0, y: 1.0)
        if isDark {
            core.colors = [
                UIColor(red: 1.00, green: 0.996, blue: 0.97, alpha: 0.88 * f).cgColor,
                UIColor(red: 1.00, green: 0.96, blue: 0.85, alpha: 0.56 * f).cgColor,
                UIColor(red: 1.00, green: 0.91, blue: 0.72, alpha: 0.16 * f).cgColor,
                UIColor(red: 1.00, green: 0.91, blue: 0.72, alpha: 0.0).cgColor,
            ]
        } else {
            core.colors = [
                UIColor(red: 1.00, green: 0.998, blue: 0.98, alpha: 0.96 * f).cgColor,
                UIColor(red: 1.00, green: 0.98, blue: 0.91, alpha: 0.68 * f).cgColor,
                UIColor(red: 1.00, green: 0.95, blue: 0.82, alpha: 0.18 * f).cgColor,
                UIColor(red: 1.00, green: 0.95, blue: 0.82, alpha: 0.0).cgColor,
            ]
        }
        core.locations = [0.0, 0.24, 0.52, 1.0]

        let pulse = CABasicAnimation(keyPath: "transform.scale")
        pulse.fromValue = 0.97
        pulse.toValue = 1.04
        pulse.duration = 4.6
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.isRemovedOnCompletion = false
        core.add(pulse, forKey: "sunPulse")

        sunContainer.addSublayer(core)
        sunCoreLayer = core
    }

    private static func makeWeatherSunRaysImage(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let center = CGPoint(x: size / 2, y: size / 2)
            let rayCount = 12
            let outerRadius = size * 0.48

            for i in 0 ..< rayCount {
                let angle = (CGFloat(i) / CGFloat(rayCount)) * .pi * 2
                let spread: CGFloat = (i % 2 == 0) ? 0.13 : 0.085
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
                    UIColor(red: 1.0, green: 0.99, blue: 0.92, alpha: 0.44).cgColor,
                    UIColor(red: 1.0, green: 0.96, blue: 0.84, alpha: 0.0).cgColor,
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

    private static func makeWeatherSunHaloImage(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let center = CGPoint(x: size / 2, y: size / 2)
            let radius = size / 2
            let colors = [
                UIColor(red: 1.0, green: 0.98, blue: 0.90, alpha: 0.0).cgColor,
                UIColor(red: 1.0, green: 0.96, blue: 0.84, alpha: 0.16).cgColor,
                UIColor(red: 0.70, green: 0.93, blue: 1.0, alpha: 0.12).cgColor,
                UIColor(red: 1.0, green: 0.86, blue: 0.70, alpha: 0.12).cgColor,
                UIColor(red: 1.0, green: 0.86, blue: 0.70, alpha: 0.0).cgColor,
            ] as CFArray
            let locations: [CGFloat] = [0.42, 0.56, 0.68, 0.78, 0.92]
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
