//
//  MarketShareCardSystem.swift
//  ZhiXing
//
//  全局统一精美分享卡片系统（基金 / 股票 / 讨论帖 / 持仓收益）
//  - 纯原生 UIGraphicsImageRenderer 3x 高清海报绘制，适配浅色 / 深色 / 液态玻璃 / 5 套行情背景
//  - 支持系统分享面板直发微信/朋友圈/隔空投送、保存高清海报到相册、复制摘要、复制代码/链接
//

import LinkPresentation
import Photos
import UIKit

enum MarketSharePayload {
    case fund(
        quote: MarketQuote,
        oneYearPct: Double?,
        dayPct: Double?,
        navText: String,
        riskTag: String,
        points: [Double]
    )
    case stock(
        quote: MarketQuote,
        points: [Double]
    )
    case discussionPost(
        fundName: String,
        fundCode: String,
        fundPct: Double,
        author: String,
        title: String,
        excerpt: String,
        commentCount: Int,
        likeCount: Int,
        postURL: String?
    )
    case holdings(
        totalAmount: Double,
        todayEst: Double,
        todayEstPct: Double?,
        holdProfit: Double,
        holdProfitPct: Double?,
        cumProfit: Double,
        holdingCount: Int
    )
    case marketHome(
        title: String,
        subtitle: String,
        summary: String
    )

    var summaryText: String {
        switch self {
        case let .fund(q, y1, day, nav, _, _):
            let dStr = day.map { MarketTheme.formatPercent($0) } ?? "--"
            let y1Str = y1.map { MarketTheme.formatPercent($0) } ?? "--"
            return "【知行基金】\(q.name)（\(q.code)）最新净值 \(nav)，日涨跌 \(dStr)，近1年 \(y1Str)"
        case let .stock(q, _):
            return "【知行行情】\(q.name)（\(q.code)）现价 \(q.formattedPrice)（\(MarketTheme.formatPercent(q.changePercent))）"
        case let .discussionPost(fName, fCode, fPct, author, title, excerpt, _, _, url):
            let base = "【知行基金讨论区】\(fName)（\(fCode) \(MarketTheme.formatPercent(fPct))）\n\(title)\n—— \(author)：\(excerpt.prefix(80))"
            if let url, !url.isEmpty { return "\(base)\n\(url)" }
            return base
        case let .holdings(total, est, estPct, hold, holdPct, cum, count):
            let estStr = estPct.map { MarketTheme.formatPercent($0) } ?? String(format: "%+.2f", est)
            let holdStr = holdPct.map { MarketTheme.formatPercent($0) } ?? String(format: "%+.2f", hold)
            return "【知行基金持仓】共持有 \(count) 只基金，总金额 \(String(format: "%.2f", total))，今日预估 \(estStr)，持有收益 \(holdStr)，累计收益 \(String(format: "%+.2f", cum))"
        case let .marketHome(_, _, summary):
            return summary
        }
    }

    var shareTitle: String {
        switch self {
        case let .fund(q, _, _, _, _, _): return "\(q.name)（\(q.code)）"
        case let .stock(q, _): return "\(q.name)（\(q.code)）"
        case let .discussionPost(fName, _, _, _, title, _, _, _, _): return title.isEmpty ? "\(fName) 讨论区" : title
        case .holdings: return "我的基金持仓"
        case let .marketHome(title, _, _): return title
        }
    }

    var shareSubtitle: String {
        switch self {
        case .fund: return "知行 · 基金详情"
        case .stock: return "知行 · 股票行情"
        case let .discussionPost(fName, fCode, _, _, _, _, _, _, _): return "知行 · \(fName)(\(fCode)) 讨论区"
        case .holdings: return "知行 · 基金持仓"
        case let .marketHome(_, subtitle, _): return subtitle
        }
    }

    var copyableCodeOrLink: (label: String, value: String) {
        switch self {
        case let .fund(q, _, _, _, _, _):
            return ("复制代码", q.code)
        case let .stock(q, _):
            return ("复制代码", q.code)
        case let .discussionPost(_, fCode, _, _, _, _, _, _, url):
            if let url, !url.isEmpty { return ("复制原帖", url) }
            return ("复制代码", fCode)
        case .holdings, .marketHome:
            return ("复制摘要", summaryText)
        }
    }
}

// MARK: - 3x 高清分享海报渲染器

enum MarketSharePosterRenderer {
    static func render(
        payload: MarketSharePayload,
        isDark: Bool,
        hideAmount: Bool = false,
        width: CGFloat = 342
    ) -> UIImage {
        let style = MarketBackdropStyleStore.shared.currentStyle
        let gradCols = style.gradientColors(isDark: isDark, alphaScale: 1.0)
        let textPrimary: UIColor = isDark ? UIColor(red: 0.95, green: 0.96, blue: 0.98, alpha: 1) : UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1)
        let textSecondary: UIColor = isDark ? UIColor(red: 0.66, green: 0.70, blue: 0.77, alpha: 1) : UIColor(red: 0.36, green: 0.40, blue: 0.47, alpha: 1)
        let textTertiary: UIColor = isDark ? UIColor(red: 0.47, green: 0.51, blue: 0.58, alpha: 1) : UIColor(red: 0.56, green: 0.60, blue: 0.67, alpha: 1)
        let hairlineColor: UIColor = isDark ? UIColor.white.withAlphaComponent(0.10) : UIColor.black.withAlphaComponent(0.07)
        let accent = AppTheme.primaryColor

        let height: CGFloat
        switch payload {
        case .fund: height = 276
        case .stock: height = 270
        case .discussionPost: height = 264
        case .holdings: height = 248
        case .marketHome: height = 220
        }

        let size = CGSize(width: width, height: height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3.0
        format.opaque = false

        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let bounds = CGRect(origin: .zero, size: size)

            // 1. 圆角渐变底色
            let cardPath = UIBezierPath(roundedRect: bounds, cornerRadius: 20)
            cardPath.addClip()

            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let colors = [
                gradCols.top.withAlphaComponent(1.0).cgColor,
                gradCols.mid.withAlphaComponent(1.0).cgColor,
                gradCols.bottom.withAlphaComponent(1.0).cgColor,
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0, 0.45, 1.0]) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: width * 0.6, y: height),
                    options: []
                )
            }

            // 柔白内罩提亮
            let cardWash = isDark ? UIColor.white.withAlphaComponent(0.04) : UIColor.white.withAlphaComponent(0.38)
            cardWash.setFill()
            cg.fill(bounds)

            let pad: CGFloat = 18
            let contentW = width - pad * 2
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            let nowStr = df.string(from: Date())

            func drawFooter(left: String) {
                let y = height - 38
                hairlineColor.setFill()
                cg.fill(CGRect(x: pad, y: y, width: contentW, height: 0.5))

                let leftAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
                    .foregroundColor: textTertiary,
                ]
                (left as NSString).draw(at: CGPoint(x: pad, y: y + 11), withAttributes: leftAttr)

                let rightAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular),
                    .foregroundColor: textTertiary,
                ]
                let rSize = (nowStr as NSString).size(withAttributes: rightAttr)
                (nowStr as NSString).draw(at: CGPoint(x: width - pad - rSize.width, y: y + 11), withAttributes: rightAttr)
            }

            func drawBadge(_ text: String, at rightX: CGFloat, y: CGFloat) {
                let attr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold),
                    .foregroundColor: accent,
                ]
                let s = (text as NSString).size(withAttributes: attr)
                let rect = CGRect(x: rightX - s.width - 14, y: y, width: s.width + 14, height: 22)
                accent.withAlphaComponent(isDark ? 0.22 : 0.12).setFill()
                UIBezierPath(roundedRect: rect, cornerRadius: 7).fill()
                (text as NSString).draw(at: CGPoint(x: rect.minX + 7, y: rect.minY + 4), withAttributes: attr)
            }

            func drawSparkline(_ pts: [Double], rect: CGRect, lineColor: UIColor) {
                let source = pts.count >= 2 ? pts : [1.0, 1.01, 0.995, 1.018, 1.012, 1.028, 1.022, 1.036]
                guard let minV = source.min(), let maxV = source.max() else { return }
                let span = max(maxV - minV, 0.0001)
                let line = UIBezierPath()
                let fill = UIBezierPath()
                for (i, v) in source.enumerated() {
                    let x = rect.minX + rect.width * CGFloat(i) / CGFloat(max(source.count - 1, 1))
                    let y = rect.maxY - rect.height * CGFloat((v - minV) / span)
                    if i == 0 {
                        line.move(to: CGPoint(x: x, y: y))
                        fill.move(to: CGPoint(x: x, y: rect.maxY))
                        fill.addLine(to: CGPoint(x: x, y: y))
                    } else {
                        line.addLine(to: CGPoint(x: x, y: y))
                        fill.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                fill.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                fill.close()

                cg.saveGState()
                fill.addClip()
                let fCols = [lineColor.withAlphaComponent(0.24).cgColor, lineColor.withAlphaComponent(0.0).cgColor] as CFArray
                if let g = CGGradient(colorsSpace: colorSpace, colors: fCols, locations: [0, 1]) {
                    cg.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.minY), end: CGPoint(x: rect.midX, y: rect.maxY), options: [])
                }
                cg.restoreGState()

                lineColor.setStroke()
                line.lineWidth = 2.0
                line.lineJoinStyle = .round
                line.lineCapStyle = .round
                line.stroke()
            }

            switch payload {
            case let .fund(q, y1, day, nav, riskTag, pts):
                drawBadge("基金卡片", at: width - pad, y: pad)
                let nameAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 16.5, weight: .bold),
                    .foregroundColor: textPrimary,
                ]
                (q.name as NSString).draw(in: CGRect(x: pad, y: pad, width: contentW - 76, height: 22), withAttributes: nameAttr)

                let subAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular),
                    .foregroundColor: textSecondary,
                ]
                ("\(q.code) · \(riskTag)" as NSString).draw(at: CGPoint(x: pad, y: pad + 26), withAttributes: subAttr)

                let cols: [(String, String, UIColor)] = [
                    (y1.map { MarketTheme.formatPercent($0) } ?? "--", "近1年涨跌", y1.map { MarketTheme.changeColor(for: $0) } ?? textPrimary),
                    (day.map { MarketTheme.formatPercent($0) } ?? "--", "最新日涨跌", day.map { MarketTheme.changeColor(for: $0) } ?? textPrimary),
                    (nav, "单位净值", textPrimary),
                ]
                let colW = contentW / 3.0
                for (i, c) in cols.enumerated() {
                    let x = pad + CGFloat(i) * colW
                    (c.0 as NSString).draw(at: CGPoint(x: x, y: pad + 56), withAttributes: [
                        .font: UIFont.monospacedDigitSystemFont(ofSize: 18, weight: .heavy),
                        .foregroundColor: c.2,
                    ])
                    (c.1 as NSString).draw(at: CGPoint(x: x, y: pad + 82), withAttributes: [
                        .font: UIFont.systemFont(ofSize: 11, weight: .regular),
                        .foregroundColor: textTertiary,
                    ])
                }

                let trendColor = MarketTheme.changeColor(for: y1 ?? day ?? 0)
                drawSparkline(pts, rect: CGRect(x: pad, y: pad + 114, width: contentW, height: 84), lineColor: trendColor)
                drawFooter(left: "知行 · 基金行情")

            case let .stock(q, pts):
                drawBadge("实时行情", at: width - pad, y: pad)
                (q.name as NSString).draw(in: CGRect(x: pad, y: pad, width: contentW - 76, height: 22), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 17, weight: .bold),
                    .foregroundColor: textPrimary,
                ])
                ("\(q.code) · \(q.region.badgeText)" as NSString).draw(at: CGPoint(x: pad, y: pad + 26), withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular),
                    .foregroundColor: textSecondary,
                ])

                let col = MarketTheme.changeColor(for: q.changePercent)
                let priceAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .heavy),
                    .foregroundColor: col,
                ]
                let pSize = (q.formattedPrice as NSString).size(withAttributes: priceAttr)
                (q.formattedPrice as NSString).draw(at: CGPoint(x: pad, y: pad + 52), withAttributes: priceAttr)

                let chgStr = "\(MarketTheme.formatSigned(q.change))  \(MarketTheme.formatPercent(q.changePercent))"
                (chgStr as NSString).draw(at: CGPoint(x: pad + pSize.width + 10, y: pad + 65), withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold),
                    .foregroundColor: col,
                ])

                drawSparkline(pts, rect: CGRect(x: pad, y: pad + 98, width: contentW, height: 80), lineColor: col)

                let metaStr = "高 \(String(format: "%.2f", q.high))    低 \(String(format: "%.2f", q.low))    成交 \(q.volumeText)"
                (metaStr as NSString).draw(at: CGPoint(x: pad, y: pad + 188), withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium),
                    .foregroundColor: textSecondary,
                ])
                drawFooter(left: "知行 · 股票行情")

            case let .discussionPost(fName, fCode, fPct, author, title, excerpt, cCnt, lCnt, _):
                let fundLine = "\(fName) (\(fCode))"
                (fundLine as NSString).draw(in: CGRect(x: pad, y: pad, width: contentW - 72, height: 18), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 13, weight: .bold),
                    .foregroundColor: textPrimary,
                ])
                let pctStr = MarketTheme.formatPercent(fPct)
                let pctAttr: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy),
                    .foregroundColor: MarketTheme.changeColor(for: fPct),
                ]
                let ps = (pctStr as NSString).size(withAttributes: pctAttr)
                (pctStr as NSString).draw(at: CGPoint(x: width - pad - ps.width, y: pad), withAttributes: pctAttr)

                hairlineColor.setFill()
                cg.fill(CGRect(x: pad, y: pad + 26, width: contentW, height: 0.5))

                (title as NSString).draw(in: CGRect(x: pad, y: pad + 38, width: contentW, height: 46), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 16, weight: .bold),
                    .foregroundColor: textPrimary,
                ])

                let pStyle = NSMutableParagraphStyle()
                pStyle.lineSpacing = 4
                pStyle.lineBreakMode = .byTruncatingTail
                (excerpt as NSString).draw(in: CGRect(x: pad, y: pad + 90, width: contentW, height: 74), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
                    .foregroundColor: textSecondary,
                    .paragraphStyle: pStyle,
                ])

                ("作者：\(author)  ·  评论 \(cCnt)  ·  点赞 \(lCnt)" as NSString).draw(at: CGPoint(x: pad, y: pad + 176), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .regular),
                    .foregroundColor: textTertiary,
                ])
                drawFooter(left: "知行 · 基金讨论区")

            case let .holdings(total, est, estPct, hold, holdPct, cum, count):
                drawBadge("持有 \(count) 只", at: width - pad, y: pad)
                ("我的基金持仓" as NSString).draw(at: CGPoint(x: pad, y: pad), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 16, weight: .bold),
                    .foregroundColor: textPrimary,
                ])
                ("总金额（元）" as NSString).draw(at: CGPoint(x: pad, y: pad + 36), withAttributes: [
                    .font: UIFont.systemFont(ofSize: 11.5, weight: .regular),
                    .foregroundColor: textSecondary,
                ])
                let totalText = hideAmount ? "****" : String(format: "%.2f", total)
                (totalText as NSString).draw(at: CGPoint(x: pad, y: pad + 56), withAttributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .heavy),
                    .foregroundColor: textPrimary,
                ])

                let estDisplay = hideAmount
                    ? (estPct.map { MarketTheme.formatPercent($0) } ?? "--")
                    : String(format: "%+.2f", est)
                let holdDisplay = hideAmount
                    ? (holdPct.map { MarketTheme.formatPercent($0) } ?? "--")
                    : String(format: "%+.2f", hold)
                let cumDisplay = hideAmount ? "****" : String(format: "%+.2f", cum)

                let cols: [(String, String, UIColor)] = [
                    (estDisplay, "今日预估", MarketTheme.changeColor(for: est)),
                    (holdDisplay, "持有收益", MarketTheme.changeColor(for: hold)),
                    (cumDisplay, "累计收益", MarketTheme.changeColor(for: cum)),
                ]
                let colW = contentW / 3.0
                for (i, c) in cols.enumerated() {
                    let x = pad + CGFloat(i) * colW
                    (c.0 as NSString).draw(at: CGPoint(x: x, y: pad + 114), withAttributes: [
                        .font: UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold),
                        .foregroundColor: c.2,
                    ])
                    (c.1 as NSString).draw(at: CGPoint(x: x, y: pad + 138), withAttributes: [
                        .font: UIFont.systemFont(ofSize: 11, weight: .regular),
                        .foregroundColor: textTertiary,
                    ])
                }
                drawFooter(left: "知行 · 基金持仓")

            case let .marketHome(title, subtitle, summary):
                drawBadge("知行行情", at: width - pad, y: pad)
                (title as NSString).draw(
                    in: CGRect(x: pad, y: pad, width: contentW - 86, height: 26),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 20, weight: .bold), .foregroundColor: textPrimary]
                )
                (subtitle as NSString).draw(
                    in: CGRect(x: pad, y: pad + 32, width: contentW, height: 18),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 12.5, weight: .medium), .foregroundColor: textSecondary]
                )
                (summary as NSString).draw(
                    in: CGRect(x: pad, y: pad + 62, width: contentW, height: 90),
                    withAttributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .regular), .foregroundColor: textPrimary]
                )
                drawFooter(left: subtitle)
            }

            // 细微边框
            (isDark ? UIColor.white.withAlphaComponent(0.14) : UIColor.white.withAlphaComponent(0.75)).setStroke()
            cardPath.lineWidth = 1.0
            cardPath.stroke()
        }
    }
}

// MARK: - 系统原生分享数据源（带 LPLinkMetadata 富预览头，对齐图3）

private final class MarketShareActivityItemSource: NSObject, UIActivityItemSource {
    private let image: UIImage
    private let titleText: String
    private let subtitleText: String

    init(image: UIImage, title: String, subtitle: String) {
        self.image = image
        self.titleText = title
        self.subtitleText = subtitle
        super.init()
    }

    func activityViewControllerPlaceholderItem(_: UIActivityViewController) -> Any {
        image
    }

    func activityViewController(_: UIActivityViewController, itemForActivityType _: UIActivity.ActivityType?) -> Any? {
        image
    }

    func activityViewControllerLinkMetadata(_: UIActivityViewController) -> LPLinkMetadata? {
        let meta = LPLinkMetadata()
        meta.title = titleText
        meta.originalURL = URL(string: "https://zhixing.app")
        meta.iconProvider = NSItemProvider(object: image)
        meta.imageProvider = NSItemProvider(object: image)
        return meta
    }
}

// MARK: - 页面截屏自动弹分享监听器（股票详情 / 基金详情 / 讨论详情 / 基金持仓通用）

final class MarketScreenshotShareObserver {
    private var token: NSObjectProtocol?
    private weak var host: UIViewController?
    private var provider: (() -> (payload: MarketSharePayload, customPoster: UIImage?)?)?

    func start(
        in host: UIViewController,
        provider: @escaping () -> (payload: MarketSharePayload, customPoster: UIImage?)?
    ) {
        stop()
        self.host = host
        self.provider = provider
        token = NotificationCenter.default.addObserver(
            forName: UIApplication.userDidTakeScreenshotNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self,
                  let host = self.host,
                  host.viewIfLoaded?.window != nil,
                  host.presentedViewController == nil,
                  let built = self.provider?()
            else { return }
            MarketShareCardSheetViewController.present(
                from: host,
                payload: built.payload,
                customPosterImage: built.customPoster,
                titleOverride: "分享此图像"
            )
        }
    }

    func stop() {
        if let token {
            NotificationCenter.default.removeObserver(token)
            self.token = nil
        }
    }

    deinit {
        stop()
    }
}

// MARK: - 多视图纵向拼接 3x 长图合成工具（用于基金详情 / 基金持仓整页分享）

enum MarketLongPosterCompositor {
    static func compose(
        views: [UIView],
        isDark: Bool,
        useThemeTopGradient: Bool = false,
        footerLeft: String
    ) -> UIImage? {
        let validViews = views.filter { !$0.isHidden && $0.bounds.width > 20 && $0.bounds.height > 4 }
        guard !validViews.isEmpty else { return nil }

        let maxW = validViews.map(\.bounds.width).max() ?? 375
        let pad: CGFloat = 12
        let gap: CGFloat = 10
        let footerH: CGFloat = 44
        let totalW = maxW + pad * 2
        let contentH = validViews.reduce(CGFloat(0)) { $0 + $1.bounds.height } + CGFloat(max(0, validViews.count - 1)) * gap
        let totalH = pad + contentH + footerH

        let style = MarketBackdropStyleStore.shared.currentStyle
        let gradCols = style.gradientColors(isDark: isDark, alphaScale: 1.0)
        let primary = AppTheme.primaryColor

        // 限制最大像素高度避免超长内存峰值（保持高清晰度 2.5x~3.0x）
        let scale: CGFloat = totalH > 3200 ? 2.0 : 3.0
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true

        return UIGraphicsImageRenderer(size: CGSize(width: totalW, height: totalH), format: format).image { ctx in
            let cg = ctx.cgContext
            let cs = CGColorSpaceCreateDeviceRGB()

            // 1. 铺满渐变背景
            if useThemeTopGradient {
                let c0 = primary.withAlphaComponent(isDark ? 0.85 : 1.0)
                let c1 = primary.withAlphaComponent(isDark ? 0.35 : 0.42)
                let c2 = isDark ? UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1) : UIColor(red: 0.96, green: 0.97, blue: 0.99, alpha: 1)
                c2.setFill()
                cg.fill(CGRect(x: 0, y: 0, width: totalW, height: totalH))
                if let g = CGGradient(colorsSpace: cs, colors: [c0.cgColor, c1.cgColor, c2.cgColor] as CFArray, locations: [0, 0.25, 0.55]) {
                    cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: totalH), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                }
            } else {
                gradCols.bottom.withAlphaComponent(1.0).setFill()
                cg.fill(CGRect(x: 0, y: 0, width: totalW, height: totalH))
                let bgCols = [gradCols.top.withAlphaComponent(1.0).cgColor, gradCols.mid.withAlphaComponent(1.0).cgColor, gradCols.bottom.withAlphaComponent(1.0).cgColor] as CFArray
                if let g = CGGradient(colorsSpace: cs, colors: bgCols, locations: [0, 0.45, 1.0]) {
                    cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: totalW * 0.5, y: totalH), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                }
            }

            // 2. 依次绘制各个模块
            var curY = pad
            for v in validViews {
                let x = (totalW - v.bounds.width) * 0.5
                cg.saveGState()
                cg.translateBy(x: x, y: curY)
                v.layer.render(in: cg)
                cg.restoreGState()
                curY += v.bounds.height + gap
            }

            // 3. 底部品牌水印
            let footY = totalH - 30
            let footCol: UIColor = isDark ? UIColor.white.withAlphaComponent(0.50) : UIColor.black.withAlphaComponent(0.42)
            (footerLeft as NSString).draw(
                in: CGRect(x: pad + 4, y: footY, width: totalW - pad * 2 - 115, height: 18),
                withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .semibold), .foregroundColor: footCol]
            )
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            let nowStr = df.string(from: Date())
            let rAttr: [NSAttributedString.Key: Any] = [.font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular), .foregroundColor: footCol]
            let rSize = (nowStr as NSString).size(withAttributes: rAttr)
            (nowStr as NSString).draw(at: CGPoint(x: totalW - pad - 4 - rSize.width, y: footY), withAttributes: rAttr)
        }
    }
}

// MARK: - 统一底部分享预览弹窗（支持长按系统菜单 + 底部「复制 / 保存海报 / 复制摘要 / 更多(系统分享)」）

final class MarketShareCardSheetViewController: UIViewController, UIContextMenuInteractionDelegate {
    private let payload: MarketSharePayload
    private let customPosterImage: UIImage?
    private let titleOverride: String?
    private var hideAmount = false
    private var renderedImage: UIImage?

    private let previewScrollView = UIScrollView()
    private let posterImageView = UIImageView()
    private var posterHeightConstraint: NSLayoutConstraint?
    private let privacyButton = UIButton(type: .system)

    init(payload: MarketSharePayload, customPosterImage: UIImage? = nil, titleOverride: String? = nil) {
        self.payload = payload
        self.customPosterImage = customPosterImage
        self.titleOverride = titleOverride
        super.init(nibName: nil, bundle: nil)
        if let sheet = sheetPresentationController {
            sheet.detents = customPosterImage != nil ? [.large(), .medium()] : [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 24
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    static func present(
        from host: UIViewController,
        payload: MarketSharePayload,
        customPosterImage: UIImage? = nil,
        titleOverride: String? = nil
    ) {
        let vc = MarketShareCardSheetViewController(
            payload: payload,
            customPosterImage: customPosterImage,
            titleOverride: titleOverride
        )
        host.present(vc, animated: true)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = AppGlassTheme.isEnabled
            ? AppGlassTheme.pageBackgroundColor
            : SettingsStyle.pageBackgroundColor

        setupUI()
        refreshPoster()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshPoster()
        }
    }

    private func setupUI() {
        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = titleOverride ?? "分享卡片预览"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)
        titleLbl.textColor = .label
        headerRow.addArrangedSubview(titleLbl)
        headerRow.addArrangedSubview(UIView())

        if case .holdings = payload, customPosterImage == nil {
            privacyButton.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
            privacyButton.setTitleColor(.secondaryLabel, for: .normal)
            privacyButton.backgroundColor = UIColor.label.withAlphaComponent(0.06)
            privacyButton.layer.cornerRadius = 12
            privacyButton.applyContentInsets(UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10))
            privacyButton.addTarget(self, action: #selector(togglePrivacy), for: .touchUpInside)
            updatePrivacyButtonTitle()
            headerRow.addArrangedSubview(privacyButton)
        }

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark.circle.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)), for: .normal)
        closeBtn.tintColor = .tertiaryLabel
        closeBtn.addTarget(self, action: #selector(dismissSelf), for: .touchUpInside)
        headerRow.addArrangedSubview(closeBtn)
        headerRow.setCustomSpacing(10, after: privacyButton)

        previewScrollView.showsVerticalScrollIndicator = true
        previewScrollView.alwaysBounceVertical = customPosterImage != nil
        previewScrollView.layer.cornerRadius = 20
        previewScrollView.clipsToBounds = true
        previewScrollView.translatesAutoresizingMaskIntoConstraints = false

        posterImageView.contentMode = .scaleAspectFit
        posterImageView.layer.cornerRadius = 20
        posterImageView.clipsToBounds = true
        posterImageView.isUserInteractionEnabled = true
        posterImageView.addInteraction(UIContextMenuInteraction(delegate: self))
        posterImageView.translatesAutoresizingMaskIntoConstraints = false
        previewScrollView.addSubview(posterImageView)

        let actions: [(icon: String, title: String, action: () -> Void)] = [
            ("doc.on.doc", "复制图片", { [weak self] in self?.copyImageToClipboard() }),
            ("square.and.arrow.down", "保存海报", { [weak self] in self?.savePosterToPhotos() }),
            ("text.quote", "复制摘要", { [weak self] in self?.copySummary() }),
            ("ellipsis", "更多", { [weak self] in self?.openSystemShareSheet() }),
        ]

        let actionsRow = UIStackView()
        actionsRow.axis = .horizontal
        actionsRow.distribution = .fillEqually
        actionsRow.spacing = 10
        actionsRow.translatesAutoresizingMaskIntoConstraints = false

        for item in actions {
            let btn = UIControl()
            let iconBox = UIView()
            iconBox.backgroundColor = UIColor.label.withAlphaComponent(0.06)
            iconBox.layer.cornerRadius = 14
            iconBox.isUserInteractionEnabled = false
            iconBox.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                iconBox.widthAnchor.constraint(equalToConstant: 48),
                iconBox.heightAnchor.constraint(equalToConstant: 48),
            ])

            let iv = UIImageView(image: UIImage(systemName: item.icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)))
            iv.tintColor = AppTheme.primaryColor
            iv.translatesAutoresizingMaskIntoConstraints = false
            iconBox.addSubview(iv)
            NSLayoutConstraint.activate([
                iv.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
                iv.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),
            ])

            let lbl = UILabel()
            lbl.text = item.title
            lbl.font = .systemFont(ofSize: 11.5, weight: .medium)
            lbl.textColor = .secondaryLabel
            lbl.textAlignment = .center

            let col = UIStackView(arrangedSubviews: [iconBox, lbl])
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 6
            col.isUserInteractionEnabled = false
            col.translatesAutoresizingMaskIntoConstraints = false
            btn.addSubview(col)
            NSLayoutConstraint.activate([
                col.topAnchor.constraint(equalTo: btn.topAnchor),
                col.bottomAnchor.constraint(equalTo: btn.bottomAnchor),
                col.centerXAnchor.constraint(equalTo: btn.centerXAnchor),
            ])
            btn.addAction(UIAction { _ in item.action() }, for: .touchUpInside)
            actionsRow.addArrangedSubview(btn)
        }

        view.addSubview(headerRow)
        view.addSubview(previewScrollView)
        view.addSubview(actionsRow)

        let heightConstraint = posterImageView.heightAnchor.constraint(equalToConstant: 264)
        posterHeightConstraint = heightConstraint

        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            headerRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            headerRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),

            previewScrollView.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 14),
            previewScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            previewScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),

            posterImageView.topAnchor.constraint(equalTo: previewScrollView.contentLayoutGuide.topAnchor),
            posterImageView.leadingAnchor.constraint(equalTo: previewScrollView.frameLayoutGuide.leadingAnchor),
            posterImageView.trailingAnchor.constraint(equalTo: previewScrollView.frameLayoutGuide.trailingAnchor),
            posterImageView.bottomAnchor.constraint(equalTo: previewScrollView.contentLayoutGuide.bottomAnchor),
            heightConstraint,

            actionsRow.topAnchor.constraint(equalTo: previewScrollView.bottomAnchor, constant: 16),
            actionsRow.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            actionsRow.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            actionsRow.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -14),
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updatePosterLayoutHeight()
    }

    private func updatePosterLayoutHeight() {
        guard let img = renderedImage, img.size.width > 0 else { return }
        let w = previewScrollView.bounds.width
        guard w > 0 else { return }
        let aspectH = w * (img.size.height / img.size.width)
        posterHeightConstraint?.constant = aspectH
    }

    private func updatePrivacyButtonTitle() {
        privacyButton.setTitle(hideAmount ? "显示金额" : "隐藏金额", for: .normal)
    }

    @objc private func togglePrivacy() {
        hideAmount.toggle()
        updatePrivacyButtonTitle()
        refreshPoster()
    }

    private func refreshPoster() {
        if let customPosterImage {
            renderedImage = customPosterImage
            posterImageView.image = customPosterImage
            updatePosterLayoutHeight()
            return
        }
        let img = MarketSharePosterRenderer.render(
            payload: payload,
            isDark: traitCollection.userInterfaceStyle == .dark,
            hideAmount: hideAmount
        )
        renderedImage = img
        posterImageView.image = img
        updatePosterLayoutHeight()
    }

    private func savePosterToPhotos() {
        guard let img = renderedImage else { return }
        if let pngData = img.pngData() {
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                let opts = PHAssetResourceCreationOptions()
                opts.uniformTypeIdentifier = "public.png"
                req.addResource(with: .photo, data: pngData, options: opts)
            }) { [weak self] success, error in
                DispatchQueue.main.async {
                    if success {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                        self?.showToast("超清长图海报已保存到相册")
                    } else if let error {
                        self?.showToast("保存失败：\(error.localizedDescription)")
                    }
                }
            }
        } else {
            UIImageWriteToSavedPhotosAlbum(img, self, #selector(handleImageSaved(_:didFinishSavingWithError:contextInfo:)), nil)
        }
    }

    @objc private func handleImageSaved(_: UIImage, didFinishSavingWithError error: Error?, contextInfo _: UnsafeRawPointer?) {
        if let error {
            showToast("保存失败：\(error.localizedDescription)")
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            showToast("高清分享海报已保存到相册")
        }
    }

    // MARK: - 图1 长按预览图拉出系统菜单（复制 / 保存到“照片” / 分享）

    func contextMenuInteraction(_: UIContextMenuInteraction, configurationForMenuAtLocation _: CGPoint) -> UIContextMenuConfiguration? {
        UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            let copyAction = UIAction(title: "复制", image: UIImage(systemName: "doc.on.doc")) { _ in
                self?.copyImageToClipboard()
            }
            let saveAction = UIAction(title: "保存到“照片”", image: UIImage(systemName: "square.and.arrow.down")) { _ in
                self?.savePosterToPhotos()
            }
            let shareAction = UIAction(title: "分享", image: UIImage(systemName: "square.and.arrow.up")) { _ in
                self?.openSystemShareSheet()
            }
            return UIMenu(title: "", children: [copyAction, saveAction, shareAction])
        }
    }

    private func copyImageToClipboard() {
        guard let img = renderedImage else { return }
        UIPasteboard.general.image = img
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showToast("已复制图片，可直接粘贴发送")
    }

    private func openSystemShareSheet() {
        guard let img = renderedImage else { return }
        let source = MarketShareActivityItemSource(
            image: img,
            title: payload.shareTitle,
            subtitle: payload.shareSubtitle
        )
        let ac = UIActivityViewController(activityItems: [source], applicationActivities: nil)
        if let pop = ac.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 60, width: 1, height: 1)
        }
        present(ac, animated: true)
    }

    private func copySummary() {
        UIPasteboard.general.string = payload.summaryText
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showToast("已复制摘要到剪贴板")
    }

    private func copyCodeOrLink() {
        let info = payload.copyableCodeOrLink
        UIPasteboard.general.string = info.value
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showToast("已复制：\(info.value)")
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }

    private func showToast(_ text: String) {
        let pill = UILabel()
        pill.text = "  \(text)  "
        pill.font = .systemFont(ofSize: 13, weight: .medium)
        pill.textColor = .white
        pill.backgroundColor = UIColor.black.withAlphaComponent(0.80)
        pill.layer.cornerRadius = 16
        pill.clipsToBounds = true
        pill.textAlignment = .center
        pill.alpha = 0
        pill.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pill)
        NSLayoutConstraint.activate([
            pill.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            pill.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -18),
            pill.heightAnchor.constraint(equalToConstant: 32),
        ])
        UIView.animate(withDuration: 0.2) { pill.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            UIView.animate(withDuration: 0.25, animations: { pill.alpha = 0 }) { _ in
                pill.removeFromSuperview()
            }
        }
    }
}
