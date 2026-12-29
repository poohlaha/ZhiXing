//
//  MineHeaderSkinManager.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 「我的」页面顶部皮肤数据模型
struct MineHeaderSkin: Codable, Equatable {
    enum Kind: String, Codable {
        case solid
        case gradient
        case wallpaper
        case customPhoto
    }

    let id: String
    let name: String
    let kind: Kind
    /// 十六进制颜色数组（纯色 1 个，渐变 2~3 个）
    let hexColors: [String]
    /// 内置精选壁纸标识
    let wallpaperId: String?
    /// 顶部暗度遮罩透明度（0.0 ~ 0.60），用于保证白色文字与图标清晰可读
    var scrimAlpha: Double
    /// 是否开启轻度毛玻璃虚化（主要用于自定义相册图片）
    var isBlurred: Bool

    static let `default` = MineHeaderSkin(
        id: "solid_default",
        name: "薰衣草紫",
        kind: .solid,
        hexColors: ["#7B74A6"],
        wallpaperId: nil,
        scrimAlpha: 0,
        isBlurred: false
    )
}

/// 内置皮肤目录（纯色、渐变、程序化高清氛围壁纸）
enum MineHeaderSkinCatalog {
    static let solidSkins: [MineHeaderSkin] = [
        .default,
        MineHeaderSkin(id: "solid_mist_blue", name: "雾霾蓝", kind: .solid, hexColors: ["#5B7FA6"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "solid_morandi_green", name: "莫兰迪绿", kind: .solid, hexColors: ["#5F8D7B"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "solid_warm_rose", name: "暖陶粉", kind: .solid, hexColors: ["#A86E78"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "solid_caramel", name: "焦糖暖棕", kind: .solid, hexColors: ["#9E7B5B"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "solid_deep_indigo", name: "深海靛蓝", kind: .solid, hexColors: ["#3D5A80"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "solid_obsidian", name: "曜石炭灰", kind: .solid, hexColors: ["#2F3542"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
    ]

    static let gradientSkins: [MineHeaderSkin] = [
        MineHeaderSkin(id: "grad_dawn_purple", name: "晨曦紫霞", kind: .gradient, hexColors: ["#6E659B", "#A17BB0"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "grad_sea_salt", name: "海盐晴空", kind: .gradient, hexColors: ["#3B82C4", "#6EB5E5"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "grad_sunset_orange", name: "暮色橘光", kind: .gradient, hexColors: ["#D96B52", "#E8A87C"], wallpaperId: nil, scrimAlpha: 0.08, isBlurred: false),
        MineHeaderSkin(id: "grad_forest_mist", name: "森林薄雾", kind: .gradient, hexColors: ["#2D6A4F", "#74A892"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "grad_aurora_night", name: "极光星夜", kind: .gradient, hexColors: ["#1E2942", "#435585", "#5C8984"], wallpaperId: nil, scrimAlpha: 0, isBlurred: false),
        MineHeaderSkin(id: "grad_sakura", name: "樱落暖粉", kind: .gradient, hexColors: ["#B56576", "#E5989B"], wallpaperId: nil, scrimAlpha: 0.06, isBlurred: false),
    ]

    static let wallpaperSkins: [MineHeaderSkin] = [
        MineHeaderSkin(id: "wall_mountain", name: "雪山晨雾", kind: .wallpaper, hexColors: [], wallpaperId: "mountain", scrimAlpha: 0.14, isBlurred: false),
        MineHeaderSkin(id: "wall_starry", name: "静谧星夜", kind: .wallpaper, hexColors: [], wallpaperId: "starry", scrimAlpha: 0.10, isBlurred: false),
        MineHeaderSkin(id: "wall_aurora", name: "极光漫步", kind: .wallpaper, hexColors: [], wallpaperId: "aurora", scrimAlpha: 0.10, isBlurred: false),
        MineHeaderSkin(id: "wall_sunset_sea", name: "日落海平线", kind: .wallpaper, hexColors: [], wallpaperId: "sunset_sea", scrimAlpha: 0.16, isBlurred: false),
        MineHeaderSkin(id: "wall_ink_hills", name: "水墨远山", kind: .wallpaper, hexColors: [], wallpaperId: "ink_hills", scrimAlpha: 0.16, isBlurred: false),
        MineHeaderSkin(id: "wall_prism", name: "几何流光", kind: .wallpaper, hexColors: [], wallpaperId: "prism", scrimAlpha: 0.12, isBlurred: false),
    ]

    /// 生成内置高清程序化氛围壁纸（无外部图片依赖，零包体积膨胀）
    static func renderWallpaper(id: String, size: CGSize = CGSize(width: 440, height: 240)) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let space = CGColorSpaceCreateDeviceRGB()

            func drawLinear(_ hexes: [String], start: CGPoint, end: CGPoint) {
                let colors = hexes.map { MineHeaderSkinManager.color(fromHex: $0).cgColor } as CFArray
                if let grad = CGGradient(colorsSpace: space, colors: colors, locations: nil) {
                    cg.drawLinearGradient(grad, start: start, end: end, options: [])
                }
            }

            func drawRadial(center: CGPoint, radius: CGFloat, inner: UIColor, outer: UIColor = .clear) {
                let colors = [inner.cgColor, outer.cgColor] as CFArray
                if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0, 1]) {
                    cg.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
                }
            }

            switch id {
            case "mountain":
                drawLinear(["#2B4570", "#5B7BA6", "#8CA8C8"], start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height))
                drawRadial(
                    center: CGPoint(x: size.width * 0.80, y: size.height * 0.24),
                    radius: size.width * 0.42,
                    inner: UIColor(red: 1.0, green: 0.90, blue: 0.72, alpha: 0.58)
                )
                // 远山层
                let far = UIBezierPath()
                far.move(to: CGPoint(x: 0, y: size.height))
                far.addLine(to: CGPoint(x: 0, y: size.height * 0.66))
                far.addLine(to: CGPoint(x: size.width * 0.24, y: size.height * 0.46))
                far.addLine(to: CGPoint(x: size.width * 0.48, y: size.height * 0.62))
                far.addLine(to: CGPoint(x: size.width * 0.76, y: size.height * 0.40))
                far.addLine(to: CGPoint(x: size.width, y: size.height * 0.58))
                far.addLine(to: CGPoint(x: size.width, y: size.height))
                far.close()
                UIColor(red: 0.16, green: 0.25, blue: 0.42, alpha: 0.48).setFill()
                far.fill()

                // 近山层
                let near = UIBezierPath()
                near.move(to: CGPoint(x: 0, y: size.height))
                near.addLine(to: CGPoint(x: 0, y: size.height * 0.78))
                near.addLine(to: CGPoint(x: size.width * 0.34, y: size.height * 0.58))
                near.addLine(to: CGPoint(x: size.width * 0.65, y: size.height * 0.75))
                near.addLine(to: CGPoint(x: size.width * 0.88, y: size.height * 0.62))
                near.addLine(to: CGPoint(x: size.width, y: size.height * 0.72))
                near.addLine(to: CGPoint(x: size.width, y: size.height))
                near.close()
                UIColor(red: 0.10, green: 0.17, blue: 0.30, alpha: 0.58).setFill()
                near.fill()

            case "starry":
                drawLinear(["#0D1528", "#1B2945", "#2D3E5E"], start: CGPoint(x: 0, y: 0), end: CGPoint(x: size.width, y: size.height))
                drawRadial(
                    center: CGPoint(x: size.width * 0.72, y: size.height * 0.30),
                    radius: size.width * 0.45,
                    inner: UIColor(red: 0.48, green: 0.56, blue: 0.92, alpha: 0.24)
                )
                let stars: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                    (0.12, 0.22, 2.2, 0.90), (0.24, 0.38, 1.5, 0.70), (0.31, 0.15, 2.0, 0.85),
                    (0.45, 0.28, 1.4, 0.65), (0.56, 0.18, 2.4, 0.95), (0.64, 0.42, 1.6, 0.75),
                    (0.76, 0.20, 2.2, 0.88), (0.86, 0.36, 1.8, 0.80), (0.91, 0.16, 1.5, 0.72),
                    (0.18, 0.62, 1.6, 0.55), (0.40, 0.56, 1.4, 0.50), (0.72, 0.60, 1.8, 0.65),
                    (0.84, 0.68, 1.5, 0.60), (0.52, 0.48, 2.0, 0.78),
                ]
                for (rx, ry, r, a) in stars {
                    UIColor.white.withAlphaComponent(a).setFill()
                    UIBezierPath(ovalIn: CGRect(x: size.width * rx, y: size.height * ry, width: r * 2, height: r * 2)).fill()
                }
                // 新月
                let moonRect = CGRect(x: size.width * 0.80, y: size.height * 0.16, width: 22, height: 22)
                UIColor(red: 1.0, green: 0.96, blue: 0.82, alpha: 0.9).setFill()
                UIBezierPath(ovalIn: moonRect).fill()
                MineHeaderSkinManager.color(fromHex: "#16233C").setFill()
                UIBezierPath(ovalIn: moonRect.offsetBy(dx: 6, dy: -3)).fill()

            case "aurora":
                drawLinear(["#0B132B", "#162447", "#1F4068"], start: CGPoint(x: 0, y: 0), end: CGPoint(x: size.width, y: size.height))
                drawRadial(
                    center: CGPoint(x: size.width * 0.28, y: size.height * 0.24),
                    radius: size.width * 0.46,
                    inner: UIColor(red: 0.22, green: 0.94, blue: 0.56, alpha: 0.40)
                )
                drawRadial(
                    center: CGPoint(x: size.width * 0.76, y: size.height * 0.42),
                    radius: size.width * 0.48,
                    inner: UIColor(red: 0.45, green: 0.44, blue: 0.96, alpha: 0.46)
                )
                drawRadial(
                    center: CGPoint(x: size.width * 0.52, y: size.height * 0.70),
                    radius: size.width * 0.42,
                    inner: UIColor(red: 0.16, green: 0.76, blue: 0.86, alpha: 0.28)
                )

            case "sunset_sea":
                drawLinear(["#355C7D", "#6C5B7B", "#C06C84"], start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height))
                drawRadial(
                    center: CGPoint(x: size.width * 0.55, y: size.height * 0.66),
                    radius: size.width * 0.36,
                    inner: UIColor(red: 1.0, green: 0.84, blue: 0.56, alpha: 0.72)
                )
                // 海平面与柔和波光
                let seaRect = CGRect(x: 0, y: size.height * 0.68, width: size.width, height: size.height * 0.32)
                UIColor(red: 0.18, green: 0.22, blue: 0.36, alpha: 0.45).setFill()
                UIBezierPath(rect: seaRect).fill()
                for i in 0 ..< 5 {
                    let y = size.height * (0.73 + CGFloat(i) * 0.05)
                    let w = size.width * (0.28 - CGFloat(i) * 0.04)
                    let shimmer = CGRect(x: size.width * 0.55 - w / 2, y: y, width: w, height: 2.5)
                    UIColor(red: 1.0, green: 0.88, blue: 0.65, alpha: 0.45 - CGFloat(i) * 0.07).setFill()
                    UIBezierPath(roundedRect: shimmer, cornerRadius: 1.25).fill()
                }

            case "ink_hills":
                drawLinear(["#475569", "#64748B", "#94A3B8"], start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height))
                drawRadial(
                    center: CGPoint(x: size.width * 0.25, y: size.height * 0.25),
                    radius: size.width * 0.38,
                    inner: UIColor.white.withAlphaComponent(0.26)
                )
                let wave1 = UIBezierPath()
                wave1.move(to: CGPoint(x: 0, y: size.height))
                wave1.addLine(to: CGPoint(x: 0, y: size.height * 0.62))
                wave1.addCurve(
                    to: CGPoint(x: size.width, y: size.height * 0.52),
                    controlPoint1: CGPoint(x: size.width * 0.35, y: size.height * 0.38),
                    controlPoint2: CGPoint(x: size.width * 0.68, y: size.height * 0.72)
                )
                wave1.addLine(to: CGPoint(x: size.width, y: size.height))
                wave1.close()
                UIColor(red: 0.20, green: 0.25, blue: 0.33, alpha: 0.46).setFill()
                wave1.fill()

                let wave2 = UIBezierPath()
                wave2.move(to: CGPoint(x: 0, y: size.height))
                wave2.addLine(to: CGPoint(x: 0, y: size.height * 0.76))
                wave2.addCurve(
                    to: CGPoint(x: size.width, y: size.height * 0.68),
                    controlPoint1: CGPoint(x: size.width * 0.40, y: size.height * 0.88),
                    controlPoint2: CGPoint(x: size.width * 0.72, y: size.height * 0.50)
                )
                wave2.addLine(to: CGPoint(x: size.width, y: size.height))
                wave2.close()
                UIColor(red: 0.12, green: 0.16, blue: 0.22, alpha: 0.58).setFill()
                wave2.fill()

            default: // prism
                drawLinear(["#312E81", "#4C1D95", "#5B21B6"], start: CGPoint(x: 0, y: 0), end: CGPoint(x: size.width, y: size.height))
                drawRadial(
                    center: CGPoint(x: size.width * 0.18, y: size.height * 0.22),
                    radius: size.width * 0.45,
                    inner: UIColor(red: 0.76, green: 0.52, blue: 0.99, alpha: 0.48)
                )
                drawRadial(
                    center: CGPoint(x: size.width * 0.84, y: size.height * 0.76),
                    radius: size.width * 0.48,
                    inner: UIColor(red: 0.22, green: 0.74, blue: 0.97, alpha: 0.45)
                )
                // 柔光几何折带
                let ribbon = UIBezierPath()
                ribbon.move(to: CGPoint(x: size.width * 0.1, y: 0))
                ribbon.addLine(to: CGPoint(x: size.width * 0.42, y: 0))
                ribbon.addLine(to: CGPoint(x: size.width * 0.75, y: size.height))
                ribbon.addLine(to: CGPoint(x: size.width * 0.43, y: size.height))
                ribbon.close()
                UIColor.white.withAlphaComponent(0.08).setFill()
                ribbon.fill()
            }

            _ = rect
        }
    }
}

/// 皮肤持久化管理器
final class MineHeaderSkinManager {
    static let shared = MineHeaderSkinManager()
    static let didChangeNotification = Notification.Name("ZhiXing.MineHeaderSkinDidChange")

    private let skinStorageKey = "ZhiXing.MineHeaderSkin.current.v1"
    private let customPhotoFilename = "mine_header_skin_custom.jpg"
    private var cachedCustomPhoto: UIImage?

    private init() {}

    func currentSkin() -> MineHeaderSkin {
        guard let data = UserDefaults.standard.data(forKey: skinStorageKey),
              let decoded = try? JSONDecoder().decode(MineHeaderSkin.self, from: data)
        else {
            return .default
        }
        return decoded
    }

    func applySkin(_ skin: MineHeaderSkin) {
        if let data = try? JSONEncoder().encode(skin) {
            UserDefaults.standard.set(data, forKey: skinStorageKey)
        }
        NotificationCenter.default.post(name: Self.didChangeNotification, object: nil)
    }

    func resetToDefault() {
        applySkin(.default)
    }

    private var customPhotoURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent(customPhotoFilename)
    }

    @discardableResult
    func saveCustomPhoto(_ image: UIImage) -> Bool {
        let resized = downsampleIfNeeded(image, maxDimension: 1400)
        cachedCustomPhoto = resized
        guard let url = customPhotoURL,
              let data = resized.jpegData(compressionQuality: 0.84)
        else {
            return false
        }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    func loadCustomPhoto() -> UIImage? {
        if let cachedCustomPhoto {
            return cachedCustomPhoto
        }
        guard let url = customPhotoURL,
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data)
        else {
            return nil
        }
        cachedCustomPhoto = image
        return image
    }

    private func downsampleIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let maxSide = max(image.size.width, image.size.height)
        guard maxSide > maxDimension else { return image }
        let scale = maxDimension / maxSide
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    // MARK: - Hex 颜色转换

    static func color(fromHex hex: String) -> UIColor {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        guard cleaned.count == 6, let rgb = UInt64(cleaned, radix: 16) else {
            return AppTheme.defaultColor
        }
        let r = CGFloat((rgb & 0xFF0000) >> 16) / 255.0
        let g = CGFloat((rgb & 0x00FF00) >> 8) / 255.0
        let b = CGFloat(rgb & 0x0000FF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1)
    }

    static func hexString(from color: UIColor) -> String {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = Int(round(max(0, min(1, r)) * 255))
        let gi = Int(round(max(0, min(1, g)) * 255))
        let bi = Int(round(max(0, min(1, b)) * 255))
        return String(format: "#%02X%02X%02X", ri, gi, bi)
    }
}

/// 可复用的「我的」顶部皮肤背景视图（用于「我的」页面与「皮肤中心」实时预览）
final class MineHeaderSkinBackdropView: UIView {
    private let gradientLayer = CAGradientLayer()
    private let imageView = UIImageView()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let scrimView = UIView()

    private var currentSkin: MineHeaderSkin = .default
    private var overridePhoto: UIImage?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true

        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 1)
        layer.addSublayer(gradientLayer)

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.setContentHuggingPriority(.init(1), for: .horizontal)
        imageView.setContentHuggingPriority(.init(1), for: .vertical)
        imageView.setContentCompressionResistancePriority(.init(1), for: .horizontal)
        imageView.setContentCompressionResistancePriority(.init(1), for: .vertical)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        blurView.alpha = 0
        blurView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(blurView)

        scrimView.backgroundColor = .black
        scrimView.alpha = 0
        scrimView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrimView)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            blurView.topAnchor.constraint(equalTo: topAnchor),
            blurView.leadingAnchor.constraint(equalTo: leadingAnchor),
            blurView.trailingAnchor.constraint(equalTo: trailingAnchor),
            blurView.bottomAnchor.constraint(equalTo: bottomAnchor),

            scrimView.topAnchor.constraint(equalTo: topAnchor),
            scrimView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrimView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrimView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleThemeColorChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleThemeColorChanged() {
        renderVisuals()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = bounds
        CATransaction.commit()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            renderVisuals()
        }
    }

    func apply(skin: MineHeaderSkin, overridePhoto: UIImage? = nil) {
        currentSkin = skin
        self.overridePhoto = overridePhoto
        renderVisuals()
    }

    private func renderVisuals() {
        let isDark = traitCollection.userInterfaceStyle == .dark

        switch currentSkin.kind {
        case .solid:
            imageView.isHidden = true
            imageView.image = nil
            gradientLayer.isHidden = true
            let baseColor = currentSkin.id == MineHeaderSkin.default.id
                ? AppTheme.primaryColor
                : MineHeaderSkinManager.color(fromHex: currentSkin.hexColors.first ?? "#7B74A6")
            backgroundColor = baseColor

        case .gradient:
            imageView.isHidden = true
            imageView.image = nil
            gradientLayer.isHidden = false
            let colors = currentSkin.hexColors.map { MineHeaderSkinManager.color(fromHex: $0).cgColor }
            gradientLayer.colors = colors.count >= 2 ? colors : [AppTheme.defaultColor.cgColor, AppTheme.defaultColor.cgColor]

        case .wallpaper:
            gradientLayer.isHidden = true
            imageView.isHidden = false
            let wallId = currentSkin.wallpaperId ?? "mountain"
            imageView.image = MineHeaderSkinCatalog.renderWallpaper(id: wallId)

        case .customPhoto:
            gradientLayer.isHidden = true
            let photo = overridePhoto ?? MineHeaderSkinManager.shared.loadCustomPhoto()
            if let photo {
                imageView.isHidden = false
                imageView.image = photo
            } else {
                imageView.isHidden = true
                backgroundColor = AppTheme.defaultColor
            }
        }

        blurView.alpha = currentSkin.isBlurred ? 0.55 : 0
        // 深色模式下略微叠加柔和暗层，使高亮背景在暗色界面下依然舒适不刺眼
        let darkExtra: Double = (isDark && currentSkin.kind != .wallpaper) ? 0.12 : 0
        scrimView.alpha = CGFloat(min(0.72, max(0, currentSkin.scrimAlpha + darkExtra)))
    }
}
