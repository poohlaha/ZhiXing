//
//  AppGlassTheme.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/29.
//

import ObjectiveC
import UIKit

/// 液态玻璃通透度档位
enum AppGlassIntensity: String, CaseIterable {
    case liquid
    case balanced
    case frosted

    var displayName: String {
        switch self {
        case .liquid: return "清透"
        case .balanced: return "标准"
        case .frosted: return "磨砂"
        }
    }

    var blurStyle: UIBlurEffect.Style {
        switch self {
        case .liquid: return .systemUltraThinMaterial
        case .balanced: return .systemThinMaterial
        case .frosted: return .systemMaterial
        }
    }

    var lightTintAlpha: CGFloat {
        switch self {
        case .liquid: return 0.36
        case .balanced: return 0.56
        case .frosted: return 0.72
        }
    }

    var darkTintAlpha: CGFloat {
        switch self {
        case .liquid: return 0.22
        case .balanced: return 0.38
        case .frosted: return 0.54
        }
    }

    var rimAlpha: CGFloat {
        switch self {
        case .liquid: return 0.88
        case .balanced: return 0.72
        case .frosted: return 0.52
        }
    }
}

/// 玻璃表面层级（L1 卡片 / L2 悬浮操作栏 / L3 弹窗弹层 / 胶囊）
enum AppGlassLevel {
    case regular
    case elevated
    case modal
    case pill
}

/// 全局液态玻璃 UI 主题引擎（支持设置开关实时切换 实体 ↔ 液态玻璃，全面兼容浅色与深色模式）
enum AppGlassTheme {
    static let didChangeNotification = Notification.Name("ZhiXing.AppGlassTheme.didChange")

    private static let enabledKey = "ZhiXing.AppGlassTheme.isEnabled.v1"
    private static let intensityKey = "ZhiXing.AppGlassTheme.intensity.v1"
    private static var hasInstalledGlobalHooks = false

    /// 是否开启全局液态玻璃 UI（默认关闭，可在「我的」开关一键启用）
    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: enabledKey) }
        set {
            guard UserDefaults.standard.bool(forKey: enabledKey) != newValue else { return }
            UserDefaults.standard.set(newValue, forKey: enabledKey)
            notifyAndRefreshAll()
        }
    }

    /// 玻璃通透度档位（默认「标准」）
    static var intensity: AppGlassIntensity {
        get {
            if let raw = UserDefaults.standard.string(forKey: intensityKey),
               let val = AppGlassIntensity(rawValue: raw)
            {
                return val
            }
            return .balanced
        }
        set {
            guard intensity != newValue else { return }
            UserDefaults.standard.set(newValue.rawValue, forKey: intensityKey)
            notifyAndRefreshAll()
        }
    }

    static var statusDisplayText: String {
        isEnabled ? "已开启 · \(intensity.displayName)" : "已关闭"
    }

    /// 页面底色（玻璃态为柔雾浅蓝白 / 曜石黑，供 L0 弥散光斑衬底）
    static var pageBackgroundColor: UIColor {
        UIColor { tc in
            guard isEnabled else {
                return UIColor.systemGroupedBackground.resolvedColor(with: tc)
            }
            return tc.userInterfaceStyle == .dark
                ? UIColor(red: 0.027, green: 0.039, blue: 0.071, alpha: 1) // #070A12
                : UIColor(red: 0.933, green: 0.949, blue: 0.976, alpha: 1) // #EEF2F9
        }
    }

    /// 全局卡片表面色（供未挂载独立 blur 视图的轻量控件兜底使用）
    static var cardSurfaceColor: UIColor {
        UIColor { tc in
            guard isEnabled else {
                return UIColor.secondarySystemGroupedBackground.resolvedColor(with: tc)
            }
            return cardTintColor(level: .regular).resolvedColor(with: tc)
        }
    }

    static func blurEffect(level: AppGlassLevel = .regular) -> UIBlurEffect {
        switch level {
        case .modal:
            return UIBlurEffect(style: intensity == .liquid ? .systemThinMaterial : .systemMaterial)
        case .elevated:
            return UIBlurEffect(style: intensity == .frosted ? .systemChromeMaterial : intensity.blurStyle)
        case .pill:
            return UIBlurEffect(style: .systemUltraThinMaterial)
        case .regular:
            return UIBlurEffect(style: intensity.blurStyle)
        }
    }

    static func cardTintColor(level: AppGlassLevel = .regular) -> UIColor {
        let cur = intensity
        let extraLight: CGFloat
        let extraDark: CGFloat
        switch level {
        case .regular: extraLight = 0; extraDark = 0
        case .elevated: extraLight = 0.14; extraDark = 0.14
        case .modal: extraLight = 0.22; extraDark = 0.24
        case .pill: extraLight = -0.10; extraDark = -0.08
        }
        return UIColor { tc in
            if tc.userInterfaceStyle == .dark {
                let alpha = max(0.14, min(0.84, cur.darkTintAlpha + extraDark))
                return UIColor(red: 0.095, green: 0.118, blue: 0.180, alpha: alpha)
            } else {
                let alpha = max(0.24, min(0.92, cur.lightTintAlpha + extraLight))
                return UIColor.white.withAlphaComponent(alpha)
            }
        }
    }

    static func cardBorderColor(level: AppGlassLevel = .regular) -> UIColor {
        let rim = intensity.rimAlpha
        let mul: CGFloat = level == .modal ? 1.1 : 1.0
        return UIColor { tc in
            if tc.userInterfaceStyle == .dark {
                return UIColor.white.withAlphaComponent(min(0.40, rim * 0.26 * mul))
            } else {
                return UIColor.white.withAlphaComponent(min(0.95, rim * mul))
            }
        }
    }

    static func subtleFillColor() -> UIColor {
        UIColor { tc in
            guard isEnabled else {
                return UIColor.tertiarySystemFill.resolvedColor(with: tc)
            }
            return tc.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.white.withAlphaComponent(0.46)
        }
    }

    static func specularGradientColors(for tc: UITraitCollection) -> [CGColor] {
        let rim = intensity.rimAlpha
        if tc.userInterfaceStyle == .dark {
            return [
                UIColor.white.withAlphaComponent(0.14 * rim).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor,
            ]
        } else {
            return [
                UIColor.white.withAlphaComponent(0.40 * rim).cgColor,
                UIColor.white.withAlphaComponent(0.0).cgColor,
            ]
        }
    }

    static var dividerColor: UIColor {
        UIColor { tc in
            if tc.userInterfaceStyle == .dark {
                return UIColor.white.withAlphaComponent(isEnabled ? 0.10 : 0.08)
            } else {
                return UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: isEnabled ? 0.075 : 0.06)
            }
        }
    }

    /// 广播通知并实时刷新全部窗口中的页面、导航栏、底栏与已挂载玻璃卡片
    static func notifyAndRefreshAll() {
        NotificationCenter.default.post(name: didChangeNotification, object: nil)
        DispatchQueue.main.async {
            refreshAllWindows()
        }
    }

    static func refreshAllWindows() {
        for scene in UIApplication.shared.connectedScenes {
            guard let ws = scene as? UIWindowScene else { continue }
            for window in ws.windows {
                refreshSubtree(window)
                if let root = window.rootViewController {
                    refreshControllerTree(root)
                }
            }
        }
    }

    private static func refreshSubtree(_ view: UIView) {
        if let backdrop = view as? AppMeshBackdropView {
            backdrop.refreshAppearance()
        }
        if let cell = view as? UITableViewCell {
            cell.zx_refreshGlassCellIfNeeded()
        }
        view.zx_refreshGlassSurfaceIfNeeded()
        for sub in view.subviews {
            refreshSubtree(sub)
        }
    }

    private static func refreshControllerTree(_ vc: UIViewController) {
        if vc.isViewLoaded {
            applyAutoGlassIfEligible(to: vc)
        }
        for child in vc.children {
            refreshControllerTree(child)
        }
        if let presented = vc.presentedViewController {
            refreshControllerTree(presented)
            stylePresentedController(presented)
        }
    }

    // MARK: - 全局页面与弹窗自动玻璃化 Hook（App Store 安全，仅使用公开 UIKit API）

    private static func safeSwizzle(cls: AnyClass, original origSel: Selector, swizzled swizSel: Selector) {
        guard let orig = class_getInstanceMethod(cls, origSel),
              let swiz = class_getInstanceMethod(cls, swizSel)
        else { return }
        if class_addMethod(cls, origSel, method_getImplementation(swiz), method_getTypeEncoding(swiz)) {
            class_replaceMethod(cls, swizSel, method_getImplementation(orig), method_getTypeEncoding(orig))
        } else {
            method_exchangeImplementations(orig, swiz)
        }
    }

    static func installGlobalHooks() {
        guard !hasInstalledGlobalHooks else { return }
        hasInstalledGlobalHooks = true

        // 钩住 UIViewController.present(_:animated:completion:)，确保所有底部弹窗 / Sheet / Alert 自动适配全局玻璃态
        safeSwizzle(
            cls: UIViewController.self,
            original: #selector(UIViewController.present(_:animated:completion:)),
            swizzled: #selector(UIViewController.zx_glassPresent(_:animated:completion:))
        )

        // 钩住 UITableViewCell.didMoveToWindow()（必须走 safeSwizzle 的 class_addMethod，绝不污染父类 UIView 的方法表）
        safeSwizzle(
            cls: UITableViewCell.self,
            original: #selector(UITableViewCell.didMoveToWindow),
            swizzled: #selector(UITableViewCell.zx_glassDidMoveToWindow)
        )
    }

    /// 为指定 ViewController 自动挂载/隐藏 L0 弥散背景，并智能玻璃化页面中的圆角卡片与 UITableView
    static func applyAutoGlassIfEligible(to vc: UIViewController) {
        guard vc.isViewLoaded, let rootView = vc.view else { return }

        // 排除全屏相机、全屏网页、全屏横屏K线、自带独立皮肤的页面以及系统内部控制器
        let typeName = String(describing: type(of: vc))
        if vc is UINavigationController || vc is UITabBarController || vc is UIAlertController {
            return
        }
        let excludedTypes: Set<String> = [
            "MineViewController",
            "WebViewController",
            "AssistantViewController",
            "QRScannerViewController",
            "StockFullscreenChartViewController",
            "ProfileAvatarViewController",
            "WeatherViewController",
            "MarketFundHoldingsViewController",
            "FundHolidayTradingRulesViewController",
            "FundHoldingsViewModeSheetController",
            "FundHoldingAddPickerViewController",
            "FundHoldingEditViewController",
            "FundAlipayScreenshotImportViewController",
            "FundAlipaySummaryEditSheetController",
            "FundAlipayDraftEditSheetController",
            "FundEstimateBreakdownViewController",
        ]
        if excludedTypes.contains(typeName) {
            return
        }
        // 不干扰系统相册/分享等内部控制器
        if typeName.hasPrefix("UI") || typeName.hasPrefix("_UI") || typeName.hasPrefix("PU") || typeName.hasPrefix("PH") || typeName.hasPrefix("SF") {
            return
        }

        // overFullScreen 透明遮罩弹窗单独走弹层玻璃化，不铺全屏背景
        if vc.modalPresentationStyle == .overFullScreen || vc.modalPresentationStyle == .overCurrentContext {
            styleOverFullScreenModal(vc)
            return
        }

        // 若页面本身用了 SettingsPageView（已内置 AppMeshBackdropView），不重复叠加
        if rootView.subviews.contains(where: { $0 is SettingsPageView }) {
            return
        }

        let backdrop = ensureBackdrop(in: rootView)
        if isEnabled {
            if rootView.zx_savedSolidPageBackground == nil {
                rootView.zx_savedSolidPageBackground = rootView.backgroundColor
            }
            rootView.backgroundColor = pageBackgroundColor
            backdrop.isHidden = false
            backdrop.refreshAppearance()
            // 透明化顶层 UITableView / UIScrollView 背景，让 L0 光斑透出
            for sub in rootView.subviews {
                if let tv = sub as? UITableView {
                    if tv.zx_savedSolidPageBackground == nil {
                        tv.zx_savedSolidPageBackground = tv.backgroundColor
                    }
                    tv.backgroundColor = .clear
                    tv.backgroundView = nil
                } else if sub is UIScrollView, sub.backgroundColor != nil, sub.backgroundColor != .clear {
                    if sub.zx_savedSolidPageBackground == nil {
                        sub.zx_savedSolidPageBackground = sub.backgroundColor
                    }
                    sub.backgroundColor = .clear
                }
            }
            retrofitEligibleCards(in: rootView, depth: 0)
        } else {
            backdrop.isHidden = true
            if let orig = rootView.zx_savedSolidPageBackground {
                rootView.backgroundColor = orig
            }
            for sub in rootView.subviews where sub is UITableView || sub is UIScrollView {
                if let orig = sub.zx_savedSolidPageBackground {
                    sub.backgroundColor = orig
                }
            }
        }
    }

    /// 自动玻璃化所有被 present 的弹窗 / Sheet / Alert
    static func stylePresentedController(_ vc: UIViewController) {
        let typeName = String(describing: type(of: vc))
        if typeName == "StockFullscreenChartViewController" || typeName == "QRScannerViewController" || typeName == "ProfileAvatarViewController" {
            return
        }

        if let alert = vc as? UIAlertController {
            alert.view.tintColor = AppTheme.primaryColor
            DispatchQueue.main.async {
                alert.view.tintColor = AppTheme.primaryColor
            }
            return
        }

        if vc.modalPresentationStyle == .overFullScreen || vc.modalPresentationStyle == .overCurrentContext {
            DispatchQueue.main.async {
                styleOverFullScreenModal(vc)
            }
            return
        }

        if let nav = vc as? UINavigationController {
            if isEnabled, nav.sheetPresentationController != nil {
                DispatchQueue.main.async {
                    nav.view.backgroundColor = pageBackgroundColor
                    if let top = nav.topViewController {
                        applyAutoGlassIfEligible(to: top)
                    }
                }
            }
            return
        }

        if vc.sheetPresentationController != nil {
            DispatchQueue.main.async {
                applyAutoGlassIfEligible(to: vc)
            }
        }
    }

    private static func styleOverFullScreenModal(_ vc: UIViewController) {
        guard vc.isViewLoaded, let rootView = vc.view else { return }
        for sub in rootView.subviews {
            // 跳过全屏暗色遮罩层（通常是 UIControl 或与 rootView 同宽高的黑色半透明层）
            let isDimOverlay = (sub is UIControl) && sub.layer.cornerRadius < 4
            if isDimOverlay { continue }
            if sub.layer.cornerRadius >= 12 {
                sub.zx_configureGlassSurface(
                    cornerRadius: sub.layer.cornerRadius,
                    maskedCorners: sub.layer.maskedCorners,
                    level: .modal,
                    solidBackground: sub.zx_savedSolidCardBackground ?? sub.backgroundColor ?? MarketTheme.cardBackground,
                    showsShadow: true
                )
            } else {
                // 检查一层子视图（部分弹窗把 card 嵌在容器内）
                for child in sub.subviews where child.layer.cornerRadius >= 12 {
                    child.zx_configureGlassSurface(
                        cornerRadius: child.layer.cornerRadius,
                        maskedCorners: child.layer.maskedCorners,
                        level: .modal,
                        solidBackground: child.zx_savedSolidCardBackground ?? child.backgroundColor ?? MarketTheme.cardBackground,
                        showsShadow: true
                    )
                }
            }
        }
    }

    /// 递归识别使用系统实体卡片底色（secondarySystemGroupedBackground / cardBackground）的圆角卡片，自动应用玻璃态
    private static func retrofitEligibleCards(in view: UIView, depth: Int) {
        guard depth <= 5 else { return }
        for sub in view.subviews {
            if sub is AppMeshBackdropView || sub is AppGlassBackingView || sub is UIVisualEffectView || sub is UITableViewCell || sub is UIButton || sub is UISwitch || sub is UITextField || sub is UILabel || sub is UIImageView {
                continue
            }
            if sub is FundCardContainerView || sub is SettingsCardView {
                sub.zx_refreshGlassSurfaceIfNeeded()
                continue
            }
            if sub.layer.cornerRadius >= 12,
               let bg = sub.backgroundColor,
               bg != .clear,
               isCardLikeSolidColor(bg, traitCollection: sub.traitCollection),
               sub.bounds.height == 0 || sub.bounds.height >= 44
            {
                sub.zx_configureGlassSurface(
                    cornerRadius: sub.layer.cornerRadius,
                    maskedCorners: sub.layer.maskedCorners,
                    level: .regular,
                    solidBackground: sub.zx_savedSolidCardBackground ?? bg,
                    showsShadow: true
                )
            }
            retrofitEligibleCards(in: sub, depth: depth + 1)
        }
    }

    fileprivate static func isCardLikeSolidColor(_ color: UIColor, traitCollection: UITraitCollection) -> Bool {
        let resolved = color.resolvedColor(with: traitCollection)
        let candidates: [UIColor] = [
            UIColor.secondarySystemGroupedBackground.resolvedColor(with: traitCollection),
            UIColor.systemBackground.resolvedColor(with: traitCollection),
            UIColor.secondarySystemBackground.resolvedColor(with: traitCollection),
            UIColor.white,
        ]
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        guard resolved.getRed(&r1, green: &g1, blue: &b1, alpha: &a1), a1 >= 0.92 else { return false }
        for c in candidates {
            var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
            if c.getRed(&r2, green: &g2, blue: &b2, alpha: &a2),
               abs(r1 - r2) < 0.05, abs(g1 - g2) < 0.05, abs(b1 - b2) < 0.05
            {
                return true
            }
        }
        return false
    }

    @discardableResult
    static func ensureBackdrop(in container: UIView) -> AppMeshBackdropView {
        if let existing = container.subviews.first(where: { $0 is AppMeshBackdropView }) as? AppMeshBackdropView {
            return existing
        }
        let backdrop = AppMeshBackdropView()
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        container.insertSubview(backdrop, at: 0)
        NSLayoutConstraint.activate([
            backdrop.topAnchor.constraint(equalTo: container.topAnchor),
            backdrop.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            backdrop.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        return backdrop
    }
}

// MARK: - L0 弥散极光氛围背景（离屏渲染缓存，120fps 零卡顿）

final class AppMeshBackdropView: UIView {
    private let imageView = UIImageView()
    private var lastCacheKey: String = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear

        imageView.contentMode = .scaleAspectFill
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(refreshAppearance), name: AppGlassTheme.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshAppearance), name: AppTheme.didChangeNotification, object: nil)
        refreshAppearance()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshAppearance()
        }
    }

    @objc func refreshAppearance() {
        isHidden = !AppGlassTheme.isEnabled
        guard AppGlassTheme.isEnabled else { return }
        let isDark = traitCollection.userInterfaceStyle == .dark
        let accentHex = AppTheme.currentHex
        let key = "\(isDark ? "D" : "L")_\(accentHex)"
        guard key != lastCacheKey else { return }
        lastCacheKey = key
        imageView.image = Self.cachedMeshImage(isDark: isDark, accentColor: AppTheme.primaryColor, cacheKey: key)
    }

    private static var imageCache: [String: UIImage] = [:]

    private static func cachedMeshImage(isDark: Bool, accentColor: UIColor, cacheKey: String) -> UIImage {
        if let hit = imageCache[cacheKey] { return hit }
        let size = CGSize(width: 240, height: 520)
        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let base = isDark
                ? UIColor(red: 0.027, green: 0.039, blue: 0.071, alpha: 1)
                : UIColor(red: 0.933, green: 0.949, blue: 0.976, alpha: 1)
            base.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            let space = CGColorSpaceCreateDeviceRGB()
            func drawOrb(cx: CGFloat, cy: CGFloat, radius: CGFloat, color: UIColor, alpha: CGFloat) {
                let colors = [color.withAlphaComponent(alpha).cgColor, color.withAlphaComponent(0).cgColor] as CFArray
                if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
                    let center = CGPoint(x: size.width * cx, y: size.height * cy)
                    cg.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
                }
            }

            let sky = UIColor(red: 0.34, green: 0.62, blue: 0.98, alpha: 1)
            let mint = UIColor(red: 0.16, green: 0.78, blue: 0.62, alpha: 1)
            let warm = UIColor(red: 0.96, green: 0.74, blue: 0.44, alpha: 1)

            if isDark {
                drawOrb(cx: 0.15, cy: 0.08, radius: 190, color: accentColor, alpha: 0.38)
                drawOrb(cx: 0.92, cy: 0.22, radius: 175, color: sky, alpha: 0.28)
                drawOrb(cx: 0.12, cy: 0.72, radius: 165, color: mint, alpha: 0.16)
                drawOrb(cx: 0.88, cy: 0.88, radius: 170, color: accentColor, alpha: 0.24)
            } else {
                drawOrb(cx: 0.14, cy: 0.06, radius: 200, color: accentColor, alpha: 0.26)
                drawOrb(cx: 0.92, cy: 0.18, radius: 190, color: sky, alpha: 0.28)
                drawOrb(cx: 0.12, cy: 0.74, radius: 175, color: accentColor, alpha: 0.16)
                drawOrb(cx: 0.88, cy: 0.90, radius: 170, color: warm, alpha: 0.14)
            }
        }
        imageCache[cacheKey] = img
        return img
    }
}

// MARK: - 通用玻璃卡片衬底视图（UIVisualEffectView + 半透明染色 + 镜面顶边高光）

final class AppGlassBackingView: UIView {
    private let blurView = UIVisualEffectView(effect: nil)
    private let tintOverlay = UIView()
    private let specularLayer = CAGradientLayer()
    private var level: AppGlassLevel

    init(level: AppGlassLevel = .regular, cornerRadius: CGFloat = 18, maskedCorners: CACornerMask = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]) {
        self.level = level
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.cornerRadius = cornerRadius
        layer.cornerCurve = .continuous
        layer.maskedCorners = maskedCorners
        clipsToBounds = true

        blurView.translatesAutoresizingMaskIntoConstraints = false
        tintOverlay.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blurView)
        addSubview(tintOverlay)
        NSLayoutConstraint.activate([
            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor),
            tintOverlay.topAnchor.constraint(equalTo: topAnchor),
            tintOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            tintOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            tintOverlay.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        specularLayer.startPoint = CGPoint(x: 0.5, y: 0.0)
        specularLayer.endPoint = CGPoint(x: 0.5, y: 0.34)
        layer.addSublayer(specularLayer)

        refresh(level: level, cornerRadius: cornerRadius, maskedCorners: maskedCorners)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func refresh(level: AppGlassLevel, cornerRadius: CGFloat, maskedCorners: CACornerMask) {
        self.level = level
        layer.cornerRadius = cornerRadius
        layer.maskedCorners = maskedCorners
        blurView.effect = AppGlassTheme.blurEffect(level: level)
        tintOverlay.backgroundColor = AppGlassTheme.cardTintColor(level: level)
        specularLayer.colors = AppGlassTheme.specularGradientColors(for: traitCollection)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        specularLayer.frame = bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            tintOverlay.backgroundColor = AppGlassTheme.cardTintColor(level: level)
            specularLayer.colors = AppGlassTheme.specularGradientColors(for: traitCollection)
        }
    }
}

// MARK: - 任意 UIView 一键接入/退出液态玻璃（零侵入保留原实体底色）

private final class AppGlassConfigBox {
    var cornerRadius: CGFloat
    var maskedCorners: CACornerMask
    var level: AppGlassLevel
    var solidBackground: UIColor
    var solidBorderColor: UIColor?
    var solidBorderWidth: CGFloat
    var showsShadow: Bool

    init(
        cornerRadius: CGFloat,
        maskedCorners: CACornerMask,
        level: AppGlassLevel,
        solidBackground: UIColor,
        solidBorderColor: UIColor?,
        solidBorderWidth: CGFloat,
        showsShadow: Bool
    ) {
        self.cornerRadius = cornerRadius
        self.maskedCorners = maskedCorners
        self.level = level
        self.solidBackground = solidBackground
        self.solidBorderColor = solidBorderColor
        self.solidBorderWidth = solidBorderWidth
        self.showsShadow = showsShadow
    }
}

private var zxGlassConfigKey: UInt8 = 0
private var zxSavedPageBgKey: UInt8 = 0

extension UIView {
    fileprivate var zx_savedSolidPageBackground: UIColor? {
        get { objc_getAssociatedObject(self, &zxSavedPageBgKey) as? UIColor }
        set { objc_setAssociatedObject(self, &zxSavedPageBgKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }

    fileprivate var zx_savedSolidCardBackground: UIColor? {
        (objc_getAssociatedObject(self, &zxGlassConfigKey) as? AppGlassConfigBox)?.solidBackground
    }

    /// 将当前卡片/弹层声明为支持「实体 ↔ 液态玻璃」双态容器
    func zx_configureGlassSurface(
        cornerRadius: CGFloat = 18,
        maskedCorners: CACornerMask = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner],
        level: AppGlassLevel = .regular,
        solidBackground: UIColor? = nil,
        solidBorderColor: UIColor? = nil,
        solidBorderWidth: CGFloat = 0,
        showsShadow: Bool = true
    ) {
        let existingBox = objc_getAssociatedObject(self, &zxGlassConfigKey) as? AppGlassConfigBox
        let savedBg = solidBackground ?? existingBox?.solidBackground ?? backgroundColor ?? .secondarySystemGroupedBackground
        let box = AppGlassConfigBox(
            cornerRadius: cornerRadius,
            maskedCorners: maskedCorners,
            level: level,
            solidBackground: savedBg,
            solidBorderColor: solidBorderColor ?? existingBox?.solidBorderColor,
            solidBorderWidth: solidBorderWidth > 0 ? solidBorderWidth : (existingBox?.solidBorderWidth ?? 0),
            showsShadow: showsShadow
        )
        objc_setAssociatedObject(self, &zxGlassConfigKey, box, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        zx_refreshGlassSurfaceIfNeeded()
    }

    func zx_refreshGlassSurfaceIfNeeded() {
        guard let box = objc_getAssociatedObject(self, &zxGlassConfigKey) as? AppGlassConfigBox else { return }
        let existingBacking = subviews.first(where: { $0 is AppGlassBackingView }) as? AppGlassBackingView
        layer.cornerRadius = box.cornerRadius
        layer.cornerCurve = .continuous
        layer.maskedCorners = box.maskedCorners

        if AppGlassTheme.isEnabled {
            backgroundColor = .clear
            let backing: AppGlassBackingView
            if let existingBacking {
                backing = existingBacking
            } else {
                backing = AppGlassBackingView(level: box.level, cornerRadius: box.cornerRadius, maskedCorners: box.maskedCorners)
                backing.translatesAutoresizingMaskIntoConstraints = false
                insertSubview(backing, at: 0)
                NSLayoutConstraint.activate([
                    backing.topAnchor.constraint(equalTo: topAnchor),
                    backing.leadingAnchor.constraint(equalTo: leadingAnchor),
                    backing.trailingAnchor.constraint(equalTo: trailingAnchor),
                    backing.bottomAnchor.constraint(equalTo: bottomAnchor),
                ])
            }
            backing.isHidden = false
            backing.refresh(level: box.level, cornerRadius: box.cornerRadius, maskedCorners: box.maskedCorners)
            layer.borderWidth = 1.0
            layer.borderColor = AppGlassTheme.cardBorderColor(level: box.level).resolvedColor(with: traitCollection).cgColor
            if box.showsShadow, !clipsToBounds {
                let isDark = traitCollection.userInterfaceStyle == .dark
                layer.shadowColor = UIColor.black.cgColor
                layer.shadowOpacity = isDark ? 0.34 : 0.08
                layer.shadowRadius = isDark ? 22 : 14
                layer.shadowOffset = CGSize(width: 0, height: isDark ? 10 : 6)
            }
        } else {
            existingBacking?.isHidden = true
            backgroundColor = box.solidBackground
            layer.borderWidth = box.solidBorderWidth
            layer.borderColor = box.solidBorderColor?.resolvedColor(with: traitCollection).cgColor
            if !box.showsShadow {
                layer.shadowOpacity = 0
            }
        }
    }
}

// MARK: - UIViewController 弹层自动玻璃化 Swizzle

extension UIViewController {
    @objc fileprivate func zx_glassPresent(
        _ viewControllerToPresent: UIViewController,
        animated flag: Bool,
        completion: (() -> Void)? = nil
    ) {
        if AppGlassTheme.isEnabled {
            AppGlassTheme.stylePresentedController(viewControllerToPresent)
        }
        zx_glassPresent(viewControllerToPresent, animated: flag, completion: {
            if AppGlassTheme.isEnabled {
                AppGlassTheme.stylePresentedController(viewControllerToPresent)
            }
            completion?()
        })
    }
}

// MARK: - UITableViewCell 全局自动玻璃化适配

private var zxCellHasSavedBgKey: UInt8 = 0
private var zxCellSavedBgKey: UInt8 = 0

extension UITableViewCell {
    @objc fileprivate func zx_glassDidMoveToWindow() {
        zx_glassDidMoveToWindow()
        guard window != nil else { return }
        zx_refreshGlassCellIfNeeded()
    }

    func zx_refreshGlassCellIfNeeded() {
        // 仅针对当前 App 内的列表单元格生效，不干扰系统私有弹窗/相册控件
        var ancestor: UIView? = superview
        var enclosingTable: UITableView?
        while let v = ancestor {
            if let tv = v as? UITableView {
                enclosingTable = tv
                break
            }
            ancestor = v.superview
        }
        guard let table = enclosingTable else { return }
        let tableClassName = String(describing: type(of: table))
        if tableClassName.hasPrefix("_UI") { return }

        let hasSaved = (objc_getAssociatedObject(self, &zxCellHasSavedBgKey) as? Bool) ?? false

        if AppGlassTheme.isEnabled {
            // 若单元格明确设置为透明（例如内嵌自定义卡片或悬浮盯盘列表），保持透明不覆盖
            if !hasSaved, backgroundColor == .clear {
                return
            }
            let isDefaultOrSolid = (backgroundColor == nil)
                || (backgroundColor.map { AppGlassTheme.isCardLikeSolidColor($0, traitCollection: traitCollection) } ?? false)
            if !hasSaved {
                guard isDefaultOrSolid else { return }
                objc_setAssociatedObject(self, &zxCellHasSavedBgKey, true, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                objc_setAssociatedObject(self, &zxCellSavedBgKey, backgroundColor, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            }
            backgroundColor = AppGlassTheme.cardTintColor(level: .regular)
        } else if hasSaved {
            let savedBg = objc_getAssociatedObject(self, &zxCellSavedBgKey) as? UIColor
            backgroundColor = savedBg
        }
    }
}
