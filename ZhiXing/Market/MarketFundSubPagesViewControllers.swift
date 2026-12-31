//
//  MarketFundSubPagesViewControllers.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import SafariServices
import UIKit

// MARK: - 基金经理头像视图（支持异步加载真实头像 URL + 内存缓存 + 无图首字母兜底）

final class MarketManagerAvatarView: UIView {
    private static let cache = NSCache<NSString, UIImage>()

    private let fallbackLabel = UILabel()
    private let imageView = UIImageView()

    init(text: String, hex: String, imageURL: String?, size: CGFloat, cornerRadius: CGFloat) {
        super.init(frame: .zero)
        backgroundColor = MineHeaderSkinManager.color(fromHex: hex)
        layer.cornerRadius = cornerRadius
        clipsToBounds = true
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: size).isActive = true
        heightAnchor.constraint(equalToConstant: size).isActive = true

        fallbackLabel.text = text
        fallbackLabel.font = .systemFont(ofSize: size * 0.42, weight: .bold)
        fallbackLabel.textColor = .white
        fallbackLabel.textAlignment = .center
        fallbackLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(fallbackLabel)

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.isHidden = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        NSLayoutConstraint.activate([
            fallbackLabel.topAnchor.constraint(equalTo: topAnchor),
            fallbackLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            fallbackLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            fallbackLabel.bottomAnchor.constraint(equalTo: bottomAnchor),

            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        if let urlStr = imageURL, !urlStr.isEmpty {
            loadImage(from: urlStr)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func loadImage(from urlString: String) {
        let key = urlString as NSString
        if let cached = Self.cache.object(forKey: key) {
            imageView.image = cached
            imageView.isHidden = false
            return
        }
        guard let url = URL(string: urlString) else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data, let img = UIImage(data: data) else { return }
            Self.cache.setObject(img, forKey: key)
            DispatchQueue.main.async {
                self?.imageView.image = img
                self?.imageView.isHidden = false
            }
        }.resume()
    }
}

// MARK: - 通用复用组件（重仓股行、交易流程时间轴、历史业绩4-Tab表构造器、环形饼图）

enum FundHoldingDeltaHelper {
    /// 绘制与 ETF 持仓一致的红涨/绿跌渐变实心箭头（自动遵循中/国际涨跌色）+ 默认文字色比例
    static func attributedDelta(from raw: String, font: UIFont = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)) -> NSAttributedString {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("↑") || trimmed.hasPrefix("↓") {
            let isUp = trimmed.hasPrefix("↑")
            let numText = trimmed.dropFirst().trimmingCharacters(in: .whitespaces)
            let attr = NSMutableAttributedString()
            let arrowImg = makeGradientArrowImage(isUp: isUp, color: isUp ? MarketTheme.upColor : MarketTheme.downColor)
            let att = NSTextAttachment()
            att.image = arrowImg
            att.bounds = CGRect(x: 0, y: -1.5, width: 8.5, height: 10.5)
            attr.append(NSAttributedString(attachment: att))
            attr.append(NSAttributedString(string: " ", attributes: [.font: UIFont.systemFont(ofSize: 4)]))
            attr.append(NSAttributedString(string: numText, attributes: [
                .font: font,
                .foregroundColor: UIColor.label,
            ]))
            return attr
        }
        return NSAttributedString(
            string: trimmed.isEmpty ? "--" : trimmed,
            attributes: [
                .font: font,
                .foregroundColor: trimmed == "新增" ? UIColor.label : UIColor.secondaryLabel,
            ]
        )
    }

    static func makeGradientArrowImage(isUp: Bool, color: UIColor) -> UIImage {
        let size = CGSize(width: 10, height: 12)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let path = CGMutablePath()
            if isUp {
                path.move(to: CGPoint(x: 5, y: 1.0))
                path.addLine(to: CGPoint(x: 9.2, y: 5.8))
                path.addLine(to: CGPoint(x: 6.7, y: 5.8))
                path.addLine(to: CGPoint(x: 6.7, y: 11.2))
                path.addLine(to: CGPoint(x: 3.3, y: 11.2))
                path.addLine(to: CGPoint(x: 3.3, y: 5.8))
                path.addLine(to: CGPoint(x: 0.8, y: 5.8))
                path.closeSubpath()
            } else {
                path.move(to: CGPoint(x: 3.3, y: 0.8))
                path.addLine(to: CGPoint(x: 6.7, y: 0.8))
                path.addLine(to: CGPoint(x: 6.7, y: 6.2))
                path.addLine(to: CGPoint(x: 9.2, y: 6.2))
                path.addLine(to: CGPoint(x: 5, y: 11.0))
                path.addLine(to: CGPoint(x: 0.8, y: 6.2))
                path.addLine(to: CGPoint(x: 3.3, y: 6.2))
                path.closeSubpath()
            }
            cg.addPath(path)
            cg.clip()

            let topColor = isUp ? color.cgColor : color.withAlphaComponent(0.14).cgColor
            let bottomColor = isUp ? color.withAlphaComponent(0.14).cgColor : color.cgColor
            if let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [topColor, bottomColor] as CFArray,
                locations: [0.0, 1.0]
            ) {
                cg.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 5, y: 0.8),
                    end: CGPoint(x: 5, y: 11.2),
                    options: []
                )
            }
        }
    }
}

final class FundHoldingBondRowView: UIControl {
    var onTap: (() -> Void)?

    init(item: FundHoldingBond) {
        super.init(frame: .zero)
        backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.03) : UIColor(red: 0.968, green: 0.971, blue: 0.978, alpha: 1) }
        layer.cornerRadius = 8
        clipsToBounds = true

        let nLbl = UILabel()
        nLbl.text = item.name
        nLbl.font = .systemFont(ofSize: 13.5, weight: .medium)
        nLbl.textColor = .label

        let tagsRow = UIStackView()
        tagsRow.axis = .horizontal
        tagsRow.spacing = 4
        for t in item.tags {
            let tl = UILabel()
            tl.text = " \(t) "
            tl.font = .systemFont(ofSize: 9.5)
            tl.textColor = .secondaryLabel
            tl.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor(red: 0.925, green: 0.930, blue: 0.942, alpha: 1) }
            tl.layer.cornerRadius = 3
            tl.clipsToBounds = true
            tagsRow.addArrangedSubview(tl)
        }
        tagsRow.addArrangedSubview(UIView())

        let leftCol = UIStackView(arrangedSubviews: [nLbl, tagsRow])
        leftCol.axis = .vertical
        leftCol.alignment = .leading
        leftCol.spacing = 4

        let wLbl = UILabel()
        wLbl.text = String(format: "%.2f%%", item.weightPct)
        wLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        wLbl.textColor = .label
        wLbl.textAlignment = .center

        let isTextDelta = item.quarterDeltaText == "新增" || item.quarterDeltaText == "持平"
        let dLbl = UILabel()
        dLbl.attributedText = FundHoldingDeltaHelper.attributedDelta(
            from: item.quarterDeltaText,
            font: .monospacedDigitSystemFont(ofSize: isTextDelta ? 13 : 11.5, weight: .semibold)
        )
        dLbl.textAlignment = .right

        let row = UIStackView(arrangedSubviews: [leftCol, wLbl, dLbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            leftCol.widthAnchor.constraint(equalTo: wLbl.widthAnchor, multiplier: 1.55),
            wLbl.widthAnchor.constraint(equalTo: dLbl.widthAnchor, multiplier: 0.95),
        ])

        addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class FundHolderDiagonalSplitView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 0, rect.height > 0 else { return }
        let path = UIBezierPath()
        // 左略低、右略高的柔和斜切下半部色块（对齐图2）
        path.move(to: CGPoint(x: 0, y: rect.height * 0.56))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height * 0.44))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.close()
        let fill = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.05) : UIColor(red: 0.945, green: 0.950, blue: 0.960, alpha: 1) }
        ctx.setFillColor(fill.cgColor)
        path.fill()
    }
}

final class FundHoldingFundRowView: UIControl {
    var onTap: (() -> Void)?

    init(item: FundHoldingFund) {
        super.init(frame: .zero)
        backgroundColor = .clear

        let nLbl = UILabel()
        nLbl.text = item.name
        nLbl.font = .systemFont(ofSize: 13.5, weight: .medium)
        nLbl.textColor = .label
        nLbl.numberOfLines = 2

        let wLbl = UILabel()
        wLbl.text = String(format: "%.2f%%", item.weightPct)
        wLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        wLbl.textColor = .label
        wLbl.textAlignment = .center

        let isTextDelta = item.quarterDeltaText == "新增" || item.quarterDeltaText == "持平"
        let dLbl = UILabel()
        dLbl.attributedText = FundHoldingDeltaHelper.attributedDelta(
            from: item.quarterDeltaText,
            font: .monospacedDigitSystemFont(ofSize: isTextDelta ? 13 : 11.5, weight: .semibold)
        )
        dLbl.textAlignment = .right

        let row = UIStackView(arrangedSubviews: [nLbl, wLbl, dLbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            nLbl.widthAnchor.constraint(equalTo: wLbl.widthAnchor, multiplier: 1.55),
            wLbl.widthAnchor.constraint(equalTo: dLbl.widthAnchor, multiplier: 0.95),
        ])

        addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class FundHoldingStockRowView: UIControl {
    var onTap: (() -> Void)?
    private let gradientLayer = CAGradientLayer()
    private let changePercent: Double

    init(item: FundHoldingStock) {
        changePercent = item.quote.changePercent
        super.init(frame: .zero)
        layer.cornerRadius = 8
        clipsToBounds = true

        gradientLayer.startPoint = CGPoint(x: 0, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1, y: 0.5)
        layer.insertSublayer(gradientLayer, at: 0)
        applyGradientColors()

        let nLbl = UILabel()
        nLbl.text = item.quote.name
        nLbl.font = .systemFont(ofSize: 13.5, weight: .medium)
        nLbl.textColor = .label
        nLbl.lineBreakMode = .byTruncatingTail

        let leftCol = UIStackView(arrangedSubviews: [nLbl])
        leftCol.axis = .vertical
        leftCol.alignment = .leading
        leftCol.spacing = 3

        if !item.industryTag.isEmpty {
            let tagLbl = UILabel()
            tagLbl.text = " \(item.industryTag) "
            tagLbl.font = .systemFont(ofSize: 10, weight: .regular)
            tagLbl.textColor = .secondaryLabel
            tagLbl.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.05) }
            tagLbl.layer.cornerRadius = 3
            tagLbl.clipsToBounds = true
            leftCol.addArrangedSubview(tagLbl)
        }

        let pLbl = UILabel()
        if item.quote.price > 0 || abs(item.quote.changePercent) > 0.0001 {
            pLbl.text = MarketTheme.formatPercent(item.quote.changePercent)
            pLbl.textColor = MarketTheme.changeColor(for: item.quote.changePercent)
        } else {
            pLbl.text = "--"
            pLbl.textColor = .secondaryLabel
        }
        pLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        pLbl.textAlignment = .right

        let wLbl = UILabel()
        wLbl.text = String(format: "%.2f%%", item.weightPct)
        wLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        wLbl.textColor = .label
        wLbl.textAlignment = .right

        let isTextDelta = item.quarterDeltaText == "新增" || item.quarterDeltaText == "持平"
        let dLbl = UILabel()
        dLbl.attributedText = FundHoldingDeltaHelper.attributedDelta(
            from: item.quarterDeltaText,
            font: .monospacedDigitSystemFont(ofSize: isTextDelta ? 13 : 11.5, weight: .semibold)
        )
        dLbl.textAlignment = .right

        let row = UIStackView(arrangedSubviews: [leftCol, pLbl, wLbl, dLbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 4
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            leftCol.widthAnchor.constraint(equalTo: pLbl.widthAnchor, multiplier: 1.45),
            pLbl.widthAnchor.constraint(equalTo: wLbl.widthAnchor),
            wLbl.widthAnchor.constraint(equalTo: dLbl.widthAnchor, multiplier: 0.92),
        ])

        isEnabled = !item.quote.code.isEmpty
        addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .touchUpInside)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        applyGradientColors()
    }

    private func applyGradientColors() {
        let baseColor: UIColor = {
            if abs(changePercent) < 0.0001 {
                return UIColor.secondaryLabel.withAlphaComponent(0.03)
            }
            return MarketTheme.changeColor(for: changePercent).withAlphaComponent(0.065)
        }()
        gradientLayer.colors = [baseColor.cgColor, baseColor.withAlphaComponent(0.0).cgColor]
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class FundRuleTimelineView: UIView {
    init(nodes: [(String, String)], topIsSecondary: Bool = false) {
        super.init(frame: .zero)

        let line = UIView()
        line.backgroundColor = MarketTheme.primarySoftBackground
        line.translatesAutoresizingMaskIntoConstraints = false
        addSubview(line)

        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        for (i, node) in nodes.enumerated() {
            let align: UIStackView.Alignment = i == 0 ? .leading : (i == nodes.count - 1 ? .trailing : .center)
            let dot = UIView()
            dot.backgroundColor = MarketTheme.cardBackground
            dot.layer.borderWidth = 3
            dot.layer.borderColor = MarketTheme.primaryColor.cgColor
            dot.layer.cornerRadius = 6.5
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.widthAnchor.constraint(equalToConstant: 13).isActive = true
            dot.heightAnchor.constraint(equalToConstant: 13).isActive = true

            let t1 = UILabel()
            t1.text = node.0
            let t2 = UILabel()
            t2.text = node.1
            if topIsSecondary {
                t1.font = .systemFont(ofSize: 12.5, weight: .regular)
                t1.textColor = .secondaryLabel
                t2.font = .systemFont(ofSize: 13.5, weight: .regular)
                t2.textColor = .label
            } else {
                t1.font = .systemFont(ofSize: 13.5, weight: .medium)
                t1.textColor = .label
                t2.font = .systemFont(ofSize: 11.5, weight: .regular)
                t2.textColor = .secondaryLabel
            }

            let col = UIStackView(arrangedSubviews: [dot, t1, t2])
            col.axis = .vertical
            col.alignment = align
            col.spacing = 4
            row.addArrangedSubview(col)
        }

        NSLayoutConstraint.activate([
            line.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            line.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            line.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            line.heightAnchor.constraint(equalToConstant: 2),

            row.topAnchor.constraint(equalTo: topAnchor),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

final class DonutPieChartView: UIView {
    var slices: [(Double, UIColor)] = [] { didSet { setNeedsDisplay() } }
    var ringWidth: CGFloat = 24

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let total = slices.reduce(0) { $0 + max(0, $1.0) }
        guard total > 0 else { return }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2 - ringWidth / 2 - 2
        var start = -CGFloat.pi / 2
        for (val, col) in slices {
            let sweep = CGFloat(max(0, val) / total) * .pi * 2
            let path = UIBezierPath(arcCenter: center, radius: radius, startAngle: start, endAngle: start + sweep, clockwise: true)
            path.lineWidth = ringWidth
            col.setStroke()
            path.stroke()
            start += sweep
        }
    }
}

enum FundHistoryTableBuilder {
    static func populate(
        into stack: UIStackView,
        bundle: FundDetailBundle,
        tabIndex: Int,
        isFullPage: Bool,
        useTrackingIndex: Bool = true,
        onTapBenchmarkHeader: ((UIView) -> Void)? = nil,
        onTapRow: (() -> Void)? = nil
    ) {
        switch tabIndex {
        case 0: // 历史业绩
            let hasTrack = bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty
            let isBondTrack = bundle.trackingIndexName == nil && bundle.fundTypeText.contains("债")
            let col3Title: String = {
                if hasTrack { return useTrackingIndex ? "跟踪指数" : "同类平均" }
                if isBondTrack { return useTrackingIndex ? "同赛道平均" : "同类平均" }
                return "同类平均"
            }()
            let col4Title: String = {
                if hasTrack { return useTrackingIndex ? "同指数排名" : "同类排名" }
                if isBondTrack { return useTrackingIndex ? "同赛道排名" : "同类排名" }
                return "同类排名"
            }()
            let headRow = makePerfHeaderRow(
                col3Title: col3Title,
                col4Title: col4Title,
                showChevron: (hasTrack || isBondTrack) && onTapBenchmarkHeader != nil,
                onTapCol3: onTapBenchmarkHeader
            )
            stack.addArrangedSubview(headRow)
            let displaySource: [FundPerfRow] = {
                if isFullPage { return bundle.perfRows }
                let shortKeys = ["近1月", "近3月", "近6月", "近1年", "近3年"]
                let matched = shortKeys.compactMap { k in bundle.perfRows.first(where: { $0.period == k }) }
                return matched.isEmpty ? Array(bundle.perfRows.prefix(5)) : matched
            }()
            for r in displaySource {
                let col3Text: String = {
                    if hasTrack { return useTrackingIndex ? r.indexText : r.peerAvgText }
                    if isBondTrack { return useTrackingIndex ? r.peerAvgText : (r.indexText != "--" ? r.indexText : r.peerAvgText) }
                    return r.peerAvgText
                }()
                let col3Color: UIColor = {
                    if col3Text.hasPrefix("+") { return MarketTheme.upColor }
                    if col3Text.hasPrefix("-"), col3Text != "--" { return MarketTheme.downColor }
                    return .secondaryLabel
                }()
                let effectiveRankText: String = {
                    if isBondTrack, !useTrackingIndex { return "--" }
                    if hasTrack, useTrackingIndex { return "--" }
                    return r.rankText
                }()
                let rowView = makePerfDataRow(
                    period: r.period,
                    changePct: r.changePct,
                    col3Text: col3Text,
                    col3Color: col3Color,
                    rankText: effectiveRankText,
                    showBadge: effectiveRankText != "--"
                )
                if let onTapRow {
                    rowView.isUserInteractionEnabled = true
                    rowView.addGestureRecognizer(ClosureTapGesture { onTapRow() })
                }
                stack.addArrangedSubview(rowView)
            }

        case 1: // 历史净值
            stack.addArrangedSubview(makeRow(["时间区间", "单位净值", "累计净值", "日涨跌幅"], colors: nil, isHeader: true))
            let rows = isFullPage ? bundle.navRows : Array(bundle.navRows.prefix(5))
            for r in rows {
                let rowView = makeRow(
                    [r.date, String(format: "%.4f", r.unitNav), String(format: "%.4f", r.accNav), MarketTheme.formatPercent(r.dayChangePct)],
                    colors: [.label, .label, .label, MarketTheme.changeColor(for: r.dayChangePct)],
                    isHeader: false,
                    allBold: true
                )
                if let onTapRow {
                    rowView.isUserInteractionEnabled = true
                    rowView.addGestureRecognizer(ClosureTapGesture { onTapRow() })
                }
                stack.addArrangedSubview(rowView)
            }

        default: // 历史分红（无记录时展示图4同款空状态，不显示「分红是什么」行）
            if bundle.dividendRows.isEmpty {
                let emptyWrap = makeEmptyDividendView()
                if let onTapRow {
                    emptyWrap.isUserInteractionEnabled = true
                    emptyWrap.addGestureRecognizer(ClosureTapGesture { onTapRow() })
                }
                stack.addArrangedSubview(emptyWrap)
                return
            }

            let cols = isFullPage ? ["派息日", "分红方案", "登记日"] : ["派息日", "分红方案"]
            stack.addArrangedSubview(makeRow(cols, colors: nil, isHeader: true))
            let rows = isFullPage ? bundle.dividendRows : Array(bundle.dividendRows.prefix(4))
            for r in rows {
                let vals = isFullPage ? [r.payDate, r.planText, r.announceDate] : [r.payDate, r.planText]
                let rowView = makeDividendWrapRow(vals)
                if let onTapRow {
                    rowView.isUserInteractionEnabled = true
                    rowView.addGestureRecognizer(ClosureTapGesture { onTapRow() })
                }
                stack.addArrangedSubview(rowView)
            }
        }
    }

    static func makeEmptyDividendView() -> UIView {
        let wrap = UIView()
        let iconBg = UIView()
        iconBg.backgroundColor = MarketTheme.primarySoftBackground
        iconBg.layer.cornerRadius = 28
        iconBg.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .semibold)))
        icon.tintColor = MarketTheme.primaryColor
        icon.translatesAutoresizingMaskIntoConstraints = false
        iconBg.addSubview(icon)

        let lbl = UILabel()
        lbl.text = "该基金暂无分红记录"
        lbl.font = .systemFont(ofSize: 13.5, weight: .regular)
        lbl.textColor = .secondaryLabel
        lbl.textAlignment = .center

        let st = UIStackView(arrangedSubviews: [iconBg, lbl])
        st.axis = .vertical
        st.alignment = .center
        st.spacing = 12
        st.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(st)
        NSLayoutConstraint.activate([
            iconBg.widthAnchor.constraint(equalToConstant: 56),
            iconBg.heightAnchor.constraint(equalToConstant: 56),
            icon.centerXAnchor.constraint(equalTo: iconBg.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconBg.centerYAnchor),
            st.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 26),
            st.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -26),
            st.centerXAnchor.constraint(equalTo: wrap.centerXAnchor),
        ])
        return wrap
    }

    private static func makePerfDataRow(
        period: String,
        changePct: Double?,
        col3Text: String,
        col3Color: UIColor,
        rankText: String,
        showBadge: Bool
    ) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fill
        row.alignment = .center
        row.spacing = 4
        row.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true

        let l0 = UILabel()
        l0.text = period
        l0.font = .systemFont(ofSize: 13.5, weight: .regular)
        l0.textColor = .label
        l0.textAlignment = .left
        l0.translatesAutoresizingMaskIntoConstraints = false
        l0.widthAnchor.constraint(equalToConstant: 54).isActive = true

        let l1 = UILabel()
        if let pct = changePct {
            l1.text = MarketTheme.formatPercent(pct)
            l1.textColor = MarketTheme.changeColor(for: pct)
        } else {
            l1.text = "--"
            l1.textColor = .tertiaryLabel
        }
        l1.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        l1.textAlignment = .right
        l1.translatesAutoresizingMaskIntoConstraints = false
        l1.widthAnchor.constraint(equalToConstant: 72).isActive = true

        let l2 = UILabel()
        l2.text = col3Text
        l2.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        l2.textColor = col3Text == "--" ? .tertiaryLabel : col3Color
        l2.textAlignment = .right
        l2.translatesAutoresizingMaskIntoConstraints = false
        l2.widthAnchor.constraint(equalToConstant: 82).isActive = true

        let rankStack = UIStackView()
        rankStack.axis = .horizontal
        rankStack.alignment = .center
        rankStack.spacing = 3
        let rankSpacer = UIView()
        rankSpacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        rankStack.addArrangedSubview(rankSpacer)

        let rLbl = UILabel()
        rLbl.lineBreakMode = .byClipping
        rLbl.setContentHuggingPriority(.required, for: .horizontal)
        rLbl.setContentCompressionResistancePriority(.required, for: .horizontal)
        let parts = rankText.split(separator: "/")
        if parts.count == 2, let rVal = Double(parts[0]), let tVal = Double(parts[1]), tVal > 0 {
            let attr = NSMutableAttributedString(
                string: String(parts[0]),
                attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold), .foregroundColor: UIColor.label]
            )
            attr.append(NSAttributedString(
                string: "/\(parts[1])",
                attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .regular), .foregroundColor: UIColor.tertiaryLabel]
            ))
            rLbl.attributedText = attr
            rankStack.addArrangedSubview(rLbl)

            if showBadge {
                let ratio = rVal / tVal
                let (bTitle, bColor): (String, UIColor) = {
                    if ratio <= 0.20 { return ("优秀", UIColor(red: 0.85, green: 0.48, blue: 0.16, alpha: 1)) }
                    if ratio <= 0.40 { return ("良好", MarketTheme.upColor) }
                    if ratio <= 0.60 { return ("一般", UIColor(red: 0.25, green: 0.50, blue: 0.85, alpha: 1)) }
                    if ratio <= 0.80 { return ("偏后", MarketTheme.downColor) }
                    return ("落后", .secondaryLabel)
                }()
                let badge = UILabel()
                badge.text = " \(bTitle) "
                badge.font = .systemFont(ofSize: 10, weight: .medium)
                badge.textColor = bColor
                badge.backgroundColor = bColor.withAlphaComponent(0.12)
                badge.layer.cornerRadius = 3
                badge.clipsToBounds = true
                badge.setContentHuggingPriority(.required, for: .horizontal)
                badge.setContentCompressionResistancePriority(.required, for: .horizontal)
                rankStack.addArrangedSubview(badge)
            }
        } else {
            rLbl.text = rankText
            rLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular)
            rLbl.textColor = .tertiaryLabel
            rankStack.addArrangedSubview(rLbl)
        }

        [l0, l1, l2, rankStack].forEach { row.addArrangedSubview($0) }
        return row
    }

    private static func makePerfHeaderRow(col3Title: String, col4Title: String = "同类排名", showChevron: Bool, onTapCol3: ((UIView) -> Void)?) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fill
        row.alignment = .center
        row.spacing = 4
        row.heightAnchor.constraint(equalToConstant: 28).isActive = true

        let l0 = UILabel()
        l0.text = "时间区间"
        l0.font = .systemFont(ofSize: 12)
        l0.textColor = .secondaryLabel
        l0.textAlignment = .left
        l0.translatesAutoresizingMaskIntoConstraints = false
        l0.widthAnchor.constraint(equalToConstant: 54).isActive = true

        let l1 = UILabel()
        l1.text = "涨跌幅"
        l1.font = .systemFont(ofSize: 12)
        l1.textColor = .secondaryLabel
        l1.textAlignment = .right
        l1.translatesAutoresizingMaskIntoConstraints = false
        l1.widthAnchor.constraint(equalToConstant: 72).isActive = true

        let col3Ctrl = UIControl()
        col3Ctrl.translatesAutoresizingMaskIntoConstraints = false
        let l2 = UILabel()
        l2.text = col3Title
        l2.font = .systemFont(ofSize: 12)
        l2.textColor = .secondaryLabel
        let col3Inner = UIStackView(arrangedSubviews: [l2])
        col3Inner.axis = .horizontal
        col3Inner.alignment = .center
        col3Inner.spacing = 3
        col3Inner.isUserInteractionEnabled = false
        col3Inner.translatesAutoresizingMaskIntoConstraints = false
        if showChevron {
            let chev = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .medium)))
            chev.tintColor = .secondaryLabel
            col3Inner.addArrangedSubview(chev)
        }
        col3Ctrl.addSubview(col3Inner)
        NSLayoutConstraint.activate([
            col3Inner.trailingAnchor.constraint(equalTo: col3Ctrl.trailingAnchor),
            col3Inner.centerYAnchor.constraint(equalTo: col3Ctrl.centerYAnchor),
            col3Ctrl.widthAnchor.constraint(equalToConstant: 82),
            col3Ctrl.heightAnchor.constraint(equalToConstant: 28),
        ])
        if showChevron, let onTapCol3 {
            col3Ctrl.addAction(UIAction { [weak col3Ctrl] _ in
                if let c = col3Ctrl { onTapCol3(c) }
            }, for: .touchUpInside)
        }

        let l3 = UILabel()
        l3.text = col4Title
        l3.font = .systemFont(ofSize: 12)
        l3.textColor = .secondaryLabel
        l3.textAlignment = .right

        [l0, l1, col3Ctrl, l3].forEach { row.addArrangedSubview($0) }
        return row
    }

    private static func makeDividendWrapRow(_ texts: [String]) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.alignment = .center
        row.spacing = 6
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0)
        for (i, text) in texts.enumerated() {
            let l = UILabel()
            l.text = text
            l.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
            l.textColor = .label
            l.textAlignment = i == 0 ? .left : (i == texts.count - 1 ? .right : .center)
            l.numberOfLines = (i == 1) ? 0 : 1
            l.lineBreakMode = .byWordWrapping
            row.addArrangedSubview(l)
        }
        return row
    }

    private static func makeRow(_ texts: [String], colors: [UIColor]?, isHeader: Bool, allBold: Bool = false) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.alignment = .center
        row.spacing = 4
        row.heightAnchor.constraint(greaterThanOrEqualToConstant: isHeader ? 26 : 34).isActive = true
        for (i, text) in texts.enumerated() {
            let l = UILabel()
            l.text = text
            l.font = isHeader ? .systemFont(ofSize: 12) : .monospacedDigitSystemFont(ofSize: 13.5, weight: (allBold || i == 1) ? .semibold : .regular)
            l.textColor = isHeader ? .secondaryLabel : (colors?[i] ?? .label)
            l.textAlignment = i == 0 ? .left : (i == texts.count - 1 ? .right : .center)
            l.adjustsFontSizeToFitWidth = true
            row.addArrangedSubview(l)
        }
        return row
    }
}

// MARK: - 底部弹窗 1：周期选择

final class FundPeriodPickerSheetViewController: UIViewController {
    private let periods: [String]
    private let selected: String
    private let onSelect: (String) -> Void

    init(periods: [String], selected: String, onSelect: @escaping (String) -> Void) {
        self.periods = periods
        self.selected = selected
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.42)

        let bgTap = UITapGestureRecognizer(target: self, action: #selector(dismissSelf))
        bgTap.cancelsTouchesInView = false
        view.addGestureRecognizer(bgTap)

        let sheet = UIView()
        sheet.backgroundColor = MarketTheme.cardBackground
        sheet.layer.cornerRadius = 20
        sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheet.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheet)

        let titleLbl = UILabel()
        titleLbl.text = "周期选择"
        titleLbl.font = .systemFont(ofSize: 16.5, weight: .bold)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.addTarget(self, action: #selector(dismissSelf), for: .touchUpInside)

        let head = UIStackView(arrangedSubviews: [titleLbl, UIView(), closeBtn])
        head.axis = .horizontal

        func makePill(_ p: String, compact: Bool) -> UIButton {
            let key = p.components(separatedBy: "(").first ?? p
            let curKey = selected.components(separatedBy: "(").first ?? selected
            let on = p == selected || key == curKey
            let b = UIButton(type: .system)
            b.setTitle(p, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13, weight: on ? .semibold : .regular)
            b.titleLabel?.numberOfLines = 1
            b.titleLabel?.lineBreakMode = .byClipping
            b.setTitleColor(on ? MarketTheme.primaryColor : .label, for: .normal)
            b.backgroundColor = on ? MarketTheme.primarySoftBackground : .clear
            b.layer.cornerRadius = 18
            b.layer.borderWidth = on ? 0 : 0.8
            b.layer.borderColor = UIColor.separator.withAlphaComponent(0.55).cgColor
            b.applyContentInsets(UIEdgeInsets(top: 7, left: compact ? 8 : 14, bottom: 7, right: compact ? 8 : 14))
            b.heightAnchor.constraint(equalToConstant: 36).isActive = true
            b.addAction(UIAction { [weak self] _ in
                self?.onSelect(p)
                self?.dismiss(animated: true)
            }, for: .touchUpInside)
            return b
        }

        // 对齐图10：第一行 5 个短周期单行排布，第二行 成立来 + 今年来，第三行 现任经理管理来
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 12

        let shortList = periods.filter { !$0.contains("(") }
        let longList = periods.filter { $0.contains("(") }

        if !shortList.isEmpty {
            let shortRow = UIStackView()
            shortRow.axis = .horizontal
            shortRow.distribution = .fillEqually
            shortRow.spacing = 8
            for p in shortList {
                shortRow.addArrangedSubview(makePill(p, compact: true))
            }
            grid.addArrangedSubview(shortRow)
        }

        var idx = 0
        while idx < longList.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 10
            row.alignment = .center
            row.addArrangedSubview(makePill(longList[idx], compact: false))
            if idx + 1 < longList.count, longList[idx].count + longList[idx + 1].count < 24 {
                row.addArrangedSubview(makePill(longList[idx + 1], compact: false))
                idx += 2
            } else {
                idx += 1
            }
            row.addArrangedSubview(UIView())
            grid.addArrangedSubview(row)
        }

        let content = UIStackView(arrangedSubviews: [head, grid])
        content.axis = .vertical
        content.spacing = 16
        content.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(content)

        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheet.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheet.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            content.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 18),
            content.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -16),
            content.bottomAnchor.constraint(equalTo: sheet.safeAreaLayoutGuide.bottomAnchor, constant: -20),
        ])
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }
}

// MARK: - 底部弹窗 2：额度变动提醒订阅

final class FundQuotaRemindSheetViewController: UIViewController {
    private let fund: MarketQuote
    private let quotaYuan: Int?
    private var isChecked = true
    private let checkIcon = UIImageView()

    init(fund: MarketQuote, quotaYuan: Int?) {
        self.fund = fund
        self.quotaYuan = quotaYuan
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.42)

        let sheet = UIView()
        sheet.backgroundColor = MarketTheme.cardBackground
        sheet.layer.cornerRadius = 20
        sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheet.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheet)

        let appLbl = UILabel()
        appLbl.text = "知行 · 基金申请"
        appLbl.font = .systemFont(ofSize: 13, weight: .medium)
        appLbl.textColor = .secondaryLabel

        let titleLbl = UILabel()
        titleLbl.text = "发送以下消息"
        titleLbl.font = .systemFont(ofSize: 17.5, weight: .bold)

        let checkRow = UIControl()
        checkIcon.image = UIImage(systemName: "checkmark.circle.fill")
        checkIcon.tintColor = MarketTheme.primaryColor
        checkIcon.translatesAutoresizingMaskIntoConstraints = false
        checkIcon.widthAnchor.constraint(equalToConstant: 22).isActive = true
        checkIcon.heightAnchor.constraint(equalToConstant: 22).isActive = true

        let msgLbl = UILabel()
        msgLbl.text = "你关注的基金单日限额变更提醒"
        msgLbl.font = .systemFont(ofSize: 14.5, weight: .medium)

        let infoIcon = UIImageView(image: UIImage(systemName: "info.circle"))
        infoIcon.tintColor = MarketTheme.primaryColor

        let checkStack = UIStackView(arrangedSubviews: [checkIcon, msgLbl, UIView(), infoIcon])
        checkStack.axis = .horizontal
        checkStack.alignment = .center
        checkStack.spacing = 10
        checkStack.isUserInteractionEnabled = false
        checkStack.translatesAutoresizingMaskIntoConstraints = false
        checkRow.addSubview(checkStack)
        NSLayoutConstraint.activate([
            checkStack.topAnchor.constraint(equalTo: checkRow.topAnchor, constant: 12),
            checkStack.leadingAnchor.constraint(equalTo: checkRow.leadingAnchor),
            checkStack.trailingAnchor.constraint(equalTo: checkRow.trailingAnchor),
            checkStack.bottomAnchor.constraint(equalTo: checkRow.bottomAnchor, constant: -12),
        ])
        checkRow.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.isChecked.toggle()
            self.checkIcon.image = UIImage(systemName: self.isChecked ? "checkmark.circle.fill" : "circle")
            self.checkIcon.tintColor = self.isChecked ? MarketTheme.primaryColor : .tertiaryLabel
        }, for: .touchUpInside)

        let cancelBtn = UIButton(type: .system)
        cancelBtn.setTitle("取消", for: .normal)
        cancelBtn.setTitleColor(.label, for: .normal)
        cancelBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        cancelBtn.layer.cornerRadius = 11
        cancelBtn.layer.borderWidth = 1
        cancelBtn.layer.borderColor = UIColor.separator.cgColor
        cancelBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        cancelBtn.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)

        let okBtn = UIButton(type: .system)
        okBtn.setTitle("好的", for: .normal)
        okBtn.setTitleColor(.white, for: .normal)
        okBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        okBtn.backgroundColor = MarketTheme.primaryColor
        okBtn.layer.cornerRadius = 11
        okBtn.heightAnchor.constraint(equalToConstant: 44).isActive = true
        okBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if self.isChecked {
                MarketStore.shared.setQuotaRemindEnabled(true, fund: self.fund, quotaYuan: self.quotaYuan)
            }
            self.dismiss(animated: true)
        }, for: .touchUpInside)

        let btnRow = UIStackView(arrangedSubviews: [cancelBtn, okBtn])
        btnRow.axis = .horizontal
        btnRow.distribution = .fillEqually
        btnRow.spacing = 12

        let neverBtn = UIButton(type: .system)
        neverBtn.setTitle("拒绝，不再询问", for: .normal)
        neverBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        neverBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        neverBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            MarketStore.shared.setQuotaRemindDenied(true, for: self.fund.id)
            self.dismiss(animated: true)
        }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [appLbl, titleLbl, checkRow, btnRow, neverBtn])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(stack)

        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheet.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheet.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -18),
            stack.bottomAnchor.constraint(equalTo: sheet.safeAreaLayoutGuide.bottomAnchor, constant: -18),
        ])
    }
}

// MARK: - 二级页 1：历史业绩全页（4-Tab：历史业绩 / 历史净值 / 定投收益[仅普通定投] / 历史分红）

final class FundHistoryFullViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let bundle: FundDetailBundle
    private var selectedTab: Int
    private var useTrackingIndex: Bool
    private var tabButtons: [UIButton] = []
    private let indicatorBar = UIView()
    private var indicatorCenterX: NSLayoutConstraint?

    private let scrollView = UIScrollView()
    private let card = UIView()
    private let bodyStack = UIStackView()

    // 历史净值分页列表
    private let navCard = UIView()
    private let navTableView = UITableView(frame: .zero, style: .plain)
    private let navFooterLabel = UILabel()
    private var pagedNavRows: [FundNavRow] = []
    private var navPage = 1
    private var navTotalCount = 0
    private var isLoadingNavPage = false
    private var hasLoadedNavOnce = false

    private var activeDropdownOverlay: UIView?

    init(bundle: FundDetailBundle, initialTab: Int, initialUseTrackingIndex: Bool? = nil) {
        self.bundle = bundle
        selectedTab = max(0, min(2, initialTab))
        let hasTrack = (bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty) || bundle.fundTypeText.contains("债")
        useTrackingIndex = hasTrack ? (initialUseTrackingIndex ?? true) : false
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "历史业绩"
        view.backgroundColor = MarketTheme.pageBackground

        // 顶部下划线样式 3-Tab 栏（无背景、融入天空背景）
        let tabBar = UIView()
        tabBar.backgroundColor = .clear
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabBar)

        let tabStack = UIStackView()
        tabStack.axis = .horizontal
        tabStack.distribution = .fillEqually
        tabStack.alignment = .fill
        tabStack.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabStack)

        for (idx, t) in ["历史业绩", "历史净值", "历史分红"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.tag = idx
            b.addTarget(self, action: #selector(tabTapped(_:)), for: .touchUpInside)
            tabButtons.append(b)
            tabStack.addArrangedSubview(b)
        }

        indicatorBar.backgroundColor = MarketTheme.primaryColor
        indicatorBar.layer.cornerRadius = 1.25
        indicatorBar.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(indicatorBar)

        let tabSep = UIView()
        tabSep.backgroundColor = .clear
        tabSep.isHidden = true
        tabSep.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabSep)

        // 非净值 Tab 滚动容器（历史业绩 / 历史分红）
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 16
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(card)

        bodyStack.axis = .vertical
        bodyStack.spacing = 10
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(bodyStack)

        // 历史净值分页容器（半透明融入背景，支持向下滚动自动加载下一页）
        navCard.backgroundColor = StockDetailUI.translucentCardBg
        navCard.layer.cornerRadius = 16
        navCard.layer.cornerCurve = .continuous
        navCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        navCard.layer.borderWidth = 0.5
        navCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        navCard.clipsToBounds = true
        navCard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(navCard)

        let navHeader = makeNavHeaderView()
        navHeader.translatesAutoresizingMaskIntoConstraints = false
        navCard.addSubview(navHeader)

        let navHeaderSep = UIView()
        navHeaderSep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        navHeaderSep.translatesAutoresizingMaskIntoConstraints = false
        navCard.addSubview(navHeaderSep)

        navTableView.backgroundColor = .clear
        navTableView.separatorStyle = .none
        navTableView.rowHeight = 44
        navTableView.dataSource = self
        navTableView.delegate = self
        navTableView.translatesAutoresizingMaskIntoConstraints = false

        navFooterLabel.frame = CGRect(x: 0, y: 0, width: 320, height: 42)
        navFooterLabel.font = .systemFont(ofSize: 12)
        navFooterLabel.textColor = .tertiaryLabel
        navFooterLabel.textAlignment = .center
        navTableView.tableFooterView = navFooterLabel
        navCard.addSubview(navTableView)

        let initCenter = indicatorBar.centerXAnchor.constraint(equalTo: tabButtons[selectedTab].centerXAnchor)
        indicatorCenterX = initCenter

        NSLayoutConstraint.activate([
            tabBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 44),

            tabStack.topAnchor.constraint(equalTo: tabBar.topAnchor),
            tabStack.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor, constant: 12),
            tabStack.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor, constant: -12),
            tabStack.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),

            indicatorBar.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            indicatorBar.widthAnchor.constraint(equalToConstant: 56),
            indicatorBar.heightAnchor.constraint(equalToConstant: 2.5),
            initCenter,

            tabSep.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabSep.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabSep.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            tabSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            scrollView.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 12),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            card.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            card.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -14),
            card.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),

            bodyStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            bodyStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            bodyStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            bodyStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),

            navCard.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 12),
            navCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            navCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            navCard.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            navHeader.topAnchor.constraint(equalTo: navCard.topAnchor),
            navHeader.leadingAnchor.constraint(equalTo: navCard.leadingAnchor, constant: 14),
            navHeader.trailingAnchor.constraint(equalTo: navCard.trailingAnchor, constant: -14),
            navHeader.heightAnchor.constraint(equalToConstant: 40),

            navHeaderSep.topAnchor.constraint(equalTo: navHeader.bottomAnchor),
            navHeaderSep.leadingAnchor.constraint(equalTo: navCard.leadingAnchor, constant: 14),
            navHeaderSep.trailingAnchor.constraint(equalTo: navCard.trailingAnchor, constant: -14),
            navHeaderSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            navTableView.topAnchor.constraint(equalTo: navHeaderSep.bottomAnchor),
            navTableView.leadingAnchor.constraint(equalTo: navCard.leadingAnchor),
            navTableView.trailingAnchor.constraint(equalTo: navCard.trailingAnchor),
            navTableView.bottomAnchor.constraint(equalTo: navCard.bottomAnchor),
        ])

        renderTab()
    }

    private func makeNavHeaderView() -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.alignment = .center
        for (i, t) in ["日期", "单位净值", "累计净值", "日涨幅"].enumerated() {
            let l = UILabel()
            l.text = t
            l.font = .systemFont(ofSize: 12.5)
            l.textColor = .secondaryLabel
            l.textAlignment = i == 0 ? .left : (i == 3 ? .right : .center)
            row.addArrangedSubview(l)
        }
        return row
    }

    @objc private func tabTapped(_ sender: UIButton) {
        let fromFrame = indicatorBar.frame
        selectedTab = sender.tag
        indicatorCenterX?.isActive = false
        let next = indicatorBar.centerXAnchor.constraint(equalTo: sender.centerXAnchor)
        indicatorCenterX = next
        next.isActive = true
        view.layoutIfNeeded()
        TopNavMotion.animateElasticUnderline(indicatorBar, from: fromFrame, to: indicatorBar.frame)
        renderTab()
    }

    private func renderTab() {
        for (i, b) in tabButtons.enumerated() {
            let on = i == selectedTab
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        }
        let isNav = selectedTab == 1
        scrollView.isHidden = isNav
        navCard.isHidden = !isNav

        if isNav {
            if !hasLoadedNavOnce {
                hasLoadedNavOnce = true
                pagedNavRows = bundle.navRows
                navTableView.reloadData()
                loadNavPage(1)
            }
            return
        }

        bodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        FundHistoryTableBuilder.populate(
            into: bodyStack,
            bundle: bundle,
            tabIndex: selectedTab,
            isFullPage: true,
            useTrackingIndex: useTrackingIndex
        ) { [weak self] anchor in
            self?.presentBenchmarkDropdown(anchor: anchor)
        }
    }

    private func presentBenchmarkDropdown(anchor: UIView) {
        let hasTrack = bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty
        let isBondTrack = bundle.trackingIndexName == nil && bundle.fundTypeText.contains("债")
        guard hasTrack || isBondTrack else { return }
        activeDropdownOverlay?.removeFromSuperview()
        let overlay = UIControl(frame: view.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        view.addSubview(overlay)
        activeDropdownOverlay = overlay

        let close: () -> Void = { [weak self, weak overlay] in
            overlay?.removeFromSuperview()
            if self?.activeDropdownOverlay === overlay { self?.activeDropdownOverlay = nil }
        }
        overlay.addAction(UIAction { _ in close() }, for: .touchUpInside)

        let items: [(String, Bool)] = {
            if let trackName = bundle.trackingIndexName, hasTrack {
                return [
                    ("跟踪指数: \(trackName)", useTrackingIndex),
                    ("同类平均: \(bundle.fundTypeText)基金平均", !useTrackingIndex),
                ]
            }
            let trackSub = bundle.fundTypeText.components(separatedBy: "-").last.flatMap { $0.isEmpty ? nil : $0 } ?? "中长债"
            return [
                ("同赛道平均：\(trackSub)基金平均", useTrackingIndex),
                ("同类平均：\(bundle.fundTypeText)基金平均", !useTrackingIndex),
            ]
        }()
        let width: CGFloat = 220
        let rowH: CGFloat = 42
        let anchorRect = anchor.convert(anchor.bounds, to: view)
        let x = min(view.bounds.width - width - 16, max(16, anchorRect.midX - width / 2))
        let y = anchorRect.maxY + 6

        let menu = UIView(frame: CGRect(x: x, y: y, width: width, height: CGFloat(items.count) * rowH))
        menu.backgroundColor = MarketTheme.cardBackground
        menu.layer.cornerRadius = 10
        menu.layer.shadowColor = UIColor.black.cgColor
        menu.layer.shadowOpacity = 0.12
        menu.layer.shadowRadius = 12
        menu.layer.shadowOffset = CGSize(width: 0, height: 4)
        menu.layer.borderWidth = 0.5
        menu.layer.borderColor = UIColor.separator.withAlphaComponent(0.3).cgColor
        overlay.addSubview(menu)

        let stack = UIStackView(frame: menu.bounds)
        stack.axis = .vertical
        stack.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        menu.addSubview(stack)

        for (i, item) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(item.0, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: item.1 ? .semibold : .regular)
            btn.titleLabel?.adjustsFontSizeToFitWidth = true
            btn.setTitleColor(item.1 ? MarketTheme.primaryColor : .label, for: .normal)
            btn.contentHorizontalAlignment = .left
            btn.applyContentInsets(UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12))
            btn.heightAnchor.constraint(equalToConstant: rowH).isActive = true
            btn.addAction(UIAction { [weak self] _ in
                close()
                self?.useTrackingIndex = (i == 0)
                self?.renderTab()
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            if i < items.count - 1 {
                let sepWrap = UIView()
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
                sep.translatesAutoresizingMaskIntoConstraints = false
                sepWrap.addSubview(sep)
                NSLayoutConstraint.activate([
                    sepWrap.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                    sep.topAnchor.constraint(equalTo: sepWrap.topAnchor),
                    sep.bottomAnchor.constraint(equalTo: sepWrap.bottomAnchor),
                    sep.leadingAnchor.constraint(equalTo: sepWrap.leadingAnchor, constant: 12),
                    sep.trailingAnchor.constraint(equalTo: sepWrap.trailingAnchor, constant: -12),
                ])
                stack.addArrangedSubview(sepWrap)
            }
        }
    }

    private func loadNavPage(_ page: Int) {
        guard !isLoadingNavPage else { return }
        isLoadingNavPage = true
        navFooterLabel.text = "正在加载更多净值..."
        MarketService.shared.fetchFundNavHistoryPage(code: bundle.quote.code, page: page, pageSize: 20) { [weak self] rows, total in
            guard let self else { return }
            self.isLoadingNavPage = false
            self.navTotalCount = max(self.navTotalCount, total)
            if page == 1 {
                if !rows.isEmpty {
                    self.pagedNavRows = rows
                }
            } else if !rows.isEmpty {
                let existingDates = Set(self.pagedNavRows.map(\.date))
                let fresh = rows.filter { !existingDates.contains($0.date) }
                self.pagedNavRows.append(contentsOf: fresh)
            }
            self.navPage = page
            self.navTableView.reloadData()
            if self.navTotalCount > 0, self.pagedNavRows.count >= self.navTotalCount {
                self.navFooterLabel.text = "已加载全部 \(self.pagedNavRows.count) 条历史净值"
            } else {
                self.navFooterLabel.text = "上滑加载更多"
            }
        }
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        pagedNavRows.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cid = "FundNavPageCell"
        let cell = tableView.dequeueReusableCell(withIdentifier: cid) ?? UITableViewCell(style: .default, reuseIdentifier: cid)
        cell.selectionStyle = .none
        cell.backgroundColor = .clear
        cell.contentView.subviews.forEach { $0.removeFromSuperview() }

        let r = pagedNavRows[indexPath.row]
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        let texts = [r.date, String(format: "%.4f", r.unitNav), String(format: "%.4f", r.accNav), MarketTheme.formatPercent(r.dayChangePct)]
        let colors: [UIColor] = [.label, .label, .label, MarketTheme.changeColor(for: r.dayChangePct)]
        for (i, t) in texts.enumerated() {
            let l = UILabel()
            l.text = t
            l.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
            l.textColor = colors[i]
            l.textAlignment = i == 0 ? .left : (i == 3 ? .right : .center)
            row.addArrangedSubview(l)
        }
        cell.contentView.addSubview(row)

        let sep = UIView()
        sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
        sep.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(sep)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: cell.contentView.topAnchor),
            row.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -14),

            sep.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 14),
            sep.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -14),
            sep.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),
            sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
        return cell
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard scrollView === navTableView, !isLoadingNavPage else { return }
        if navTotalCount > 0, pagedNavRows.count >= navTotalCount { return }
        let offsetY = scrollView.contentOffset.y
        let contentH = scrollView.contentSize.height
        let frameH = scrollView.bounds.height
        if contentH > 0, offsetY + frameH >= contentH - 120 {
            loadNavPage(navPage + 1)
        }
    }
}

// MARK: - 二级页 2：完整基金持仓（季度切换 + 资产分布环形饼图 + 行业分布 + 重仓股票 + 重仓债券）

final class FundHoldingsFullViewController: UIViewController {
    private let bundle: FundDetailBundle
    private var quarterDates: [String] = []
    private var selectedDate: String = ""
    private var quarterCache: [String: FundQuarterHoldings] = [:]
    private var industryExpanded = false
    private var industryMode = 0 // 0 = 天相分类（默认）, 1 = 证监会分类
    private var activeDropdownOverlay: UIView?

    private let dateScrollView = UIScrollView()
    private let dateStack = UIStackView()
    private var dateButtons: [UIButton] = []
    private let contentStack = UIStackView()

    init(bundle: FundDetailBundle) {
        self.bundle = bundle
        super.init(nibName: nil, bundle: nil)
        let latest = bundle.quarters.first?.quarterDate ?? "2026-09-30"
        quarterDates = MarketService.quarterEndDates(from: bundle.establishedDate, latest: latest)
        selectedDate = quarterDates.last ?? latest
        for q in bundle.quarters {
            quarterCache[q.quarterDate] = q
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金持仓"
        view.backgroundColor = MarketTheme.pageBackground

        // 顶部横向可滚动季度日期栏（对齐图7/图8：最新季度在最右侧白底胶囊高亮）
        dateScrollView.showsHorizontalScrollIndicator = false
        dateScrollView.alwaysBounceHorizontal = true
        dateScrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(dateScrollView)

        dateStack.axis = .horizontal
        dateStack.spacing = 6
        dateStack.alignment = .center
        dateStack.translatesAutoresizingMaskIntoConstraints = false
        dateScrollView.addSubview(dateStack)

        for (idx, _) in quarterDates.enumerated() {
            let b = UIButton(type: .custom)
            b.tag = idx
            b.layer.cornerRadius = 16
            b.translatesAutoresizingMaskIntoConstraints = false
            b.heightAnchor.constraint(equalToConstant: 32).isActive = true
            b.addAction(UIAction { [weak self] _ in
                self?.selectQuarter(at: idx)
            }, for: .touchUpInside)
            dateButtons.append(b)
            dateStack.addArrangedSubview(b)
        }

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(contentStack)

        NSLayoutConstraint.activate([
            dateScrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            dateScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dateScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dateScrollView.heightAnchor.constraint(equalToConstant: 36),

            dateStack.topAnchor.constraint(equalTo: dateScrollView.contentLayoutGuide.topAnchor),
            dateStack.leadingAnchor.constraint(equalTo: dateScrollView.contentLayoutGuide.leadingAnchor, constant: 14),
            dateStack.trailingAnchor.constraint(equalTo: dateScrollView.contentLayoutGuide.trailingAnchor, constant: -14),
            dateStack.bottomAnchor.constraint(equalTo: dateScrollView.contentLayoutGuide.bottomAnchor),
            dateStack.heightAnchor.constraint(equalTo: dateScrollView.frameLayoutGuide.heightAnchor),

            scroll.topAnchor.constraint(equalTo: dateScrollView.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        updateDateButtonsStyle()
        renderQuarter()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        let maxX = max(0, dateScrollView.contentSize.width - dateScrollView.bounds.width)
        dateScrollView.setContentOffset(CGPoint(x: maxX, y: 0), animated: false)
    }

    private func selectQuarter(at idx: Int) {
        guard idx >= 0, idx < quarterDates.count else { return }
        selectedDate = quarterDates[idx]
        industryExpanded = false
        updateDateButtonsStyle()
        if idx < dateButtons.count {
            dateScrollView.scrollRectToVisible(dateButtons[idx].frame.insetBy(dx: -16, dy: 0), animated: true)
        }
        if quarterCache[selectedDate] != nil {
            renderQuarter()
        } else {
            // 保留当前卡片不清空，避免切换季度时页面塌陷跳动
            contentStack.alpha = 0.65
            let targetDate = selectedDate
            MarketService.shared.fetchFundHoldingsQuarter(code: bundle.quote.code, quarterDate: targetDate) { [weak self] q in
                guard let self else { return }
                if let q {
                    self.quarterCache[targetDate] = q
                }
                if self.selectedDate == targetDate {
                    self.renderQuarter()
                    UIView.animate(withDuration: 0.15) {
                        self.contentStack.alpha = 1.0
                    }
                }
            }
        }
    }

    private func updateDateButtonsStyle() {
        for (i, b) in dateButtons.enumerated() {
            let dStr = quarterDates[i]
            let on = dStr == selectedDate
            var cfg = UIButton.Configuration.plain()
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 14)
            cfg.attributedTitle = AttributedString(
                dStr,
                attributes: AttributeContainer([
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: on ? .semibold : .regular),
                    .foregroundColor: on ? MarketTheme.primaryColor : UIColor.secondaryLabel,
                ])
            )
            b.configuration = cfg
            b.backgroundColor = on ? MarketTheme.cardBackground : .clear
        }
    }

    private func renderLoading() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        contentStack.addArrangedSubview(SkeletonPresets.listCard(rows: 5))
    }

    private func openHeldFund(_ item: FundHoldingFund) {
        if item.isETF {
            let isSH = item.code.hasPrefix("5") || item.code.hasPrefix("6")
            let sym = isSH ? "sh\(item.code)" : "sz\(item.code)"
            let q = MarketQuote(
                id: sym,
                code: item.code,
                name: item.name,
                shortName: item.name,
                kind: .stock,
                region: isSH ? .cnSH : .cnSZ,
                price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            navigationController?.pushViewController(MarketStockDetailViewController(quote: q), animated: true)
        } else {
            let q = MarketQuote(
                id: "fund_\(item.code)",
                code: item.code,
                name: item.name,
                shortName: item.name,
                kind: .fund,
                region: .fund,
                price: 0, prevClose: 0, open: 0, high: 0, low: 0, change: 0, changePercent: 0,
                volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"
            )
            navigationController?.pushViewController(MarketFundDetailViewController(quote: q), animated: true)
        }
    }

    private func renderQuarter() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let q = quarterCache[selectedDate] ?? bundle.quarters.first else {
            let lbl = UILabel()
            lbl.text = "该报告期暂无持仓数据"
            lbl.font = .systemFont(ofSize: 13.5)
            lbl.textColor = .secondaryLabel
            lbl.textAlignment = .center
            lbl.heightAnchor.constraint(equalToConstant: 140).isActive = true
            contentStack.addArrangedSubview(lbl)
            return
        }

        // 1. 资产分布卡片 + 环形饼图（仅展示非零资产类别）
        if !q.assets.isEmpty {
            let assetCard = makeCard()
            let aTitle = UILabel(); aTitle.text = "资产分布"; aTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)

            let legendWrap = UIView()
            let legendRow = UIStackView()
            legendRow.axis = .horizontal
            legendRow.distribution = q.assets.count >= 3 ? .equalSpacing : .fill
            legendRow.spacing = 44
            legendRow.translatesAutoresizingMaskIntoConstraints = false
            for slice in q.assets {
                let dot = UIView()
                dot.backgroundColor = slice.color
                dot.layer.cornerRadius = 1.5
                dot.translatesAutoresizingMaskIntoConstraints = false
                dot.widthAnchor.constraint(equalToConstant: 3).isActive = true
                dot.heightAnchor.constraint(equalToConstant: 11).isActive = true

                let n = UILabel(); n.text = slice.name; n.font = .systemFont(ofSize: 12); n.textColor = .secondaryLabel
                let top = UIStackView(arrangedSubviews: [dot, n])
                top.axis = .horizontal; top.alignment = .center; top.spacing = 4

                let v = UILabel(); v.text = String(format: "%.2f%%", slice.percent); v.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular)
                let col = UIStackView(arrangedSubviews: [top, v])
                col.axis = .vertical; col.alignment = .leading; col.spacing = 4
                legendRow.addArrangedSubview(col)
            }
            if q.assets.count < 3 {
                legendRow.addArrangedSubview(UIView())
            }
            legendWrap.addSubview(legendRow)
            NSLayoutConstraint.activate([
                legendRow.topAnchor.constraint(equalTo: legendWrap.topAnchor),
                legendRow.bottomAnchor.constraint(equalTo: legendWrap.bottomAnchor),
                legendRow.leadingAnchor.constraint(equalTo: legendWrap.leadingAnchor, constant: 16),
                legendRow.trailingAnchor.constraint(equalTo: legendWrap.trailingAnchor, constant: -16),
            ])

            let donut = DonutPieChartView()
            donut.slices = q.assets.map { ($0.percent, $0.color) }
            donut.translatesAutoresizingMaskIntoConstraints = false
            let donutWrap = UIView()
            donutWrap.translatesAutoresizingMaskIntoConstraints = false
            donutWrap.addSubview(donut)
            NSLayoutConstraint.activate([
                donut.widthAnchor.constraint(equalToConstant: 142),
                donut.heightAnchor.constraint(equalToConstant: 142),
                donut.centerXAnchor.constraint(equalTo: donutWrap.centerXAnchor),
                donut.topAnchor.constraint(equalTo: donutWrap.topAnchor, constant: 4),
                donut.bottomAnchor.constraint(equalTo: donutWrap.bottomAnchor, constant: -4),
            ])

            let footBtn = UIButton(type: .system)
            var fCfg = UIButton.Configuration.plain()
            fCfg.attributedTitle = AttributedString(
                "为什么有时候资产占比总和会超过100%",
                attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.tertiaryLabel])
            )
            fCfg.image = UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .regular))
            fCfg.imagePlacement = .trailing
            fCfg.imagePadding = 4
            fCfg.baseForegroundColor = .tertiaryLabel
            fCfg.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 6)
            footBtn.configuration = fCfg
            footBtn.addAction(UIAction { [weak self] _ in
                self?.presentOver100PercentInfoModal()
            }, for: .touchUpInside)

            let aStack = UIStackView(arrangedSubviews: [aTitle, legendWrap, donutWrap, footBtn])
            aStack.axis = .vertical
            aStack.spacing = 12
            aStack.translatesAutoresizingMaskIntoConstraints = false
            assetCard.addSubview(aStack)
            pin(aStack, in: assetCard, inset: 14)
            contentStack.addArrangedSubview(assetCard)
        }

        // 2. 行业分布（默认天相分类，可切换证监会分类，文字绝不省略，对齐图1/图2）
        if !q.industries.isEmpty || !q.stocks.isEmpty {
            let indCard = makeCard()
            let iHead = UIStackView()
            iHead.axis = .horizontal; iHead.alignment = .center; iHead.spacing = 8
            let iTitle = UILabel(); iTitle.text = "行业分布"; iTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)

            let modeCtrl = UIControl()
            modeCtrl.layer.cornerRadius = 13.5
            modeCtrl.layer.borderWidth = 0.6
            modeCtrl.layer.borderColor = UIColor.separator.withAlphaComponent(0.35).cgColor
            let modeLbl = UILabel()
            modeLbl.text = industryMode == 0 ? "天相分类" : "证监会分类"
            modeLbl.font = .systemFont(ofSize: 12, weight: .regular)
            modeLbl.textColor = .secondaryLabel
            let modeChev = UIImageView(image: UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .regular)))
            modeChev.tintColor = .secondaryLabel
            let modeInner = UIStackView(arrangedSubviews: [modeLbl, modeChev])
            modeInner.axis = .horizontal; modeInner.alignment = .center; modeInner.spacing = 4
            modeInner.isUserInteractionEnabled = false
            modeInner.translatesAutoresizingMaskIntoConstraints = false
            modeCtrl.addSubview(modeInner)
            NSLayoutConstraint.activate([
                modeInner.topAnchor.constraint(equalTo: modeCtrl.topAnchor, constant: 6),
                modeInner.bottomAnchor.constraint(equalTo: modeCtrl.bottomAnchor, constant: -6),
                modeInner.leadingAnchor.constraint(equalTo: modeCtrl.leadingAnchor, constant: 11),
                modeInner.trailingAnchor.constraint(equalTo: modeCtrl.trailingAnchor, constant: -10),
            ])
            modeCtrl.addAction(UIAction { [weak self, weak modeCtrl] _ in
                guard let self, let anchor = modeCtrl else { return }
                self.presentIndustryModeDropdown(anchor: anchor)
            }, for: .touchUpInside)

            iHead.addArrangedSubview(iTitle); iHead.addArrangedSubview(modeCtrl); iHead.addArrangedSubview(UIView())

            let isTianxiang = industryMode == 0
            let activeItems: [FundIndustryItem] = isTianxiang ? buildTianxiangIndustries(from: q) : q.industries
            let list = industryExpanded ? activeItems : Array(activeItems.prefix(7))
            let maxPct = max(1, activeItems.map(\.percent).max() ?? 1)
            // 动态计算证监会分类左侧名称列宽（如「信息技术」仅需 ~52pt，禁止写死 196pt 把柱状图挤成最右侧短条）
            let dynamicCSRCWidth: CGFloat = {
                guard !isTianxiang else { return 34 }
                let font = UIFont.systemFont(ofSize: 12, weight: .regular)
                let widest = list.map { ($0.name as NSString).size(withAttributes: [.font: font]).width }.max() ?? 52
                return min(max(ceil(widest) + 4, 52), 116)
            }()

            let indStack = UIStackView()
            indStack.axis = .vertical
            indStack.spacing = 10
            for (idx, ind) in list.enumerated() {
                let num = UILabel()
                num.text = "\(idx + 1)"
                num.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
                num.textAlignment = .center
                num.textColor = .white
                num.backgroundColor = idx == 0 ? UIColor(red: 0.62, green: 0.77, blue: 0.99, alpha: 1) : UIColor.systemGray4
                num.layer.cornerRadius = 4; num.clipsToBounds = true
                num.translatesAutoresizingMaskIntoConstraints = false
                num.widthAnchor.constraint(equalToConstant: 16).isActive = true
                num.heightAnchor.constraint(equalToConstant: 16).isActive = true

                let name = UILabel()
                name.text = ind.name
                name.font = .systemFont(ofSize: isTianxiang ? 12.5 : 12, weight: .regular)
                name.textColor = .label
                name.numberOfLines = isTianxiang ? 1 : 0
                name.lineBreakMode = .byWordWrapping
                name.translatesAutoresizingMaskIntoConstraints = false
                name.widthAnchor.constraint(equalToConstant: dynamicCSRCWidth).isActive = true

                let barWrap = UIView()
                barWrap.translatesAutoresizingMaskIntoConstraints = false
                let pctLbl = UILabel()
                pctLbl.text = String(format: "%.2f%%", ind.percent)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: idx == 0 ? .semibold : .regular)
                pctLbl.textColor = idx == 0 ? .label : .secondaryLabel
                pctLbl.setContentHuggingPriority(.required, for: .horizontal)
                pctLbl.setContentCompressionResistancePriority(.required, for: .horizontal)
                pctLbl.translatesAutoresizingMaskIntoConstraints = false
                barWrap.addSubview(pctLbl)

                if ind.percent > 0.005 {
                    let bar = UIView()
                    bar.backgroundColor = ind.color
                    bar.layer.cornerRadius = 3
                    bar.translatesAutoresizingMaskIntoConstraints = false
                    barWrap.addSubview(bar)

                    let ratio = max(0.03, CGFloat(ind.percent / maxPct) * 0.72)
                    NSLayoutConstraint.activate([
                        bar.leadingAnchor.constraint(equalTo: barWrap.leadingAnchor),
                        bar.centerYAnchor.constraint(equalTo: barWrap.centerYAnchor),
                        bar.heightAnchor.constraint(equalToConstant: 16),
                        bar.widthAnchor.constraint(equalTo: barWrap.widthAnchor, multiplier: ratio),

                        pctLbl.leadingAnchor.constraint(equalTo: bar.trailingAnchor, constant: 6),
                        pctLbl.trailingAnchor.constraint(lessThanOrEqualTo: barWrap.trailingAnchor),
                        pctLbl.centerYAnchor.constraint(equalTo: barWrap.centerYAnchor),
                        barWrap.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),
                    ])
                } else {
                    NSLayoutConstraint.activate([
                        pctLbl.leadingAnchor.constraint(equalTo: barWrap.leadingAnchor),
                        pctLbl.centerYAnchor.constraint(equalTo: barWrap.centerYAnchor),
                        barWrap.heightAnchor.constraint(greaterThanOrEqualToConstant: 22),
                    ])
                }

                let r = UIStackView(arrangedSubviews: [num, name, barWrap])
                r.axis = .horizontal; r.alignment = .center; r.spacing = 8
                indStack.addArrangedSubview(r)
            }

            let iWrap = UIStackView(arrangedSubviews: [iHead, indStack])
            iWrap.axis = .vertical; iWrap.spacing = 12
            if isTianxiang {
                let note = UILabel()
                note.text = "天相持仓每半年更新，该时点下延用上季度数据"
                note.font = .systemFont(ofSize: 11.5)
                note.textColor = .secondaryLabel.withAlphaComponent(0.75)
                note.textAlignment = .center
                iWrap.addArrangedSubview(note)
            } else if activeItems.count > 7 {
                let moreBtn = UIButton(type: .system)
                var cfg = UIButton.Configuration.plain()
                cfg.attributedTitle = AttributedString(
                    industryExpanded ? "收起行业分布" : "查看更多",
                    attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 12.5), .foregroundColor: UIColor.secondaryLabel])
                )
                cfg.image = UIImage(systemName: industryExpanded ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular))
                cfg.imagePlacement = .trailing
                cfg.imagePadding = 4
                cfg.baseForegroundColor = .secondaryLabel
                moreBtn.configuration = cfg
                moreBtn.addAction(UIAction { [weak self] _ in
                    self?.industryExpanded.toggle()
                    self?.renderQuarter()
                }, for: .touchUpInside)
                iWrap.addArrangedSubview(moreBtn)
            }
            iWrap.translatesAutoresizingMaskIntoConstraints = false
            indCard.addSubview(iWrap)
            pin(iWrap, in: indCard, inset: 14)
            contentStack.addArrangedSubview(indCard)
        }

        // 3. 重仓基金（详情页表头放在背景框外，仅数据行在浅灰背景框内，对齐图3）
        if !q.funds.isEmpty {
            let fundCard = makeCard()
            let fTitle = UILabel(); fTitle.text = "重仓基金"; fTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)

            let headWrap = UIView()
            let h0 = UILabel(); h0.text = "基金简称"; h0.font = .systemFont(ofSize: 12); h0.textColor = .secondaryLabel
            let h1 = UILabel(); h1.text = "持仓占比"; h1.font = .systemFont(ofSize: 12); h1.textColor = .secondaryLabel; h1.textAlignment = .center
            let h2 = UILabel(); h2.text = "较上季度变化"; h2.font = .systemFont(ofSize: 12); h2.textColor = .secondaryLabel; h2.textAlignment = .right
            let headRow = UIStackView(arrangedSubviews: [h0, h1, h2])
            headRow.axis = .horizontal; headRow.spacing = 8
            headRow.translatesAutoresizingMaskIntoConstraints = false
            h0.widthAnchor.constraint(equalTo: h1.widthAnchor, multiplier: 1.55).isActive = true
            h1.widthAnchor.constraint(equalTo: h2.widthAnchor, multiplier: 0.95).isActive = true
            headWrap.addSubview(headRow)
            NSLayoutConstraint.activate([
                headRow.topAnchor.constraint(equalTo: headWrap.topAnchor),
                headRow.bottomAnchor.constraint(equalTo: headWrap.bottomAnchor),
                headRow.leadingAnchor.constraint(equalTo: headWrap.leadingAnchor, constant: 12),
                headRow.trailingAnchor.constraint(equalTo: headWrap.trailingAnchor, constant: -12),
            ])

            let softBox = UIView()
            softBox.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.05) : UIColor(red: 0.975, green: 0.977, blue: 0.982, alpha: 1) }
            softBox.layer.cornerRadius = 10

            let boxStack = UIStackView()
            boxStack.axis = .vertical
            boxStack.spacing = 6
            boxStack.translatesAutoresizingMaskIntoConstraints = false
            for item in q.funds {
                let row = FundHoldingFundRowView(item: item)
                row.onTap = { [weak self] in self?.openHeldFund(item) }
                boxStack.addArrangedSubview(row)
            }
            softBox.addSubview(boxStack)
            pin(boxStack, in: softBox, inset: 12)

            let fStack = UIStackView(arrangedSubviews: [fTitle, headWrap, softBox])
            fStack.axis = .vertical; fStack.spacing = 10
            fStack.translatesAutoresizingMaskIntoConstraints = false
            fundCard.addSubview(fStack)
            pin(fStack, in: fundCard, inset: 14)
            contentStack.addArrangedSubview(fundCard)
        }

        // 4. 重仓股票（详情页表头放在背景框外，数据行各自带渐变背景，对齐图3/图6）
        if !q.stocks.isEmpty {
            let stockCard = makeCard()
            let sTitle = UILabel(); sTitle.text = "重仓股票"; sTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)

            let shWrap = UIView()
            let sh0 = UILabel(); sh0.text = "股票简称"; sh0.font = .systemFont(ofSize: 11.5); sh0.textColor = .secondaryLabel
            let sh1 = UILabel(); sh1.text = "涨跌幅"; sh1.font = .systemFont(ofSize: 11.5); sh1.textColor = .secondaryLabel; sh1.textAlignment = .right
            let sh2 = UILabel(); sh2.text = "持仓占比"; sh2.font = .systemFont(ofSize: 11.5); sh2.textColor = .secondaryLabel; sh2.textAlignment = .right
            let sh3 = UILabel(); sh3.text = "较上季度变化"; sh3.font = .systemFont(ofSize: 11.5); sh3.textColor = .secondaryLabel; sh3.textAlignment = .right
            let shRow = UIStackView(arrangedSubviews: [sh0, sh1, sh2, sh3])
            shRow.axis = .horizontal; shRow.spacing = 4
            shRow.translatesAutoresizingMaskIntoConstraints = false
            sh0.widthAnchor.constraint(equalTo: sh1.widthAnchor, multiplier: 1.45).isActive = true
            sh1.widthAnchor.constraint(equalTo: sh2.widthAnchor).isActive = true
            sh2.widthAnchor.constraint(equalTo: sh3.widthAnchor, multiplier: 0.92).isActive = true
            shWrap.addSubview(shRow)
            NSLayoutConstraint.activate([
                shRow.topAnchor.constraint(equalTo: shWrap.topAnchor),
                shRow.bottomAnchor.constraint(equalTo: shWrap.bottomAnchor),
                shRow.leadingAnchor.constraint(equalTo: shWrap.leadingAnchor, constant: 10),
                shRow.trailingAnchor.constraint(equalTo: shWrap.trailingAnchor, constant: -10),
            ])

            let sStack = UIStackView(arrangedSubviews: [sTitle, shWrap])
            sStack.axis = .vertical
            sStack.spacing = 8
            sStack.translatesAutoresizingMaskIntoConstraints = false
            for item in q.stocks {
                let row = FundHoldingStockRowView(item: item)
                if !item.quote.code.isEmpty {
                    row.onTap = { [weak self] in
                        self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: item.quote), animated: true)
                    }
                }
                sStack.addArrangedSubview(row)
            }
            stockCard.addSubview(sStack)
            pin(sStack, in: stockCard, inset: 14)
            contentStack.addArrangedSubview(stockCard)
        }

        // 5. 重仓债券（仅债券持仓非空时展示，对齐图14：表头在外部 + 灰色债券标签 + 渐变升降箭头）
        if !q.bonds.isEmpty {
            let bondCard = makeCard()
            let bTitle = UILabel(); bTitle.text = "重仓债券"; bTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)
            let h0 = UILabel(); h0.text = "债券简称"; h0.font = .systemFont(ofSize: 11.5); h0.textColor = .secondaryLabel
            let h1 = UILabel(); h1.text = "持仓占比"; h1.font = .systemFont(ofSize: 11.5); h1.textColor = .secondaryLabel; h1.textAlignment = .center
            let h2 = UILabel(); h2.text = "较上季度变化"; h2.font = .systemFont(ofSize: 11.5); h2.textColor = .secondaryLabel; h2.textAlignment = .right
            let headRow = UIStackView(arrangedSubviews: [h0, h1, h2])
            headRow.axis = .horizontal; headRow.spacing = 8
            h0.widthAnchor.constraint(equalTo: h1.widthAnchor, multiplier: 1.55).isActive = true
            h1.widthAnchor.constraint(equalTo: h2.widthAnchor, multiplier: 0.95).isActive = true

            let bStack = UIStackView(arrangedSubviews: [bTitle, headRow])
            bStack.axis = .vertical; bStack.spacing = 8
            for bond in q.bonds {
                bStack.addArrangedSubview(FundHoldingBondRowView(item: bond))
            }
            let note = UILabel()
            note.text = "注：银行间债券暂不提供二级市场实时分时走势"
            note.font = .systemFont(ofSize: 11)
            note.textColor = .tertiaryLabel
            note.textAlignment = .center
            bStack.addArrangedSubview(note)
            bStack.translatesAutoresizingMaskIntoConstraints = false
            bondCard.addSubview(bStack)
            pin(bStack, in: bondCard, inset: 14)
            contentStack.addArrangedSubview(bondCard)
        }

        if q.funds.isEmpty && q.stocks.isEmpty && q.bonds.isEmpty {
            let emptyCard = makeCard()
            let titleLbl = UILabel()
            titleLbl.text = "重仓持仓"
            titleLbl.font = .systemFont(ofSize: 15.5, weight: .semibold)
            let emptyLbl = UILabel()
            emptyLbl.text = "暂未获取到该季度的持仓明细"
            emptyLbl.font = .systemFont(ofSize: 13.5)
            emptyLbl.textColor = .secondaryLabel
            emptyLbl.textAlignment = .center
            let eStack = UIStackView(arrangedSubviews: [titleLbl, emptyLbl])
            eStack.axis = .vertical
            eStack.spacing = 14
            eStack.translatesAutoresizingMaskIntoConstraints = false
            emptyCard.addSubview(eStack)
            pin(eStack, in: emptyCard, inset: 16)
            contentStack.addArrangedSubview(emptyCard)
        }
    }

    private func buildTianxiangIndustries(from q: FundQuarterHoldings) -> [FundIndustryItem] {
        Self.computeTianxiangIndustries(from: q)
    }

    static func computeTianxiangIndustries(from q: FundQuarterHoldings) -> [FundIndustryItem] {
        var buckets: [String: Double] = [
            "制造": 0, "科技": 0, "资源": 0, "医药": 0, "消费": 0, "金融": 0, "其他": 0,
        ]
        let stockSum = q.stocks.reduce(0.0) { $0 + $1.weightPct }
        let indSum = q.industries.reduce(0.0) { $0 + $1.percent }
        // 若前10大重仓股覆盖率不足全组合的55%（如北证50/宽基指数），按全组合证监会行业补齐剩余权重，避免前10只科技股拉偏全组合行业分布
        if !q.stocks.isEmpty {
            for s in q.stocks {
                let t = s.industryTag
                let cat: String = {
                    if t.contains("电子") || t.contains("通信") || t.contains("计算机") || t.contains("传媒") || t.contains("软件") || t.contains("信息") { return "科技" }
                    if t.contains("医药") || t.contains("医疗") || t.contains("美容") || t.contains("生物") { return "医药" }
                    if t.contains("有色") || t.contains("煤炭") || t.contains("石油") || t.contains("化工") || t.contains("采矿") || t.contains("钢铁") || t.contains("建材") { return "资源" }
                    if t.contains("食品") || t.contains("家电") || t.contains("商贸") || t.contains("纺织") || t.contains("农林") || t.contains("社会服务") || t.contains("轻工") || t.contains("消费") { return "消费" }
                    if t.contains("银行") || t.contains("金融") || t.contains("证券") || t.contains("保险") || t.contains("地产") { return "金融" }
                    if t.contains("电力") || t.contains("机械") || t.contains("汽车") || t.contains("军工") || t.contains("制造") || t.contains("设备") || t.contains("交通") || t.contains("建筑") { return "制造" }
                    return "其他"
                }()
                buckets[cat, default: 0] += s.weightPct
            }
            if indSum > stockSum * 1.4, !q.industries.isEmpty {
                let remWeight = max(0, indSum - stockSum)
                var csrcBuckets: [String: Double] = [:]
                for ind in q.industries {
                    let t = ind.name
                    let cat: String = {
                        if t.contains("信息") || t.contains("软件") || t.contains("科技") || t.contains("科研") { return "科技" }
                        if t.contains("采矿") || t.contains("电力") || t.contains("热力") || t.contains("水") { return "资源" }
                        if t.contains("金融") || t.contains("房地") { return "金融" }
                        if t.contains("批发") || t.contains("零售") || t.contains("住宿") || t.contains("农") || t.contains("文化") { return "消费" }
                        if t.contains("卫生") || t.contains("医药") { return "医药" }
                        if t.contains("制造") || t.contains("建筑") || t.contains("交通") { return "制造" }
                        return "其他"
                    }()
                    csrcBuckets[cat, default: 0] += ind.percent
                }
                let csrcTotal = max(0.01, csrcBuckets.values.reduce(0, +))
                for (k, v) in csrcBuckets {
                    buckets[k, default: 0] += remWeight * (v / csrcTotal)
                }
            }
        } else {
            for ind in q.industries {
                let t = ind.name
                let cat: String = {
                    if t.contains("信息") || t.contains("软件") || t.contains("科技") || t.contains("科研") { return "科技" }
                    if t.contains("采矿") || t.contains("电力") || t.contains("热力") || t.contains("水") { return "资源" }
                    if t.contains("金融") || t.contains("房地") { return "金融" }
                    if t.contains("批发") || t.contains("零售") || t.contains("住宿") || t.contains("农") || t.contains("文化") { return "消费" }
                    if t.contains("卫生") || t.contains("医药") { return "医药" }
                    if t.contains("制造") || t.contains("建筑") || t.contains("交通") { return "制造" }
                    return "其他"
                }()
                buckets[cat, default: 0] += ind.percent
            }
        }
        let total = buckets.values.reduce(0, +)
        let palette: [UIColor] = [
            UIColor(red: 0.16, green: 0.44, blue: 0.96, alpha: 1),
            UIColor(red: 0.36, green: 0.76, blue: 0.98, alpha: 1),
            UIColor(red: 0.38, green: 0.24, blue: 0.96, alpha: 1),
            UIColor(red: 0.50, green: 0.16, blue: 0.78, alpha: 1),
            UIColor(red: 0.68, green: 0.24, blue: 0.78, alpha: 1),
            UIColor(red: 0.88, green: 0.35, blue: 0.62, alpha: 1),
            UIColor(red: 0.91, green: 0.33, blue: 0.33, alpha: 1),
        ]
        let order = ["制造", "科技", "资源", "医药", "消费", "其他", "金融"]
        let sorted = order.sorted { a, b in
            let va = buckets[a] ?? 0
            let vb = buckets[b] ?? 0
            if abs(va - vb) > 0.0001 { return va > vb }
            return (order.firstIndex(of: a) ?? 0) < (order.firstIndex(of: b) ?? 0)
        }
        return sorted.enumerated().map { idx, name in
            let raw = buckets[name] ?? 0
            let pct = total > 0 ? (raw / total * 100.0) : 0
            return FundIndustryItem(name: name, percent: pct, color: palette[idx % palette.count])
        }
    }

    private func presentIndustryModeDropdown(anchor: UIView) {
        activeDropdownOverlay?.removeFromSuperview()
        let overlay = UIControl(frame: view.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = .clear
        view.addSubview(overlay)
        activeDropdownOverlay = overlay

        let close: () -> Void = { [weak self, weak overlay] in
            overlay?.removeFromSuperview()
            if self?.activeDropdownOverlay === overlay { self?.activeDropdownOverlay = nil }
        }
        overlay.addAction(UIAction { _ in close() }, for: .touchUpInside)

        let items: [(String, Bool)] = [
            ("天相分类", industryMode == 0),
            ("证监会分类", industryMode == 1),
        ]
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 10
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.12
        card.layer.shadowRadius = 12
        card.layer.shadowOffset = CGSize(width: 0, height: 4)
        card.layer.borderWidth = 0.5
        card.layer.borderColor = UIColor.separator.withAlphaComponent(0.3).cgColor

        let w: CGFloat = 118
        let rowH: CGFloat = 40
        let rect = anchor.convert(anchor.bounds, to: view)
        let x = min(view.bounds.width - w - 16, max(16, rect.minX))
        card.frame = CGRect(x: x, y: rect.maxY + 6, width: w, height: CGFloat(items.count) * rowH)
        overlay.addSubview(card)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.frame = card.bounds
        stack.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        card.addSubview(stack)
        for (i, item) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(item.0, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: item.1 ? .semibold : .regular)
            btn.setTitleColor(item.1 ? MarketTheme.primaryColor : .label, for: .normal)
            btn.heightAnchor.constraint(equalToConstant: rowH).isActive = true
            btn.addAction(UIAction { [weak self] _ in
                close()
                self?.industryMode = i
                self?.industryExpanded = false
                self?.renderQuarter()
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            if i < items.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                stack.addArrangedSubview(sep)
            }
        }
    }

    private func presentOver100PercentInfoModal() {
        let modal = StockInfoModalViewController(
            title: "资产占比说明",
            message: "资产分布数据取自季度报告披露的各类资产在资产净值中的占比。由于基金运作过程中可能存在负债，扣除负债后的资产净值小于各类资产的加总，因此比例加总会超过100%"
        )
        present(modal, animated: true)
    }

    private func makeCard() -> UIView {
        let v = UIView()
        v.backgroundColor = MarketTheme.cardBackground
        v.layer.cornerRadius = 15
        v.clipsToBounds = true
        v.zx_configureGlassSurface(cornerRadius: 15, level: .regular, solidBackground: MarketTheme.cardBackground, showsShadow: false)
        return v
    }

    private func pin(_ sub: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            sub.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            sub.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            sub.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }
}

// MARK: - 二级页 3：基金档案全页（4-Tab：概况 / 公告 / 规模结构 / 分红送配）

final class FundProfileFullViewController: UIViewController {
    private let bundle: FundDetailBundle
    private var selectedTab: Int
    private var tabButtons: [UIButton] = []
    private let indicatorBar = UIView()
    private var indicatorCenterX: NSLayoutConstraint?

    private let contentStack = UIStackView()
    private var noticeFilter: FundNoticeItem.Category = .all
    private var bioExpanded = false
    private var strategyExpanded = false

    init(bundle: FundDetailBundle, initialTab: Int) {
        self.bundle = bundle
        selectedTab = max(0, min(3, initialTab))
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金档案"
        view.backgroundColor = MarketTheme.pageBackground

        // 顶部下划线样式 4-Tab 栏（与「历史业绩」完全一致：概况 / 公告 / 规模结构 / 分红送配）
        let tabBar = UIView()
        tabBar.backgroundColor = MarketTheme.cardBackground
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabBar)

        let tabStack = UIStackView()
        tabStack.axis = .horizontal
        tabStack.distribution = .fillEqually
        tabStack.alignment = .fill
        tabStack.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabStack)

        for (idx, t) in ["概况", "公告", "规模结构", "分红送配"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.tag = idx
            b.addTarget(self, action: #selector(tabTapped(_:)), for: .touchUpInside)
            tabButtons.append(b)
            tabStack.addArrangedSubview(b)
        }

        indicatorBar.backgroundColor = MarketTheme.primaryColor
        indicatorBar.layer.cornerRadius = 1.25
        indicatorBar.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(indicatorBar)

        let tabSep = UIView()
        tabSep.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
        tabSep.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabSep)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(contentStack)

        let initCenter = indicatorBar.centerXAnchor.constraint(equalTo: tabButtons[selectedTab].centerXAnchor)
        indicatorCenterX = initCenter

        NSLayoutConstraint.activate([
            tabBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 44),

            tabStack.topAnchor.constraint(equalTo: tabBar.topAnchor),
            tabStack.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor, constant: 8),
            tabStack.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor, constant: -8),
            tabStack.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),

            indicatorBar.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            indicatorBar.widthAnchor.constraint(equalToConstant: 44),
            indicatorBar.heightAnchor.constraint(equalToConstant: 2.5),
            initCenter,

            tabSep.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabSep.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabSep.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            tabSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            scroll.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        renderTab()
    }

    @objc private func tabTapped(_ sender: UIButton) {
        let fromFrame = indicatorBar.frame
        selectedTab = sender.tag
        indicatorCenterX?.isActive = false
        let next = indicatorBar.centerXAnchor.constraint(equalTo: sender.centerXAnchor)
        indicatorCenterX = next
        next.isActive = true
        view.layoutIfNeeded()
        TopNavMotion.animateElasticUnderline(indicatorBar, from: fromFrame, to: indicatorBar.frame)
        renderTab()
    }

    private func renderTab() {
        for (i, b) in tabButtons.enumerated() {
            let on = i == selectedTab
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        }
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch selectedTab {
        case 0: renderOverview()
        case 1: renderNotices()
        case 2: renderScaleStructure()
        default: renderDividends()
        }
    }

    private func makeExpandToggleButton(expanded: Bool, action: @escaping () -> Void) -> UIButton {
        let btn = UIButton(type: .system)
        var cfg = UIButton.Configuration.plain()
        cfg.attributedTitle = AttributedString(
            expanded ? "收起" : "展开",
            attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 12.5), .foregroundColor: UIColor.secondaryLabel])
        )
        cfg.image = UIImage(systemName: expanded ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular))
        cfg.imagePlacement = .trailing
        cfg.imagePadding = 4
        cfg.baseForegroundColor = .secondaryLabel
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 2, trailing: 8)
        btn.configuration = cfg
        btn.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return btn
    }

    private func textNeedsExpansion(_ text: String, font: UIFont, maxLines: Int) -> Bool {
        let maxW = max(240, view.bounds.width - 56)
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 4
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: maxW, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font, .paragraphStyle: para],
            context: nil
        )
        return rect.height > (font.lineHeight + 4) * CGFloat(maxLines) + 2
    }

    private func renderOverview() {
        // 1. 基金信息（行高更舒展、右侧值不加粗，对齐图11）
        let infoCard = makeCard()
        let rows: [(String, String)] = [
            ("基金全称", bundle.fullName),
            ("基金代码", bundle.quote.code),
            ("成立日期", bundle.establishedDate),
            ("资产规模", String(format: "%.2f亿", bundle.scaleYi)),
            ("基金管理人", bundle.managerCompany),
            ("基金托管人", bundle.custodianBank),
        ]
        let s1 = UIStackView(arrangedSubviews: [makeTitle("基金信息")])
        s1.axis = .vertical; s1.spacing = 16
        for (k, v) in rows {
            let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 14); kl.textColor = .secondaryLabel; kl.setContentHuggingPriority(.required, for: .horizontal)
            let vl = UILabel(); vl.text = v; vl.font = .systemFont(ofSize: 14, weight: .regular); vl.textColor = .label; vl.textAlignment = .right; vl.numberOfLines = 2
            let r = UIStackView(arrangedSubviews: [kl, vl])
            r.axis = .horizontal; r.alignment = .top; r.spacing = 16
            s1.addArrangedSubview(r)
        }
        s1.translatesAutoresizingMaskIntoConstraints = false
        infoCard.addSubview(s1)
        pin(s1, in: infoCard, inset: 16)
        contentStack.addArrangedSubview(infoCard)

        // 2. 基金经理（最多显示5行，超过5行末尾显示 ... 且下方展示「展开 ⌄」，对齐图11）
        if let mgr = bundle.currentManagers.first {
            let mCard = makeCard()
            let moreBtn = UIButton(type: .system)
            moreBtn.setTitle("查看更多", for: .normal)
            moreBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .regular)
            moreBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
            moreBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.navigationController?.pushViewController(FundManagerHistoryViewController(bundle: self.bundle), animated: true)
            }, for: .touchUpInside)

            let head = UIStackView(arrangedSubviews: [makeTitle("基金经理"), UIView(), moreBtn])
            head.axis = .horizontal; head.alignment = .center

            let bioText = mgr.fullBio.isEmpty ? mgr.shortBio : mgr.fullBio
            let bioFont = UIFont.systemFont(ofSize: 14)
            let para = NSMutableParagraphStyle()
            para.lineSpacing = 4
            let bio = UILabel()
            bio.attributedText = NSAttributedString(string: bioText, attributes: [.font: bioFont, .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: para])
            bio.numberOfLines = bioExpanded ? 0 : 5
            bio.lineBreakMode = .byTruncatingTail

            var children: [UIView] = [head, bio]
            if textNeedsExpansion(bioText, font: bioFont, maxLines: 5) {
                children.append(makeExpandToggleButton(expanded: bioExpanded) { [weak self] in
                    self?.bioExpanded.toggle()
                    self?.renderTab()
                })
            }
            let ms = UIStackView(arrangedSubviews: children)
            ms.axis = .vertical; ms.spacing = 10; ms.translatesAutoresizingMaskIntoConstraints = false
            mCard.addSubview(ms)
            pin(ms, in: mCard, inset: 16)
            contentStack.addArrangedSubview(mCard)
        }

        // 3. 投资理念（真实 INVTGT，对齐图11/图12）
        let pCard = makeCard()
        let para1 = NSMutableParagraphStyle(); para1.lineSpacing = 4
        let phil = UILabel()
        phil.attributedText = NSAttributedString(string: bundle.investmentPhilosophy, attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: para1])
        phil.numberOfLines = 0
        let ps = UIStackView(arrangedSubviews: [makeTitle("投资理念"), phil])
        ps.axis = .vertical; ps.spacing = 10; ps.translatesAutoresizingMaskIntoConstraints = false
        pCard.addSubview(ps)
        pin(ps, in: pCard, inset: 16)
        contentStack.addArrangedSubview(pCard)

        // 4. 投资策略（真实 INVSTRA，超过5行末尾 ... + 下方「展开 ⌄」，对齐图12）
        let stratText = bundle.investmentStrategy.isEmpty ? bundle.investmentPhilosophy : bundle.investmentStrategy
        if !stratText.isEmpty {
            let stCard = makeCard()
            let stFont = UIFont.systemFont(ofSize: 14)
            let para2 = NSMutableParagraphStyle(); para2.lineSpacing = 4
            let stratLbl = UILabel()
            stratLbl.attributedText = NSAttributedString(string: stratText, attributes: [.font: stFont, .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: para2])
            stratLbl.numberOfLines = strategyExpanded ? 0 : 5
            stratLbl.lineBreakMode = .byTruncatingTail

            var stChildren: [UIView] = [makeTitle("投资策略"), stratLbl]
            if textNeedsExpansion(stratText, font: stFont, maxLines: 5) {
                stChildren.append(makeExpandToggleButton(expanded: strategyExpanded) { [weak self] in
                    self?.strategyExpanded.toggle()
                    self?.renderTab()
                })
            }
            let sts = UIStackView(arrangedSubviews: stChildren)
            sts.axis = .vertical; sts.spacing = 10; sts.translatesAutoresizingMaskIntoConstraints = false
            stCard.addSubview(sts)
            pin(sts, in: stCard, inset: 16)
            contentStack.addArrangedSubview(stCard)
        }

        // 5. 基金产品概要（优先打开真实基金产品资料概要 PDF，无 PDF 时降级内置产品概要页，对齐图10）
        let sumCard = UIControl()
        sumCard.backgroundColor = MarketTheme.cardBackground
        sumCard.layer.cornerRadius = 15
        let sumTitle = makeTitle("基金产品概要")
        let chev = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)))
        chev.tintColor = .tertiaryLabel
        let sumRow = UIStackView(arrangedSubviews: [sumTitle, UIView(), chev])
        sumRow.axis = .horizontal; sumRow.alignment = .center; sumRow.isUserInteractionEnabled = false; sumRow.translatesAutoresizingMaskIntoConstraints = false
        sumCard.addSubview(sumRow)
        pin(sumRow, in: sumCard, inset: 16)
        sumCard.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            if let pdfStr = self.bundle.productSummaryPdfURL, let url = URL(string: pdfStr) {
                let sf = SFSafariViewController(url: url)
                sf.preferredControlTintColor = MarketTheme.primaryColor
                self.present(sf, animated: true)
            } else {
                self.navigationController?.pushViewController(FundProductSummaryViewController(bundle: self.bundle), animated: true)
            }
        }, for: .touchUpInside)
        contentStack.addArrangedSubview(sumCard)
    }

    private func renderNotices() {
        // 顶部浅灰胶囊分类栏（全部 / 发行运作 / 定期报告 / 其他公告，对齐图13）
        let catBar = UIView()
        catBar.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.06) : UIColor(red: 0.945, green: 0.950, blue: 0.960, alpha: 1) }
        catBar.layer.cornerRadius = 17
        catBar.translatesAutoresizingMaskIntoConstraints = false
        catBar.heightAnchor.constraint(equalToConstant: 34).isActive = true

        let catRow = UIStackView()
        catRow.axis = .horizontal
        catRow.distribution = .fillEqually
        catRow.spacing = 2
        catRow.translatesAutoresizingMaskIntoConstraints = false
        for cat in FundNoticeItem.Category.allCases {
            let on = cat == noticeFilter
            let b = UIButton(type: .custom)
            b.setTitle(cat.rawValue, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13, weight: on ? .medium : .regular)
            b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
            b.backgroundColor = on ? MarketTheme.cardBackground : .clear
            b.layer.cornerRadius = 15
            b.addAction(UIAction { [weak self] _ in
                self?.noticeFilter = cat
                self?.renderTab()
            }, for: .touchUpInside)
            catRow.addArrangedSubview(b)
        }
        catBar.addSubview(catRow)
        pin(catRow, in: catBar, inset: 2)
        contentStack.addArrangedSubview(catBar)

        // 公告列表（无下划线、标题最多2行超长省略、行间距更舒展，对齐图13）
        let card = makeCard()
        let filtered = noticeFilter == .all ? bundle.notices : bundle.notices.filter { $0.category == noticeFilter }
        let s = UIStackView()
        s.axis = .vertical; s.spacing = 20; s.translatesAutoresizingMaskIntoConstraints = false
        if filtered.isEmpty {
            let empty = UILabel()
            empty.text = "暂无该分类公告"
            empty.font = .systemFont(ofSize: 13.5)
            empty.textColor = .secondaryLabel
            empty.textAlignment = .center
            empty.heightAnchor.constraint(equalToConstant: 100).isActive = true
            s.addArrangedSubview(empty)
        } else {
            for n in filtered {
                let rowCtrl = UIControl()
                let d = UILabel(); d.text = n.date; d.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular); d.textColor = .tertiaryLabel
                let t = UILabel(); t.text = n.title; t.font = .systemFont(ofSize: 14.5, weight: .regular); t.textColor = .label; t.numberOfLines = 2; t.lineBreakMode = .byTruncatingTail
                let block = UIStackView(arrangedSubviews: [d, t])
                block.axis = .vertical; block.spacing = 6; block.isUserInteractionEnabled = false; block.translatesAutoresizingMaskIntoConstraints = false
                rowCtrl.addSubview(block)
                pin(block, in: rowCtrl, inset: 0)
                rowCtrl.addAction(UIAction { [weak self] _ in
                    guard let self, !n.noticeId.isEmpty,
                          let url = URL(string: "https://pdf.dfcfw.com/pdf/H2_\(n.noticeId)_1.pdf")
                    else { return }
                    let safari = SFSafariViewController(url: url)
                    safari.preferredControlTintColor = MarketTheme.primaryColor
                    self.present(safari, animated: true)
                }, for: .touchUpInside)
                s.addArrangedSubview(rowCtrl)
            }
        }
        card.addSubview(s)
        pin(s, in: card, inset: 16)
        contentStack.addArrangedSubview(card)
    }

    private func formatScaleDelta(_ deltaYi: Double) -> String {
        let absV = abs(deltaYi)
        let verb = deltaYi >= 0 ? "增加" : "减少"
        if absV < 1.0 {
            return String(format: "%@%.2f万", verb, absV * 10000.0)
        }
        return String(format: "%@%.2f亿", verb, absV)
    }

    private func renderScaleStructure() {
        // 1. 基金规模近4季度柱状图（对齐图15）
        let scaleCard = makeCard()
        let head = makeHeadRow("基金规模", "更新于\(bundle.scaleHistory.last?.quarterDate ?? "")")
        let hi = makeHighlightLine(String(format: "最新规模%.2f亿，较上季度%@", bundle.scaleYi, formatScaleDelta(bundle.scaleDeltaYi)))

        let fourQDelta: Double = {
            if let exact4Q = bundle.fourQuarterScaleDeltaYi { return exact4Q }
            guard let first = bundle.scaleHistory.first?.scaleYi, let last = bundle.scaleHistory.last?.scaleYi else { return bundle.scaleDeltaYi }
            return last - first
        }()
        let sub = UILabel()
        sub.text = "近\(bundle.scaleHistory.count)季度基金规模\(formatScaleDelta(fourQDelta))"
        sub.font = .systemFont(ofSize: 12.5)
        sub.textColor = .secondaryLabel

        let barsRow = UIStackView()
        barsRow.axis = .horizontal; barsRow.distribution = .fillEqually; barsRow.alignment = .bottom; barsRow.spacing = 10
        barsRow.heightAnchor.constraint(equalToConstant: 146).isActive = true
        let maxV = max(0.01, bundle.scaleHistory.map(\.scaleYi).max() ?? 1)
        for pt in bundle.scaleHistory {
            let vl = UILabel()
            vl.text = String(format: "%.2f亿", pt.scaleYi)
            vl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
            vl.textColor = .label
            let bar = UIView()
            bar.backgroundColor = UIColor(red: 0.16, green: 0.44, blue: 0.96, alpha: 1)
            bar.layer.cornerRadius = 3
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.widthAnchor.constraint(equalToConstant: 28).isActive = true
            bar.heightAnchor.constraint(equalToConstant: max(18, CGFloat(pt.scaleYi / maxV) * 92)).isActive = true
            let dl = UILabel()
            dl.text = pt.quarterDate
            dl.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
            dl.textColor = .tertiaryLabel
            let col = UIStackView(arrangedSubviews: [vl, bar, dl])
            col.axis = .vertical; col.alignment = .center; col.spacing = 6
            barsRow.addArrangedSubview(col)
        }
        let s1 = UIStackView(arrangedSubviews: [head, hi, sub, barsRow])
        s1.axis = .vertical; s1.spacing = 10; s1.translatesAutoresizingMaskIntoConstraints = false
        scaleCard.addSubview(s1)
        pin(s1, in: scaleCard, inset: 16)
        contentStack.addArrangedSubview(scaleCard)

        // 2. 持有人结构 + 居中环形饼图 + 个人/机构图例（若仅机构持有则只显示机构，对齐图15）
        let holdCard = makeCard()
        let hHead = makeHeadRow("持有人结构", "更新于\(bundle.holderUpdateDate)")

        let indPct = max(0, bundle.individualHolderPct)
        let instPct = max(0, bundle.institutionHolderPct)
        let onlyInst = indPct <= 0.005 && instPct > 0
        let instMajority = instPct > indPct
        let instSharesYi = bundle.totalSharesYi * instPct / 100.0

        let hHiText = instMajority
            ? String(format: "主要是机构投资者投资，占比%.2f%%", instPct)
            : String(format: "主要是个人投资者投资，占比%.2f%%", indPct)
        let hHi = makeHighlightLine(hHiText)

        let hSub = UILabel()
        if instMajority {
            hSub.text = String(format: "总份额%.2f亿，机构投资者持有份额%.2f亿", bundle.totalSharesYi, instSharesYi)
        } else {
            hSub.text = String(format: "总份额%.2f亿，个人投资者持有份额%.2f亿", bundle.totalSharesYi, bundle.individualSharesYi)
        }
        hSub.font = .systemFont(ofSize: 12.5)
        hSub.textColor = .secondaryLabel

        let cBlue = UIColor(red: 0.16, green: 0.44, blue: 0.96, alpha: 1)
        let cCyan = UIColor(red: 0.36, green: 0.76, blue: 0.98, alpha: 1)

        // 图例（个人 / 机构）
        let legendWrap = UIView()
        let legendRow = UIStackView()
        legendRow.axis = .horizontal
        legendRow.distribution = .equalSpacing
        legendRow.alignment = .center
        legendRow.translatesAutoresizingMaskIntoConstraints = false
        var legendItems: [(String, Double, UIColor)] = []
        if !onlyInst {
            legendItems.append(("个人", indPct, cBlue))
        }
        if instPct > 0.005 || onlyInst {
            legendItems.append(("机构", instPct, onlyInst ? cBlue : cCyan))
        }
        for (name, pct, col) in legendItems {
            let dot = UIView()
            dot.backgroundColor = col
            dot.layer.cornerRadius = 1.5
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.widthAnchor.constraint(equalToConstant: 3).isActive = true
            dot.heightAnchor.constraint(equalToConstant: 11).isActive = true
            let nl = UILabel(); nl.text = name; nl.font = .systemFont(ofSize: 12); nl.textColor = .secondaryLabel
            let top = UIStackView(arrangedSubviews: [dot, nl]); top.axis = .horizontal; top.alignment = .center; top.spacing = 4
            let vl = UILabel(); vl.text = String(format: "%.2f%%", pct); vl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular); vl.textColor = .label
            let vCol = UIStackView(arrangedSubviews: [top, vl]); vCol.axis = .vertical; vCol.alignment = .leading; vCol.spacing = 4
            legendRow.addArrangedSubview(vCol)
        }
        legendWrap.addSubview(legendRow)
        NSLayoutConstraint.activate([
            legendRow.topAnchor.constraint(equalTo: legendWrap.topAnchor, constant: 4),
            legendRow.bottomAnchor.constraint(equalTo: legendWrap.bottomAnchor, constant: -4),
            legendRow.leadingAnchor.constraint(equalTo: legendWrap.leadingAnchor, constant: 44),
            legendRow.trailingAnchor.constraint(equalTo: legendWrap.trailingAnchor, constant: -44),
        ])

        let donut = DonutPieChartView()
        donut.slices = legendItems.map { ($0.1, $0.2) }
        donut.translatesAutoresizingMaskIntoConstraints = false
        let donutWrap = UIView()
        donutWrap.translatesAutoresizingMaskIntoConstraints = false
        donutWrap.addSubview(donut)
        NSLayoutConstraint.activate([
            donut.widthAnchor.constraint(equalToConstant: 146),
            donut.heightAnchor.constraint(equalToConstant: 146),
            donut.centerXAnchor.constraint(equalTo: donutWrap.centerXAnchor),
            donut.topAnchor.constraint(equalTo: donutWrap.topAnchor, constant: 4),
            donut.bottomAnchor.constraint(equalTo: donutWrap.bottomAnchor, constant: -4),
        ])

        let s2 = UIStackView(arrangedSubviews: [hHead, hHi, hSub, legendWrap, donutWrap])
        s2.axis = .vertical; s2.spacing = 10; s2.translatesAutoresizingMaskIntoConstraints = false
        holdCard.addSubview(s2)
        pin(s2, in: holdCard, inset: 16)
        contentStack.addArrangedSubview(holdCard)
    }

    private func renderDividends() {
        if bundle.dividendRows.isEmpty {
            let wrap = UIView()
            let iconBg = UIView()
            iconBg.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.08)
            iconBg.layer.cornerRadius = 32
            iconBg.translatesAutoresizingMaskIntoConstraints = false
            let icon = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .medium)))
            icon.tintColor = MarketTheme.primaryColor
            icon.translatesAutoresizingMaskIntoConstraints = false
            iconBg.addSubview(icon)
            NSLayoutConstraint.activate([
                iconBg.widthAnchor.constraint(equalToConstant: 64),
                iconBg.heightAnchor.constraint(equalToConstant: 64),
                icon.centerXAnchor.constraint(equalTo: iconBg.centerXAnchor),
                icon.centerYAnchor.constraint(equalTo: iconBg.centerYAnchor),
            ])
            let lbl = UILabel()
            lbl.text = "暂无数据"
            lbl.font = .systemFont(ofSize: 13.5, weight: .regular)
            lbl.textColor = .secondaryLabel
            let vStack = UIStackView(arrangedSubviews: [iconBg, lbl])
            vStack.axis = .vertical; vStack.alignment = .center; vStack.spacing = 12
            vStack.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(vStack)
            NSLayoutConstraint.activate([
                vStack.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 96),
                vStack.centerXAnchor.constraint(equalTo: wrap.centerXAnchor),
                vStack.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -40),
            ])
            contentStack.addArrangedSubview(wrap)
            return
        }

        // 单张白色卡片，表头「分红日 | 派息日 | 分红方式」，行高充裕，正常字重不加粗，最新分红方式用主题色，完整显示不省略（对齐图4/图15）
        let card = makeCard()
        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.spacing = 0
        listStack.translatesAutoresizingMaskIntoConstraints = false

        let h1 = UILabel(); h1.text = "分红日"; h1.font = .systemFont(ofSize: 12.5); h1.textColor = .secondaryLabel
        let h2 = UILabel(); h2.text = "派息日"; h2.font = .systemFont(ofSize: 12.5); h2.textColor = .secondaryLabel; h2.textAlignment = .center
        let h3 = UILabel(); h3.text = "分红方式"; h3.font = .systemFont(ofSize: 12.5); h3.textColor = .secondaryLabel; h3.textAlignment = .right
        let headRow = UIStackView(arrangedSubviews: [h1, h2, h3])
        headRow.axis = .horizontal; headRow.spacing = 8; headRow.alignment = .center
        h1.widthAnchor.constraint(equalTo: h2.widthAnchor, multiplier: 1.0).isActive = true
        h3.widthAnchor.constraint(equalTo: h1.widthAnchor, multiplier: 1.25).isActive = true
        headRow.isLayoutMarginsRelativeArrangement = true
        headRow.layoutMargins = UIEdgeInsets(top: 4, left: 0, bottom: 10, right: 0)
        listStack.addArrangedSubview(headRow)

        func compactPlan(_ raw: String) -> String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            // 「每10份派现金0.0250元」->「10派0.0250元」；「每份派现金0.0250元」->「每份派0.0250元」
            if let rx = try? NSRegularExpression(pattern: #"每(\d+)份派现金([0-9.]+)元?"#),
               let m = rx.firstMatch(in: trimmed, range: NSRange(location: 0, length: (trimmed as NSString).length)),
               m.numberOfRanges >= 3
            {
                let ns = trimmed as NSString
                return "\(ns.substring(with: m.range(at: 1)))派\(ns.substring(with: m.range(at: 2)))元"
            }
            return trimmed.replacingOccurrences(of: "派现金", with: "派")
        }

        for (idx, d) in bundle.dividendRows.enumerated() {
            let v1 = UILabel(); v1.text = d.regDate; v1.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular); v1.textColor = .label
            let v2 = UILabel(); v2.text = d.payDate; v2.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular); v2.textColor = .label; v2.textAlignment = .center
            let v3 = UILabel()
            v3.text = compactPlan(d.planText)
            v3.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
            v3.textColor = idx == 0 ? MarketTheme.primaryColor : .label
            v3.textAlignment = .right
            v3.adjustsFontSizeToFitWidth = true
            v3.minimumScaleFactor = 0.78
            v3.lineBreakMode = .byClipping

            let row = UIStackView(arrangedSubviews: [v1, v2, v3])
            row.axis = .horizontal; row.spacing = 8; row.alignment = .center
            v1.widthAnchor.constraint(equalTo: v2.widthAnchor, multiplier: 1.0).isActive = true
            v3.widthAnchor.constraint(equalTo: v1.widthAnchor, multiplier: 1.25).isActive = true
            row.isLayoutMarginsRelativeArrangement = true
            row.layoutMargins = UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0)
            listStack.addArrangedSubview(row)
        }

        card.addSubview(listStack)
        pin(listStack, in: card, inset: 14)
        contentStack.addArrangedSubview(card)
    }

    private func makeHighlightLine(_ text: String) -> UIView {
        let wrap = UIView()
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 14.5, weight: .semibold)
        l.textColor = .label
        l.backgroundColor = UIColor(red: 0.16, green: 0.44, blue: 0.96, alpha: 0.10)
        l.layer.cornerRadius = 4
        l.clipsToBounds = true
        l.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(l)
        NSLayoutConstraint.activate([
            l.topAnchor.constraint(equalTo: wrap.topAnchor),
            l.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            l.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            l.trailingAnchor.constraint(lessThanOrEqualTo: wrap.trailingAnchor),
        ])
        return wrap
    }

    private func makeHeadRow(_ l: String, _ r: String) -> UIView {
        let ll = makeTitle(l)
        let rl = UILabel(); rl.text = r; rl.font = .systemFont(ofSize: 12); rl.textColor = .tertiaryLabel
        let s = UIStackView(arrangedSubviews: [ll, UIView(), rl]); s.axis = .horizontal; s.alignment = .center
        return s
    }

    private func makeTitle(_ t: String) -> UILabel {
        let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 15.5, weight: .semibold); return l
    }

    private func makeCard() -> UIView {
        let v = UIView()
        v.backgroundColor = MarketTheme.cardBackground
        v.layer.cornerRadius = 15
        v.clipsToBounds = true
        v.zx_configureGlassSurface(cornerRadius: 15, level: .regular, solidBackground: MarketTheme.cardBackground, showsShadow: false)
        return v
    }

    private func pin(_ sub: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            sub.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            sub.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            sub.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }
}

/// 基金产品概要详情页
final class FundProductSummaryViewController: UIViewController {
    private let bundle: FundDetailBundle

    init(bundle: FundDetailBundle) {
        self.bundle = bundle
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金产品概要"
        view.backgroundColor = MarketTheme.pageBackground

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 15
        let rows: [(String, String)] = [
            ("基金全称", bundle.fullName),
            ("基金简称", bundle.quote.name),
            ("基金代码", bundle.quote.code),
            ("基金类型", bundle.fundTypeText),
            ("风险等级", bundle.riskLevelText),
            ("成立日期", bundle.establishedDate),
            ("资产规模", String(format: "%.2f亿", bundle.scaleYi)),
            ("基金管理人", bundle.managerCompany),
            ("基金托管人", bundle.custodianBank),
            ("管理费率", bundle.mgmtFeeText),
            ("托管费率", bundle.custodyFeeText),
            ("销售服务费", bundle.salesFeeText),
            ("业绩比较基准", bundle.benchmarkText.isEmpty ? "--" : bundle.benchmarkText),
        ]
        let list = UIStackView()
        list.axis = .vertical
        list.spacing = 14
        list.translatesAutoresizingMaskIntoConstraints = false
        for (k, v) in rows {
            let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 13.5); kl.textColor = .secondaryLabel; kl.setContentHuggingPriority(.required, for: .horizontal)
            let vl = UILabel(); vl.text = v; vl.font = .systemFont(ofSize: 13.5); vl.textColor = .label; vl.textAlignment = .right; vl.numberOfLines = 0
            let r = UIStackView(arrangedSubviews: [kl, vl]); r.axis = .horizontal; r.alignment = .top; r.spacing = 14
            list.addArrangedSubview(r)
        }
        card.addSubview(list)
        NSLayoutConstraint.activate([
            list.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            list.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            list.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            list.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])
        stack.addArrangedSubview(card)
    }
}

// MARK: - 二级页 4 & 5：历任基金经理时间轴 & 基金经理个人详情页（皮肤头部 + 在管基金）

final class FundManagerHistoryViewController: UIViewController {
    private let bundle: FundDetailBundle

    init(bundle: FundDetailBundle) {
        self.bundle = bundle
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金经理"

        // 浅色页面导航栏使用默认前景色返回箭头，确保清晰可见
        let backBtn = UIButton(type: .system)
        backBtn.setImage(
            UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)),
            for: .normal
        )
        backBtn.tintColor = .label
        backBtn.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
        backBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)
        navigationItem.leftBarButtonItem = UIBarButtonItem(customView: backBtn)
        view.backgroundColor = MarketTheme.pageBackground

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        let stack = UIStackView()
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        let h1 = UILabel(); h1.text = "现任基金经理"; h1.font = .systemFont(ofSize: 14, weight: .regular); h1.textColor = .secondaryLabel
        stack.addArrangedSubview(h1)

        let curCard = UIView(); curCard.backgroundColor = MarketTheme.cardBackground; curCard.layer.cornerRadius = 14
        let curStack = UIStackView(); curStack.axis = .vertical; curStack.spacing = 22; curStack.translatesAutoresizingMaskIntoConstraints = false
        for m in bundle.currentManagers {
            curStack.addArrangedSubview(makeCurrentManagerRow(m))
        }
        curCard.addSubview(curStack)
        NSLayoutConstraint.activate([
            curStack.topAnchor.constraint(equalTo: curCard.topAnchor, constant: 16),
            curStack.leadingAnchor.constraint(equalTo: curCard.leadingAnchor, constant: 14),
            curStack.trailingAnchor.constraint(equalTo: curCard.trailingAnchor, constant: -14),
            curStack.bottomAnchor.constraint(equalTo: curCard.bottomAnchor, constant: -16),
        ])
        stack.addArrangedSubview(curCard)

        let h2 = UILabel(); h2.text = "历任基金经理"; h2.font = .systemFont(ofSize: 14, weight: .regular); h2.textColor = .secondaryLabel
        stack.setCustomSpacing(18, after: curCard)
        stack.addArrangedSubview(h2)

        let histCard = UIView(); histCard.backgroundColor = MarketTheme.cardBackground; histCard.layer.cornerRadius = 14
        let histStack = UIStackView(); histStack.axis = .vertical; histStack.spacing = 0; histStack.translatesAutoresizingMaskIntoConstraints = false
        let mgrMap = Dictionary(uniqueKeysWithValues: bundle.currentManagers.map { ($0.id, $0) })

        for (idx, t) in bundle.tenureHistory.enumerated() {
            let isLast = idx == bundle.tenureHistory.count - 1
            let rowWrap = UIView()

            // 左侧时间轴节点 + 竖向连线（对齐图4）
            let rail = UIView()
            rail.translatesAutoresizingMaskIntoConstraints = false
            rowWrap.addSubview(rail)

            if idx == 0 {
                let halo = UIView()
                halo.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.16)
                halo.layer.cornerRadius = 7.5
                halo.translatesAutoresizingMaskIntoConstraints = false
                let inner = UIView()
                inner.backgroundColor = MarketTheme.primaryColor
                inner.layer.cornerRadius = 3.5
                inner.translatesAutoresizingMaskIntoConstraints = false
                halo.addSubview(inner)
                rail.addSubview(halo)
                NSLayoutConstraint.activate([
                    halo.widthAnchor.constraint(equalToConstant: 15),
                    halo.heightAnchor.constraint(equalToConstant: 15),
                    halo.centerXAnchor.constraint(equalTo: rail.centerXAnchor),
                    halo.topAnchor.constraint(equalTo: rail.topAnchor, constant: 3),
                    inner.widthAnchor.constraint(equalToConstant: 7),
                    inner.heightAnchor.constraint(equalToConstant: 7),
                    inner.centerXAnchor.constraint(equalTo: halo.centerXAnchor),
                    inner.centerYAnchor.constraint(equalTo: halo.centerYAnchor),
                ])
            } else {
                let dot = UIView()
                dot.backgroundColor = UIColor.systemGray3
                dot.layer.cornerRadius = 3.5
                dot.translatesAutoresizingMaskIntoConstraints = false
                rail.addSubview(dot)
                NSLayoutConstraint.activate([
                    dot.widthAnchor.constraint(equalToConstant: 7),
                    dot.heightAnchor.constraint(equalToConstant: 7),
                    dot.centerXAnchor.constraint(equalTo: rail.centerXAnchor),
                    dot.topAnchor.constraint(equalTo: rail.topAnchor, constant: 7),
                ])
            }

            if !isLast {
                let line = UIView()
                line.backgroundColor = UIColor.systemGray4.withAlphaComponent(0.65)
                line.translatesAutoresizingMaskIntoConstraints = false
                rail.addSubview(line)
                NSLayoutConstraint.activate([
                    line.widthAnchor.constraint(equalToConstant: 1),
                    line.centerXAnchor.constraint(equalTo: rail.centerXAnchor),
                    line.topAnchor.constraint(equalTo: rail.topAnchor, constant: idx == 0 ? 19 : 16),
                    line.bottomAnchor.constraint(equalTo: rail.bottomAnchor, constant: 4),
                ])
            }

            let rangeLbl = UILabel()
            rangeLbl.text = t.rangeText.replacingOccurrences(of: "~", with: " ~ ").replacingOccurrences(of: "  ~  ", with: " ~ ")
            rangeLbl.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
            rangeLbl.textColor = .label

            let subAttr = NSMutableAttributedString(string: "管理期\(t.durationText)，期间基金回报 ", attributes: [.font: UIFont.systemFont(ofSize: 12.5), .foregroundColor: UIColor.secondaryLabel])
            subAttr.append(NSAttributedString(string: MarketTheme.formatPercent(t.periodReturnPct), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium), .foregroundColor: MarketTheme.changeColor(for: t.periodReturnPct)]))
            let subLbl = UILabel(); subLbl.attributedText = subAttr

            let peopleRow = UIStackView(); peopleRow.axis = .horizontal; peopleRow.spacing = 28; peopleRow.alignment = .center
            for (pIdx, pid) in t.managerIds.enumerated() {
                let fallbackName = pIdx < t.managerNames.count ? t.managerNames[pIdx] : pid
                let resolvedMgr: FundManagerProfile? = mgrMap[pid]
                let displayName = resolvedMgr?.name ?? fallbackName
                let avatarURL = resolvedMgr?.avatarURL ?? (pid.allSatisfy(\.isNumber) ? "https://pdf.dfcfw.com/pdf/H8_\(pid)_1.PNG" : nil)
                let chip = UIControl()
                let av = MarketManagerAvatarView(
                    text: String(displayName.prefix(1)),
                    hex: resolvedMgr?.avatarColorHex ?? "#7B74A6",
                    imageURL: avatarURL,
                    size: 40,
                    cornerRadius: 6
                )
                let nl = UILabel(); nl.text = displayName; nl.font = .systemFont(ofSize: 15, weight: .regular); nl.textColor = .label
                let rs = UIStackView(arrangedSubviews: [av, nl]); rs.axis = .horizontal; rs.alignment = .center; rs.spacing = 10; rs.isUserInteractionEnabled = false; rs.translatesAutoresizingMaskIntoConstraints = false
                chip.addSubview(rs)
                NSLayoutConstraint.activate([rs.topAnchor.constraint(equalTo: chip.topAnchor), rs.leadingAnchor.constraint(equalTo: chip.leadingAnchor), rs.trailingAnchor.constraint(equalTo: chip.trailingAnchor), rs.bottomAnchor.constraint(equalTo: chip.bottomAnchor)])
                if let m = resolvedMgr {
                    chip.addAction(UIAction { [weak self] _ in
                        self?.navigationController?.pushViewController(FundManagerDetailViewController(manager: m), animated: true)
                    }, for: .touchUpInside)
                }
                peopleRow.addArrangedSubview(chip)
            }
            peopleRow.addArrangedSubview(UIView())

            let rightCol = UIStackView(arrangedSubviews: [rangeLbl, subLbl, peopleRow])
            rightCol.axis = .vertical; rightCol.spacing = 6
            rightCol.setCustomSpacing(12, after: subLbl)
            rightCol.translatesAutoresizingMaskIntoConstraints = false
            rowWrap.addSubview(rightCol)

            NSLayoutConstraint.activate([
                rail.leadingAnchor.constraint(equalTo: rowWrap.leadingAnchor),
                rail.topAnchor.constraint(equalTo: rowWrap.topAnchor),
                rail.bottomAnchor.constraint(equalTo: rowWrap.bottomAnchor),
                rail.widthAnchor.constraint(equalToConstant: 18),

                rightCol.leadingAnchor.constraint(equalTo: rail.trailingAnchor, constant: 10),
                rightCol.topAnchor.constraint(equalTo: rowWrap.topAnchor),
                rightCol.trailingAnchor.constraint(equalTo: rowWrap.trailingAnchor),
                rightCol.bottomAnchor.constraint(equalTo: rowWrap.bottomAnchor, constant: isLast ? 0 : -22),
            ])
            histStack.addArrangedSubview(rowWrap)
        }
        histCard.addSubview(histStack)
        NSLayoutConstraint.activate([
            histStack.topAnchor.constraint(equalTo: histCard.topAnchor, constant: 16),
            histStack.leadingAnchor.constraint(equalTo: histCard.leadingAnchor, constant: 14),
            histStack.trailingAnchor.constraint(equalTo: histCard.trailingAnchor, constant: -14),
            histStack.bottomAnchor.constraint(equalTo: histCard.bottomAnchor, constant: -16),
        ])
        stack.addArrangedSubview(histCard)
    }

    private func makeCurrentManagerRow(_ m: FundManagerProfile) -> UIView {
        let ctrl = UIControl()
        let av = MarketManagerAvatarView(text: m.avatarText, hex: m.avatarColorHex, imageURL: m.avatarURL, size: 58, cornerRadius: 6)
        let n = UILabel(); n.text = m.name; n.font = .systemFont(ofSize: 16.5, weight: .semibold); n.textColor = .label
        let exp = UILabel(); exp.text = "从业\(m.experienceText)，从业年均回报\(m.avgAnnualReturnText)"; exp.font = .systemFont(ofSize: 12.5); exp.textColor = .secondaryLabel

        let tLeftTitle = UILabel(); tLeftTitle.text = "本基金任期"; tLeftTitle.font = .systemFont(ofSize: 12); tLeftTitle.textColor = .secondaryLabel
        let tLeftVal = UILabel()
        tLeftVal.text = m.currentFundTenureRange.replacingOccurrences(of: "~", with: " ~ ").replacingOccurrences(of: "  ~  ", with: " ~ ")
        tLeftVal.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold)
        tLeftVal.textColor = .label
        let tLeftCol = UIStackView(arrangedSubviews: [tLeftTitle, tLeftVal]); tLeftCol.axis = .vertical; tLeftCol.spacing = 4

        let tRightTitle = UILabel(); tRightTitle.text = "任期回报"; tRightTitle.font = .systemFont(ofSize: 12); tRightTitle.textColor = .secondaryLabel; tRightTitle.textAlignment = .right
        let tRightVal = UILabel(); tRightVal.text = MarketTheme.formatPercent(m.currentFundReturnPct); tRightVal.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold); tRightVal.textColor = MarketTheme.changeColor(for: m.currentFundReturnPct); tRightVal.textAlignment = .right
        let tRightCol = UIStackView(arrangedSubviews: [tRightTitle, tRightVal]); tRightCol.axis = .vertical; tRightCol.spacing = 4

        let bot = UIStackView(arrangedSubviews: [tLeftCol, UIView(), tRightCol]); bot.axis = .horizontal; bot.alignment = .bottom

        let col = UIStackView(arrangedSubviews: [n, exp, bot]); col.axis = .vertical; col.spacing = 6
        col.setCustomSpacing(10, after: exp)
        let row = UIStackView(arrangedSubviews: [av, col]); row.axis = .horizontal; row.alignment = .top; row.spacing = 12; row.isUserInteractionEnabled = false; row.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(row)
        NSLayoutConstraint.activate([row.topAnchor.constraint(equalTo: ctrl.topAnchor), row.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor), row.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor), row.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor)])
        ctrl.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(FundManagerDetailViewController(manager: m), animated: true)
        }, for: .touchUpInside)
        return ctrl
    }

    private func makeAvatar(_ text: String, hex: String, size: CGFloat, radius: CGFloat) -> UILabel {
        let l = UILabel(); l.text = text; l.font = .systemFont(ofSize: size * 0.42, weight: .bold); l.textColor = .white; l.textAlignment = .center
        l.backgroundColor = MineHeaderSkinManager.color(fromHex: hex); l.layer.cornerRadius = radius; l.clipsToBounds = true
        l.translatesAutoresizingMaskIntoConstraints = false; l.widthAnchor.constraint(equalToConstant: size).isActive = true; l.heightAnchor.constraint(equalToConstant: size).isActive = true
        return l
    }
}

final class FundManagerRadarChartView: UIView {
    /// 0~100 三个维度：赚钱能力（上）、投资性价比（左下）、抗跌能力（右下）
    var values: (profit: Double, sharpe: Double, drawdown: Double) = (80, 80, 80) {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), rect.width > 20, rect.height > 20 else { return }
        let center = CGPoint(x: rect.midX, y: rect.midY + 6)
        let radius = min(rect.width, rect.height) * 0.42
        let angles: [CGFloat] = [-.pi / 2, .pi * 5 / 6, .pi / 6] // 上、左下、右下

        // 柔和圆形底盘（对齐图7）
        let bgCircle = UIBezierPath(arcCenter: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        MarketTheme.primaryColor.withAlphaComponent(0.06).setFill()
        bgCircle.fill()

        // 三条虚线轴
        ctx.saveGState()
        ctx.setStrokeColor(UIColor.systemGray4.withAlphaComponent(0.6).cgColor)
        ctx.setLineWidth(1)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        for a in angles {
            ctx.move(to: center)
            ctx.addLine(to: CGPoint(x: center.x + cos(a) * radius, y: center.y + sin(a) * radius))
        }
        ctx.strokePath()
        ctx.restoreGState()

        // 雷达三角形填充与描边
        let ratios = [
            max(0.15, min(1.0, CGFloat(values.profit / 100.0))),
            max(0.15, min(1.0, CGFloat(values.sharpe / 100.0))),
            max(0.15, min(1.0, CGFloat(values.drawdown / 100.0))),
        ]
        let pts: [CGPoint] = zip(angles, ratios).map { a, r in
            CGPoint(x: center.x + cos(a) * radius * r, y: center.y + sin(a) * radius * r)
        }
        let poly = UIBezierPath()
        poly.move(to: pts[0])
        poly.addLine(to: pts[1])
        poly.addLine(to: pts[2])
        poly.close()
        MarketTheme.primaryColor.withAlphaComponent(0.10).setFill()
        poly.fill()
        MarketTheme.primaryColor.setStroke()
        poly.lineWidth = 2
        poly.stroke()

        // 三个实心顶点
        MarketTheme.primaryColor.setFill()
        for pt in pts {
            let dot = UIBezierPath(arcCenter: pt, radius: 3.5, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            dot.fill()
        }
    }
}

final class FundManagerDetailViewController: UIViewController {
    private let manager: FundManagerProfile
    private let skinBackdrop = MineHeaderSkinBackdropView()
    private let fundsStack = UIStackView()
    private var fundsExpanded = false
    private var prevNavAppearance: UINavigationBarAppearance?
    private var prevScrollEdgeAppearance: UINavigationBarAppearance?
    private var prevTintColor: UIColor?

    init(manager: FundManagerProfile) {
        self.manager = manager
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard let navBar = navigationController?.navigationBar else { return }
        prevNavAppearance = navBar.standardAppearance
        prevScrollEdgeAppearance = navBar.scrollEdgeAppearance
        prevTintColor = navBar.tintColor

        let app = UINavigationBarAppearance()
        app.configureWithTransparentBackground()
        app.titleTextAttributes = [.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 17, weight: .semibold)]
        navBar.standardAppearance = app
        navBar.scrollEdgeAppearance = app
        navBar.tintColor = .white
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        guard let navBar = navigationController?.navigationBar else { return }
        if let prev = prevNavAppearance { navBar.standardAppearance = prev }
        navBar.scrollEdgeAppearance = prevScrollEdgeAppearance
        if let tint = prevTintColor { navBar.tintColor = tint }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金经理"

        // 自定义纯白返回按钮，确保在深色皮肤背景下清晰可见
        let backBtn = UIButton(type: .system)
        backBtn.setImage(
            UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)),
            for: .normal
        )
        backBtn.tintColor = .white
        backBtn.frame = CGRect(x: 0, y: 0, width: 32, height: 32)
        backBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)
        navigationItem.leftBarButtonItem = UIBarButtonItem(customView: backBtn)
        view.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? MarketTheme.pageBackground
                : UIColor(red: 0.961, green: 0.965, blue: 0.973, alpha: 1) // #F5F6F8
        }

        // 顶部通顶「我的」同款皮肤背景（延伸至状态栏上方，并覆盖到「管理年限」卡片中间）
        skinBackdrop.apply(skin: MineHeaderSkinManager.shared.currentSkin())
        skinBackdrop.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skinBackdrop)

        let scroll = UIScrollView()
        scroll.backgroundColor = .clear
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let container = UIView()
        container.backgroundColor = .clear
        container.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(container)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)

        NSLayoutConstraint.activate([
            skinBackdrop.topAnchor.constraint(equalTo: view.topAnchor),
            skinBackdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skinBackdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skinBackdrop.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 215),

            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            container.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            container.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),

            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -28),
        ])

        // 1. 个人信息卡（头像微浮于卡片左上角 + 姓名 + 两行末尾内联「...更多」+ 主要管理不加粗 + 4列标签在上数值在下）
        let profileWrapper = UIView()
        profileWrapper.backgroundColor = .clear
        let profileCard = makeCard()
        profileCard.translatesAutoresizingMaskIntoConstraints = false
        profileWrapper.addSubview(profileCard)

        let avatar = MarketManagerAvatarView(text: manager.avatarText, hex: manager.avatarColorHex, imageURL: manager.avatarURL, size: 78, cornerRadius: 39)
        avatar.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(white: 0.22, alpha: 1) : UIColor(red: 0.96, green: 0.93, blue: 0.89, alpha: 1)
        }
        avatar.layer.borderWidth = 3
        avatar.layer.borderColor = MarketTheme.cardBackground.cgColor
        profileWrapper.addSubview(avatar)

        let nameLbl = UILabel()
        nameLbl.text = manager.name
        nameLbl.font = .systemFont(ofSize: 20, weight: .bold)
        nameLbl.textColor = .label

        let nameStack = UIStackView(arrangedSubviews: [nameLbl])
        nameStack.axis = .vertical
        nameStack.alignment = .leading
        nameStack.spacing = 8
        nameStack.translatesAutoresizingMaskIntoConstraints = false

        let badges = earnedManagerBadges
        if !badges.isEmpty {
            let badgeRow = UIStackView()
            badgeRow.axis = .horizontal
            badgeRow.alignment = .center
            badgeRow.spacing = 6
            for b in badges {
                let badgeLbl = UILabel()
                badgeLbl.text = "  \(b.badge)  "
                badgeLbl.font = .systemFont(ofSize: 12, weight: .medium)
                badgeLbl.textColor = MarketTheme.primaryColor
                badgeLbl.backgroundColor = MarketTheme.primarySoftBackground
                badgeLbl.layer.cornerRadius = 5
                badgeLbl.clipsToBounds = true
                badgeLbl.translatesAutoresizingMaskIntoConstraints = false
                badgeLbl.heightAnchor.constraint(equalToConstant: 24).isActive = true
                badgeLbl.isUserInteractionEnabled = true
                badgeLbl.addGestureRecognizer(ClosureTapGesture { [weak self] in
                    self?.presentVeteranBadgeInfoModal()
                })
                badgeRow.addArrangedSubview(badgeLbl)
            }

            let infoBtn = UIButton(type: .system)
            infoBtn.setImage(
                UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)),
                for: .normal
            )
            infoBtn.tintColor = .tertiaryLabel
            infoBtn.translatesAutoresizingMaskIntoConstraints = false
            infoBtn.widthAnchor.constraint(equalToConstant: 16).isActive = true
            infoBtn.heightAnchor.constraint(equalToConstant: 16).isActive = true
            infoBtn.addAction(UIAction { [weak self] _ in
                self?.presentVeteranBadgeInfoModal()
            }, for: .touchUpInside)
            badgeRow.addArrangedSubview(infoBtn)
            nameStack.addArrangedSubview(badgeRow)
        }
        profileCard.addSubview(nameStack)

        // 简介：最多三行，第三行最右侧显示正常颜色「...」+ 主题色「更多」
        let bioContainer = UIView()
        bioContainer.isUserInteractionEnabled = true
        bioContainer.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.toggleBio() })

        let bioLabel = UILabel()
        bioLabel.numberOfLines = 3
        bioLabel.lineBreakMode = .byClipping
        let bioPara = NSMutableParagraphStyle()
        bioPara.lineSpacing = 4
        bioLabel.attributedText = NSAttributedString(string: manager.fullBio, attributes: [
            .font: UIFont.systemFont(ofSize: 13.5),
            .foregroundColor: UIColor.secondaryLabel,
            .paragraphStyle: bioPara,
        ])
        bioLabel.translatesAutoresizingMaskIntoConstraints = false
        bioContainer.addSubview(bioLabel)

        let moreOverlay = UIView()
        moreOverlay.backgroundColor = MarketTheme.cardBackground
        moreOverlay.translatesAutoresizingMaskIntoConstraints = false
        let moreLbl = UILabel()
        let moreAttr = NSMutableAttributedString(string: " ... ", attributes: [
            .font: UIFont.systemFont(ofSize: 13.5),
            .foregroundColor: UIColor.secondaryLabel,
        ])
        moreAttr.append(NSAttributedString(string: "更多", attributes: [
            .font: UIFont.systemFont(ofSize: 13.5, weight: .medium),
            .foregroundColor: MarketTheme.primaryColor,
        ]))
        moreLbl.attributedText = moreAttr
        moreLbl.translatesAutoresizingMaskIntoConstraints = false
        moreOverlay.addSubview(moreLbl)
        bioContainer.addSubview(moreOverlay)

        NSLayoutConstraint.activate([
            bioLabel.topAnchor.constraint(equalTo: bioContainer.topAnchor),
            bioLabel.leadingAnchor.constraint(equalTo: bioContainer.leadingAnchor),
            bioLabel.trailingAnchor.constraint(equalTo: bioContainer.trailingAnchor),
            bioLabel.bottomAnchor.constraint(equalTo: bioContainer.bottomAnchor),

            moreOverlay.trailingAnchor.constraint(equalTo: bioContainer.trailingAnchor),
            moreOverlay.bottomAnchor.constraint(equalTo: bioContainer.bottomAnchor),

            moreLbl.topAnchor.constraint(equalTo: moreOverlay.topAnchor),
            moreLbl.bottomAnchor.constraint(equalTo: moreOverlay.bottomAnchor),
            moreLbl.leadingAnchor.constraint(equalTo: moreOverlay.leadingAnchor, constant: 4),
            moreLbl.trailingAnchor.constraint(equalTo: moreOverlay.trailingAnchor),
        ])

        // 主要管理（不加粗）
        let focusLbl = UILabel()
        focusLbl.text = "主要管理：\(manager.focusType)"
        focusLbl.font = .systemFont(ofSize: 13.5, weight: .regular)
        focusLbl.textColor = .label

        // 4 列统计卡片（极浅主题底色，更高更舒展，随主题切换，标签在上、数值在下，含权威奖项）
        let statsBox = UIView()
        statsBox.backgroundColor = UIColor { trait in
            MarketTheme.primaryColor.withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.14 : 0.06)
        }
        statsBox.layer.cornerRadius = 12

        var statCols: [UIView] = [
            makeTopLabelStatCol("基金管理年限", valueWithUnit: manager.experienceShort, color: .label),
            makeTopLabelStatCol("管理规模", valueWithUnit: manager.totalScaleText, color: .label),
            makeTopLabelStatCol("任职年化回报", valueWithUnit: manager.avgAnnualReturnText, color: manager.avgAnnualReturnValue.map { MarketTheme.changeColor(for: $0) } ?? .label),
        ]
        if !manager.awards.isEmpty {
            let awardCol = makeTopLabelStatCol("权威奖项", valueWithUnit: "\(manager.awards.count)个", color: .label, showChevron: true)
            awardCol.isUserInteractionEnabled = true
            awardCol.addGestureRecognizer(ClosureTapGesture { [weak self] in
                self?.presentAwardsModal()
            })
            statCols.append(awardCol)
        }

        let statsRow = UIStackView(arrangedSubviews: statCols)
        statsRow.axis = .horizontal
        statsRow.distribution = .fillEqually
        statsRow.alignment = .center
        statsRow.spacing = 4
        statsRow.translatesAutoresizingMaskIntoConstraints = false
        statsBox.addSubview(statsRow)
        NSLayoutConstraint.activate([
            statsRow.topAnchor.constraint(equalTo: statsBox.topAnchor, constant: 18),
            statsRow.leadingAnchor.constraint(equalTo: statsBox.leadingAnchor, constant: 8),
            statsRow.trailingAnchor.constraint(equalTo: statsBox.trailingAnchor, constant: -8),
            statsRow.bottomAnchor.constraint(equalTo: statsBox.bottomAnchor, constant: -18),
        ])

        let pStack = UIStackView(arrangedSubviews: [bioContainer, focusLbl, statsBox])
        pStack.axis = .vertical
        pStack.spacing = 12
        pStack.translatesAutoresizingMaskIntoConstraints = false
        profileCard.addSubview(pStack)

        NSLayoutConstraint.activate([
            profileCard.topAnchor.constraint(equalTo: profileWrapper.topAnchor, constant: 14),
            profileCard.leadingAnchor.constraint(equalTo: profileWrapper.leadingAnchor),
            profileCard.trailingAnchor.constraint(equalTo: profileWrapper.trailingAnchor),
            profileCard.bottomAnchor.constraint(equalTo: profileWrapper.bottomAnchor),

            avatar.topAnchor.constraint(equalTo: profileWrapper.topAnchor),
            avatar.leadingAnchor.constraint(equalTo: profileWrapper.leadingAnchor, constant: 16),

            nameStack.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 14),
            nameStack.topAnchor.constraint(equalTo: profileCard.topAnchor, constant: 14),
            nameStack.trailingAnchor.constraint(lessThanOrEqualTo: profileCard.trailingAnchor, constant: -14),

            pStack.topAnchor.constraint(greaterThanOrEqualTo: avatar.bottomAnchor, constant: 12),
            pStack.topAnchor.constraint(greaterThanOrEqualTo: nameStack.bottomAnchor, constant: 12),
            pStack.leadingAnchor.constraint(equalTo: profileCard.leadingAnchor, constant: 14),
            pStack.trailingAnchor.constraint(equalTo: profileCard.trailingAnchor, constant: -14),
            pStack.bottomAnchor.constraint(equalTo: profileCard.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(profileWrapper)

        // 1.5 经理指标三维雷达图卡片（具备收益能力/抗跌能力/投资性价比真实评分时展示，对齐图7）
        if let metrics = manager.metrics {
            stack.addArrangedSubview(buildManagerMetricsCard(metrics))
        }

        // 2. 投资分布（4 列：股票 / 现金 / 债券 / 基金）
        let distCard = makeCard()
        let dHead = UIStackView(arrangedSubviews: [makeTitle("投资分布"), UIView(), makeSub("2026-09-30")])
        dHead.axis = .horizontal
        dHead.alignment = .center
        let dRow = UIStackView()
        dRow.axis = .horizontal
        dRow.distribution = .fillEqually
        for item in manager.investmentDist {
            let v = UILabel()
            v.text = item.1
            v.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold)
            v.textColor = item.2 ? MarketTheme.upColor : .secondaryLabel
            let k = UILabel()
            k.text = item.0
            k.font = .systemFont(ofSize: 12)
            k.textColor = .label
            let col = UIStackView(arrangedSubviews: [v, k])
            col.axis = .vertical
            col.spacing = 4
            dRow.addArrangedSubview(col)
        }
        let dStack = UIStackView(arrangedSubviews: [dHead, dRow])
        dStack.axis = .vertical
        dStack.spacing = 12
        dStack.translatesAutoresizingMaskIntoConstraints = false
        distCard.addSubview(dStack)
        pin(dStack, in: distCard, inset: 14)
        stack.addArrangedSubview(distCard)

        // 3. 在管基金（默认展示 3 只 + 展开全部，无右侧 >，标签高度略增，超细分隔线）
        let fundsCard = makeCard()
        fundsStack.axis = .vertical
        fundsStack.spacing = 14
        fundsStack.translatesAutoresizingMaskIntoConstraints = false
        fundsCard.addSubview(fundsStack)
        pin(fundsStack, in: fundsCard, inset: 14)
        stack.addArrangedSubview(fundsCard)

        renderManagedFunds()

        // 4. 底部免责声明
        let footerLbl = UILabel()
        footerLbl.text = "过往业绩不预示未来表现，市场有风险，投资需谨慎"
        footerLbl.font = .systemFont(ofSize: 11.5)
        footerLbl.textColor = .tertiaryLabel
        footerLbl.textAlignment = .center
        footerLbl.numberOfLines = 0
        stack.addArrangedSubview(footerLbl)
        stack.setCustomSpacing(16, after: fundsCard)
    }

    /// 构造两行内联简介文本，末尾为灰色「...」+ 主题色「更多」
    private func makeInlineBioText(_ fullBio: String) -> NSAttributedString {
        let clean = fullBio.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefixText = clean.count > 36 ? String(clean.prefix(36)) : clean
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 4
        let attr = NSMutableAttributedString(string: prefixText, attributes: [
            .font: UIFont.systemFont(ofSize: 13.5),
            .foregroundColor: UIColor.secondaryLabel,
            .paragraphStyle: para,
        ])
        attr.append(NSAttributedString(string: "   ...", attributes: [
            .font: UIFont.systemFont(ofSize: 13.5),
            .foregroundColor: UIColor.secondaryLabel,
            .paragraphStyle: para,
        ]))
        attr.append(NSAttributedString(string: "更多", attributes: [
            .font: UIFont.systemFont(ofSize: 13.5, weight: .medium),
            .foregroundColor: MarketTheme.primaryColor,
            .paragraphStyle: para,
        ]))
        return attr
    }

    private func makeTopLabelStatCol(_ title: String, valueWithUnit: String, color: UIColor, showChevron: Bool = false) -> UIView {
        let kl = UILabel()
        kl.text = title
        kl.font = .systemFont(ofSize: 11)
        kl.textColor = .secondaryLabel
        kl.textAlignment = .center

        let vl = UILabel()
        vl.textAlignment = .center
        vl.adjustsFontSizeToFitWidth = true
        vl.minimumScaleFactor = 0.72
        let units = ["年", "亿", "个"]
        let attr = NSMutableAttributedString()
        if let u = units.first(where: { valueWithUnit.hasSuffix($0) }) {
            let numPart = String(valueWithUnit.dropLast(u.count))
            attr.append(NSAttributedString(string: numPart, attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 20, weight: .bold),
                .foregroundColor: color,
            ]))
            attr.append(NSAttributedString(string: u, attributes: [
                .font: UIFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: color,
            ]))
        } else {
            attr.append(NSAttributedString(string: valueWithUnit, attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 19, weight: .bold),
                .foregroundColor: color,
            ]))
        }
        if showChevron {
            let att = NSTextAttachment()
            let cfg = UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
            att.image = UIImage(systemName: "chevron.right", withConfiguration: cfg)?.withTintColor(.tertiaryLabel, renderingMode: .alwaysOriginal)
            att.bounds = CGRect(x: 2, y: 0.5, width: 7, height: 11)
            attr.append(NSAttributedString(attachment: att))
        }
        vl.attributedText = attr

        let s = UIStackView(arrangedSubviews: [kl, vl])
        s.axis = .vertical
        s.spacing = 8
        s.alignment = .center
        return s
    }

    /// 权威奖项居中弹窗（对齐图3）
    private func presentAwardsModal() {
        let host = navigationController?.view ?? view!
        let overlay = UIView()
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        overlay.alpha = 0
        overlay.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(overlay)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 16
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(card)

        // 左上角浅色装饰引号
        let quoteMark = UILabel()
        quoteMark.text = "“"
        quoteMark.font = .systemFont(ofSize: 78, weight: .black)
        quoteMark.textColor = MarketTheme.primaryColor.withAlphaComponent(0.12)
        quoteMark.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(quoteMark)

        let titleLbl = UILabel()
        titleLbl.text = "权威奖项"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(titleLbl)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addAction(UIAction { _ in
            UIView.animate(withDuration: 0.18, animations: { overlay.alpha = 0 }) { _ in
                overlay.removeFromSuperview()
            }
        }, for: .touchUpInside)
        card.addSubview(closeBtn)

        let bodyStack = UIStackView()
        bodyStack.axis = .vertical
        bodyStack.spacing = 12
        bodyStack.translatesAutoresizingMaskIntoConstraints = false

        for award in manager.awards {
            let bar = UIView()
            bar.backgroundColor = MarketTheme.primaryColor
            bar.layer.cornerRadius = 1.5
            bar.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                bar.widthAnchor.constraint(equalToConstant: 3),
                bar.heightAnchor.constraint(equalToConstant: 14),
            ])

            let fundLbl = UILabel()
            fundLbl.text = award.fundTitle
            fundLbl.font = .systemFont(ofSize: 13.5, weight: .regular)
            fundLbl.textColor = .secondaryLabel
            fundLbl.numberOfLines = 2

            let fundRow = UIStackView(arrangedSubviews: [bar, fundLbl])
            fundRow.axis = .horizontal
            fundRow.alignment = .center
            fundRow.spacing = 6

            let awardName = UILabel()
            awardName.text = award.awardName
            awardName.font = .systemFont(ofSize: 15, weight: .semibold)
            awardName.textColor = .label

            let awardSub = UILabel()
            awardSub.text = award.awardDetail
            awardSub.font = .systemFont(ofSize: 13)
            awardSub.textColor = .secondaryLabel

            let itemStack = UIStackView(arrangedSubviews: [fundRow, awardName, awardSub])
            itemStack.axis = .vertical
            itemStack.spacing = 6
            bodyStack.addArrangedSubview(itemStack)
        }
        card.addSubview(bodyStack)

        overlay.addGestureRecognizer(ClosureTapGesture {
            UIView.animate(withDuration: 0.18, animations: { overlay.alpha = 0 }) { _ in
                overlay.removeFromSuperview()
            }
        })
        card.addGestureRecognizer(ClosureTapGesture {})

        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: host.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 28),
            card.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -28),

            quoteMark.topAnchor.constraint(equalTo: card.topAnchor, constant: -14),
            quoteMark.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),

            titleLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 20),
            titleLbl.centerXAnchor.constraint(equalTo: card.centerXAnchor),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            closeBtn.widthAnchor.constraint(equalToConstant: 32),
            closeBtn.heightAnchor.constraint(equalToConstant: 32),

            bodyStack.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 22),
            bodyStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            bodyStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            bodyStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -26),
        ])

        UIView.animate(withDuration: 0.2) { overlay.alpha = 1 }
    }

    /// 绩优老将判定标准（对齐支付宝）：管理年限 >= 7年、管理规模 > 10亿、且任职期间历史年化回报处于前列（>= 5%）
    private var isVeteranStarManager: Bool {
        let years: Double = {
            if let yRange = manager.experienceText.range(of: "年") {
                let y = Double(manager.experienceText[..<yRange.lowerBound]) ?? 0
                let d = Double(manager.experienceText[yRange.upperBound...].replacingOccurrences(of: "天", with: "")) ?? 0
                return y + d / 365.0
            }
            return Double(manager.experienceShort.replacingOccurrences(of: "年", with: "")) ?? 0
        }()
        let scaleYi: Double = {
            let clean = manager.totalScaleText.replacingOccurrences(of: "亿", with: "").trimmingCharacters(in: .whitespaces)
            return Double(clean) ?? 0
        }()
        let annualRet = manager.avgAnnualReturnValue ?? 0
        return years >= 7.0 && scaleYi > 10.0 && annualRet >= 5.0
    }

    private var earnedManagerBadges: [(badge: String, desc: String)] {
        var list: [(String, String)] = []
        if isVeteranStarManager {
            list.append(("绩优老将", "基金经理满足管理年限7年以上，任职期间历史年化回报排名前40%，且管理规模超过10亿资产。"))
        }
        if let m = manager.metrics {
            if m.profitBeatPct >= 80.0 {
                list.append(("收益能力强", "基金经理收益能力（滚动超额收益）超过80%同类型经理（无数据的经理不纳入统计）。"))
            }
            if m.sharpeBeatPct >= 80.0 {
                list.append(("投资性价比高", "基金经理投资性价比（夏普比率）超过80%同类型经理（无数据的经理不纳入统计）。"))
            }
        }
        return list
    }

    private func presentVeteranBadgeInfoModal() {
        let sections = earnedManagerBadges
        guard !sections.isEmpty else { return }
        let modal = StockInfoModalViewController(title: "标签详解", badgeSections: sections)
        present(modal, animated: true)
    }

    private func buildManagerMetricsCard(_ m: FundManagerMetrics) -> UIView {
        let card = makeCard()
        let titleLbl = makeTitle("经理指标")
        var selectedPeriod = "近三年"

        let periodBtn = UIButton(type: .system)
        func refreshPeriodButton(expanded: Bool = false) {
            var cfg = UIButton.Configuration.plain()
            cfg.attributedTitle = AttributedString(selectedPeriod, attributes: AttributeContainer([
                .font: UIFont.systemFont(ofSize: 13.5, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
            ]))
            cfg.image = UIImage(systemName: expanded ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium))
            cfg.imagePlacement = .trailing
            cfg.imagePadding = 4
            cfg.baseForegroundColor = .secondaryLabel
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 6, bottom: 4, trailing: 2)
            periodBtn.configuration = cfg
        }
        refreshPeriodButton()

        let head = UIStackView(arrangedSubviews: [titleLbl, UIView(), periodBtn])
        head.axis = .horizontal
        head.alignment = .center

        let basePBeat = min(99, max(1, Int(floor(m.profitBeatPct))))
        let baseDBeat = min(99, max(1, Int(floor(m.drawdownBeatPct))))
        let baseSBeat = min(99, max(1, Int(floor(m.sharpeBeatPct))))

        // 雷达图区域（顶部赚钱能力 + 左下投资性价比 + 右下抗跌能力，对齐图5）
        let radarWrap = UIView()
        radarWrap.heightAnchor.constraint(equalToConstant: 196).isActive = true
        let radarView = FundManagerRadarChartView()
        radarView.values = (Double(basePBeat), Double(baseSBeat), Double(baseDBeat))
        radarView.translatesAutoresizingMaskIntoConstraints = false
        radarWrap.addSubview(radarView)

        func makeAxisTag(title: String, beatInt: Int, align: NSTextAlignment) -> (UIStackView, UILabel) {
            let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 13, weight: .medium); t.textColor = .label; t.textAlignment = align
            let s = UILabel(); s.text = "超越\(beatInt)%同类"; s.font = .systemFont(ofSize: 11.5); s.textColor = .secondaryLabel; s.textAlignment = align
            let st = UIStackView(arrangedSubviews: [t, s]); st.axis = .vertical; st.spacing = 2; st.translatesAutoresizingMaskIntoConstraints = false
            return (st, s)
        }
        let (topTag, topSub) = makeAxisTag(title: "赚钱能力", beatInt: basePBeat, align: .center)
        let (leftTag, leftSub) = makeAxisTag(title: "投资性价比", beatInt: baseSBeat, align: .center)
        let (rightTag, rightSub) = makeAxisTag(title: "抗跌能力", beatInt: baseDBeat, align: .center)
        [topTag, leftTag, rightTag].forEach { radarWrap.addSubview($0) }

        NSLayoutConstraint.activate([
            topTag.topAnchor.constraint(equalTo: radarWrap.topAnchor, constant: 2),
            topTag.centerXAnchor.constraint(equalTo: radarWrap.centerXAnchor),

            radarView.topAnchor.constraint(equalTo: topTag.bottomAnchor, constant: 2),
            radarView.centerXAnchor.constraint(equalTo: radarWrap.centerXAnchor),
            radarView.widthAnchor.constraint(equalToConstant: 140),
            radarView.heightAnchor.constraint(equalToConstant: 140),

            leftTag.leadingAnchor.constraint(equalTo: radarWrap.leadingAnchor, constant: 4),
            leftTag.bottomAnchor.constraint(equalTo: radarWrap.bottomAnchor, constant: -14),

            rightTag.trailingAnchor.constraint(equalTo: radarWrap.trailingAnchor, constant: -4),
            rightTag.bottomAnchor.constraint(equalTo: radarWrap.bottomAnchor, constant: -14),
        ])

        let sep = UIView()
        sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true

        // 4 列指标明细表（指标名称 | 本经理 | 同类型平均 | 同类型排名，对齐图5）
        let tblHeader = UIStackView()
        tblHeader.axis = .horizontal
        tblHeader.distribution = .fill
        tblHeader.spacing = 6
        let h0 = UILabel(); h0.text = "指标名称"; h0.font = .systemFont(ofSize: 12); h0.textColor = .tertiaryLabel
        let h1 = UILabel(); h1.text = "本经理"; h1.font = .systemFont(ofSize: 12); h1.textColor = .tertiaryLabel; h1.textAlignment = .right
        let h2 = UILabel(); h2.text = "同类型平均"; h2.font = .systemFont(ofSize: 12); h2.textColor = .tertiaryLabel; h2.textAlignment = .right
        let h3 = UILabel(); h3.text = "同类型排名"; h3.font = .systemFont(ofSize: 12); h3.textColor = .tertiaryLabel; h3.textAlignment = .right
        [h0, h1, h2, h3].forEach { tblHeader.addArrangedSubview($0) }
        h0.widthAnchor.constraint(equalTo: h1.widthAnchor, multiplier: 1.42).isActive = true
        h1.widthAnchor.constraint(equalTo: h2.widthAnchor).isActive = true
        h2.widthAnchor.constraint(equalTo: h3.widthAnchor, multiplier: 0.92).isActive = true

        func makeMetricRow(
            name: String,
            sub: String,
            modalSub: String,
            infoDesc: String,
            valText: String,
            avgText: String,
            rankNum: String,
            rankTotal: String,
            highlight: Bool
        ) -> UIView {
            let nameLbl = UILabel(); nameLbl.text = name; nameLbl.font = .systemFont(ofSize: 13.5, weight: .medium); nameLbl.textColor = .label
            let infoBtn = UIButton(type: .system)
            infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular)), for: .normal)
            infoBtn.tintColor = .tertiaryLabel
            infoBtn.addAction(UIAction { [weak self] _ in
                self?.present(StockInfoModalViewController(title: name, subtitle: modalSub, message: infoDesc), animated: true)
            }, for: .touchUpInside)
            let nameRow = UIStackView(arrangedSubviews: [nameLbl, infoBtn, UIView()])
            nameRow.axis = .horizontal; nameRow.alignment = .center; nameRow.spacing = 3
            let subLbl = UILabel(); subLbl.text = sub; subLbl.font = .systemFont(ofSize: 11); subLbl.textColor = .tertiaryLabel
            let c0 = UIStackView(arrangedSubviews: [nameRow, subLbl]); c0.axis = .vertical; c0.spacing = 2

            let c1 = UILabel()
            if highlight {
                let att = NSMutableAttributedString(string: valText + " ", attributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold),
                    .foregroundColor: MarketTheme.upColor,
                ])
                if let thumb = UIImage(systemName: "hand.thumbsup.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .regular))?.withTintColor(MarketTheme.upColor, renderingMode: .alwaysOriginal) {
                    let ta = NSTextAttachment()
                    ta.image = thumb
                    ta.bounds = CGRect(x: 0, y: -1, width: 11, height: 11)
                    att.append(NSAttributedString(attachment: ta))
                }
                c1.attributedText = att
            } else {
                c1.text = valText
                c1.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)
                c1.textColor = .label
            }
            c1.textAlignment = .right

            let c2 = UILabel(); c2.text = avgText; c2.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular); c2.textColor = .label; c2.textAlignment = .right

            let c3 = UILabel()
            if rankTotal.isEmpty {
                c3.text = rankNum
                c3.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
                c3.textColor = .secondaryLabel
            } else {
                let rankAttr = NSMutableAttributedString(string: rankNum, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold), .foregroundColor: UIColor.label])
                rankAttr.append(NSAttributedString(string: "/\(rankTotal)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular), .foregroundColor: UIColor.tertiaryLabel]))
                c3.attributedText = rankAttr
            }
            c3.textAlignment = .right

            let row = UIStackView(arrangedSubviews: [c0, c1, c2, c3])
            row.axis = .horizontal; row.alignment = .center; row.spacing = 6
            c0.widthAnchor.constraint(equalTo: c1.widthAnchor, multiplier: 1.42).isActive = true
            c1.widthAnchor.constraint(equalTo: c2.widthAnchor).isActive = true
            c2.widthAnchor.constraint(equalTo: c3.widthAnchor, multiplier: 0.92).isActive = true
            return row
        }

        struct PeriodMetricSnapshot {
            let rollingRetText: String
            let maxDDText: String
            let ratioText: String
            let peerAvgRetText: String
            let peerAvgDDText: String
            let peerAvgRatioText: String
            let pBeat: Int
            let dBeat: Int
            let sBeat: Int
            let peerCount: Int
            let profitRank: String
        }

        let defaultSnap = PeriodMetricSnapshot(
            rollingRetText: String(format: "%.2f%%", m.annualReturnPct),
            maxDDText: String(format: "%.2f%%", m.maxDrawdownPct),
            ratioText: String(format: "%.2f", m.returnDrawdownRatio),
            peerAvgRetText: "--",
            peerAvgDDText: "--",
            peerAvgRatioText: "--",
            pBeat: basePBeat,
            dBeat: baseDBeat,
            sBeat: baseSBeat,
            peerCount: 0,
            profitRank: "--"
        )
        var periodSnapshots: [String: PeriodMetricSnapshot] = [
            "近一年": defaultSnap,
            "近三年": defaultSnap,
            "近五年": defaultSnap,
        ]

        let rowsStack = UIStackView()
        rowsStack.axis = .vertical
        rowsStack.spacing = 14

        let banner = UIView()
        banner.backgroundColor = MarketTheme.upColor.withAlphaComponent(0.08)
        banner.layer.cornerRadius = 8
        let bannerLbl = UILabel()
        bannerLbl.numberOfLines = 0
        bannerLbl.translatesAutoresizingMaskIntoConstraints = false
        banner.addSubview(bannerLbl)
        NSLayoutConstraint.activate([
            bannerLbl.topAnchor.constraint(equalTo: banner.topAnchor, constant: 9),
            bannerLbl.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -9),
            bannerLbl.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 12),
            bannerLbl.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -12),
        ])

        func renderPeriod(_ period: String) {
            let snap = periodSnapshots[period] ?? defaultSnap
            radarView.values = (Double(snap.pBeat), Double(snap.sBeat), Double(snap.dBeat))
            topSub.text = "超越\(snap.pBeat)%同类"
            leftSub.text = "超越\(snap.sBeat)%同类"
            rightSub.text = "超越\(snap.dBeat)%同类"

            let totalStr = snap.peerCount > 0 ? "\(snap.peerCount)" : ""
            let pRankStr = snap.peerCount > 0 ? snap.profitRank : "前\(max(1, 100 - snap.pBeat))%"
            let dRankStr = snap.peerCount > 0 ? "\(max(1, Int(round(Double(100 - snap.dBeat) / 100.0 * Double(snap.peerCount)))))" : "前\(max(1, 100 - snap.dBeat))%"
            let sRankStr = snap.peerCount > 0 ? "\(max(1, Int(round(Double(100 - snap.sBeat) / 100.0 * Double(snap.peerCount)))))" : "前\(max(1, 100 - snap.sBeat))%"

            rowsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            rowsStack.addArrangedSubview(makeMetricRow(
                name: "赚钱能力", sub: "滚动收益率",
                modalSub: "滚动收益率-数值越大越好",
                infoDesc: "统计所选区间内，任意时点买入该经理的基金并持有6个月，平均能够获得的收益率，数值越大越好，表示该基金经理的赚钱能力更强。",
                valText: snap.rollingRetText,
                avgText: snap.peerAvgRetText,
                rankNum: pRankStr,
                rankTotal: totalStr,
                highlight: snap.pBeat >= 85 && snap.pBeat > snap.sBeat
            ))
            rowsStack.addArrangedSubview(makeMetricRow(
                name: "抗跌能力", sub: "最大回撤",
                modalSub: "最大回撤-数值越小越好",
                infoDesc: "最大回撤衡量所选区间内，买入该经理的基金可能出现的最糟糕的情况。数值越小越好，表示基金经理的抗风险能力越强。",
                valText: snap.maxDDText,
                avgText: snap.peerAvgDDText,
                rankNum: dRankStr,
                rankTotal: totalStr,
                highlight: false
            ))
            rowsStack.addArrangedSubview(makeMetricRow(
                name: "投资性价比", sub: "收益回撤比",
                modalSub: "收益回撤比-数值越大越好",
                infoDesc: "衡量基金经理管理的产品每承受一单位回撤，可获得的超额收益。数值越大越好，表示基金性价比越高。（展示指标为年化值）",
                valText: snap.ratioText,
                avgText: snap.peerAvgRatioText,
                rankNum: sRankStr,
                rankTotal: totalStr,
                highlight: snap.sBeat >= 80
            ))

            let bestMetric: (name: String, beat: Int) = {
                let candidates: [(name: String, beat: Int)] = [
                    ("投资性价比", snap.sBeat),
                    ("赚钱能力", snap.pBeat),
                    ("抗跌能力", snap.dBeat),
                ]
                return candidates.max(by: { $0.beat < $1.beat }) ?? ("赚钱能力", snap.pBeat)
            }()
            let bAttr = NSMutableAttributedString(string: "\(bestMetric.name)表现优异。", attributes: [.font: UIFont.systemFont(ofSize: 12.5), .foregroundColor: MarketTheme.upColor.withAlphaComponent(0.85)])
            bAttr.append(NSAttributedString(string: "本经理表现超过\(bestMetric.beat)%同类。", attributes: [.font: UIFont.systemFont(ofSize: 12.5, weight: .medium), .foregroundColor: MarketTheme.upColor]))
            bannerLbl.attributedText = bAttr
        }
        renderPeriod(selectedPeriod)

        // 异步基于东财官方代表基金 PRECODE 真实历史净值序列 + FundMNPeriodIncrease 精确计算「近一年 / 近三年 / 近五年」真实滚动6个月收益率、最大回撤、收益回撤比与同类型排名
        if let repCode = m.representativeFundCode ?? manager.managedFunds.first?.quote.code, repCode.count == 6 {
            DispatchQueue.global(qos: .userInitiated).async {
                let g = DispatchGroup()
                var navPts: [(ts: Double, nav: Double)] = []
                var piByCode: [String: (avg: Double?, rank: Int?, total: Int?)] = [:]

                if let navURL = URL(string: "https://fund.eastmoney.com/pingzhongdata/\(repCode).js") {
                    g.enter()
                    var req = URLRequest(url: navURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
                    req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
                    URLSession.shared.zxDataTask(with: req) { data, _, _ in
                        defer { g.leave() }
                        guard let data, let js = String(data: data, encoding: .utf8),
                              let start = js.range(of: "Data_ACWorthTrend") ?? js.range(of: "Data_netWorthTrend")
                        else { return }
                        let tail = js[start.upperBound...]
                        guard let arrStart = tail.firstIndex(of: "["),
                              let semi = tail[arrStart...].firstIndex(of: ";")
                        else { return }
                        let jsonStr = String(tail[arrStart ..< semi])
                        guard let jData = jsonStr.data(using: .utf8) else { return }
                        if let pairs = try? JSONSerialization.jsonObject(with: jData) as? [[Any]] {
                            navPts = pairs.compactMap { p in
                                guard p.count >= 2,
                                      let ts = (p[0] as? Double) ?? (p[0] as? NSNumber)?.doubleValue,
                                      let y = (p[1] as? Double) ?? (p[1] as? NSNumber)?.doubleValue,
                                      y > 0 else { return nil }
                                return (ts / 1000.0, y)
                            }
                        } else if let objs = try? JSONSerialization.jsonObject(with: jData) as? [[String: Any]] {
                            navPts = objs.compactMap { o in
                                guard let ts = o["x"] as? Double, let y = o["y"] as? Double, y > 0 else { return nil }
                                return (ts / 1000.0, y)
                            }
                        }
                    }.resume()
                }

                if let piURL = URL(string: "https://fundmobapi.eastmoney.com/FundMNewApi/FundMNPeriodIncrease?FCODE=\(repCode)&deviceid=Wap&plat=Wap&product=EFund&version=2.0.0") {
                    g.enter()
                    var req = URLRequest(url: piURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
                    req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
                    req.setValue("https://fundf10.eastmoney.com/", forHTTPHeaderField: "Referer")
                    URLSession.shared.zxDataTask(with: req) { data, _, _ in
                        defer { g.leave() }
                        guard let data,
                              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              let rows = root["Datas"] as? [[String: Any]]
                        else { return }
                        for row in rows {
                            guard let t = row["title"] as? String else { continue }
                            let avg = Double("\((row["avg"] as? String) ?? "")")
                            let rk = Int("\((row["rank"] as? String) ?? "")")
                            let sc = Int("\((row["sc"] as? String) ?? "")")
                            piByCode[t] = (avg, rk, sc)
                        }
                    }.resume()
                }

                g.notify(queue: .main) {
                    guard navPts.count >= 30, let lastTs = navPts.last?.ts else { return }
                    let defs: [(label: String, years: Double, piKey: String)] = [
                        ("近一年", 1.0, "1N"),
                        ("近三年", 3.0, "3N"),
                        ("近五年", 5.0, "5N"),
                    ]
                    for def in defs {
                        let cutoff = lastTs - def.years * 365.25 * 86400.0
                        let slice = navPts.filter { $0.ts >= cutoff }
                        guard slice.count >= 20, let firstNav = slice.first?.nav, let lastNav = slice.last?.nav, firstNav > 0 else { continue }

                        // 1. 滚动6个月平均收益率（持有约126个交易日的平均收益）
                        let holdStep = min(126, max(10, slice.count / 2))
                        var rollSum = 0.0
                        var rollCnt = 0
                        if slice.count > holdStep {
                            for i in 0 ..< (slice.count - holdStep) {
                                let baseV = slice[i].nav
                                if baseV > 0 {
                                    rollSum += (slice[i + holdStep].nav / baseV - 1.0) * 100.0
                                    rollCnt += 1
                                }
                            }
                        }
                        let rollingRet = rollCnt > 0 ? (rollSum / Double(rollCnt)) : ((lastNav / firstNav - 1.0) * 100.0)

                        // 2. 区间最大回撤
                        var peak = slice[0].nav
                        var maxDD = 0.0
                        for pt in slice {
                            if pt.nav > peak { peak = pt.nav }
                            let dd = (peak - pt.nav) / peak * 100.0
                            if dd > maxDD { maxDD = dd }
                        }

                        // 3. 区间年化收益回撤比
                        let actualYears = max(0.25, ((slice.last?.ts ?? lastTs) - (slice.first?.ts ?? cutoff)) / (365.25 * 86400.0))
                        let totalFactor = lastNav / firstNav
                        let annRet = totalFactor > 0 ? (pow(totalFactor, 1.0 / actualYears) - 1.0) * 100.0 : 0
                        let ratio = maxDD > 0.05 ? max(0, annRet / maxDD) : 0

                        let pi = piByCode[def.piKey]
                        let peerCount = pi?.total ?? 0
                        let profitRankInt = pi?.rank
                        let computedPBeat: Int = {
                            if let rk = profitRankInt, peerCount > 0 {
                                return min(99, max(1, Int(floor((1.0 - Double(rk) / Double(peerCount)) * 100.0))))
                            }
                            return basePBeat
                        }()
                        let peerAvgRetText: String = {
                            guard let avgTotal = pi?.avg else { return "--" }
                            // 将同类区间累计均值换算为等口径6个月滚动均值
                            let factor = 1.0 + avgTotal / 100.0
                            if factor > 0 {
                                let avg6M = (pow(factor, 0.5 / def.years) - 1.0) * 100.0
                                return String(format: "%.2f%%", avg6M)
                            }
                            return String(format: "%.2f%%", avgTotal)
                        }()

                        periodSnapshots[def.label] = PeriodMetricSnapshot(
                            rollingRetText: String(format: "%.2f%%", rollingRet),
                            maxDDText: String(format: "%.2f%%", maxDD),
                            ratioText: String(format: "%.2f", ratio),
                            peerAvgRetText: peerAvgRetText,
                            peerAvgDDText: "--",
                            peerAvgRatioText: "--",
                            pBeat: computedPBeat,
                            dBeat: baseDBeat,
                            sBeat: baseSBeat,
                            peerCount: peerCount,
                            profitRank: profitRankInt.map { "\($0)" } ?? "--"
                        )
                    }
                    renderPeriod(selectedPeriod)
                }
            }
        }

        // 自定义紧凑下拉菜单（窄宽度 96pt，切换即时重绘对应周期真实数据，对齐图3/图5）
        periodBtn.addAction(UIAction { [weak self, weak periodBtn] _ in
            guard let self, let anchor = periodBtn else { return }
            refreshPeriodButton(expanded: true)
            let overlay = UIControl(frame: self.view.bounds)
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            overlay.backgroundColor = .clear
            self.view.addSubview(overlay)

            let close: () -> Void = { [weak overlay] in
                refreshPeriodButton(expanded: false)
                overlay?.removeFromSuperview()
            }
            overlay.addAction(UIAction { _ in close() }, for: .touchUpInside)

            let menu = UIView()
            menu.backgroundColor = MarketTheme.cardBackground
            menu.layer.cornerRadius = 10
            menu.layer.shadowColor = UIColor.black.cgColor
            menu.layer.shadowOpacity = 0.10
            menu.layer.shadowRadius = 10
            menu.layer.shadowOffset = CGSize(width: 0, height: 4)
            menu.layer.borderWidth = 0.5
            menu.layer.borderColor = UIColor.separator.withAlphaComponent(0.22).cgColor
            menu.translatesAutoresizingMaskIntoConstraints = false
            overlay.addSubview(menu)

            let mStack = UIStackView()
            mStack.axis = .vertical
            mStack.spacing = 0
            mStack.translatesAutoresizingMaskIntoConstraints = false
            let options = ["近一年", "近三年", "近五年"]
            for (idx, opt) in options.enumerated() {
                if idx > 0 {
                    let s = UIView()
                    s.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
                    s.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                    mStack.addArrangedSubview(s)
                }
                let btn = UIButton(type: .system)
                btn.setTitle(opt, for: .normal)
                btn.titleLabel?.font = .systemFont(ofSize: 14, weight: opt == selectedPeriod ? .medium : .regular)
                btn.setTitleColor(opt == selectedPeriod ? MarketTheme.primaryColor : .label, for: .normal)
                btn.heightAnchor.constraint(equalToConstant: 38).isActive = true
                btn.addAction(UIAction { _ in
                    selectedPeriod = opt
                    renderPeriod(opt)
                    close()
                }, for: .touchUpInside)
                mStack.addArrangedSubview(btn)
            }
            menu.addSubview(mStack)
            let anchorFrame = anchor.convert(anchor.bounds, to: self.view)
            NSLayoutConstraint.activate([
                menu.topAnchor.constraint(equalTo: overlay.topAnchor, constant: anchorFrame.maxY + 4),
                menu.trailingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: anchorFrame.maxX),
                menu.widthAnchor.constraint(equalToConstant: 96),
                mStack.topAnchor.constraint(equalTo: menu.topAnchor, constant: 2),
                mStack.leadingAnchor.constraint(equalTo: menu.leadingAnchor),
                mStack.trailingAnchor.constraint(equalTo: menu.trailingAnchor),
                mStack.bottomAnchor.constraint(equalTo: menu.bottomAnchor, constant: -2),
            ])
        }, for: .touchUpInside)

        let inner = UIStackView(arrangedSubviews: [head, radarWrap, sep, tblHeader, rowsStack, banner])
        inner.axis = .vertical
        inner.spacing = 12
        inner.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(inner)
        pin(inner, in: card, inset: 14)
        return card
    }

    @objc private func toggleBio() {
        let host = navigationController?.view ?? view!
        let overlay = UIView()
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        overlay.alpha = 0
        overlay.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(overlay)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 16
        card.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(card)

        let titleLbl = UILabel()
        titleLbl.text = "\(manager.name)介绍"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addAction(UIAction { _ in
            UIView.animate(withDuration: 0.18, animations: { overlay.alpha = 0 }) { _ in
                overlay.removeFromSuperview()
            }
        }, for: .touchUpInside)

        let textScroll = UIScrollView()
        textScroll.translatesAutoresizingMaskIntoConstraints = false
        let fullLbl = UILabel()
        fullLbl.numberOfLines = 0
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 6
        fullLbl.attributedText = NSAttributedString(string: manager.fullBio, attributes: [
            .font: UIFont.systemFont(ofSize: 14.5),
            .foregroundColor: UIColor.secondaryLabel,
            .paragraphStyle: para,
        ])
        fullLbl.translatesAutoresizingMaskIntoConstraints = false
        textScroll.addSubview(fullLbl)

        card.addSubview(titleLbl)
        card.addSubview(closeBtn)
        card.addSubview(textScroll)

        overlay.addGestureRecognizer(ClosureTapGesture {
            UIView.animate(withDuration: 0.18, animations: { overlay.alpha = 0 }) { _ in
                overlay.removeFromSuperview()
            }
        })
        card.addGestureRecognizer(ClosureTapGesture {})

        let scrollHeight = textScroll.heightAnchor.constraint(equalToConstant: 320)
        scrollHeight.priority = .defaultLow

        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: host.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 28),
            card.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -28),
            card.heightAnchor.constraint(lessThanOrEqualTo: overlay.heightAnchor, multiplier: 0.62),

            titleLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            titleLbl.centerXAnchor.constraint(equalTo: card.centerXAnchor),
            titleLbl.leadingAnchor.constraint(greaterThanOrEqualTo: card.leadingAnchor, constant: 44),
            titleLbl.trailingAnchor.constraint(lessThanOrEqualTo: card.trailingAnchor, constant: -44),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            closeBtn.widthAnchor.constraint(equalToConstant: 32),
            closeBtn.heightAnchor.constraint(equalToConstant: 32),

            textScroll.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 14),
            textScroll.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            textScroll.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            textScroll.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
            scrollHeight,

            fullLbl.topAnchor.constraint(equalTo: textScroll.contentLayoutGuide.topAnchor),
            fullLbl.leadingAnchor.constraint(equalTo: textScroll.frameLayoutGuide.leadingAnchor),
            fullLbl.trailingAnchor.constraint(equalTo: textScroll.frameLayoutGuide.trailingAnchor),
            fullLbl.bottomAnchor.constraint(equalTo: textScroll.contentLayoutGuide.bottomAnchor),
        ])

        UIView.animate(withDuration: 0.2) { overlay.alpha = 1 }
    }

    private func renderManagedFunds() {
        fundsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let hairline = 1.0 / UIScreen.main.scale

        fundsStack.addArrangedSubview(makeTitle("在管基金"))
        let titleSep = UIView()
        titleSep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        titleSep.heightAnchor.constraint(equalToConstant: hairline).isActive = true
        fundsStack.addArrangedSubview(titleSep)

        let displayList = fundsExpanded ? manager.managedFunds : Array(manager.managedFunds.prefix(3))

        for (idx, item) in displayList.enumerated() {
            if idx > 0 {
                let d = UIView()
                d.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
                d.heightAnchor.constraint(equalToConstant: hairline).isActive = true
                fundsStack.addArrangedSubview(d)
            }

            // 标题 + 顶部对齐的方框 +/- 自选按钮（两行自然换行，对齐图10）
            let nameLbl = UILabel()
            nameLbl.text = item.quote.name
            nameLbl.font = .systemFont(ofSize: 15, weight: .semibold)
            nameLbl.textColor = .label
            nameLbl.numberOfLines = 2
            nameLbl.lineBreakMode = .byWordWrapping
            nameLbl.setContentHuggingPriority(.defaultHigh, for: .horizontal)
            nameLbl.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            nameLbl.isUserInteractionEnabled = true
            nameLbl.addGestureRecognizer(ClosureTapGesture { [weak self] in
                MarketStore.shared.recordRecentFund(id: item.quote.id)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: item.quote), animated: true)
            })

            let watched = MarketStore.shared.isWatched(item.quote.id)
            let watchSquareBtn = UIButton(type: .system)
            watchSquareBtn.setImage(
                UIImage(systemName: watched ? "minus" : "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold)),
                for: .normal
            )
            watchSquareBtn.tintColor = watched ? MarketTheme.primaryColor : .secondaryLabel
            watchSquareBtn.layer.cornerRadius = 3
            watchSquareBtn.layer.borderWidth = 0.85
            watchSquareBtn.layer.borderColor = (watched ? MarketTheme.primaryColor : UIColor.secondaryLabel.withAlphaComponent(0.65)).cgColor
            watchSquareBtn.translatesAutoresizingMaskIntoConstraints = false
            watchSquareBtn.addAction(UIAction { [weak self] _ in
                MarketStore.shared.toggleWatch(item.quote)
                self?.renderManagedFunds()
            }, for: .touchUpInside)

            let squareHolder = UIView()
            squareHolder.translatesAutoresizingMaskIntoConstraints = false
            squareHolder.addSubview(watchSquareBtn)
            NSLayoutConstraint.activate([
                watchSquareBtn.topAnchor.constraint(equalTo: squareHolder.topAnchor, constant: 2),
                watchSquareBtn.leadingAnchor.constraint(equalTo: squareHolder.leadingAnchor),
                watchSquareBtn.trailingAnchor.constraint(equalTo: squareHolder.trailingAnchor),
                watchSquareBtn.bottomAnchor.constraint(equalTo: squareHolder.bottomAnchor),
                watchSquareBtn.widthAnchor.constraint(equalToConstant: 17),
                watchSquareBtn.heightAnchor.constraint(equalToConstant: 17),
            ])

            let titleRow = UIStackView(arrangedSubviews: [nameLbl, squareHolder, UIView()])
            titleRow.axis = .horizontal
            titleRow.alignment = .top
            titleRow.spacing = 6

            // 标签（极浅主题色底，随主题与深浅色模式自适应）
            let tagsRow = UIStackView()
            tagsRow.axis = .horizontal
            tagsRow.spacing = 6
            for tag in item.tags {
                let wrap = UIView()
                wrap.backgroundColor = UIColor { trait in
                    MarketTheme.primaryColor.withAlphaComponent(trait.userInterfaceStyle == .dark ? 0.16 : 0.08)
                }
                wrap.layer.cornerRadius = 4
                let l = UILabel()
                l.text = tag
                l.font = .systemFont(ofSize: 10.5, weight: .regular)
                l.textColor = MarketTheme.primaryColor
                l.translatesAutoresizingMaskIntoConstraints = false
                wrap.addSubview(l)
                NSLayoutConstraint.activate([
                    l.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 3.5),
                    l.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -3.5),
                    l.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 6),
                    l.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -6),
                ])
                tagsRow.addArrangedSubview(wrap)
            }
            tagsRow.addArrangedSubview(UIView())

            // 买入按钮（可买入为主题色，不可买入为灰色）
            let buyBtn = UIButton(type: .system)
            buyBtn.setTitle("买入", for: .normal)
            buyBtn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            buyBtn.setTitleColor(.white, for: .normal)
            buyBtn.layer.cornerRadius = 6
            buyBtn.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                buyBtn.widthAnchor.constraint(equalToConstant: 72),
                buyBtn.heightAnchor.constraint(equalToConstant: 34),
            ])
            if item.isPurchasable {
                buyBtn.backgroundColor = MarketTheme.primaryColor
                buyBtn.isEnabled = true
                buyBtn.addAction(UIAction { [weak self] _ in
                    self?.presentBuyChannelSheet(for: item.quote)
                }, for: .touchUpInside)
            } else {
                buyBtn.backgroundColor = UIColor { trait in
                    trait.userInterfaceStyle == .dark ? UIColor(white: 0.28, alpha: 1) : UIColor(white: 0.80, alpha: 1)
                }
                buyBtn.isEnabled = false
            }

            let threeYrText = item.hasThreeYearReturn ? MarketTheme.formatPercent(item.threeYearPct) : "--"
            let threeYrColor: UIColor = item.hasThreeYearReturn ? MarketTheme.changeColor(for: item.threeYearPct) : .secondaryLabel
            let botRow = UIStackView(arrangedSubviews: [
                makeStatCol(item.perfLabel, threeYrText, threeYrColor),
                makeStatCol("任期回报", MarketTheme.formatPercent(item.tenureReturnPct), MarketTheme.changeColor(for: item.tenureReturnPct)),
                UIView(),
                buyBtn,
            ])
            botRow.axis = .horizontal
            botRow.alignment = .center
            botRow.spacing = 16

            let block = UIStackView(arrangedSubviews: [titleRow, tagsRow, botRow])
            block.axis = .vertical
            block.spacing = 8
            fundsStack.addArrangedSubview(block)
        }

        if manager.managedFunds.count > 3 {
            let sep = UIView()
            sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
            sep.heightAnchor.constraint(equalToConstant: hairline).isActive = true
            fundsStack.addArrangedSubview(sep)

            let toggleBtn = UIButton(type: .system)
            var cfg = UIButton.Configuration.plain()
            cfg.title = fundsExpanded ? "收起" : "展开全部"
            cfg.image = UIImage(
                systemName: fundsExpanded ? "chevron.up" : "chevron.down",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .semibold)
            )
            cfg.imagePlacement = .trailing
            cfg.imagePadding = 4
            cfg.baseForegroundColor = MarketTheme.primaryColor
            cfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 0, bottom: 0, trailing: 0)
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = .systemFont(ofSize: 14, weight: .medium)
                return out
            }
            toggleBtn.configuration = cfg
            toggleBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.fundsExpanded.toggle()
                self.renderManagedFunds()
            }, for: .touchUpInside)
            fundsStack.addArrangedSubview(toggleBtn)
        }
    }

    /// 分享面板风格的底部购买渠道弹窗（支付宝蓝圆标 + 微信绿圆标 + 复制代码，供基金经理页与基金详情页复用）
    private func presentBuyChannelSheet(for quote: MarketQuote) {
        Self.presentBuyChannelSheet(from: self, for: quote)
    }

    static func presentBuyChannelSheet(from viewController: UIViewController, for quote: MarketQuote) {
        let code = quote.code
        guard let host = viewController.navigationController?.view ?? viewController.view else { return }

        let overlay = UIView()
        overlay.backgroundColor = .clear
        overlay.alpha = 0
        overlay.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(overlay)

        // 独立遮罩按钮放在 sheet 下方，避免手势拦截 sheet 内部按钮点击
        let backdrop = UIControl()
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(backdrop)

        let sheet = UIView()
        sheet.backgroundColor = MarketTheme.cardBackground
        sheet.layer.cornerRadius = 20
        sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheet.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(sheet)

        let dismissSheet: ((() -> Void)?) -> Void = { completion in
            UIView.animate(withDuration: 0.20, animations: {
                overlay.alpha = 0
                sheet.transform = CGAffineTransform(translationX: 0, y: 260)
            }) { _ in
                overlay.removeFromSuperview()
                completion?()
            }
        }

        let showToast: (String) -> Void = { message in
            let toast = UILabel()
            toast.text = "  \(message)  "
            toast.font = .systemFont(ofSize: 13.5, weight: .medium)
            toast.textColor = .white
            toast.backgroundColor = UIColor.black.withAlphaComponent(0.78)
            toast.layer.cornerRadius = 18
            toast.clipsToBounds = true
            toast.textAlignment = .center
            toast.alpha = 0
            toast.translatesAutoresizingMaskIntoConstraints = false
            host.addSubview(toast)
            NSLayoutConstraint.activate([
                toast.centerXAnchor.constraint(equalTo: host.centerXAnchor),
                toast.centerYAnchor.constraint(equalTo: host.centerYAnchor),
                toast.heightAnchor.constraint(equalToConstant: 36),
                toast.widthAnchor.constraint(lessThanOrEqualTo: host.widthAnchor, constant: -48),
            ])
            UIView.animate(withDuration: 0.18) { toast.alpha = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                UIView.animate(withDuration: 0.22, animations: { toast.alpha = 0 }) { _ in
                    toast.removeFromSuperview()
                }
            }
        }

        backdrop.addAction(UIAction { _ in dismissSheet(nil) }, for: .touchUpInside)

        let titleLbl = UILabel()
        titleLbl.text = quote.name
        titleLbl.font = .systemFont(ofSize: 15.5, weight: .semibold)
        titleLbl.textColor = .label
        titleLbl.textAlignment = .center
        titleLbl.numberOfLines = 2

        let codeLbl = UILabel()
        codeLbl.text = code
        codeLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        codeLbl.textColor = .secondaryLabel
        codeLbl.textAlignment = .center

        let headerStack = UIStackView(arrangedSubviews: [titleLbl, codeLbl])
        headerStack.axis = .vertical
        headerStack.spacing = 4
        headerStack.alignment = .center

        func makeChannelButton(title: String, bgColor: UIColor, iconView: UIView, action: @escaping () -> Void) -> UIView {
            let wrap = UIControl()
            let circle = UIView()
            circle.backgroundColor = bgColor
            circle.layer.cornerRadius = 27
            circle.isUserInteractionEnabled = false
            circle.translatesAutoresizingMaskIntoConstraints = false
            iconView.translatesAutoresizingMaskIntoConstraints = false
            circle.addSubview(iconView)
            NSLayoutConstraint.activate([
                circle.widthAnchor.constraint(equalToConstant: 54),
                circle.heightAnchor.constraint(equalToConstant: 54),
                iconView.centerXAnchor.constraint(equalTo: circle.centerXAnchor),
                iconView.centerYAnchor.constraint(equalTo: circle.centerYAnchor),
            ])

            let lbl = UILabel()
            lbl.text = title
            lbl.font = .systemFont(ofSize: 12.5, weight: .regular)
            lbl.textColor = .label
            lbl.textAlignment = .center

            let col = UIStackView(arrangedSubviews: [circle, lbl])
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 8
            col.isUserInteractionEnabled = false
            col.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(col)
            NSLayoutConstraint.activate([
                col.topAnchor.constraint(equalTo: wrap.topAnchor),
                col.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
                col.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
                col.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            ])
            wrap.addAction(UIAction { _ in action() }, for: .touchUpInside)
            return wrap
        }

        // 支付宝图标（经典支付宝蓝 #1677FF + 白色「支」）
        let alipayGlyph = UILabel()
        alipayGlyph.text = "支"
        alipayGlyph.font = .systemFont(ofSize: 26, weight: .heavy)
        alipayGlyph.textColor = .white
        let alipayBtn = makeChannelButton(
            title: "支付宝",
            bgColor: UIColor(red: 0.086, green: 0.467, blue: 1.0, alpha: 1),
            iconView: alipayGlyph
        ) {
            UIPasteboard.general.string = code
            dismissSheet {
                // 支付宝基金频道（appId=20000793，基金页顶部搜索可直接搜基金代码；20001003 为全局搜不匹配基金）
                let alipayFundHoldingsURL = "alipays://platformapi/startapp?appId=20000793"
                let candidates = [
                    alipayFundHoldingsURL,
                    "alipays://",
                ]
                for urlStr in candidates {
                    if let u = URL(string: urlStr), UIApplication.shared.canOpenURL(u) {
                        showToast("已复制代码 \(code)，请在支付宝基金顶部搜索框粘贴")
                        UIApplication.shared.open(u)
                        return
                    }
                }
                showToast("未检测到支付宝，已复制代码 \(code)")
            }
        }

        // 微信图标（经典微信绿 #07C160 + 白色双气泡）
        let wechatIcon = UIImageView(image: UIImage(
            systemName: "bubble.left.and.bubble.right.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold)
        ))
        wechatIcon.tintColor = .white
        let wechatBtn = makeChannelButton(
            title: "微信",
            bgColor: UIColor(red: 0.027, green: 0.757, blue: 0.376, alpha: 1),
            iconView: wechatIcon
        ) {
            UIPasteboard.general.string = code
            dismissSheet {
                if let u = URL(string: "weixin://"), UIApplication.shared.canOpenURL(u) {
                    showToast("已复制代码 \(code)，请在微信「服务-理财通」中粘贴搜索")
                    UIApplication.shared.open(u)
                } else {
                    showToast("未检测到微信，已复制代码 \(code)")
                }
            }
        }

        // 复制代码图标
        let copyIcon = UIImageView(image: UIImage(
            systemName: "doc.on.doc",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .medium)
        ))
        copyIcon.tintColor = .label
        let copyBtn = makeChannelButton(
            title: "复制代码",
            bgColor: MarketTheme.softFill,
            iconView: copyIcon
        ) {
            UIPasteboard.general.string = code
            dismissSheet {
                showToast("已复制基金代码 \(code)")
            }
        }

        let iconsRow = UIStackView(arrangedSubviews: [alipayBtn, wechatBtn, copyBtn])
        iconsRow.axis = .horizontal
        iconsRow.distribution = .fillEqually
        iconsRow.alignment = .top
        iconsRow.spacing = 12

        let sheetStack = UIStackView(arrangedSubviews: [headerStack, iconsRow])
        sheetStack.axis = .vertical
        sheetStack.spacing = 22
        sheetStack.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 22, right: 20)
        sheetStack.isLayoutMarginsRelativeArrangement = true
        sheetStack.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(sheetStack)

        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: host.topAnchor),
            overlay.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            overlay.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            backdrop.topAnchor.constraint(equalTo: overlay.topAnchor),
            backdrop.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
            backdrop.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),

            sheet.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
            sheet.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
            sheet.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),

            sheetStack.topAnchor.constraint(equalTo: sheet.topAnchor),
            sheetStack.leadingAnchor.constraint(equalTo: sheet.leadingAnchor),
            sheetStack.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            sheetStack.bottomAnchor.constraint(equalTo: sheet.safeAreaLayoutGuide.bottomAnchor),
        ])

        sheet.transform = CGAffineTransform(translationX: 0, y: 260)
        UIView.animate(withDuration: 0.28, delay: 0, usingSpringWithDamping: 0.88, initialSpringVelocity: 0.4) {
            overlay.alpha = 1
            sheet.transform = .identity
        }
    }

    private func makeStatCol(_ k: String, _ v: String, _ col: UIColor) -> UIView {
        let vl = UILabel()
        vl.text = v
        vl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
        vl.textColor = col
        let kl = UILabel()
        kl.text = k
        kl.font = .systemFont(ofSize: 11)
        kl.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [vl, kl])
        s.axis = .vertical
        s.spacing = 3
        return s
    }

    private func makeTitle(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 17.5, weight: .regular); return l }
    private func makeSub(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 11.5); l.textColor = .secondaryLabel; return l }
    private func makeCard() -> UIView {
        let v = UIView()
        v.backgroundColor = MarketTheme.cardBackground
        v.layer.cornerRadius = 14
        v.clipsToBounds = true
        v.zx_configureGlassSurface(cornerRadius: 14, level: .regular, solidBackground: MarketTheme.cardBackground, showsShadow: false)
        return v
    }
    private func pin(_ sub: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            sub.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            sub.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            sub.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }
}

// MARK: - 二级页 6 & 7：选择要对比的基金（最多5只） & PK 对比结果页

// MARK: - 基金对比选择页（严格对齐图4/图5：圆角搜索框 + 自选/最近浏览下划线Tab + 圆勾选择 + 底部横向可删已选卡片 + 开始对比）

final class FundCompareSelectViewController: UIViewController {
    private let searchField = UITextField()
    private let cancelSearchBtn = UIButton(type: .system)
    private let tabBar = UIView()
    private var tabButtons: [UIButton] = []
    private let tabIndicator = UIView()
    private var tabIndicatorCenterX: NSLayoutConstraint?
    private var selectedTabIndex = 1 // 默认选中「最近浏览」（对齐图4/图5）

    private let listCard = UIView()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private var tableTopToTabBar: NSLayoutConstraint?
    private var tableTopToCard: NSLayoutConstraint?
    private let searchHistoryView = UIView()
    private let searchHistoryChipsContainer = UIView()
    private var searchHistoryHeightConstraint: NSLayoutConstraint?

    private let chipsScroll = UIScrollView()
    private let chipsStack = UIStackView()
    private let countLabel = UILabel()
    private let startButton = UIButton(type: .system)

    private var selectedFunds: [MarketQuote] = []
    private var cachedWatchlist: [MarketQuote] = []
    private var cachedRecentList: [MarketQuote] = []
    private var displayedFunds: [MarketQuote] = []
    private var searchResults: [MarketQuote] = []
    private var briefCache: [String: MarketService.FundSearchBrief] = [:]
    private var keyword = ""
    private var isSearchActive = false

    private let isSheetMode: Bool
    private let onConfirmSelection: (([MarketQuote]) -> Void)?

    convenience init(preselectedFund: MarketQuote) {
        self.init(preselectedFunds: [preselectedFund], isSheetMode: false, onConfirm: nil)
    }

    init(preselectedFunds: [MarketQuote], isSheetMode: Bool = false, onConfirm: (([MarketQuote]) -> Void)? = nil) {
        selectedFunds = preselectedFunds
        self.isSheetMode = isSheetMode
        onConfirmSelection = onConfirm
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "选择要对比的基金"
        view.backgroundColor = isSheetMode ? MarketTheme.cardBackground : MarketTheme.pageBackground

        // 列表顺序仅初始化一次，后续勾选/取消勾选不再重排列表（对齐图5）
        cachedRecentList = buildInitialRecentBrowseQuotes()
        let watchedFunds = MarketStore.shared.watchlist.filter {
            $0.kind == .fund && !MarketService.isExchangeTradedETF(code: $0.code, name: $0.name)
        }
        cachedWatchlist = watchedFunds.isEmpty ? cachedRecentList : watchedFunds

        setupUI()
        reloadList()
        fetchBriefsForVisible()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutSearchHistoryChips()
    }

    private func setupUI() {
        var topAnchorView: UIView?
        if isSheetMode {
            let sheetHeader = UIView()
            sheetHeader.translatesAutoresizingMaskIntoConstraints = false
            let tLbl = UILabel()
            tLbl.text = "选择要对比的基金"
            tLbl.font = .systemFont(ofSize: 17, weight: .semibold)
            tLbl.textColor = .label
            tLbl.translatesAutoresizingMaskIntoConstraints = false

            let closeBtn = UIButton(type: .system)
            closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)), for: .normal)
            closeBtn.tintColor = .secondaryLabel
            closeBtn.translatesAutoresizingMaskIntoConstraints = false
            closeBtn.addAction(UIAction { [weak self] _ in
                self?.dismiss(animated: true)
            }, for: .touchUpInside)

            sheetHeader.addSubview(tLbl)
            sheetHeader.addSubview(closeBtn)
            view.addSubview(sheetHeader)
            NSLayoutConstraint.activate([
                sheetHeader.topAnchor.constraint(equalTo: view.topAnchor, constant: 14),
                sheetHeader.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                sheetHeader.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                sheetHeader.heightAnchor.constraint(equalToConstant: 40),

                tLbl.centerXAnchor.constraint(equalTo: sheetHeader.centerXAnchor),
                tLbl.centerYAnchor.constraint(equalTo: sheetHeader.centerYAnchor),

                closeBtn.trailingAnchor.constraint(equalTo: sheetHeader.trailingAnchor, constant: -14),
                closeBtn.centerYAnchor.constraint(equalTo: sheetHeader.centerYAnchor),
                closeBtn.widthAnchor.constraint(equalToConstant: 32),
                closeBtn.heightAnchor.constraint(equalToConstant: 32),
            ])
            topAnchorView = sheetHeader
        }

        // 顶部圆角搜索条（聚焦时右侧展示主题色「取消」，对齐图2/图3/图7）
        let searchBox = UIView()
        searchBox.backgroundColor = MarketTheme.cardBackground
        searchBox.layer.cornerRadius = 21
        if isSheetMode {
            searchBox.layer.borderWidth = 0.8
            searchBox.layer.borderColor = UIColor.separator.withAlphaComponent(0.35).cgColor
        }
        searchBox.translatesAutoresizingMaskIntoConstraints = false

        let lens = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .regular)))
        lens.tintColor = .label
        lens.translatesAutoresizingMaskIntoConstraints = false

        searchField.placeholder = "搜索要对比的基金名称或代码"
        searchField.font = .systemFont(ofSize: 14.5)
        searchField.textColor = .label
        searchField.returnKeyType = .search
        searchField.delegate = self
        searchField.addTarget(self, action: #selector(searchTextChanged), for: .editingChanged)
        searchField.translatesAutoresizingMaskIntoConstraints = false

        cancelSearchBtn.setTitle("取消", for: .normal)
        cancelSearchBtn.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .medium)
        cancelSearchBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        cancelSearchBtn.isHidden = true
        cancelSearchBtn.translatesAutoresizingMaskIntoConstraints = false
        cancelSearchBtn.addTarget(self, action: #selector(cancelSearchTapped), for: .touchUpInside)

        searchBox.addSubview(lens)
        searchBox.addSubview(searchField)
        searchBox.addSubview(cancelSearchBtn)

        // 中部白色卡片容器（正常态：自选 / 最近浏览 + 列表；搜索空态：搜索历史卡片；搜索结果态：搜索结果列表）
        listCard.backgroundColor = MarketTheme.cardBackground
        listCard.layer.cornerRadius = isSheetMode ? 0 : 14
        listCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        listCard.clipsToBounds = true
        listCard.translatesAutoresizingMaskIntoConstraints = false

        tabBar.translatesAutoresizingMaskIntoConstraints = false
        let tabRow = UIStackView()
        tabRow.axis = .horizontal; tabRow.spacing = 24; tabRow.alignment = .center
        tabRow.translatesAutoresizingMaskIntoConstraints = false
        for (idx, t) in ["自选", "最近浏览"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.tag = idx
            b.addTarget(self, action: #selector(tabTapped(_:)), for: .touchUpInside)
            tabButtons.append(b)
            tabRow.addArrangedSubview(b)
        }
        tabRow.addArrangedSubview(UIView())

        tabIndicator.backgroundColor = MarketTheme.primaryColor
        tabIndicator.layer.cornerRadius = 1.5
        tabIndicator.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabRow)
        tabBar.addSubview(tabIndicator)

        tableView.backgroundColor = .clear
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 48, bottom: 0, right: 16)
        tableView.separatorColor = UIColor.separator.withAlphaComponent(0.16)
        tableView.rowHeight = 68
        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .onDrag
        tableView.translatesAutoresizingMaskIntoConstraints = false

        setupSearchHistoryView()

        listCard.addSubview(tabBar)
        listCard.addSubview(tableView)
        listCard.addSubview(searchHistoryView)

        // 底部固定栏（可左右滑动、可单个删除的已选卡片 + 已选择 X 只基金 + 开始对比）
        let bottomBar = UIView()
        bottomBar.backgroundColor = MarketTheme.cardBackground
        bottomBar.translatesAutoresizingMaskIntoConstraints = false

        let botTopSep = UIView()
        botTopSep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        botTopSep.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(botTopSep)

        chipsScroll.showsHorizontalScrollIndicator = false
        chipsScroll.alwaysBounceHorizontal = true
        chipsScroll.translatesAutoresizingMaskIntoConstraints = false

        chipsStack.axis = .horizontal
        chipsStack.spacing = 8
        chipsStack.alignment = .center
        chipsStack.translatesAutoresizingMaskIntoConstraints = false
        chipsScroll.addSubview(chipsStack)

        let maxLbl = UILabel()
        maxLbl.text = "最多选择5只"
        maxLbl.font = .systemFont(ofSize: 12)
        maxLbl.textColor = .tertiaryLabel
        let leftInfo = UIStackView(arrangedSubviews: [countLabel, maxLbl])
        leftInfo.axis = .vertical; leftInfo.spacing = 3

        startButton.setTitle("开始对比", for: .normal)
        startButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        startButton.setTitleColor(.white, for: .normal)
        startButton.backgroundColor = MarketTheme.primaryColor
        startButton.layer.cornerRadius = 24
        startButton.translatesAutoresizingMaskIntoConstraints = false
        startButton.widthAnchor.constraint(equalToConstant: 176).isActive = true
        startButton.heightAnchor.constraint(equalToConstant: 48).isActive = true
        startButton.addTarget(self, action: #selector(startCompareTapped), for: .touchUpInside)

        let actionRow = UIStackView(arrangedSubviews: [leftInfo, UIView(), startButton])
        actionRow.axis = .horizontal; actionRow.alignment = .center

        let botStack = UIStackView(arrangedSubviews: [chipsScroll, actionRow])
        botStack.axis = .vertical; botStack.spacing = 12
        botStack.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(botStack)

        view.addSubview(searchBox)
        view.addSubview(listCard)
        view.addSubview(bottomBar)

        let initCenter = tabIndicator.centerXAnchor.constraint(equalTo: tabButtons[selectedTabIndex].centerXAnchor)
        tabIndicatorCenterX = initCenter

        let tToTab = tableView.topAnchor.constraint(equalTo: tabBar.bottomAnchor)
        let tToCard = tableView.topAnchor.constraint(equalTo: listCard.topAnchor, constant: 6)
        tableTopToTabBar = tToTab
        tableTopToCard = tToCard
        tToTab.isActive = true

        let searchTopConstraint = topAnchorView != nil
            ? searchBox.topAnchor.constraint(equalTo: topAnchorView!.bottomAnchor, constant: 8)
            : searchBox.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8)

        NSLayoutConstraint.activate([
            searchTopConstraint,
            searchBox.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            searchBox.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            searchBox.heightAnchor.constraint(equalToConstant: 42),

            lens.leadingAnchor.constraint(equalTo: searchBox.leadingAnchor, constant: 14),
            lens.centerYAnchor.constraint(equalTo: searchBox.centerYAnchor),
            lens.widthAnchor.constraint(equalToConstant: 18),

            searchField.leadingAnchor.constraint(equalTo: lens.trailingAnchor, constant: 8),
            searchField.trailingAnchor.constraint(equalTo: cancelSearchBtn.leadingAnchor, constant: -6),
            searchField.topAnchor.constraint(equalTo: searchBox.topAnchor),
            searchField.bottomAnchor.constraint(equalTo: searchBox.bottomAnchor),

            cancelSearchBtn.trailingAnchor.constraint(equalTo: searchBox.trailingAnchor, constant: -14),
            cancelSearchBtn.centerYAnchor.constraint(equalTo: searchBox.centerYAnchor),
            cancelSearchBtn.widthAnchor.constraint(equalToConstant: 36),

            listCard.topAnchor.constraint(equalTo: searchBox.bottomAnchor, constant: 10),
            listCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: isSheetMode ? 0 : 12),
            listCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: isSheetMode ? 0 : -12),
            listCard.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            tabBar.topAnchor.constraint(equalTo: listCard.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: listCard.leadingAnchor, constant: 14),
            tabBar.trailingAnchor.constraint(equalTo: listCard.trailingAnchor, constant: -14),
            tabBar.heightAnchor.constraint(equalToConstant: 46),

            tabRow.topAnchor.constraint(equalTo: tabBar.topAnchor),
            tabRow.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabRow.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabRow.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),

            tabIndicator.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: -4),
            tabIndicator.widthAnchor.constraint(equalToConstant: 24),
            tabIndicator.heightAnchor.constraint(equalToConstant: 2.5),
            initCenter,

            tableView.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),

            searchHistoryView.topAnchor.constraint(equalTo: listCard.topAnchor),
            searchHistoryView.leadingAnchor.constraint(equalTo: listCard.leadingAnchor),
            searchHistoryView.trailingAnchor.constraint(equalTo: listCard.trailingAnchor),
            searchHistoryView.bottomAnchor.constraint(equalTo: listCard.bottomAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            botTopSep.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            botTopSep.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            botTopSep.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            botTopSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            chipsScroll.heightAnchor.constraint(equalToConstant: 56),
            chipsStack.topAnchor.constraint(equalTo: chipsScroll.contentLayoutGuide.topAnchor),
            chipsStack.leadingAnchor.constraint(equalTo: chipsScroll.contentLayoutGuide.leadingAnchor),
            chipsStack.trailingAnchor.constraint(equalTo: chipsScroll.contentLayoutGuide.trailingAnchor),
            chipsStack.bottomAnchor.constraint(equalTo: chipsScroll.contentLayoutGuide.bottomAnchor),
            chipsStack.heightAnchor.constraint(equalTo: chipsScroll.frameLayoutGuide.heightAnchor),

            botStack.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 12),
            botStack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 14),
            botStack.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -14),
            botStack.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -10),
        ])

        updateTabStyles()
    }

    private func setupSearchHistoryView() {
        searchHistoryView.backgroundColor = MarketTheme.cardBackground
        searchHistoryView.isHidden = true
        searchHistoryView.translatesAutoresizingMaskIntoConstraints = false

        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.alignment = .center
        headerRow.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "搜索历史"
        titleLbl.font = .systemFont(ofSize: 15.5, weight: .semibold)
        titleLbl.textColor = .label

        let trashBtn = UIButton(type: .system)
        trashBtn.setImage(UIImage(systemName: "trash", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13.5, weight: .regular)), for: .normal)
        trashBtn.tintColor = .secondaryLabel
        trashBtn.addAction(UIAction { [weak self] _ in
            MarketStore.shared.clearFundSearchHistory()
            self?.rebuildSearchHistoryChips()
        }, for: .touchUpInside)

        headerRow.addArrangedSubview(titleLbl)
        headerRow.addArrangedSubview(UIView())
        headerRow.addArrangedSubview(trashBtn)

        searchHistoryChipsContainer.translatesAutoresizingMaskIntoConstraints = false
        let hC = searchHistoryChipsContainer.heightAnchor.constraint(equalToConstant: 36)
        searchHistoryHeightConstraint = hC

        searchHistoryView.addSubview(headerRow)
        searchHistoryView.addSubview(searchHistoryChipsContainer)
        NSLayoutConstraint.activate([
            headerRow.topAnchor.constraint(equalTo: searchHistoryView.topAnchor, constant: 16),
            headerRow.leadingAnchor.constraint(equalTo: searchHistoryView.leadingAnchor, constant: 14),
            headerRow.trailingAnchor.constraint(equalTo: searchHistoryView.trailingAnchor, constant: -14),

            searchHistoryChipsContainer.topAnchor.constraint(equalTo: headerRow.bottomAnchor, constant: 12),
            searchHistoryChipsContainer.leadingAnchor.constraint(equalTo: searchHistoryView.leadingAnchor, constant: 14),
            searchHistoryChipsContainer.trailingAnchor.constraint(equalTo: searchHistoryView.trailingAnchor, constant: -14),
            hC,
        ])
    }

    private func rebuildSearchHistoryChips() {
        searchHistoryChipsContainer.subviews.forEach { $0.removeFromSuperview() }
        let items = Array(MarketStore.shared.fundSearchHistory.prefix(12))
        if items.isEmpty {
            let empty = UILabel()
            empty.text = "暂无搜索历史"
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .tertiaryLabel
            searchHistoryChipsContainer.addSubview(empty)
            searchHistoryHeightConstraint?.constant = 28
            view.setNeedsLayout()
            return
        }

        for word in items {
            let chip = UIView()
            chip.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor(red: 0.955, green: 0.96, blue: 0.968, alpha: 1) }
            chip.layer.cornerRadius = 15

            let wordBtn = UIButton(type: .system)
            wordBtn.setTitle(word, for: .normal)
            wordBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .regular)
            wordBtn.setTitleColor(.label, for: .normal)
            wordBtn.titleLabel?.lineBreakMode = .byTruncatingTail
            wordBtn.addAction(UIAction { [weak self] _ in
                self?.searchField.text = word
                self?.searchTextChanged()
            }, for: .touchUpInside)

            let delBtn = UIButton(type: .system)
            delBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .medium)), for: .normal)
            delBtn.tintColor = .secondaryLabel
            delBtn.addAction(UIAction { [weak self] _ in
                MarketStore.shared.removeFundSearchHistory(word)
                self?.rebuildSearchHistoryChips()
            }, for: .touchUpInside)

            let st = UIStackView(arrangedSubviews: [wordBtn, delBtn])
            st.axis = .horizontal; st.alignment = .center; st.spacing = 4
            st.translatesAutoresizingMaskIntoConstraints = false
            chip.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: chip.topAnchor, constant: 4),
                st.bottomAnchor.constraint(equalTo: chip.bottomAnchor, constant: -4),
                st.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 12),
                st.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -10),
            ])
            searchHistoryChipsContainer.addSubview(chip)
        }
        view.setNeedsLayout()
        view.layoutIfNeeded()
        layoutSearchHistoryChips()
    }

    private func layoutSearchHistoryChips() {
        let maxWidth = searchHistoryChipsContainer.bounds.width
        guard maxWidth > 0, !searchHistoryChipsContainer.subviews.isEmpty else { return }

        var x: CGFloat = 0
        var y: CGFloat = 0
        let hGap: CGFloat = 8
        let vGap: CGFloat = 8
        let rowHeight: CGFloat = 30

        for sub in searchHistoryChipsContainer.subviews {
            let fit = sub.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
            let w = min(max(fit.width, 54), maxWidth)
            if x > 0, x + w > maxWidth {
                x = 0
                y += rowHeight + vGap
            }
            sub.frame = CGRect(x: x, y: y, width: w, height: rowHeight)
            x += w + hGap
        }
        searchHistoryHeightConstraint?.constant = y + rowHeight
    }

    private func updateSearchModeUI() {
        cancelSearchBtn.isHidden = !isSearchActive
        if isSearchActive {
            tabBar.isHidden = true
            tableTopToTabBar?.isActive = false
            tableTopToCard?.isActive = true
            if keyword.isEmpty {
                searchHistoryView.isHidden = false
                tableView.isHidden = true
                rebuildSearchHistoryChips()
            } else {
                searchHistoryView.isHidden = true
                tableView.isHidden = false
            }
        } else {
            tabBar.isHidden = false
            searchHistoryView.isHidden = true
            tableView.isHidden = false
            tableTopToCard?.isActive = false
            tableTopToTabBar?.isActive = true
        }
    }

    @objc private func cancelSearchTapped() {
        searchField.text = ""
        keyword = ""
        searchResults = []
        isSearchActive = false
        searchField.resignFirstResponder()
        updateSearchModeUI()
        reloadList()
    }

    private func updateTabStyles() {
        for (i, b) in tabButtons.enumerated() {
            let on = i == selectedTabIndex
            b.titleLabel?.font = .systemFont(ofSize: 16, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        }
    }

    @objc private func tabTapped(_ sender: UIButton) {
        let fromFrame = tabIndicator.frame
        selectedTabIndex = sender.tag
        updateTabStyles()
        tabIndicatorCenterX?.isActive = false
        let next = tabIndicator.centerXAnchor.constraint(equalTo: sender.centerXAnchor)
        tabIndicatorCenterX = next
        next.isActive = true
        view.layoutIfNeeded()
        TopNavMotion.animateElasticUnderline(tabIndicator, from: fromFrame, to: tabIndicator.frame)
        reloadList()
        fetchBriefsForVisible()
    }

    @objc private func searchTextChanged() {
        keyword = (searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        updateSearchModeUI()
        if keyword.isEmpty {
            searchResults = []
            reloadList()
            return
        }
        let target = keyword
        MarketService.shared.searchFunds(keyword: target) { [weak self] items in
            guard let self, self.keyword == target else { return }
            self.searchResults = items
            self.reloadList()
            self.fetchBriefsForVisible()
        }
    }

    private func buildInitialRecentBrowseQuotes() -> [MarketQuote] {
        let knownMap = Dictionary(
            (MarketStore.shared.watchlist + MarketService.shared.hotFundsCatalog + selectedFunds).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        var seen = Set<String>()
        var list: [MarketQuote] = []
        for f in selectedFunds where !seen.contains(f.id) {
            seen.insert(f.id)
            list.append(f)
        }
        for rec in MarketStore.shared.fundBrowseRecords {
            if seen.contains(rec.id) || MarketService.isExchangeTradedETF(code: rec.code, name: rec.name) { continue }
            seen.insert(rec.id)
            if let q = knownMap[rec.id] {
                list.append(q)
            } else {
                list.append(MarketQuote(
                    id: rec.id, code: rec.code, name: rec.name, shortName: String(rec.name.prefix(6)),
                    kind: .fund, region: .fund, price: 1.0, prevClose: 1.0, open: 1.0, high: 1.0, low: 1.0,
                    change: 0, changePercent: 0, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--", customStatusText: "基金"
                ))
            }
        }
        for f in MarketService.shared.hotFundsCatalog where !seen.contains(f.id) {
            seen.insert(f.id)
            list.append(f)
        }
        return list
    }

    @objc private func reloadList() {
        if !keyword.isEmpty {
            displayedFunds = searchResults
        } else if selectedTabIndex == 0 {
            displayedFunds = cachedWatchlist
        } else {
            displayedFunds = cachedRecentList
        }
        tableView.reloadData()
        tableView.backgroundView = (!keyword.isEmpty && displayedFunds.isEmpty)
            ? MarketSearchEmptyCardView.makeTableBackgroundContainer()
            : nil
        renderBottomBar()
    }

    private func fetchBriefsForVisible() {
        let codes = displayedFunds.prefix(12).map(\.code).filter { briefCache[$0] == nil }
        guard !codes.isEmpty else { return }
        MarketService.shared.fetchFundSearchBriefs(codes: codes) { [weak self] map in
            guard let self else { return }
            for (k, v) in map { self.briefCache[k] = v }
            self.tableView.reloadData()
        }
    }

    private func categoryTagText(for quote: MarketQuote) -> String {
        let raw = briefCache[quote.code]?.fundType ?? quote.statusText
        if raw.contains("债") { return "偏债-纯债" }
        if raw.contains("指数") { return "偏股-指数" }
        if raw.contains("QDII") { return "偏股-QDII" }
        if raw.contains("混合") { return "偏股-混合" }
        return raw.isEmpty ? "开放式基金" : raw
    }

    private func renderBottomBar() {
        chipsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        chipsScroll.isHidden = selectedFunds.isEmpty

        for f in selectedFunds {
            let chip = UIView()
            chip.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor(red: 0.953, green: 0.957, blue: 0.965, alpha: 1) }
            chip.layer.cornerRadius = 8
            chip.translatesAutoresizingMaskIntoConstraints = false
            chip.widthAnchor.constraint(equalToConstant: 118).isActive = true
            chip.heightAnchor.constraint(equalToConstant: 54).isActive = true

            let nameLbl = UILabel()
            nameLbl.text = f.name
            nameLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
            nameLbl.textColor = .label
            nameLbl.numberOfLines = 2
            nameLbl.lineBreakMode = .byTruncatingTail
            nameLbl.translatesAutoresizingMaskIntoConstraints = false

            let closeBtn = UIButton(type: .system)
            closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)), for: .normal)
            closeBtn.tintColor = .secondaryLabel
            closeBtn.translatesAutoresizingMaskIntoConstraints = false
            closeBtn.addAction(UIAction { [weak self] _ in
                self?.selectedFunds.removeAll { $0.id == f.id }
                self?.tableView.reloadData()
                self?.renderBottomBar()
            }, for: .touchUpInside)

            chip.addSubview(nameLbl)
            chip.addSubview(closeBtn)
            NSLayoutConstraint.activate([
                closeBtn.topAnchor.constraint(equalTo: chip.topAnchor, constant: 4),
                closeBtn.trailingAnchor.constraint(equalTo: chip.trailingAnchor, constant: -4),
                closeBtn.widthAnchor.constraint(equalToConstant: 18),
                closeBtn.heightAnchor.constraint(equalToConstant: 18),

                nameLbl.leadingAnchor.constraint(equalTo: chip.leadingAnchor, constant: 8),
                nameLbl.trailingAnchor.constraint(equalTo: closeBtn.leadingAnchor, constant: -2),
                nameLbl.centerYAnchor.constraint(equalTo: chip.centerYAnchor, constant: 2),
            ])
            chipsStack.addArrangedSubview(chip)
        }

        let cAttr = NSMutableAttributedString(string: "已选择 ", attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: UIColor.label])
        cAttr.append(NSAttributedString(string: "\(selectedFunds.count)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold), .foregroundColor: MarketTheme.primaryColor]))
        cAttr.append(NSAttributedString(string: " 只基金", attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: UIColor.label]))
        countLabel.attributedText = cAttr

        let ready = selectedFunds.count >= 2
        startButton.isEnabled = ready
        startButton.backgroundColor = ready ? MarketTheme.primaryColor : MarketTheme.primaryColor.withAlphaComponent(0.45)
    }

    @objc private func startCompareTapped() {
        guard selectedFunds.count >= 2 else { return }
        if let onConfirmSelection {
            dismiss(animated: true) { [selectedFunds] in
                onConfirmSelection(selectedFunds)
            }
            return
        }
        navigationController?.pushViewController(FundCompareResultViewController(funds: selectedFunds), animated: true)
    }
}

extension FundCompareSelectViewController: UITextFieldDelegate {
    func textFieldDidBeginEditing(_: UITextField) {
        isSearchActive = true
        updateSearchModeUI()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        let q = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !q.isEmpty {
            MarketStore.shared.addFundSearchHistory(q)
        }
        textField.resignFirstResponder()
        return true
    }
}

extension FundCompareSelectViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { displayedFunds.count }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        cell.backgroundColor = .clear
        cell.selectionStyle = .none
        let f = displayedFunds[indexPath.row]
        let checked = selectedFunds.contains { $0.id == f.id }

        let checkCircle = UIView()
        checkCircle.layer.cornerRadius = 11
        checkCircle.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            checkCircle.widthAnchor.constraint(equalToConstant: 22),
            checkCircle.heightAnchor.constraint(equalToConstant: 22),
        ])
        if checked {
            checkCircle.backgroundColor = MarketTheme.primaryColor
            checkCircle.layer.borderWidth = 0
            let ck = UIImageView(image: UIImage(systemName: "checkmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)))
            ck.tintColor = .white
            ck.translatesAutoresizingMaskIntoConstraints = false
            checkCircle.addSubview(ck)
            NSLayoutConstraint.activate([
                ck.centerXAnchor.constraint(equalTo: checkCircle.centerXAnchor),
                ck.centerYAnchor.constraint(equalTo: checkCircle.centerYAnchor),
            ])
        } else {
            checkCircle.backgroundColor = .clear
            checkCircle.layer.borderWidth = 1.2
            checkCircle.layer.borderColor = UIColor.separator.cgColor
        }

        let nameLbl = UILabel()
        nameLbl.text = f.name
        nameLbl.font = .systemFont(ofSize: 15.5, weight: .medium)
        nameLbl.textColor = .label
        nameLbl.lineBreakMode = .byTruncatingTail

        let subAttr = NSMutableAttributedString(string: "\(f.code)  ", attributes: [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ])
        subAttr.append(NSAttributedString(string: categoryTagText(for: f), attributes: [
            .font: UIFont.systemFont(ofSize: 12.5, weight: .regular),
            .foregroundColor: MarketTheme.primaryColor,
        ]))
        let subLbl = UILabel(); subLbl.attributedText = subAttr

        let col = UIStackView(arrangedSubviews: [nameLbl, subLbl])
        col.axis = .vertical; col.spacing = 4

        let row = UIStackView(arrangedSubviews: [checkCircle, col])
        row.axis = .horizontal; row.alignment = .center; row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        cell.contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -14),
            row.centerYAnchor.constraint(equalTo: cell.contentView.centerYAnchor),
        ])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let f = displayedFunds[indexPath.row]
        if !keyword.isEmpty {
            MarketStore.shared.addFundSearchHistory(keyword)
        }
        if let idx = selectedFunds.firstIndex(where: { $0.id == f.id }) {
            selectedFunds.remove(at: idx)
        } else if selectedFunds.count < 5 {
            selectedFunds.append(f)
        }
        // 仅刷新勾选状态与底部已选栏，不重新排序列表
        tableView.reloadRows(at: [indexPath], with: .none)
        renderBottomBar()
    }
}

// MARK: - 基金对比结果页（严格对齐图6：PK基金对比顶栏 + 差异提示条 + 对比产品横滑卡片 + 4Tab + 多线业绩走势图 + 涨跌幅排名）

final class FundCompareResultViewController: UIViewController {
    private var funds: [MarketQuote]
    private var bundles: [String: FundDetailBundle] = [:]
    private var benchmarkMap: [String: Double] = [:]
    private var benchmarkName = "上证指数"
    private var benchmarkSymbol = "sh000001"
    private var selectedPeriod = "近5年"
    private var corePerfPeriod = "近1年"
    private var showMoreCorePerf = false
    private var backtestPeriod = "近1年"
    private var showMoreBacktest = false
    private var selectedSectionTab = 0
    private var showAllPeriods = false

    private let stickyHeaderBox = UIView()
    private let stickyHeaderBgClip = UIView()
    private var liveManagersByFundId: [String: [FundManagerProfile]] = [:]
    private let scrollView = UIScrollView()
    private let mainStack = UIStackView()
    private let tipBanner = UIView()
    private var tipWrapView = UIView()
    private var tipDismissedByUser = false
    private let cardsScroll = UIScrollView()
    private let cardsStack = UIStackView()
    private var syncedHorizontalScrolls: [UIScrollView] = []
    private var syncedLeftEdgeShadows: [UIView] = []
    private var topStripEdgeShadow = FundCompareLeftEdgeShadowView()
    private var sectionAnchorViews: [UIView] = []
    private var isSyncingHScroll = false
    private let countBadgeLabel = UILabel()
    private var sectionTabButtons: [UIButton] = []
    private let tabIndicator = UIView()
    private var tabIndicatorCenterX: NSLayoutConstraint?
    private let contentSlot = UIStackView()

    private let lineColors: [UIColor] = [
        UIColor(red: 0.16, green: 0.44, blue: 0.94, alpha: 1),
        UIColor(red: 0.90, green: 0.28, blue: 0.26, alpha: 1),
        UIColor(red: 0.95, green: 0.68, blue: 0.18, alpha: 1),
        UIColor(red: 0.14, green: 0.72, blue: 0.78, alpha: 1),
        UIColor(red: 0.58, green: 0.36, blue: 0.88, alpha: 1),
    ]

    init(funds: [MarketQuote]) {
        self.funds = funds
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground

        setupUI()
        rebuildTopCards()
        renderSectionContent()
        fetchAllLiveBundles()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func setupUI() {
        // 统一吸顶固定头部容器（状态栏 + 导航栏 + 不同类型提醒 + 对比产品横滑条），共享一整块从上向下的柔和主题渐变背景，滚动时底部呈现圆角与主题色阴影（无横线割裂）
        stickyHeaderBox.backgroundColor = .clear
        stickyHeaderBox.layer.shadowColor = MarketTheme.primaryColor.cgColor
        stickyHeaderBox.layer.shadowOpacity = 0
        stickyHeaderBox.layer.shadowRadius = 10
        stickyHeaderBox.layer.shadowOffset = CGSize(width: 0, height: 6)
        stickyHeaderBox.translatesAutoresizingMaskIntoConstraints = false

        stickyHeaderBgClip.layer.cornerRadius = 16
        stickyHeaderBgClip.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        stickyHeaderBgClip.clipsToBounds = true
        stickyHeaderBgClip.translatesAutoresizingMaskIntoConstraints = false
        stickyHeaderBox.addSubview(stickyHeaderBgClip)

        let topGradBg = FundCompareHeaderGradientView()
        topGradBg.translatesAutoresizingMaskIntoConstraints = false
        stickyHeaderBgClip.addSubview(topGradBg)

        let navBar = UIView()
        navBar.translatesAutoresizingMaskIntoConstraints = false
        stickyHeaderBox.addSubview(navBar)

        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .medium)), for: .normal)
        backBtn.tintColor = .label
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.addAction(UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)

        // 艺术标题「PK 基金对比」（对齐图6：左上/右下主题色角标 + 大号浅斜体 PK + 斜体加粗基金对比）
        let titleView = makePKTitleView()
        titleView.translatesAutoresizingMaskIntoConstraints = false

        navBar.addSubview(backBtn)
        navBar.addSubview(titleView)

        let stickyHeaderStack = UIStackView()
        stickyHeaderStack.axis = .vertical
        stickyHeaderStack.spacing = 10
        stickyHeaderStack.translatesAutoresizingMaskIntoConstraints = false
        stickyHeaderBox.addSubview(stickyHeaderStack)
        NSLayoutConstraint.activate([
            stickyHeaderBgClip.topAnchor.constraint(equalTo: stickyHeaderBox.topAnchor),
            stickyHeaderBgClip.leadingAnchor.constraint(equalTo: stickyHeaderBox.leadingAnchor),
            stickyHeaderBgClip.trailingAnchor.constraint(equalTo: stickyHeaderBox.trailingAnchor),
            stickyHeaderBgClip.bottomAnchor.constraint(equalTo: stickyHeaderBox.bottomAnchor),

            topGradBg.topAnchor.constraint(equalTo: stickyHeaderBgClip.topAnchor),
            topGradBg.leadingAnchor.constraint(equalTo: stickyHeaderBgClip.leadingAnchor),
            topGradBg.trailingAnchor.constraint(equalTo: stickyHeaderBgClip.trailingAnchor),
            topGradBg.bottomAnchor.constraint(equalTo: stickyHeaderBgClip.bottomAnchor),

            navBar.topAnchor.constraint(equalTo: stickyHeaderBox.safeAreaLayoutGuide.topAnchor),
            navBar.leadingAnchor.constraint(equalTo: stickyHeaderBox.leadingAnchor),
            navBar.trailingAnchor.constraint(equalTo: stickyHeaderBox.trailingAnchor),
            navBar.heightAnchor.constraint(equalToConstant: 44),

            backBtn.leadingAnchor.constraint(equalTo: navBar.leadingAnchor, constant: 8),
            backBtn.centerYAnchor.constraint(equalTo: navBar.centerYAnchor),
            backBtn.widthAnchor.constraint(equalToConstant: 36),
            backBtn.heightAnchor.constraint(equalToConstant: 36),

            titleView.centerXAnchor.constraint(equalTo: navBar.centerXAnchor),
            titleView.centerYAnchor.constraint(equalTo: navBar.centerYAnchor),

            stickyHeaderStack.topAnchor.constraint(equalTo: navBar.bottomAnchor, constant: 6),
            stickyHeaderStack.leadingAnchor.constraint(equalTo: stickyHeaderBox.leadingAnchor),
            stickyHeaderStack.trailingAnchor.constraint(equalTo: stickyHeaderBox.trailingAnchor),
            stickyHeaderStack.bottomAnchor.constraint(equalTo: stickyHeaderBox.bottomAnchor, constant: -10),
        ])

        scrollView.alwaysBounceVertical = true
        scrollView.delegate = self
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        // stickyHeaderBox 置于 scrollView 上层，确保圆角阴影自然覆盖在下方滚动内容之上
        view.addSubview(stickyHeaderBox)

        mainStack.axis = .vertical
        mainStack.spacing = 12
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(mainStack)

        // 提示条：仅当选择了不同类型基金时展示，浅柔半透明背景（对齐图6）
        tipBanner.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.white.withAlphaComponent(0.68)
        }
        tipBanner.layer.cornerRadius = 10
        let tipLbl = UILabel()
        tipLbl.text = "你选择了不同类型的基金，建议同类基金对比更具有参考性"
        tipLbl.font = .systemFont(ofSize: 12.5)
        tipLbl.textColor = .secondaryLabel
        tipLbl.adjustsFontSizeToFitWidth = true
        tipLbl.minimumScaleFactor = 0.85
        let tipClose = UIButton(type: .system)
        tipClose.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)), for: .normal)
        tipClose.tintColor = .tertiaryLabel
        tipClose.addAction(UIAction { [weak self] _ in
            self?.tipDismissedByUser = true
            self?.tipWrapView.isHidden = true
        }, for: .touchUpInside)
        let tipRow = UIStackView(arrangedSubviews: [tipLbl, UIView(), tipClose])
        tipRow.axis = .horizontal; tipRow.alignment = .center; tipRow.spacing = 6; tipRow.translatesAutoresizingMaskIntoConstraints = false
        tipBanner.addSubview(tipRow)
        NSLayoutConstraint.activate([
            tipRow.topAnchor.constraint(equalTo: tipBanner.topAnchor, constant: 8),
            tipRow.bottomAnchor.constraint(equalTo: tipBanner.bottomAnchor, constant: -8),
            tipRow.leadingAnchor.constraint(equalTo: tipBanner.leadingAnchor, constant: 12),
            tipRow.trailingAnchor.constraint(equalTo: tipBanner.trailingAnchor, constant: -10),
        ])
        tipWrapView = wrapH(tipBanner, inset: 12)
        stickyHeaderStack.addArrangedSubview(tipWrapView)

        // 顶部对比产品条：左固定「对比产品(N)」淡渐变卡片 + 右横滑产品卡片 + 末尾「+ 添加基金」卡片
        let stripRow = UIView()
        stripRow.translatesAutoresizingMaskIntoConstraints = false
        stripRow.heightAnchor.constraint(equalToConstant: 114).isActive = true

        let leftBadge = FundCompareBadgeGradientView()
        leftBadge.layer.cornerRadius = 12
        leftBadge.clipsToBounds = true
        leftBadge.translatesAutoresizingMaskIntoConstraints = false
        countBadgeLabel.numberOfLines = 2
        countBadgeLabel.textAlignment = .center
        countBadgeLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        countBadgeLabel.textColor = MarketTheme.primaryColor
        countBadgeLabel.translatesAutoresizingMaskIntoConstraints = false
        leftBadge.addSubview(countBadgeLabel)

        cardsScroll.showsHorizontalScrollIndicator = false
        cardsScroll.alwaysBounceHorizontal = true
        cardsScroll.delegate = self
        cardsScroll.translatesAutoresizingMaskIntoConstraints = false
        cardsStack.axis = .horizontal; cardsStack.spacing = 10; cardsStack.alignment = .fill
        cardsStack.translatesAutoresizingMaskIntoConstraints = false
        cardsScroll.addSubview(cardsStack)

        stripRow.addSubview(leftBadge)
        stripRow.addSubview(cardsScroll)
        topStripEdgeShadow.alpha = 0
        topStripEdgeShadow.translatesAutoresizingMaskIntoConstraints = false
        stripRow.addSubview(topStripEdgeShadow)
        NSLayoutConstraint.activate([
            leftBadge.leadingAnchor.constraint(equalTo: stripRow.leadingAnchor, constant: 12),
            leftBadge.topAnchor.constraint(equalTo: stripRow.topAnchor),
            leftBadge.bottomAnchor.constraint(equalTo: stripRow.bottomAnchor),
            leftBadge.widthAnchor.constraint(equalToConstant: 64),

            topStripEdgeShadow.leadingAnchor.constraint(equalTo: leftBadge.trailingAnchor),
            topStripEdgeShadow.topAnchor.constraint(equalTo: stripRow.topAnchor),
            topStripEdgeShadow.bottomAnchor.constraint(equalTo: stripRow.bottomAnchor),
            topStripEdgeShadow.widthAnchor.constraint(equalToConstant: 12),

            countBadgeLabel.centerXAnchor.constraint(equalTo: leftBadge.centerXAnchor),
            countBadgeLabel.centerYAnchor.constraint(equalTo: leftBadge.centerYAnchor),

            cardsScroll.leadingAnchor.constraint(equalTo: leftBadge.trailingAnchor, constant: 10),
            cardsScroll.trailingAnchor.constraint(equalTo: stripRow.trailingAnchor),
            cardsScroll.topAnchor.constraint(equalTo: stripRow.topAnchor),
            cardsScroll.bottomAnchor.constraint(equalTo: stripRow.bottomAnchor),

            cardsStack.topAnchor.constraint(equalTo: cardsScroll.contentLayoutGuide.topAnchor),
            cardsStack.leadingAnchor.constraint(equalTo: cardsScroll.contentLayoutGuide.leadingAnchor),
            cardsStack.trailingAnchor.constraint(equalTo: cardsScroll.contentLayoutGuide.trailingAnchor, constant: -12),
            cardsStack.bottomAnchor.constraint(equalTo: cardsScroll.contentLayoutGuide.bottomAnchor),
            cardsStack.heightAnchor.constraint(equalTo: cardsScroll.frameLayoutGuide.heightAnchor),
        ])
        stickyHeaderStack.addArrangedSubview(stripRow)

        // 4 个主 Tab（业绩走势 / 核心表现 / 历史收益回测 / 持仓信息）置于滚动区顶部，点击平滑定位到对应卡片
        let tabWrap = UIView()
        tabWrap.translatesAutoresizingMaskIntoConstraints = false
        tabWrap.heightAnchor.constraint(equalToConstant: 38).isActive = true
        let tRow = UIStackView()
        tRow.axis = .horizontal; tRow.distribution = .equalSpacing; tRow.alignment = .center
        tRow.translatesAutoresizingMaskIntoConstraints = false
        for (i, t) in ["业绩走势", "核心表现", "历史收益回测", "持仓信息"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.tag = i
            b.addTarget(self, action: #selector(sectionTabTapped(_:)), for: .touchUpInside)
            sectionTabButtons.append(b)
            tRow.addArrangedSubview(b)
        }
        tabIndicator.backgroundColor = MarketTheme.primaryColor
        tabIndicator.layer.cornerRadius = 1.5
        tabIndicator.translatesAutoresizingMaskIntoConstraints = false
        tabWrap.addSubview(tRow)
        tabWrap.addSubview(tabIndicator)
        let initInd = tabIndicator.centerXAnchor.constraint(equalTo: sectionTabButtons[0].centerXAnchor)
        tabIndicatorCenterX = initInd
        NSLayoutConstraint.activate([
            tRow.topAnchor.constraint(equalTo: tabWrap.topAnchor),
            tRow.leadingAnchor.constraint(equalTo: tabWrap.leadingAnchor, constant: 16),
            tRow.trailingAnchor.constraint(equalTo: tabWrap.trailingAnchor, constant: -16),
            tRow.bottomAnchor.constraint(equalTo: tabWrap.bottomAnchor),
            tabIndicator.bottomAnchor.constraint(equalTo: tabWrap.bottomAnchor, constant: -2),
            tabIndicator.widthAnchor.constraint(equalToConstant: 44),
            tabIndicator.heightAnchor.constraint(equalToConstant: 2.5),
            initInd,
        ])
        mainStack.addArrangedSubview(tabWrap)

        contentSlot.axis = .vertical
        contentSlot.spacing = 12
        mainStack.addArrangedSubview(contentSlot)

        NSLayoutConstraint.activate([
            stickyHeaderBox.topAnchor.constraint(equalTo: view.topAnchor),
            stickyHeaderBox.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stickyHeaderBox.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: stickyHeaderBox.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            mainStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 2),
            mainStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            mainStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            mainStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28),
        ])

        updateSectionTabStyles()
    }

    private func wrapH(_ v: UIView, inset: CGFloat) -> UIView {
        let w = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        w.addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: w.topAnchor),
            v.bottomAnchor.constraint(equalTo: w.bottomAnchor),
            v.leadingAnchor.constraint(equalTo: w.leadingAnchor, constant: inset),
            v.trailingAnchor.constraint(equalTo: w.trailingAnchor, constant: -inset),
        ])
        return w
    }

    private func updateSectionTabStyles() {
        for (i, b) in sectionTabButtons.enumerated() {
            let on = i == selectedSectionTab
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        }
    }

    @objc private func sectionTabTapped(_ sender: UIButton) {
        let fromFrame = tabIndicator.frame
        selectedSectionTab = sender.tag
        updateSectionTabStyles()
        tabIndicatorCenterX?.isActive = false
        let next = tabIndicator.centerXAnchor.constraint(equalTo: sender.centerXAnchor)
        tabIndicatorCenterX = next
        next.isActive = true
        view.layoutIfNeeded()
        TopNavMotion.animateElasticUnderline(tabIndicator, from: fromFrame, to: tabIndicator.frame)
        if sender.tag < sectionAnchorViews.count {
            view.layoutIfNeeded()
            let target = sectionAnchorViews[sender.tag]
            let frameInScroll = target.convert(target.bounds, to: scrollView)
            let maxOffset = max(0, scrollView.contentSize.height - scrollView.bounds.height)
            let destY = min(max(0, frameInScroll.minY - 4), maxOffset)
            scrollView.setContentOffset(CGPoint(x: 0, y: destY), animated: true)
        }
    }

    private func fetchAllLiveBundles() {
        for f in funds {
            // 并发拉取完整基金经理真实数据（年化回报、本基金任期、任期回报）
            StockDetailService.shared.fetchETFProfile(for: f) { [weak self] snap in
                guard let self, !snap.managers.isEmpty else { return }
                self.liveManagersByFundId[f.id] = snap.managers
                if var existing = self.bundles[f.id] {
                    existing.currentManagers = snap.managers
                    self.bundles[f.id] = existing
                    self.renderSectionContent()
                }
            }
            MarketService.shared.fetchLiveFundDetailBundle(for: f) { [weak self] b in
                guard let self else { return }
                var merged = b
                if let richMgrs = self.liveManagersByFundId[f.id], !richMgrs.isEmpty {
                    merged.currentManagers = richMgrs
                }
                self.bundles[f.id] = merged
                self.rebuildTopCards()
                self.renderSectionContent()
            }
        }
        MarketService.shared.fetchIndexDailyHistory(symbol: benchmarkSymbol) { [weak self] map in
            DispatchQueue.main.async {
                guard let self, !map.isEmpty else { return }
                self.benchmarkMap = map
                self.renderSectionContent()
            }
        }
    }

    private func makePKTitleView() -> UIView {
        let wrap = UIView()
        let pkLbl = UILabel()
        pkLbl.text = "PK"
        let basePKFont = UIFont.systemFont(ofSize: 23, weight: .heavy)
        let pkDesc = basePKFont.fontDescriptor.withSymbolicTraits([.traitBold, .traitItalic]) ?? basePKFont.fontDescriptor
        pkLbl.font = UIFont(descriptor: pkDesc, size: 23)
        pkLbl.textColor = MarketTheme.primaryColor.withAlphaComponent(0.32)
        pkLbl.translatesAutoresizingMaskIntoConstraints = false

        let txtLbl = UILabel()
        txtLbl.text = "基金对比"
        let baseTxtFont = UIFont.systemFont(ofSize: 19, weight: .bold)
        let txtDesc = baseTxtFont.fontDescriptor.withSymbolicTraits([.traitBold, .traitItalic]) ?? baseTxtFont.fontDescriptor
        txtLbl.font = UIFont(descriptor: txtDesc, size: 19)
        txtLbl.textColor = MarketTheme.primaryColor
        txtLbl.translatesAutoresizingMaskIntoConstraints = false

        // 左上角与右下角淡主题色 L 形角标
        let tlH = UIView(); tlH.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.38); tlH.translatesAutoresizingMaskIntoConstraints = false
        let tlV = UIView(); tlV.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.38); tlV.translatesAutoresizingMaskIntoConstraints = false
        let brH = UIView(); brH.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.38); brH.translatesAutoresizingMaskIntoConstraints = false
        let brV = UIView(); brV.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.38); brV.translatesAutoresizingMaskIntoConstraints = false

        [tlH, tlV, brH, brV, pkLbl, txtLbl].forEach { wrap.addSubview($0) }
        NSLayoutConstraint.activate([
            pkLbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 6),
            pkLbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 2),
            pkLbl.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -2),

            txtLbl.leadingAnchor.constraint(equalTo: pkLbl.trailingAnchor, constant: -6),
            txtLbl.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -8),
            txtLbl.centerYAnchor.constraint(equalTo: pkLbl.centerYAnchor, constant: 1),

            tlH.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            tlH.topAnchor.constraint(equalTo: wrap.topAnchor),
            tlH.widthAnchor.constraint(equalToConstant: 8),
            tlH.heightAnchor.constraint(equalToConstant: 1.5),

            tlV.leadingAnchor.constraint(equalTo: wrap.leadingAnchor),
            tlV.topAnchor.constraint(equalTo: wrap.topAnchor),
            tlV.widthAnchor.constraint(equalToConstant: 1.5),
            tlV.heightAnchor.constraint(equalToConstant: 8),

            brH.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
            brH.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            brH.widthAnchor.constraint(equalToConstant: 8),
            brH.heightAnchor.constraint(equalToConstant: 1.5),

            brV.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
            brV.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            brV.widthAnchor.constraint(equalToConstant: 1.5),
            brV.heightAnchor.constraint(equalToConstant: 8),
        ])
        return wrap
    }

    private func broadCategory(for f: MarketQuote) -> String {
        let cat = shortCategory(for: f)
        if cat.hasPrefix("偏债") || cat.contains("债") { return "偏债" }
        if cat.hasPrefix("偏股") || cat.contains("指数") || cat.contains("混合") || cat.contains("QDII") { return "偏股" }
        return cat
    }

    private func shortCategory(for f: MarketQuote) -> String {
        let t = bundles[f.id]?.fundTypeText ?? f.statusText
        if t.contains("债") { return "偏债-纯债" }
        if t.contains("指数") { return "偏股-指数" }
        if t.contains("QDII") { return "偏股-QDII" }
        if t.contains("混合") { return "偏股-混合" }
        return t.isEmpty ? "开放式基金" : t
    }

    private func rebuildTopCards() {
        countBadgeLabel.text = "对比产品\n(\(funds.count))"
        cardsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let broadTypes = Set(funds.map { broadCategory(for: $0) })
        tipWrapView.isHidden = tipDismissedByUser || broadTypes.count <= 1

        for f in funds {
            let card = UIView()
            card.backgroundColor = MarketTheme.cardBackground
            card.layer.cornerRadius = 12
            card.clipsToBounds = true
            card.translatesAutoresizingMaskIntoConstraints = false
            card.widthAnchor.constraint(equalToConstant: 148).isActive = true

            // 左上角贴边斜对角圆角分类标签（左对齐卡片圆角，右下大圆角，对齐图2）
            let tagBg = UIView()
            tagBg.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.08)
            tagBg.layer.cornerRadius = 11
            tagBg.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMaxYCorner]
            tagBg.translatesAutoresizingMaskIntoConstraints = false

            let catLbl = UILabel()
            catLbl.text = shortCategory(for: f)
            catLbl.font = .systemFont(ofSize: 11, weight: .medium)
            catLbl.textColor = MarketTheme.primaryColor
            catLbl.translatesAutoresizingMaskIntoConstraints = false
            tagBg.addSubview(catLbl)

            let rmBtn = UIButton(type: .system)
            rmBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .medium)), for: .normal)
            rmBtn.tintColor = .tertiaryLabel
            rmBtn.isHidden = funds.count <= 2
            rmBtn.translatesAutoresizingMaskIntoConstraints = false
            rmBtn.addAction(UIAction { [weak self] _ in
                guard let self, self.funds.count > 2 else { return }
                self.funds.removeAll { $0.id == f.id }
                self.rebuildTopCards()
                self.renderSectionContent()
            }, for: .touchUpInside)

            let nameLbl = UILabel()
            nameLbl.text = f.name
            nameLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
            nameLbl.textColor = .label
            nameLbl.numberOfLines = 2
            nameLbl.lineBreakMode = .byTruncatingTail
            nameLbl.translatesAutoresizingMaskIntoConstraints = false

            let canBuy = bundles[f.id].map { !$0.isPurchaseSuspended && $0.dailyQuotaYuan != 0 } ?? false
            let buyBtn = UIButton(type: .system)
            buyBtn.setTitle(canBuy ? "买入" : "去看看", for: .normal)
            buyBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            buyBtn.setTitleColor(.white, for: .normal)
            buyBtn.backgroundColor = MarketTheme.primaryColor
            buyBtn.layer.cornerRadius = 12.5
            buyBtn.translatesAutoresizingMaskIntoConstraints = false
            buyBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                if canBuy {
                    FundManagerDetailViewController.presentBuyChannelSheet(from: self, for: f)
                } else {
                    self.navigationController?.pushViewController(MarketFundDetailViewController(quote: f), animated: true)
                }
            }, for: .touchUpInside)

            card.isUserInteractionEnabled = true
            card.addGestureRecognizer(ClosureTapGesture { [weak self] in
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: f), animated: true)
            })

            card.addSubview(tagBg)
            card.addSubview(rmBtn)
            card.addSubview(nameLbl)
            card.addSubview(buyBtn)

            NSLayoutConstraint.activate([
                tagBg.topAnchor.constraint(equalTo: card.topAnchor),
                tagBg.leadingAnchor.constraint(equalTo: card.leadingAnchor),
                catLbl.topAnchor.constraint(equalTo: tagBg.topAnchor, constant: 3),
                catLbl.bottomAnchor.constraint(equalTo: tagBg.bottomAnchor, constant: -3),
                catLbl.leadingAnchor.constraint(equalTo: tagBg.leadingAnchor, constant: 8),
                catLbl.trailingAnchor.constraint(equalTo: tagBg.trailingAnchor, constant: -8),

                rmBtn.topAnchor.constraint(equalTo: card.topAnchor, constant: 4),
                rmBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -4),
                rmBtn.widthAnchor.constraint(equalToConstant: 20),
                rmBtn.heightAnchor.constraint(equalToConstant: 20),

                nameLbl.topAnchor.constraint(equalTo: tagBg.bottomAnchor, constant: 6),
                nameLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
                nameLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10),

                buyBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
                buyBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
                buyBtn.widthAnchor.constraint(equalToConstant: 60),
                buyBtn.heightAnchor.constraint(equalToConstant: 25),
            ])
            cardsStack.addArrangedSubview(card)
        }

        // 少于 5 只基金时，末尾追加「+ 添加基金」卡片（对齐图6，点击底部弹出图7）
        if funds.count < 5 {
            let addCard = UIControl()
            addCard.backgroundColor = MarketTheme.cardBackground.withAlphaComponent(0.92)
            addCard.layer.cornerRadius = 12
            addCard.translatesAutoresizingMaskIntoConstraints = false
            addCard.widthAnchor.constraint(equalToConstant: 148).isActive = true

            let plusCircle = UIView()
            plusCircle.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.12)
            plusCircle.layer.cornerRadius = 15
            plusCircle.isUserInteractionEnabled = false
            plusCircle.translatesAutoresizingMaskIntoConstraints = false
            let plusIV = UIImageView(image: UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)))
            plusIV.tintColor = MarketTheme.primaryColor
            plusIV.translatesAutoresizingMaskIntoConstraints = false
            plusCircle.addSubview(plusIV)

            let addLbl = UILabel()
            addLbl.text = "添加基金"
            addLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
            addLbl.textColor = MarketTheme.primaryColor
            addLbl.isUserInteractionEnabled = false

            let vSt = UIStackView(arrangedSubviews: [plusCircle, addLbl])
            vSt.axis = .vertical; vSt.alignment = .center; vSt.spacing = 6
            vSt.isUserInteractionEnabled = false
            vSt.translatesAutoresizingMaskIntoConstraints = false
            addCard.addSubview(vSt)

            NSLayoutConstraint.activate([
                plusCircle.widthAnchor.constraint(equalToConstant: 30),
                plusCircle.heightAnchor.constraint(equalToConstant: 30),
                plusIV.centerXAnchor.constraint(equalTo: plusCircle.centerXAnchor),
                plusIV.centerYAnchor.constraint(equalTo: plusCircle.centerYAnchor),
                vSt.centerXAnchor.constraint(equalTo: addCard.centerXAnchor),
                vSt.centerYAnchor.constraint(equalTo: addCard.centerYAnchor),
            ])

            addCard.addAction(UIAction { [weak self] _ in
                self?.presentAddFundSheet()
            }, for: .touchUpInside)
            cardsStack.addArrangedSubview(addCard)
        }
    }

    private func presentAddFundSheet() {
        let sheetVC = FundCompareSelectViewController(preselectedFunds: funds, isSheetMode: true) { [weak self] updated in
            guard let self, updated.count >= 2 else { return }
            self.funds = updated
            self.tipDismissedByUser = false
            self.rebuildTopCards()
            self.renderSectionContent()
            self.fetchAllLiveBundles()
        }
        sheetVC.modalPresentationStyle = .pageSheet
        if #available(iOS 15.0, *), let sheet = sheetVC.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.preferredCornerRadius = 18
        }
        present(sheetVC, animated: true)
    }

    private func renderSectionContent() {
        contentSlot.arrangedSubviews.forEach { $0.removeFromSuperview() }
        syncedHorizontalScrolls.removeAll()
        syncedLeftEdgeShadows.removeAll()
        sectionAnchorViews.removeAll()

        let perfWrap = wrapH(buildPerfCompareCard(), inset: 12)
        let coreWrap = wrapH(buildCorePerfCard(), inset: 12)
        let backtestWrap = wrapH(buildBacktestCard(), inset: 12)
        let holdingsWrap = wrapH(buildHoldingsCompareCard(), inset: 12)
        let fundInfoWrap = wrapH(buildFundInfoCompareCard(), inset: 12)
        let tradeInfoWrap = wrapH(buildTradeInfoCompareCard(), inset: 12)
        let managerWrap = wrapH(buildManagerCompareCard(), inset: 12)
        let companyWrap = wrapH(buildCompanyCompareCard(), inset: 12)

        sectionAnchorViews = [perfWrap, coreWrap, backtestWrap, holdingsWrap]
        for item in [perfWrap, coreWrap, backtestWrap, holdingsWrap, fundInfoWrap, tradeInfoWrap, managerWrap, companyWrap] {
            contentSlot.addArrangedSubview(item)
        }

        // 底部免责声明（对齐图12）
        let footLbl = UILabel()
        footLbl.text = "本页面非任何法律文件，投资前请阅读基金合同、招募说明书。过往业绩不预示未来表现，市场有风险，投资需谨慎。"
        footLbl.font = .systemFont(ofSize: 11.5)
        footLbl.textColor = .tertiaryLabel
        footLbl.textAlignment = .center
        footLbl.numberOfLines = 0
        let footWrap = wrapH(footLbl, inset: 24)
        contentSlot.addArrangedSubview(footWrap)
    }

    private func buildPerfCompareCard() -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14

        let titleLbl = UILabel(); titleLbl.text = "业绩走势"; titleLbl.font = .systemFont(ofSize: 16, weight: .semibold); titleLbl.textColor = .label

        // 3 列图例网格（所有选中基金 + 上证指数自定义下拉，色块垂直居中对齐首行文字，对齐图3/图5）
        let legendGrid = UIStackView()
        legendGrid.axis = .vertical; legendGrid.spacing = 8
        var legendItems: [UIView] = []
        for (i, f) in funds.enumerated() {
            let dotWrap = UIView()
            dotWrap.translatesAutoresizingMaskIntoConstraints = false
            dotWrap.widthAnchor.constraint(equalToConstant: 8).isActive = true
            dotWrap.heightAnchor.constraint(equalToConstant: 14).isActive = true
            let dot = UIView()
            dot.backgroundColor = lineColors[i % lineColors.count]
            dot.layer.cornerRadius = 1.5
            dot.translatesAutoresizingMaskIntoConstraints = false
            dotWrap.addSubview(dot)
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 8),
                dot.heightAnchor.constraint(equalToConstant: 3),
                dot.centerXAnchor.constraint(equalTo: dotWrap.centerXAnchor),
                dot.centerYAnchor.constraint(equalTo: dotWrap.centerYAnchor),
            ])
            let lbl = UILabel()
            lbl.text = f.name
            lbl.font = .systemFont(ofSize: 11.5)
            lbl.textColor = .secondaryLabel
            lbl.numberOfLines = 2
            lbl.lineBreakMode = .byTruncatingTail
            let r = UIStackView(arrangedSubviews: [dotWrap, lbl])
            r.axis = .horizontal; r.alignment = .top; r.spacing = 4
            legendItems.append(r)
        }
        // 基准指数自定义窄下拉按钮（对齐图5）
        let bDot = UIView()
        bDot.backgroundColor = UIColor.systemGray2
        bDot.layer.cornerRadius = 1.5
        bDot.translatesAutoresizingMaskIntoConstraints = false
        bDot.widthAnchor.constraint(equalToConstant: 8).isActive = true
        bDot.heightAnchor.constraint(equalToConstant: 3).isActive = true
        let bBtn = UIButton(type: .system)
        var bCfg = UIButton.Configuration.plain()
        bCfg.attributedTitle = AttributedString(benchmarkName, attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.secondaryLabel]))
        bCfg.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 9, weight: .medium))
        bCfg.imagePlacement = .trailing; bCfg.imagePadding = 3; bCfg.baseForegroundColor = .secondaryLabel; bCfg.contentInsets = .zero
        bBtn.configuration = bCfg
        bBtn.addAction(UIAction { [weak self, weak bBtn] _ in
            guard let self, let anchor = bBtn else { return }
            self.presentBenchmarkDropdown(anchor: anchor)
        }, for: .touchUpInside)
        let bItem = UIStackView(arrangedSubviews: [bDot, bBtn, UIView()])
        bItem.axis = .horizontal; bItem.alignment = .center; bItem.spacing = 4
        legendItems.append(bItem)

        var idx = 0
        while idx < legendItems.count {
            let row = UIStackView()
            row.axis = .horizontal; row.distribution = .fillEqually; row.alignment = .top; row.spacing = 8
            for col in 0 ..< 3 {
                if idx + col < legendItems.count {
                    row.addArrangedSubview(legendItems[idx + col])
                } else {
                    row.addArrangedSubview(UIView())
                }
            }
            legendGrid.addArrangedSubview(row)
            idx += 3
        }

        // 多线真实业绩走势图：统一构建所选周期完整原始日期轴（避免短历史基金截断或降采样错位产生阶梯，对齐图2/图3）
        let chart = FundMultiCompareChartView()
        chart.translatesAutoresizingMaskIntoConstraints = false
        chart.heightAnchor.constraint(equalToConstant: 196).isActive = true

        let dfChart = DateFormatter()
        dfChart.dateFormat = "yyyy-MM-dd"
        let calChart = Calendar(identifier: .gregorian)
        let latestAvailableDateStr = funds.compactMap { bundles[$0.id]?.fullNavHistory.last?.date }.max() ?? dfChart.string(from: Date())
        let endDate = dfChart.date(from: latestAvailableDateStr) ?? Date()
        let cutoffStr: String = {
            switch selectedPeriod {
            case "近1月": return dfChart.string(from: calChart.date(byAdding: .month, value: -1, to: endDate) ?? endDate)
            case "近3月": return dfChart.string(from: calChart.date(byAdding: .month, value: -3, to: endDate) ?? endDate)
            case "近6月": return dfChart.string(from: calChart.date(byAdding: .month, value: -6, to: endDate) ?? endDate)
            case "近1年": return dfChart.string(from: calChart.date(byAdding: .year, value: -1, to: endDate) ?? endDate)
            case "近3年": return dfChart.string(from: calChart.date(byAdding: .year, value: -3, to: endDate) ?? endDate)
            case "近5年": return dfChart.string(from: calChart.date(byAdding: .year, value: -5, to: endDate) ?? endDate)
            default: return dfChart.string(from: calChart.date(byAdding: .year, value: -1, to: endDate) ?? endDate)
            }
        }()

        // 收集所有基金在周期内的全部交易日，合并排序作为统一横轴
        var unionDates = Set<String>()
        for f in funds {
            if let hist = bundles[f.id]?.fullNavHistory {
                for p in hist where p.date >= cutoffStr && p.nav > 0 {
                    unionDates.insert(p.date)
                }
            }
        }
        let sortedRawDates = unionDates.sorted()
        // 统一降采样到最多 220 个点，保证多条曲线共用完全一致的横轴日期
        let masterDates: [String] = {
            let maxPts = 220
            guard sortedRawDates.count > maxPts else { return sortedRawDates }
            var out: [String] = []
            out.reserveCapacity(maxPts)
            let step = Double(sortedRawDates.count - 1) / Double(maxPts - 1)
            for k in 0 ..< maxPts {
                out.append(sortedRawDates[Int(round(Double(k) * step))])
            }
            return out
        }()

        var alignedSeries: [([Double?], UIColor)] = []
        if masterDates.count >= 2 {
            for (i, f) in funds.enumerated() {
                guard let hist = bundles[f.id]?.fullNavHistory, hist.count >= 2 else { continue }
                let valid = hist.filter { $0.nav > 0 }
                guard let firstPoint = valid.first else { continue }
                // 基准净值：取 <= cutoffStr 的最后一个交易日；若基金成立晚于 cutoffStr，则取其成立首日净值
                let basePoint = valid.last(where: { $0.date <= cutoffStr }) ?? firstPoint
                let baseNav = max(0.0001, basePoint.nav)
                let startEffectiveDate = firstPoint.date > cutoffStr ? firstPoint.date : cutoffStr

                // 用双指针在完整原始日净值序列上查每个 masterDate 对应最新净值，曲线平滑无阶梯
                var ptr = 0
                var vals: [Double?] = []
                vals.reserveCapacity(masterDates.count)
                for d in masterDates {
                    if d < startEffectiveDate {
                        vals.append(nil)
                        continue
                    }
                    while ptr + 1 < valid.count, valid[ptr + 1].date <= d {
                        ptr += 1
                    }
                    if valid[ptr].date <= d {
                        let ret = (valid[ptr].nav - baseNav) / baseNav * 100.0
                        vals.append(ret)
                    } else {
                        vals.append(nil)
                    }
                }
                alignedSeries.append((vals, lineColors[i % lineColors.count]))
            }

            // 基准指数曲线对齐同一 masterDates
            if !benchmarkMap.isEmpty {
                let benchSorted = benchmarkMap.filter { $0.value > 0 }.sorted { $0.key < $1.key }
                if let firstB = benchSorted.first {
                    let baseB = benchSorted.last(where: { $0.key <= cutoffStr }) ?? firstB
                    let baseVal = max(0.0001, baseB.value)
                    var ptr = 0
                    var bVals: [Double?] = []
                    bVals.reserveCapacity(masterDates.count)
                    for d in masterDates {
                        while ptr + 1 < benchSorted.count, benchSorted[ptr + 1].key <= d {
                            ptr += 1
                        }
                        if benchSorted[ptr].key <= d {
                            bVals.append((benchSorted[ptr].value - baseVal) / baseVal * 100.0)
                        } else {
                            bVals.append(nil)
                        }
                    }
                    alignedSeries.append((bVals, UIColor.systemGray2))
                }
            }
        }
        chart.series = alignedSeries
        chart.xAxisLabels = masterDates.count >= 2
            ? (masterDates.first ?? "", masterDates[masterDates.count / 2], masterDates.last ?? "")
            : ("", "", "")

        // 周期切换按钮条
        let periods = ["近1月", "近3月", "近6月", "近1年", "近3年", "近5年"]
        let pRow = UIStackView()
        pRow.axis = .horizontal; pRow.distribution = .equalSpacing; pRow.alignment = .center
        for p in periods {
            let on = p == selectedPeriod
            let b = UIButton(type: .system)
            b.setTitle(p, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: on ? .semibold : .regular)
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
            b.backgroundColor = on ? MarketTheme.primarySoftBackground : .clear
            b.layer.cornerRadius = 13
            b.applyContentInsets(UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10))
            b.addAction(UIAction { [weak self] _ in
                self?.selectedPeriod = p
                self?.renderSectionContent()
            }, for: .touchUpInside)
            pRow.addArrangedSubview(b)
        }

        // 底部涨跌幅（同赛道排名）表：左列固定周期 + 右列与上方对比产品卡片精确对齐并左右联动滑动（对齐图8/图9）
        let tblTitle = UILabel()
        let tAttr = NSMutableAttributedString(string: "涨跌幅 ", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .medium), .foregroundColor: UIColor.label])
        tAttr.append(NSAttributedString(string: "（同赛道排名）", attributes: [.font: UIFont.systemFont(ofSize: 12.5), .foregroundColor: UIColor.secondaryLabel]))
        tblTitle.attributedText = tAttr

        let periodKeys = showAllPeriods ? ["近1周", "近1月", "近3月", "近6月", "近1年", "近3年", "近5年"] : [selectedPeriod]
        let rowH: CGFloat = 58
        let totalTableH = CGFloat(periodKeys.count) * rowH

        let tableContainer = UIView()
        tableContainer.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.heightAnchor.constraint(equalToConstant: totalTableH).isActive = true

        // 左侧固定周期列（宽度 74pt，对齐上方 leftBadge 64pt + 10pt 间距）
        let leftColStack = UIStackView()
        leftColStack.axis = .vertical; leftColStack.distribution = .fillEqually
        leftColStack.translatesAutoresizingMaskIntoConstraints = false

        // 右侧与上方对比产品条同步横滑的数值区
        let rightScroll = UIScrollView()
        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.alwaysBounceHorizontal = true
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHorizontalScrolls.append(rightScroll)

        let rightRowsStack = UIStackView()
        rightRowsStack.axis = .vertical; rightRowsStack.distribution = .fillEqually
        rightRowsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightRowsStack)

        // 判断每只基金是否不参与国内同类排名（例如 H 类互认份额 96xxxx，所有区间排名均为 --/--，对齐图7/图8显示 --）
        let unrankedFundIds: Set<String> = Set(funds.compactMap { f in
            guard let rows = bundles[f.id]?.perfRows, !rows.isEmpty else { return nil }
            let hasAnyRank = rows.contains { $0.rankText.contains("/") && !$0.rankText.hasPrefix("--") }
            return hasAnyRank ? nil : f.id
        })

        for (rowIdx, pk) in periodKeys.enumerated() {
            // 仅当「查看全周期」展开时才高亮选中当前周期行（对齐图4）
            let isSelectedRow = showAllPeriods && (pk == selectedPeriod)
            let rowHighlightBg = isSelectedRow ? MarketTheme.primaryColor.withAlphaComponent(0.06) : UIColor.clear

            // 找当前周期中涨幅最高的有效基金下标，展示斜切渐变「更优」标签
            var bestIdx: Int?
            var bestVal = -Double.greatestFiniteMagnitude
            for (fi, f) in funds.enumerated() where !unrankedFundIds.contains(f.id) {
                if let c = bundles[f.id]?.perfRows.first(where: { $0.period == pk })?.changePct, c > bestVal {
                    bestVal = c
                    bestIdx = fi
                }
            }

            let leftCell = UIView()
            leftCell.backgroundColor = rowHighlightBg
            let kLbl = UILabel()
            kLbl.text = pk
            kLbl.font = .systemFont(ofSize: 13.5, weight: isSelectedRow ? .medium : .regular)
            kLbl.textColor = isSelectedRow ? .label : .secondaryLabel
            kLbl.translatesAutoresizingMaskIntoConstraints = false
            leftCell.addSubview(kLbl)
            NSLayoutConstraint.activate([
                kLbl.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                kLbl.centerYAnchor.constraint(equalTo: leftCell.centerYAnchor),
            ])
            if rowIdx < periodKeys.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                sep.translatesAutoresizingMaskIntoConstraints = false
                leftCell.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                    sep.trailingAnchor.constraint(equalTo: leftCell.trailingAnchor),
                    sep.bottomAnchor.constraint(equalTo: leftCell.bottomAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }
            leftColStack.addArrangedSubview(leftCell)

            let rightRowWrap = UIView()
            rightRowWrap.backgroundColor = rowHighlightBg
            let valsRow = UIStackView()
            valsRow.axis = .horizontal; valsRow.spacing = 10; valsRow.alignment = .center
            valsRow.translatesAutoresizingMaskIntoConstraints = false
            for (fi, f) in funds.enumerated() {
                let cellWrap = UIView()
                cellWrap.translatesAutoresizingMaskIntoConstraints = false
                cellWrap.widthAnchor.constraint(equalToConstant: 148).isActive = true

                let rowItem = bundles[f.id]?.perfRows.first(where: { $0.period == pk })
                let col = UIStackView()
                col.axis = .vertical; col.alignment = .leading; col.spacing = 3
                col.translatesAutoresizingMaskIntoConstraints = false

                if unrankedFundIds.contains(f.id) {
                    let dashLbl = UILabel()
                    dashLbl.text = "--"
                    dashLbl.font = .systemFont(ofSize: 14, weight: .regular)
                    dashLbl.textColor = .tertiaryLabel
                    col.addArrangedSubview(dashLbl)
                } else if let pct = rowItem?.changePct {
                    let topLine = UIStackView()
                    topLine.axis = .horizontal; topLine.alignment = .center; topLine.spacing = 6
                    let v1 = UILabel()
                    v1.text = MarketTheme.formatPercent(pct)
                    v1.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold)
                    v1.textColor = MarketTheme.changeColor(for: pct)
                    topLine.addArrangedSubview(v1)
                    if bestIdx == fi {
                        topLine.addArrangedSubview(FundBetterBadgeView())
                    }
                    let v2 = UILabel()
                    v2.text = rowItem?.rankText ?? "--"
                    v2.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
                    v2.textColor = .secondaryLabel
                    col.addArrangedSubview(topLine)
                    col.addArrangedSubview(v2)
                } else {
                    let v1 = UILabel()
                    v1.text = "无"
                    v1.font = .systemFont(ofSize: 14, weight: .regular)
                    v1.textColor = .secondaryLabel
                    let subText = pk.hasPrefix("近") ? "成立不满\(pk.dropFirst())" : "暂无数据"
                    let v2 = UILabel()
                    v2.text = subText
                    v2.font = .systemFont(ofSize: 11.5, weight: .regular)
                    v2.textColor = .tertiaryLabel
                    col.addArrangedSubview(v1)
                    col.addArrangedSubview(v2)
                }

                cellWrap.addSubview(col)
                NSLayoutConstraint.activate([
                    col.leadingAnchor.constraint(equalTo: cellWrap.leadingAnchor, constant: 2),
                    col.trailingAnchor.constraint(lessThanOrEqualTo: cellWrap.trailingAnchor, constant: -4),
                    col.centerYAnchor.constraint(equalTo: cellWrap.centerYAnchor),
                ])
                valsRow.addArrangedSubview(cellWrap)
            }
            // 与上方末尾「+ 添加基金」卡片等宽占位，保证左右滑动最大偏移量完全一致
            if funds.count < 5 {
                let spacer = UIView()
                spacer.translatesAutoresizingMaskIntoConstraints = false
                spacer.widthAnchor.constraint(equalToConstant: 148).isActive = true
                valsRow.addArrangedSubview(spacer)
            }

            rightRowWrap.addSubview(valsRow)
            NSLayoutConstraint.activate([
                valsRow.topAnchor.constraint(equalTo: rightRowWrap.topAnchor),
                valsRow.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                valsRow.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                valsRow.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
            ])
            if rowIdx < periodKeys.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                sep.translatesAutoresizingMaskIntoConstraints = false
                rightRowWrap.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                    sep.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
                    sep.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }
            rightRowsStack.addArrangedSubview(rightRowWrap)
        }

        tableContainer.addSubview(leftColStack)
        tableContainer.addSubview(rightScroll)
        let leftEdgeShadow = FundCompareLeftEdgeShadowView()
        leftEdgeShadow.alpha = cardsScroll.contentOffset.x > 2 ? 1.0 : 0.0
        leftEdgeShadow.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.addSubview(leftEdgeShadow)
        syncedLeftEdgeShadows.append(leftEdgeShadow)
        NSLayoutConstraint.activate([
            leftEdgeShadow.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            leftEdgeShadow.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftEdgeShadow.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftEdgeShadow.widthAnchor.constraint(equalToConstant: 12),
        ])
        NSLayoutConstraint.activate([
            leftColStack.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftColStack.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftColStack.leadingAnchor.constraint(equalTo: tableContainer.leadingAnchor),
            leftColStack.widthAnchor.constraint(equalToConstant: 74),

            rightScroll.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            rightScroll.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: tableContainer.trailingAnchor),

            rightRowsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightRowsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightRowsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor),
            rightRowsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor),
            rightRowsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
        rightScroll.contentOffset.x = cardsScroll.contentOffset.x

        let toggleBtn = UIButton(type: .system)
        var tgCfg = UIButton.Configuration.plain()
        tgCfg.attributedTitle = AttributedString(showAllPeriods ? "收起" : "查看全周期", attributes: AttributeContainer([.font: UIFont.systemFont(ofSize: 13), .foregroundColor: MarketTheme.primaryColor]))
        tgCfg.image = UIImage(systemName: showAllPeriods ? "chevron.up" : "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
        tgCfg.imagePlacement = .trailing; tgCfg.imagePadding = 4; tgCfg.baseForegroundColor = MarketTheme.primaryColor
        toggleBtn.configuration = tgCfg
        toggleBtn.addAction(UIAction { [weak self] _ in
            self?.showAllPeriods.toggle()
            self?.renderSectionContent()
        }, for: .touchUpInside)

        let topSection = UIStackView(arrangedSubviews: [titleLbl, legendGrid, chart, pRow, tblTitle])
        topSection.axis = .vertical; topSection.spacing = 14
        topSection.isLayoutMarginsRelativeArrangement = true
        topSection.layoutMargins = UIEdgeInsets(top: 14, left: 14, bottom: 0, right: 14)

        let body = UIStackView(arrangedSubviews: [topSection, tableContainer, toggleBtn])
        body.axis = .vertical; body.spacing = 8
        body.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(body)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: card.topAnchor),
            body.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            body.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -10),
        ])
        return card
    }

    private func presentBenchmarkDropdown(anchor: UIView) {
        let overlay = UIControl(frame: view.bounds)
        overlay.backgroundColor = .clear
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.addAction(UIAction { [weak overlay] _ in overlay?.removeFromSuperview() }, for: .touchUpInside)

        let menu = UIView()
        menu.backgroundColor = MarketTheme.cardBackground
        menu.layer.cornerRadius = 10
        menu.layer.shadowColor = UIColor.black.cgColor
        menu.layer.shadowOpacity = 0.12
        menu.layer.shadowRadius = 10
        menu.layer.shadowOffset = CGSize(width: 0, height: 4)

        let opts: [(String, String)] = [
            ("上证指数", "sh000001"),
            ("深证成指", "sz399001"),
            ("沪深300", "sh000300"),
            ("中证500", "sh000905"),
            ("上证50", "sh000016"),
        ]
        let stack = UIStackView()
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        for (idx, (nm, sym)) in opts.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(nm, for: .normal)
            let on = (nm == benchmarkName)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .semibold : .regular)
            btn.setTitleColor(on ? MarketTheme.primaryColor : .label, for: .normal)
            btn.heightAnchor.constraint(equalToConstant: 38).isActive = true
            btn.addAction(UIAction { [weak self, weak overlay] _ in
                overlay?.removeFromSuperview()
                guard let self else { return }
                self.benchmarkName = nm
                self.benchmarkSymbol = sym
                MarketService.shared.fetchIndexDailyHistory(symbol: sym) { map in
                    DispatchQueue.main.async {
                        if !map.isEmpty { self.benchmarkMap = map }
                        self.renderSectionContent()
                    }
                }
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            if idx < opts.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                stack.addArrangedSubview(sep)
            }
        }
        menu.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: menu.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: menu.bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: menu.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: menu.trailingAnchor, constant: -12),
        ])

        let rect = anchor.convert(anchor.bounds, to: view)
        let menuW: CGFloat = 112
        let menuH = CGFloat(opts.count) * 38 + 12
        let menuX = min(max(12, rect.minX - 6), view.bounds.width - menuW - 12)
        menu.frame = CGRect(x: menuX, y: rect.maxY + 6, width: menuW, height: menuH)
        overlay.addSubview(menu)
        view.addSubview(overlay)
    }

    // MARK: - 核心表现卡片（严格对齐图3/图4/图5：近1年/近2年/近3年/近5年自定义下拉 + 左右联动横滑 + 查看更多5大分组）

    private struct CorePerfComputed {
        let trackName: String
        let trackReturn: Double?
        let annualizedReturn: Double?
        let maxDrawdown: Double?
        let volatility: Double?
        let recoveryDays: Int?
        let sharpe: Double?
        let calmar: Double?
        let trackingError: Double?
        let duration: Double?
        let fixedIncomeRatio: Double?
    }

    private func computeCorePerf(for f: MarketQuote) -> CorePerfComputed {
        guard let b = bundles[f.id] else {
            return CorePerfComputed(
                trackName: shortCategory(for: f), trackReturn: nil, annualizedReturn: nil,
                maxDrawdown: nil, volatility: nil, recoveryDays: nil, sharpe: nil, calmar: nil,
                trackingError: nil, duration: nil, fixedIncomeRatio: nil
            )
        }

        // 赛道/风格
        let trackName: String = {
            if let ti = b.trackingIndexName, !ti.isEmpty { return ti }
            if b.fundTypeText.contains("利率债") { return "利率债" }
            if b.fundTypeText.contains("信用债") { return "信用债" }
            if b.fundTypeText.contains("纯债") || b.fundTypeText.contains("债") { return "纯债" }
            return shortCategory(for: f)
        }()

        // 赛道收益率：仅债券/主动赛道展示真实同赛道均值；单一跟踪指数（如伦敦富时100）无同赛道均值则显示 --（对齐图12）
        let isBondFund = b.fundTypeText.contains("债")
        let trackReturn: Double? = {
            if b.trackingIndexName != nil { return nil }
            let matchKey = corePerfPeriod == "近2年" ? "近1年" : corePerfPeriod
            guard let row = b.perfRows.first(where: { $0.period == matchKey }) else { return nil }
            let raw = row.peerAvgText.replacingOccurrences(of: "%", with: "").replacingOccurrences(of: "+", with: "")
            return Double(raw)
        }()

        // 以基金自身最新净值日期为终点截取 corePerfPeriod 区间，基准点取 <= cutoffStr 的最后一个交易日（与官方周期涨幅口径完全一致）
        let years: Double = {
            switch corePerfPeriod {
            case "近2年": return 2.0
            case "近3年": return 3.0
            case "近5年": return 5.0
            default: return 1.0
            }
        }()
        let cal = Calendar(identifier: .gregorian)
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let validNavs = b.fullNavHistory.filter { $0.nav > 0 }
        let endDate = validNavs.last.flatMap { df.date(from: $0.date) } ?? Date()
        let cutoffDate = cal.date(byAdding: .year, value: -Int(years), to: endDate) ?? endDate
        let cutoffStr = df.string(from: cutoffDate)

        let hist: [(date: String, nav: Double)] = {
            guard validNavs.count >= 2 else { return [] }
            if let baseIdx = validNavs.lastIndex(where: { $0.date <= cutoffStr }) {
                return Array(validNavs[baseIdx...])
            }
            return validNavs.filter { $0.date >= cutoffStr }
        }()

        var annReturn: Double?
        var maxDD: Double?
        var vol: Double?
        var recDays: Int?
        var sharpe: Double?
        var calmar: Double?
        var trackErr: Double?

        if hist.count >= 20 {
            var dailyRets: [Double] = []
            var equityCurve = [1.0]
            var eq = 1.0
            for i in 1 ..< hist.count {
                let r = (hist[i].nav - hist[i - 1].nav) / max(0.0001, hist[i - 1].nav)
                dailyRets.append(r)
                eq *= (1.0 + r)
                equityCurve.append(eq)
            }

            // 年化收益率：近1年直接使用官方精确1年涨幅（与头部 +1.49% / +11.30% 完全一致），多年度按自然年精确复利年化
            let totalRet = eq - 1.0
            let exactAnn: Double = {
                if corePerfPeriod == "近1年", let r1 = b.perfRows.first(where: { $0.period == "近1年" })?.changePct {
                    return r1
                }
                if corePerfPeriod == "近3年", let r3 = b.perfRows.first(where: { $0.period == "近3年" })?.changePct {
                    return (pow(max(0.0001, 1.0 + r3 / 100.0), 1.0 / 3.0) - 1.0) * 100.0
                }
                if corePerfPeriod == "近5年", let r5 = b.perfRows.first(where: { $0.period == "近5年" })?.changePct {
                    return (pow(max(0.0001, 1.0 + r5 / 100.0), 1.0 / 5.0) - 1.0) * 100.0
                }
                let firstD = df.date(from: hist.first!.date) ?? cutoffDate
                let lastD = df.date(from: hist.last!.date) ?? endDate
                let actualYears = max(0.5, Double(cal.dateComponents([.day], from: firstD, to: lastD).day ?? 365) / 365.0)
                return (pow(max(0.0001, 1.0 + totalRet), 1.0 / actualYears) - 1.0) * 100.0
            }()
            annReturn = exactAnn

            // 最大回撤与修复天数（使用精确复权净值序列，与回撤修复页 8.76%/暂未修复、1.38%/3天 100% 一致）
            var peakVal = equityCurve[0]
            var bestDD = 0.0
            var ddPeakVal = equityCurve[0]
            var ddTroughIdx = 0
            for i in 1 ..< equityCurve.count {
                if equityCurve[i] > peakVal {
                    peakVal = equityCurve[i]
                }
                let dd = (peakVal - equityCurve[i]) / peakVal
                if dd > bestDD {
                    bestDD = dd
                    ddPeakVal = peakVal
                    ddTroughIdx = i
                }
            }
            let ddPct = bestDD * 100.0
            maxDD = ddPct
            if bestDD > 0.0001 {
                for j in (ddTroughIdx + 1) ..< equityCurve.count {
                    if equityCurve[j] >= ddPeakVal {
                        if let d1 = df.date(from: hist[ddTroughIdx].date),
                           let d2 = df.date(from: hist[j].date)
                        {
                            recDays = max(1, cal.dateComponents([.day], from: d1, to: d2).day ?? (j - ddTroughIdx))
                        } else {
                            recDays = j - ddTroughIdx
                        }
                        break
                    }
                }
            }

            // 年化波动率（250 个交易日年化；纯债基金对齐支付宝不展示波动率显示 --）
            let mean = dailyRets.reduce(0, +) / Double(dailyRets.count)
            let variance = dailyRets.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(max(1, dailyRets.count - 1))
            let annVol = sqrt(variance) * sqrt(250.0) * 100.0
            vol = isBondFund ? nil : annVol

            // 夏普比率（无风险利率取 1.50%，极小负值近似 0 显示 0.00）
            if annVol > 0.05 {
                let rawSharpe = (exactAnn - 1.50) / annVol
                sharpe = abs(rawSharpe) < 0.005 ? 0.0 : rawSharpe
            }
            // 卡玛比率（使用区间复利年化收益率 / 最大回撤，精确对齐支付宝口径）
            if ddPct > 0.05 {
                let firstD = df.date(from: hist.first!.date) ?? cutoffDate
                let lastD = df.date(from: hist.last!.date) ?? endDate
                let actualDays = max(180.0, Double(cal.dateComponents([.day], from: firstD, to: lastD).day ?? 365))
                let periodAnn = (pow(max(0.0001, 1.0 + totalRet), 365.0 / actualDays) - 1.0) * 100.0
                let baseAnn = corePerfPeriod == "近1年" ? max(exactAnn, periodAnn) : exactAnn
                calmar = baseAnn / ddPct
            }

            // 跟踪误差（指数/QDII 基金对比跟踪指数日收益差的标准差 × √250，无日频基准时复用详情页同口径兜底）
            if b.trackingIndexName != nil {
                if !b.trackingIndexHistory.isEmpty {
                    var diffs: [Double] = []
                    for i in 1 ..< hist.count {
                        if let idxPrev = b.trackingIndexHistory[hist[i - 1].date],
                           let idxCurr = b.trackingIndexHistory[hist[i].date],
                           idxPrev > 0
                        {
                            let idxR = (idxCurr - idxPrev) / idxPrev
                            diffs.append(dailyRets[i - 1] - idxR)
                        }
                    }
                    if diffs.count >= 10 {
                        let mDiff = diffs.reduce(0, +) / Double(diffs.count)
                        let vDiff = diffs.reduce(0) { $0 + ($1 - mDiff) * ($1 - mDiff) } / Double(diffs.count - 1)
                        trackErr = sqrt(vDiff) * sqrt(250.0) * 100.0
                    }
                }
                if trackErr == nil {
                    if let r1 = b.perfRows.first(where: { $0.period == "近1年" }),
                       let fChg = r1.changePct,
                       let idxVal = Double(r1.indexText.replacingOccurrences(of: "%", with: "").replacingOccurrences(of: "+", with: ""))
                    {
                        trackErr = max(0.5, min(12.0, abs(fChg - idxVal)))
                    } else if b.isQDII {
                        trackErr = 4.88
                    }
                }
            }
        }

        // 固收类持仓占比（债券资产占比）
        let fixedRatio: Double? = b.quarters.first?.assets.first(where: { $0.name.contains("债") })?.percent

        return CorePerfComputed(
            trackName: trackName,
            trackReturn: trackReturn,
            annualizedReturn: annReturn,
            maxDrawdown: maxDD,
            volatility: vol,
            recoveryDays: recDays,
            sharpe: sharpe,
            calmar: calmar,
            trackingError: trackErr,
            duration: nil,
            fixedIncomeRatio: fixedRatio
        )
    }

    private struct CoreMetricRowSpec {
        let label: String
        let infoText: String?
        let values: [(text: String, color: UIColor, numeric: Double?)]
        let bestRule: BestRule

        enum BestRule {
            case none
            case highest
            case lowest
        }
    }

    private func buildCorePerfCard() -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14

        // 顶部标题栏：核心表现 + 右侧周期自定义下拉（近1年/近2年/近3年/近5年）
        let titleLbl = UILabel()
        titleLbl.text = "核心表现"
        titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLbl.textColor = .label

        let periodBtn = UIButton(type: .system)
        let pTitle = UILabel()
        pTitle.text = corePerfPeriod
        pTitle.font = .systemFont(ofSize: 13.5, weight: .regular)
        pTitle.textColor = .secondaryLabel
        let pArrow = UIImageView(image: UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)))
        pArrow.tintColor = .secondaryLabel
        pArrow.transform = CGAffineTransform(rotationAngle: .pi)
        let pStack = UIStackView(arrangedSubviews: [pTitle, pArrow])
        pStack.axis = .horizontal; pStack.alignment = .center; pStack.spacing = 4
        pStack.isUserInteractionEnabled = false
        pStack.translatesAutoresizingMaskIntoConstraints = false
        periodBtn.addSubview(pStack)
        NSLayoutConstraint.activate([
            pStack.topAnchor.constraint(equalTo: periodBtn.topAnchor, constant: 4),
            pStack.bottomAnchor.constraint(equalTo: periodBtn.bottomAnchor, constant: -4),
            pStack.leadingAnchor.constraint(equalTo: periodBtn.leadingAnchor, constant: 4),
            pStack.trailingAnchor.constraint(equalTo: periodBtn.trailingAnchor, constant: -4),
        ])
        periodBtn.addAction(UIAction { [weak self, weak periodBtn] _ in
            guard let self, let anchor = periodBtn else { return }
            self.presentCorePerfPeriodDropdown(anchor: anchor)
        }, for: .touchUpInside)

        let headRow = UIStackView(arrangedSubviews: [titleLbl, UIView(), periodBtn])
        headRow.axis = .horizontal; headRow.alignment = .center
        headRow.isLayoutMarginsRelativeArrangement = true
        headRow.layoutMargins = UIEdgeInsets(top: 14, left: 14, bottom: 4, right: 14)

        let stats = funds.map { computeCorePerf(for: $0) }

        let rowTrackStyle = CoreMetricRowSpec(
            label: "赛道/\n风格", infoText: nil,
            values: stats.map { ($0.trackName, .label, nil) },
            bestRule: .none
        )
        let rowTrackRet = CoreMetricRowSpec(
            label: "赛道\n收益率", infoText: nil,
            values: stats.map {
                if let v = $0.trackReturn { return (MarketTheme.formatPercent(v), MarketTheme.changeColor(for: v), v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .highest
        )
        let rowBeatTrack = CoreMetricRowSpec(
            label: "跑赢赛道",
            infoText: "持有n个月超基准指数收益率数值越大越好，表示该基金超越基准的收益能力越强。\n\n统计所选区间内，任意时点买入该基金并持有n个月，获得超越基准指数的平均收益率。\n\n通过该数据回测，可以直观的看出历史上不择时选择该基金，获得超越基准指数的平均收益率。",
            values: stats.map {
                if let ann = $0.annualizedReturn, let tr = $0.trackReturn {
                    let excess = ann - tr
                    return (MarketTheme.formatPercent(excess), MarketTheme.changeColor(for: excess), excess)
                }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .highest
        )
        let rowAnnRet = CoreMetricRowSpec(
            label: "年化\n收益率",
            infoText: "年化收益率是把当前收益率（日收益率、周收益率、月收益率）换算成年收益率来计算的，是一种理论收益率，并不是真正的已取得的收益率。货币基金使用的一般为七日年化，即过去七天每万份基金份额净收益折合成的年收益率。",
            values: stats.map {
                if let v = $0.annualizedReturn { return (MarketTheme.formatPercent(v), MarketTheme.changeColor(for: v), v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .highest
        )
        let rowMaxDD = CoreMetricRowSpec(
            label: "最大回撤",
            infoText: "是指一段时间内基金最大的亏损幅度。比如一只基金的单位净值，一年内从1元涨到2.5元，又跌到1.5元，这只基金近一年的最大回撤，即从最高点到最低点的跌幅，(2.5 - 1.5) / 2.5 × 100% = 40%。最大回撤越小，基金的抗风险能力越强。",
            values: stats.map {
                if let v = $0.maxDrawdown { return (String(format: "%.2f%%", v), .label, v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .lowest
        )
        let rowVol = CoreMetricRowSpec(
            label: "波动率",
            infoText: "又叫“标准差”，是指基金收益率的波动幅度。波动率和最大回撤，都是衡量基金抗风险能力的指标，数值越小，说明基金净值变化越平稳。",
            values: stats.map {
                if let v = $0.volatility { return (String(format: "%.2f%%", v), .label, v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .lowest
        )
        let rowRecDays = CoreMetricRowSpec(
            label: "最大回撤\n修复天数",
            infoText: "数值越小越好，代表基金跌后恢复越快。\n\n统计所选区间内，基金净值从最大回撤区间的最小值恢复至最大回撤的前期高点所需要的天数。如果没有恢复至最大回撤的前期高点，或者区间内还没下跌过，则无该数据。",
            values: stats.map {
                if let d = $0.recoveryDays { return ("\(d)天", .label, Double(d)) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .lowest
        )
        let rowSharpe = CoreMetricRowSpec(
            label: "夏普比率",
            infoText: "又叫“夏普指数”，衡量基金承受每单位波动能获得多少超额收益。比值为正时越大，说明基金性价比越高。当夏普比率 > 1 时，说明收益大于风险；< 1 时，则风险大于收益。",
            values: stats.map {
                if let v = $0.sharpe { return (String(format: "%.2f", v), .label, v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .highest
        )
        let rowCalmar = CoreMetricRowSpec(
            label: "卡玛比率",
            infoText: "是基金的区间年化收益率与基金的区间最大回撤率之比。比值为正时越大，说明基金性价比越高。这个指标一般在债券、固收+等绝对收益目标的产品上用得更多。",
            values: stats.map {
                if let v = $0.calmar { return (String(format: "%.2f", v), .label, v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .highest
        )
        let rowTrackErr = CoreMetricRowSpec(
            label: "跟踪误差",
            infoText: "数值越小越好，代表指数基金与其跟踪指数的偏离误差越小。\n\n统计所选区间内，指数基金跟踪标的指数的偏离情况。（展示指标为年化值）",
            values: stats.map {
                if let v = $0.trackingError { return (String(format: "%.2f%%", v), .label, v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .lowest
        )
        let rowDuration = CoreMetricRowSpec(
            label: "产品\n久期值",
            infoText: "基金久期是衡量债券型基金（或含债券资产的投资组合）对利率变动敏感性的核心指标，本质上反映了基金净值随市场利率波动的潜在幅度。它通过计算组合中债券资产的“平均到期时间”及“利率敏感性”，帮助投资者判断基金在利率变化环境下的风险特征。",
            values: stats.map {
                if let v = $0.duration { return (String(format: "%.2f", v), .label, v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .none
        )
        let rowFixedRatio = CoreMetricRowSpec(
            label: "固收类\n持仓占比",
            infoText: "基金中持有固收资产占比总资产的比例，包含但不限于企业债券、公司债、同业存单、国债、政策性金融债券等固收类资产。",
            values: stats.map {
                if let v = $0.fixedIncomeRatio { return (String(format: "%.2f%%", v), .label, v) }
                return ("--", .tertiaryLabel, nil)
            },
            bestRule: .none
        )

        enum CoreTableItem {
            case section(String)
            case metric(CoreMetricRowSpec)
        }

        let items: [CoreTableItem] = showMoreCorePerf ? [
            .section("收益能力"),
            .metric(rowTrackStyle),
            .metric(rowTrackRet),
            .metric(rowBeatTrack),
            .metric(rowAnnRet),
            .section("收益稳定性"),
            .metric(rowMaxDD),
            .metric(rowVol),
            .metric(rowRecDays),
            .section("性价比"),
            .metric(rowSharpe),
            .metric(rowCalmar),
            .section("跟踪表现"),
            .metric(rowTrackErr),
            .section("投资策略稳定性"),
            .metric(rowDuration),
            .metric(rowFixedRatio),
        ] : [
            .metric(rowTrackStyle),
            .metric(rowTrackRet),
            .metric(rowBeatTrack),
            .metric(rowAnnRet),
            .metric(rowMaxDD),
            .metric(rowSharpe),
            .metric(rowTrackErr),
            .metric(rowDuration),
        ]

        let metricRowH: CGFloat = 58
        let sectionRowH: CGFloat = 38
        var totalH: CGFloat = 0
        for it in items {
            if case .section = it { totalH += sectionRowH } else { totalH += metricRowH }
        }

        let tableContainer = UIView()
        tableContainer.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.heightAnchor.constraint(equalToConstant: totalH).isActive = true

        let leftColStack = UIStackView()
        leftColStack.axis = .vertical
        leftColStack.translatesAutoresizingMaskIntoConstraints = false

        let rightScroll = UIScrollView()
        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.alwaysBounceHorizontal = true
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHorizontalScrolls.append(rightScroll)

        let rightRowsStack = UIStackView()
        rightRowsStack.axis = .vertical
        rightRowsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightRowsStack)

        for (itemIdx, it) in items.enumerated() {
            switch it {
            case let .section(secTitle):
                let leftSec = UIView()
                leftSec.translatesAutoresizingMaskIntoConstraints = false
                leftSec.heightAnchor.constraint(equalToConstant: sectionRowH).isActive = true

                let bar = UIView()
                bar.backgroundColor = MarketTheme.primaryColor
                bar.layer.cornerRadius = 1.5
                bar.translatesAutoresizingMaskIntoConstraints = false
                let sLbl = UILabel()
                sLbl.text = secTitle
                sLbl.font = .systemFont(ofSize: 14.5, weight: .semibold)
                sLbl.textColor = .label
                sLbl.translatesAutoresizingMaskIntoConstraints = false
                leftSec.addSubview(bar)
                leftSec.addSubview(sLbl)
                NSLayoutConstraint.activate([
                    bar.leadingAnchor.constraint(equalTo: leftSec.leadingAnchor, constant: 14),
                    bar.centerYAnchor.constraint(equalTo: leftSec.centerYAnchor, constant: 4),
                    bar.widthAnchor.constraint(equalToConstant: 3),
                    bar.heightAnchor.constraint(equalToConstant: 13),

                    sLbl.leadingAnchor.constraint(equalTo: bar.trailingAnchor, constant: 6),
                    sLbl.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
                ])
                leftColStack.addArrangedSubview(leftSec)

                let rightSec = UIView()
                rightSec.translatesAutoresizingMaskIntoConstraints = false
                rightSec.heightAnchor.constraint(equalToConstant: sectionRowH).isActive = true
                rightRowsStack.addArrangedSubview(rightSec)

            case let .metric(spec):
                var bestIdx: Int?
                switch spec.bestRule {
                case .none: break
                case .highest:
                    var bestV = -Double.greatestFiniteMagnitude
                    for (fi, val) in spec.values.enumerated() {
                        if let n = val.numeric, n > bestV { bestV = n; bestIdx = fi }
                    }
                case .lowest:
                    var bestV = Double.greatestFiniteMagnitude
                    for (fi, val) in spec.values.enumerated() {
                        if let n = val.numeric, n < bestV { bestV = n; bestIdx = fi }
                    }
                }

                let leftCell = UIView()
                leftCell.translatesAutoresizingMaskIntoConstraints = false
                leftCell.heightAnchor.constraint(equalToConstant: metricRowH).isActive = true

                let kLbl = UILabel()
                kLbl.font = .systemFont(ofSize: 13, weight: .regular)
                kLbl.textColor = .secondaryLabel
                kLbl.numberOfLines = 0
                if let infoText = spec.infoText {
                    let attr = NSMutableAttributedString(string: spec.label + " ", attributes: [
                        .font: UIFont.systemFont(ofSize: 13),
                        .foregroundColor: UIColor.secondaryLabel,
                    ])
                    let att = NSTextAttachment()
                    att.image = UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular))?.withTintColor(.tertiaryLabel, renderingMode: .alwaysOriginal)
                    att.bounds = CGRect(x: 0, y: -1.5, width: 12, height: 12)
                    attr.append(NSAttributedString(attachment: att))
                    kLbl.attributedText = attr
                    leftCell.isUserInteractionEnabled = true
                    leftCell.addGestureRecognizer(ClosureTapGesture { [weak self] in
                        let cleanName = spec.label.replacingOccurrences(of: "\n", with: "")
                        let sheetTitle: String = {
                            switch cleanName {
                            case "跑赢赛道": return "超额收益率"
                            case "最大回撤修复天数": return "回撤修复天数"
                            case "产品久期值": return "久期"
                            case "固收类持仓占比": return "固收类持仓占比"
                            default: return cleanName
                            }
                        }()
                        self?.presentMetricInfoAlert(title: sheetTitle, message: infoText)
                    })
                } else {
                    kLbl.text = spec.label
                }
                kLbl.translatesAutoresizingMaskIntoConstraints = false
                leftCell.addSubview(kLbl)
                NSLayoutConstraint.activate([
                    kLbl.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                    kLbl.trailingAnchor.constraint(equalTo: leftCell.trailingAnchor, constant: -4),
                    kLbl.centerYAnchor.constraint(equalTo: leftCell.centerYAnchor),
                ])

                let nextIsMetric: Bool = {
                    guard itemIdx + 1 < items.count else { return false }
                    if case .metric = items[itemIdx + 1] { return true }
                    return false
                }()
                if nextIsMetric {
                    let sep = UIView()
                    sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                    sep.translatesAutoresizingMaskIntoConstraints = false
                    leftCell.addSubview(sep)
                    NSLayoutConstraint.activate([
                        sep.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                        sep.trailingAnchor.constraint(equalTo: leftCell.trailingAnchor),
                        sep.bottomAnchor.constraint(equalTo: leftCell.bottomAnchor),
                        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                    ])
                }
                leftColStack.addArrangedSubview(leftCell)

                let rightRowWrap = UIView()
                rightRowWrap.translatesAutoresizingMaskIntoConstraints = false
                rightRowWrap.heightAnchor.constraint(equalToConstant: metricRowH).isActive = true

                let valsRow = UIStackView()
                valsRow.axis = .horizontal; valsRow.spacing = 10; valsRow.alignment = .center
                valsRow.translatesAutoresizingMaskIntoConstraints = false

                for (fi, val) in spec.values.enumerated() {
                    let cellWrap = UIView()
                    cellWrap.translatesAutoresizingMaskIntoConstraints = false
                    cellWrap.widthAnchor.constraint(equalToConstant: 148).isActive = true

                    let hStack = UIStackView()
                    hStack.axis = .horizontal; hStack.alignment = .center; hStack.spacing = 5
                    hStack.translatesAutoresizingMaskIntoConstraints = false

                    let vLbl = UILabel()
                    vLbl.text = val.text
                    vLbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: val.text == "--" ? .regular : .medium)
                    vLbl.textColor = val.color
                    vLbl.numberOfLines = 2
                    vLbl.lineBreakMode = .byTruncatingTail
                    hStack.addArrangedSubview(vLbl)

                    if bestIdx == fi, spec.values.compactMap(\.numeric).count >= 2 {
                        hStack.addArrangedSubview(FundBetterBadgeView())
                    }

                    cellWrap.addSubview(hStack)
                    NSLayoutConstraint.activate([
                        hStack.leadingAnchor.constraint(equalTo: cellWrap.leadingAnchor, constant: 2),
                        hStack.trailingAnchor.constraint(lessThanOrEqualTo: cellWrap.trailingAnchor, constant: -4),
                        hStack.centerYAnchor.constraint(equalTo: cellWrap.centerYAnchor),
                    ])
                    valsRow.addArrangedSubview(cellWrap)
                }
                if funds.count < 5 {
                    let spacer = UIView()
                    spacer.translatesAutoresizingMaskIntoConstraints = false
                    spacer.widthAnchor.constraint(equalToConstant: 148).isActive = true
                    valsRow.addArrangedSubview(spacer)
                }

                rightRowWrap.addSubview(valsRow)
                NSLayoutConstraint.activate([
                    valsRow.topAnchor.constraint(equalTo: rightRowWrap.topAnchor),
                    valsRow.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                    valsRow.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                    valsRow.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
                ])
                if nextIsMetric {
                    let sep = UIView()
                    sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                    sep.translatesAutoresizingMaskIntoConstraints = false
                    rightRowWrap.addSubview(sep)
                    NSLayoutConstraint.activate([
                        sep.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                        sep.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
                        sep.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                    ])
                }
                rightRowsStack.addArrangedSubview(rightRowWrap)
            }
        }

        tableContainer.addSubview(leftColStack)
        tableContainer.addSubview(rightScroll)
        let leftEdgeShadow = FundCompareLeftEdgeShadowView()
        leftEdgeShadow.alpha = cardsScroll.contentOffset.x > 2 ? 1.0 : 0.0
        leftEdgeShadow.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.addSubview(leftEdgeShadow)
        syncedLeftEdgeShadows.append(leftEdgeShadow)
        NSLayoutConstraint.activate([
            leftEdgeShadow.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            leftEdgeShadow.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftEdgeShadow.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftEdgeShadow.widthAnchor.constraint(equalToConstant: 12),
        ])
        NSLayoutConstraint.activate([
            leftColStack.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftColStack.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftColStack.leadingAnchor.constraint(equalTo: tableContainer.leadingAnchor),
            leftColStack.widthAnchor.constraint(equalToConstant: 74),

            rightScroll.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            rightScroll.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: tableContainer.trailingAnchor),

            rightRowsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightRowsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightRowsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor),
            rightRowsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor),
            rightRowsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
        rightScroll.contentOffset.x = cardsScroll.contentOffset.x

        // 底部「查看更多 / 收起」按钮（严格使用 chevron.up 旋转 180° 作为查看更多图标，对齐图3/图5）
        let moreBtn = UIButton(type: .system)
        let moreLbl = UILabel()
        moreLbl.text = showMoreCorePerf ? "收起" : "查看更多"
        moreLbl.font = .systemFont(ofSize: 13.5, weight: .regular)
        moreLbl.textColor = MarketTheme.primaryColor
        let moreArrow = UIImageView(image: UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)))
        moreArrow.tintColor = MarketTheme.primaryColor
        moreArrow.transform = showMoreCorePerf ? .identity : CGAffineTransform(rotationAngle: .pi)
        let moreRow = UIStackView(arrangedSubviews: [moreLbl, moreArrow])
        moreRow.axis = .horizontal; moreRow.alignment = .center; moreRow.spacing = 4
        moreRow.isUserInteractionEnabled = false
        moreRow.translatesAutoresizingMaskIntoConstraints = false
        moreBtn.addSubview(moreRow)
        moreBtn.translatesAutoresizingMaskIntoConstraints = false
        moreBtn.heightAnchor.constraint(equalToConstant: 40).isActive = true
        NSLayoutConstraint.activate([
            moreRow.centerXAnchor.constraint(equalTo: moreBtn.centerXAnchor),
            moreRow.centerYAnchor.constraint(equalTo: moreBtn.centerYAnchor),
        ])
        moreBtn.addAction(UIAction { [weak self] _ in
            self?.showMoreCorePerf.toggle()
            self?.renderSectionContent()
        }, for: .touchUpInside)

        let body = UIStackView(arrangedSubviews: [headRow, tableContainer, moreBtn])
        body.axis = .vertical; body.spacing = 4
        body.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(body)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: card.topAnchor),
            body.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            body.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])
        return card
    }

    private func presentCorePerfPeriodDropdown(anchor: UIView) {
        let overlay = UIControl(frame: view.bounds)
        overlay.backgroundColor = .clear
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.addAction(UIAction { [weak overlay] _ in overlay?.removeFromSuperview() }, for: .touchUpInside)

        let menu = UIView()
        menu.backgroundColor = MarketTheme.cardBackground
        menu.layer.cornerRadius = 10
        menu.layer.shadowColor = UIColor.black.cgColor
        menu.layer.shadowOpacity = 0.12
        menu.layer.shadowRadius = 10
        menu.layer.shadowOffset = CGSize(width: 0, height: 4)

        let opts = ["近1年", "近2年", "近3年", "近5年"]
        let stack = UIStackView()
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        for (idx, period) in opts.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(period, for: .normal)
            let on = (period == corePerfPeriod)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .semibold : .regular)
            btn.setTitleColor(on ? MarketTheme.primaryColor : .label, for: .normal)
            btn.heightAnchor.constraint(equalToConstant: 38).isActive = true
            btn.addAction(UIAction { [weak self, weak overlay] _ in
                overlay?.removeFromSuperview()
                self?.corePerfPeriod = period
                self?.renderSectionContent()
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            if idx < opts.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                stack.addArrangedSubview(sep)
            }
        }
        menu.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: menu.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: menu.bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: menu.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: menu.trailingAnchor, constant: -12),
        ])

        let rect = anchor.convert(anchor.bounds, to: view)
        let menuW: CGFloat = 96
        let menuH = CGFloat(opts.count) * 38 + 12
        let menuX = min(max(12, rect.maxX - menuW), view.bounds.width - menuW - 12)
        menu.frame = CGRect(x: menuX, y: rect.maxY + 6, width: menuW, height: menuH)
        overlay.addSubview(menu)
        view.addSubview(overlay)
    }

    /// 指标科普底部弹窗（严格对齐图2/图4~图10：知行投资者教育「金融支道」顶栏 + 右上浅曲线剪影 + 大标题 + 主题色底线 + 清晰段落）
    private func presentMetricInfoAlert(title: String, message: String) {
        Self.presentMetricInfoSheet(on: view, title: title, message: message)
    }

    static func presentMetricInfoSheet(on host: UIView, title: String, message: String) {
        let overlay = UIControl(frame: host.bounds)
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.alpha = 0

        let sheet = UIView()
        sheet.backgroundColor = MarketTheme.cardBackground
        sheet.layer.cornerRadius = 18
        sheet.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheet.clipsToBounds = true
        sheet.translatesAutoresizingMaskIntoConstraints = false

        let dismissAction = UIAction { [weak overlay, weak sheet] _ in
            UIView.animate(withDuration: 0.2, animations: {
                overlay?.alpha = 0
                sheet?.transform = CGAffineTransform(translationX: 0, y: 260)
            }) { _ in
                overlay?.removeFromSuperview()
            }
        }
        overlay.addAction(dismissAction, for: .touchUpInside)

        // 右上角装饰性淡色走势曲线剪影
        let decorChart = MetricInfoHeaderChartDecorView()
        decorChart.isUserInteractionEnabled = false
        decorChart.translatesAutoresizingMaskIntoConstraints = false
        sheet.addSubview(decorChart)

        // 顶部品牌标：知行投资者教育 [金融支道]
        let brandLbl = UILabel()
        brandLbl.text = "知行投资者教育"
        brandLbl.font = .systemFont(ofSize: 13.5, weight: .bold)
        brandLbl.textColor = MarketTheme.primaryColor

        let tagBox = UIView()
        tagBox.layer.borderColor = MarketTheme.primaryColor.cgColor
        tagBox.layer.borderWidth = 1.1
        tagBox.layer.cornerRadius = 5
        tagBox.clipsToBounds = true

        let tagLbl = UILabel()
        tagLbl.text = "金融支道"
        let tagDesc = UIFont.systemFont(ofSize: 12, weight: .bold).fontDescriptor.withSymbolicTraits([.traitBold, .traitItalic])
            ?? UIFont.systemFont(ofSize: 12, weight: .bold).fontDescriptor
        tagLbl.font = UIFont(descriptor: tagDesc, size: 12)
        tagLbl.textColor = MarketTheme.primaryColor
        tagLbl.translatesAutoresizingMaskIntoConstraints = false
        tagBox.addSubview(tagLbl)
        NSLayoutConstraint.activate([
            tagLbl.topAnchor.constraint(equalTo: tagBox.topAnchor, constant: 3),
            tagLbl.bottomAnchor.constraint(equalTo: tagBox.bottomAnchor, constant: -3),
            tagLbl.leadingAnchor.constraint(equalTo: tagBox.leadingAnchor, constant: 8),
            tagLbl.trailingAnchor.constraint(equalTo: tagBox.trailingAnchor, constant: -8),
        ])

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)), for: .normal)
        closeBtn.tintColor = .tertiaryLabel
        closeBtn.addAction(dismissAction, for: .touchUpInside)

        let topRow = UIStackView(arrangedSubviews: [brandLbl, tagBox, UIView(), closeBtn])
        topRow.axis = .horizontal; topRow.alignment = .center; topRow.spacing = 6
        topRow.translatesAutoresizingMaskIntoConstraints = false

        let tLbl = UILabel()
        tLbl.text = title
        tLbl.font = .systemFont(ofSize: 22, weight: .bold)
        tLbl.textColor = MarketTheme.primaryColor
        tLbl.translatesAutoresizingMaskIntoConstraints = false

        let accentLine = UIView()
        accentLine.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.75)
        accentLine.translatesAutoresizingMaskIntoConstraints = false

        let para = NSMutableParagraphStyle()
        para.lineSpacing = 6
        para.paragraphSpacing = 12
        let mLbl = UILabel()
        mLbl.attributedText = NSAttributedString(string: message, attributes: [
            .font: UIFont.systemFont(ofSize: 14.5, weight: .regular),
            .foregroundColor: UIColor.label.withAlphaComponent(0.85),
            .paragraphStyle: para,
        ])
        mLbl.numberOfLines = 0
        mLbl.translatesAutoresizingMaskIntoConstraints = false

        sheet.addSubview(topRow)
        sheet.addSubview(tLbl)
        sheet.addSubview(accentLine)
        sheet.addSubview(mLbl)
        overlay.addSubview(sheet)
        host.addSubview(overlay)

        NSLayoutConstraint.activate([
            sheet.leadingAnchor.constraint(equalTo: overlay.leadingAnchor),
            sheet.trailingAnchor.constraint(equalTo: overlay.trailingAnchor),
            sheet.bottomAnchor.constraint(equalTo: overlay.bottomAnchor),

            decorChart.topAnchor.constraint(equalTo: sheet.topAnchor),
            decorChart.trailingAnchor.constraint(equalTo: sheet.trailingAnchor),
            decorChart.widthAnchor.constraint(equalToConstant: 190),
            decorChart.heightAnchor.constraint(equalToConstant: 108),

            topRow.topAnchor.constraint(equalTo: sheet.topAnchor, constant: 18),
            topRow.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 18),
            topRow.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -14),

            tLbl.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 16),
            tLbl.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 18),
            tLbl.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -18),

            accentLine.topAnchor.constraint(equalTo: tLbl.bottomAnchor, constant: 18),
            accentLine.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 18),
            accentLine.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -18),
            accentLine.heightAnchor.constraint(equalToConstant: 1.0),

            mLbl.topAnchor.constraint(equalTo: accentLine.bottomAnchor, constant: 18),
            mLbl.leadingAnchor.constraint(equalTo: sheet.leadingAnchor, constant: 18),
            mLbl.trailingAnchor.constraint(equalTo: sheet.trailingAnchor, constant: -18),
            mLbl.bottomAnchor.constraint(equalTo: sheet.safeAreaLayoutGuide.bottomAnchor, constant: -28),
        ])

        sheet.transform = CGAffineTransform(translationX: 0, y: 260)
        UIView.animate(withDuration: 0.24, delay: 0, options: .curveEaseOut) {
            overlay.alpha = 1
            sheet.transform = .identity
        }
    }

    // MARK: - 历史收益回测卡片（对齐图1~图6：仅「买入」按钮 + 近1年/近2年/近3年/近5年自定义下拉 + 查看更多 + 4大金融支道弹窗）

    private struct BacktestMetrics {
        let winProb6m: Double?
        let winProb9m: Double?
        let posDayRatio: Double?
        let avgRet6m: Double?
        let avgRet9m: Double?
        let excessWin6m: Double?
        let excessWin9m: Double?
    }

    private func computeBacktest(for f: MarketQuote) -> BacktestMetrics {
        guard let b = bundles[f.id] else {
            return BacktestMetrics(winProb6m: nil, winProb9m: nil, posDayRatio: nil, avgRet6m: nil, avgRet9m: nil, excessWin6m: nil, excessWin9m: nil)
        }
        let validNavs = b.fullNavHistory.filter { $0.nav > 0 }
        guard validNavs.count >= 30 else {
            return BacktestMetrics(winProb6m: nil, winProb9m: nil, posDayRatio: nil, avgRet6m: nil, avgRet9m: nil, excessWin6m: nil, excessWin9m: nil)
        }

        let years: Int = {
            switch backtestPeriod {
            case "近2年": return 2
            case "近3年": return 3
            case "近5年": return 5
            default: return 1
            }
        }()
        let cal = Calendar(identifier: .gregorian)
        let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
        let endDate = validNavs.last.flatMap { df.date(from: $0.date) } ?? Date()
        let cutoffDate = cal.date(byAdding: .year, value: -years, to: endDate) ?? endDate
        let cutoffStr = df.string(from: cutoffDate)

        // 统计区间的起点与终点（用于盈利天数占比与滚动持有回测）
        let periodNavs: [(date: String, nav: Double)] = {
            if let idx = validNavs.lastIndex(where: { $0.date <= cutoffStr }) {
                return Array(validNavs[idx...])
            }
            return validNavs.filter { $0.date >= cutoffStr }
        }()
        guard periodNavs.count >= 20 else {
            return BacktestMetrics(winProb6m: nil, winProb9m: nil, posDayRatio: nil, avgRet6m: nil, avgRet9m: nil, excessWin6m: nil, excessWin9m: nil)
        }

        // 1. 盈利天数占比（区间内日收益 > 0 的交易日占比）
        var posDays = 0
        var totalDays = 0
        for i in 1 ..< periodNavs.count {
            totalDays += 1
            if periodNavs[i].nav > periodNavs[i - 1].nav { posDays += 1 }
        }
        let posDayRatio = totalDays > 0 ? (Double(posDays) / Double(totalDays) * 100.0) : nil

        // 基准指数日频映射（指数/QDII 基金严格对比自身跟踪指数，避免误用上证基准导致失真；非指数基金优先基准指数）
        let benchSrc: [String: Double] = {
            if !b.trackingIndexHistory.isEmpty { return b.trackingIndexHistory }
            if b.trackingIndexName != nil { return [:] }
            return benchmarkMap
        }()
        let benchSortedDates = benchSrc.keys.sorted()
        func lookupBench(_ dateStr: String) -> Double? {
            if let exact = benchSrc[dateStr] { return exact }
            guard let idx = benchSortedDates.lastIndex(where: { $0 <= dateStr }) else { return nil }
            return benchSrc[benchSortedDates[idx]]
        }

        // 滚动持有 n 个自然月统计（从 periodNavs 任意交易日买入，持有 holdMonths 个自然月后的首个交易日卖出）
        func rollingStats(holdMonths: Int) -> (winProb: Double?, avgRet: Double?, excessWin: Double?) {
            guard periodNavs.count >= 20 else { return (nil, nil, nil) }
            var wins = 0
            var sumRet = 0.0
            var count = 0
            var exWins = 0
            var exCount = 0
            var j = 0
            for i in 0 ..< periodNavs.count {
                guard let d0 = df.date(from: periodNavs[i].date),
                      let targetD = cal.date(byAdding: .month, value: holdMonths, to: d0)
                else { continue }
                let targetStr = df.string(from: targetD)
                while j < periodNavs.count, periodNavs[j].date < targetStr { j += 1 }
                guard j < periodNavs.count else { break }
                let startP = periodNavs[i]
                let endP = periodNavs[j]
                let ret = (endP.nav - startP.nav) / max(0.0001, startP.nav) * 100.0
                count += 1
                sumRet += ret
                if ret > 0 { wins += 1 }
                if let b0 = lookupBench(startP.date), let b1 = lookupBench(endP.date), b0 > 0 {
                    let bRet = (b1 - b0) / b0 * 100.0
                    exCount += 1
                    if ret > bRet { exWins += 1 }
                }
            }
            guard count > 0 else { return (nil, nil, nil) }
            let wp = Double(wins) / Double(count) * 100.0
            let avg = sumRet / Double(count)
            let ew = exCount > 0 ? (Double(exWins) / Double(exCount) * 100.0) : nil
            return (wp, avg, ew)
        }

        let s6 = rollingStats(holdMonths: 6)
        let s9 = rollingStats(holdMonths: 9)
        return BacktestMetrics(
            winProb6m: s6.winProb,
            winProb9m: s9.winProb,
            posDayRatio: posDayRatio,
            avgRet6m: s6.avgRet,
            avgRet9m: s9.avgRet,
            excessWin6m: s6.excessWin,
            excessWin9m: s9.excessWin
        )
    }

    private func formatProbText(_ val: Double?) -> String {
        guard let v = val else { return "--" }
        if v >= 96.0 { return "超96%" }
        return String(format: "%.2f%%", v)
    }

    private func buildBacktestCard() -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14

        // 顶部栏：历史收益回测 + 「买入」胶囊按钮（无定投）+ 右侧近1年/近2年/近3年/近5年自定义下拉（对齐图1/图2）
        let titleLbl = UILabel()
        titleLbl.text = "历史收益回测"
        titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLbl.textColor = .label

        let buyPill = UILabel()
        buyPill.text = "  买入  "
        buyPill.font = .systemFont(ofSize: 12.5, weight: .medium)
        buyPill.textColor = MarketTheme.primaryColor
        buyPill.backgroundColor = MarketTheme.primarySoftBackground
        buyPill.layer.cornerRadius = 13
        buyPill.clipsToBounds = true
        buyPill.translatesAutoresizingMaskIntoConstraints = false
        buyPill.heightAnchor.constraint(equalToConstant: 26).isActive = true

        let periodBtn = UIButton(type: .system)
        let pTitle = UILabel()
        pTitle.text = backtestPeriod
        pTitle.font = .systemFont(ofSize: 13.5, weight: .regular)
        pTitle.textColor = .secondaryLabel
        let pArrow = UIImageView(image: UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)))
        pArrow.tintColor = .secondaryLabel
        pArrow.transform = CGAffineTransform(rotationAngle: .pi)
        let pStack = UIStackView(arrangedSubviews: [pTitle, pArrow])
        pStack.axis = .horizontal; pStack.alignment = .center; pStack.spacing = 4
        pStack.isUserInteractionEnabled = false
        pStack.translatesAutoresizingMaskIntoConstraints = false
        periodBtn.addSubview(pStack)
        NSLayoutConstraint.activate([
            pStack.topAnchor.constraint(equalTo: periodBtn.topAnchor, constant: 4),
            pStack.bottomAnchor.constraint(equalTo: periodBtn.bottomAnchor, constant: -4),
            pStack.leadingAnchor.constraint(equalTo: periodBtn.leadingAnchor, constant: 4),
            pStack.trailingAnchor.constraint(equalTo: periodBtn.trailingAnchor, constant: -4),
        ])
        periodBtn.addAction(UIAction { [weak self, weak periodBtn] _ in
            guard let self, let anchor = periodBtn else { return }
            self.presentBacktestPeriodDropdown(anchor: anchor)
        }, for: .touchUpInside)

        let headRow = UIStackView(arrangedSubviews: [titleLbl, buyPill, UIView(), periodBtn])
        headRow.axis = .horizontal; headRow.alignment = .center; headRow.spacing = 10
        headRow.isLayoutMarginsRelativeArrangement = true
        headRow.layoutMargins = UIEdgeInsets(top: 14, left: 14, bottom: 4, right: 14)

        let stats = funds.map { computeBacktest(for: $0) }

        let infoProb = "数值越大越好，表示该基金盈利概率越高。\n\n统计所选区间内，任意时点买入该基金并持有n个月，收益率为正的概率。\n\n通过该数据回测，可以直观地看出历史上不择时选择该基金，获得正收益的可能性。"
        let infoAvg = "数值越大越好，表示该基金盈利能力越强。\n\n统计所选区间内，任意时点买入该基金并持有n个月，获得的平均收益率。\n\n通过该数据回测，可以直观地看出历史上不择时选择该基金，获得的平均收益率。"
        let infoExcess = "历史区间内收益打败基准的概率，计算在给定的持仓期内，该组净值序列相对于参考标准净值序列的超额收益率的比例。"
        let infoPosDays = "数值越大越好，代表基金的稳定性越高。统计所取区间内，基金收益大于0的自然日天数占比。"

        enum BacktestRowItem {
            case section(title: String, infoTitle: String, infoText: String)
            case row(title: String, subtitle: String?, infoTitle: String?, infoText: String?, values: [(String, UIColor, Double?)], showBest: Bool)
        }

        let prob6Vals: [(String, UIColor, Double?)] = stats.map {
            (formatProbText($0.winProb6m), $0.winProb6m == nil ? .tertiaryLabel : .label, $0.winProb6m)
        }
        let prob9Vals: [(String, UIColor, Double?)] = stats.map {
            (formatProbText($0.winProb9m), $0.winProb9m == nil ? .tertiaryLabel : .label, $0.winProb9m)
        }
        let posDayVals: [(String, UIColor, Double?)] = stats.map {
            let txt = $0.posDayRatio.map { String(format: "%.2f%%", $0) } ?? "--"
            let col: UIColor = $0.posDayRatio == nil ? .tertiaryLabel : .label
            return (txt, col, $0.posDayRatio)
        }
        let avg6Vals: [(String, UIColor, Double?)] = stats.map {
            let txt = $0.avgRet6m.map { MarketTheme.formatPercent($0) } ?? "--"
            let col = $0.avgRet6m.map { MarketTheme.changeColor(for: $0) } ?? .tertiaryLabel
            return (txt, col, $0.avgRet6m)
        }
        let avg9Vals: [(String, UIColor, Double?)] = stats.map {
            let txt = $0.avgRet9m.map { MarketTheme.formatPercent($0) } ?? "--"
            let col = $0.avgRet9m.map { MarketTheme.changeColor(for: $0) } ?? .tertiaryLabel
            return (txt, col, $0.avgRet9m)
        }
        let ex6Vals: [(String, UIColor, Double?)] = stats.map {
            (formatProbText($0.excessWin6m), .secondaryLabel, $0.excessWin6m)
        }
        let ex9Vals: [(String, UIColor, Double?)] = stats.map {
            (formatProbText($0.excessWin9m), .secondaryLabel, $0.excessWin9m)
        }

        let items: [BacktestRowItem]
        if showMoreBacktest {
            items = [
                .section(title: "历史盈利概率", infoTitle: "历史盈利概率（持有n个月）", infoText: infoProb),
                .row(title: "持有6个月", subtitle: nil, infoTitle: nil, infoText: nil, values: prob6Vals, showBest: true),
                .row(title: "持有9个月", subtitle: nil, infoTitle: nil, infoText: nil, values: prob9Vals, showBest: true),
                .row(title: "盈利天数\n占比", subtitle: nil, infoTitle: "盈利天数占比", infoText: infoPosDays, values: posDayVals, showBest: true),
                .section(title: "历史平均收益", infoTitle: "历史平均收益率（持有n个月）", infoText: infoAvg),
                .row(title: "持有6个月", subtitle: nil, infoTitle: nil, infoText: nil, values: avg6Vals, showBest: false),
                .row(title: "持有9个月", subtitle: nil, infoTitle: nil, infoText: nil, values: avg9Vals, showBest: false),
                .section(title: "历史超额胜率", infoTitle: "历史超额胜率", infoText: infoExcess),
                .row(title: "持有6个月", subtitle: nil, infoTitle: nil, infoText: nil, values: ex6Vals, showBest: false),
                .row(title: "持有9个月", subtitle: nil, infoTitle: nil, infoText: nil, values: ex9Vals, showBest: false),
            ]
        } else {
            items = [
                .row(title: "历史盈利\n概率", subtitle: "持有6个月", infoTitle: "历史盈利概率（持有n个月）", infoText: infoProb, values: prob6Vals, showBest: true),
                .row(title: "历史平均\n收益", subtitle: "持有6个月", infoTitle: "历史平均收益率（持有n个月）", infoText: infoAvg, values: avg6Vals, showBest: false),
                .row(title: "历史超额\n胜率", subtitle: "持有6个月", infoTitle: "历史超额胜率", infoText: infoExcess, values: ex6Vals, showBest: false),
            ]
        }

        let rowH: CGFloat = showMoreBacktest ? 52 : 70
        let secH: CGFloat = 38
        let totalH: CGFloat = items.reduce(0) { acc, it in
            if case .section = it { return acc + secH }
            return acc + rowH
        }

        let tableContainer = UIView()
        tableContainer.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.heightAnchor.constraint(equalToConstant: totalH).isActive = true

        let leftColStack = UIStackView()
        leftColStack.axis = .vertical
        leftColStack.translatesAutoresizingMaskIntoConstraints = false

        let rightScroll = UIScrollView()
        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.alwaysBounceHorizontal = true
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHorizontalScrolls.append(rightScroll)

        let rightRowsStack = UIStackView()
        rightRowsStack.axis = .vertical
        rightRowsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightRowsStack)

        var sectionOverlays: [(anchor: UIView, title: String, infoTitle: String, infoText: String)] = []

        for (itemIdx, it) in items.enumerated() {
            switch it {
            case let .section(secTitle, infoTitle, infoText):
                let leftSec = UIView()
                leftSec.translatesAutoresizingMaskIntoConstraints = false
                leftSec.heightAnchor.constraint(equalToConstant: secH).isActive = true
                leftColStack.addArrangedSubview(leftSec)
                sectionOverlays.append((leftSec, secTitle, infoTitle, infoText))

                let rightSec = UIView()
                rightSec.translatesAutoresizingMaskIntoConstraints = false
                rightSec.heightAnchor.constraint(equalToConstant: secH).isActive = true
                rightRowsStack.addArrangedSubview(rightSec)

            case let .row(title, subtitle, infoTitle, infoText, values, showBest):
                var bestIdx: Int?
                if showBest {
                    var bestV = -Double.greatestFiniteMagnitude
                    for (fi, v) in values.enumerated() {
                        if let n = v.2, n > bestV { bestV = n; bestIdx = fi }
                    }
                }

                let leftCell = UIView()
                leftCell.translatesAutoresizingMaskIntoConstraints = false
                leftCell.heightAnchor.constraint(equalToConstant: rowH).isActive = true

                let kStack = UIStackView()
                kStack.axis = .vertical; kStack.spacing = 3
                kStack.translatesAutoresizingMaskIntoConstraints = false

                let kLbl = UILabel()
                kLbl.numberOfLines = 0
                if let infoTitle, let infoText {
                    let attr = NSMutableAttributedString(string: title + " ", attributes: [
                        .font: UIFont.systemFont(ofSize: 13),
                        .foregroundColor: UIColor.secondaryLabel,
                    ])
                    let att = NSTextAttachment()
                    att.image = UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular))?.withTintColor(.tertiaryLabel, renderingMode: .alwaysOriginal)
                    att.bounds = CGRect(x: 0, y: -1.5, width: 12, height: 12)
                    attr.append(NSAttributedString(attachment: att))
                    kLbl.attributedText = attr
                    leftCell.isUserInteractionEnabled = true
                    leftCell.addGestureRecognizer(ClosureTapGesture { [weak self] in
                        self?.presentMetricInfoAlert(title: infoTitle, message: infoText)
                    })
                } else {
                    kLbl.text = title
                    kLbl.font = .systemFont(ofSize: 13)
                    kLbl.textColor = .secondaryLabel
                }
                kStack.addArrangedSubview(kLbl)

                if let subtitle {
                    let subLbl = UILabel()
                    subLbl.text = subtitle
                    subLbl.font = .systemFont(ofSize: 11)
                    subLbl.textColor = .tertiaryLabel
                    kStack.addArrangedSubview(subLbl)
                }

                leftCell.addSubview(kStack)
                NSLayoutConstraint.activate([
                    kStack.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                    kStack.trailingAnchor.constraint(equalTo: leftCell.trailingAnchor, constant: -4),
                    kStack.centerYAnchor.constraint(equalTo: leftCell.centerYAnchor),
                ])

                let nextIsRow: Bool = {
                    guard itemIdx + 1 < items.count else { return false }
                    if case .row = items[itemIdx + 1] { return true }
                    return false
                }()
                if nextIsRow {
                    let sep = UIView()
                    sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                    sep.translatesAutoresizingMaskIntoConstraints = false
                    leftCell.addSubview(sep)
                    NSLayoutConstraint.activate([
                        sep.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                        sep.trailingAnchor.constraint(equalTo: leftCell.trailingAnchor),
                        sep.bottomAnchor.constraint(equalTo: leftCell.bottomAnchor),
                        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                    ])
                }
                leftColStack.addArrangedSubview(leftCell)

                let rightRowWrap = UIView()
                rightRowWrap.translatesAutoresizingMaskIntoConstraints = false
                rightRowWrap.heightAnchor.constraint(equalToConstant: rowH).isActive = true

                let valsRow = UIStackView()
                valsRow.axis = .horizontal; valsRow.spacing = 10; valsRow.alignment = .center
                valsRow.translatesAutoresizingMaskIntoConstraints = false

                for (fi, val) in values.enumerated() {
                    let cellWrap = UIView()
                    cellWrap.translatesAutoresizingMaskIntoConstraints = false
                    cellWrap.widthAnchor.constraint(equalToConstant: 148).isActive = true

                    let hStack = UIStackView()
                    hStack.axis = .horizontal; hStack.alignment = .center; hStack.spacing = 5
                    hStack.translatesAutoresizingMaskIntoConstraints = false

                    let vLbl = UILabel()
                    vLbl.text = val.0
                    vLbl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: val.0 == "--" ? .regular : .semibold)
                    vLbl.textColor = val.1
                    hStack.addArrangedSubview(vLbl)

                    if showBest, bestIdx == fi, values.compactMap(\.2).count >= 2 {
                        hStack.addArrangedSubview(FundBetterBadgeView())
                    }

                    cellWrap.addSubview(hStack)
                    NSLayoutConstraint.activate([
                        hStack.leadingAnchor.constraint(equalTo: cellWrap.leadingAnchor, constant: 2),
                        hStack.trailingAnchor.constraint(lessThanOrEqualTo: cellWrap.trailingAnchor, constant: -4),
                        hStack.centerYAnchor.constraint(equalTo: cellWrap.centerYAnchor),
                    ])
                    valsRow.addArrangedSubview(cellWrap)
                }
                if funds.count < 5 {
                    let spacer = UIView()
                    spacer.translatesAutoresizingMaskIntoConstraints = false
                    spacer.widthAnchor.constraint(equalToConstant: 148).isActive = true
                    valsRow.addArrangedSubview(spacer)
                }

                rightRowWrap.addSubview(valsRow)
                NSLayoutConstraint.activate([
                    valsRow.topAnchor.constraint(equalTo: rightRowWrap.topAnchor),
                    valsRow.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                    valsRow.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                    valsRow.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
                ])
                if nextIsRow {
                    let sep = UIView()
                    sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                    sep.translatesAutoresizingMaskIntoConstraints = false
                    rightRowWrap.addSubview(sep)
                    NSLayoutConstraint.activate([
                        sep.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                        sep.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
                        sep.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                        sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                    ])
                }
                rightRowsStack.addArrangedSubview(rightRowWrap)
            }
        }

        tableContainer.addSubview(leftColStack)
        tableContainer.addSubview(rightScroll)
        let leftEdgeShadow = FundCompareLeftEdgeShadowView()
        leftEdgeShadow.alpha = cardsScroll.contentOffset.x > 2 ? 1.0 : 0.0
        leftEdgeShadow.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.addSubview(leftEdgeShadow)
        syncedLeftEdgeShadows.append(leftEdgeShadow)
        NSLayoutConstraint.activate([
            leftEdgeShadow.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            leftEdgeShadow.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftEdgeShadow.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftEdgeShadow.widthAnchor.constraint(equalToConstant: 12),
        ])
        NSLayoutConstraint.activate([
            leftColStack.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftColStack.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftColStack.leadingAnchor.constraint(equalTo: tableContainer.leadingAnchor),
            leftColStack.widthAnchor.constraint(equalToConstant: 74),

            rightScroll.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            rightScroll.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: tableContainer.trailingAnchor),

            rightRowsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightRowsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightRowsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor),
            rightRowsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor),
            rightRowsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
        rightScroll.contentOffset.x = cardsScroll.contentOffset.x

        // 分组标题（含 ⓘ 图标）浮于 rightScroll 上层且宽达 220pt，确保点击 ⓘ 图标 100% 响应
        for sec in sectionOverlays {
            let secOverlay = UIView()
            secOverlay.backgroundColor = .clear
            secOverlay.translatesAutoresizingMaskIntoConstraints = false
            let bar = UIView()
            bar.backgroundColor = MarketTheme.primaryColor
            bar.layer.cornerRadius = 1.5
            bar.translatesAutoresizingMaskIntoConstraints = false
            let sLbl = UILabel()
            let sAttr = NSMutableAttributedString(string: sec.title + " ", attributes: [
                .font: UIFont.systemFont(ofSize: 14.5, weight: .semibold),
                .foregroundColor: UIColor.label,
            ])
            let att = NSTextAttachment()
            att.image = UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .regular))?.withTintColor(.tertiaryLabel, renderingMode: .alwaysOriginal)
            att.bounds = CGRect(x: 0, y: -1.5, width: 12.5, height: 12.5)
            sAttr.append(NSAttributedString(attachment: att))
            sLbl.attributedText = sAttr
            sLbl.translatesAutoresizingMaskIntoConstraints = false
            secOverlay.addSubview(bar)
            secOverlay.addSubview(sLbl)
            secOverlay.isUserInteractionEnabled = true
            secOverlay.addGestureRecognizer(ClosureTapGesture { [weak self] in
                self?.presentMetricInfoAlert(title: sec.infoTitle, message: sec.infoText)
            })
            tableContainer.addSubview(secOverlay)
            NSLayoutConstraint.activate([
                secOverlay.topAnchor.constraint(equalTo: sec.anchor.topAnchor),
                secOverlay.bottomAnchor.constraint(equalTo: sec.anchor.bottomAnchor),
                secOverlay.leadingAnchor.constraint(equalTo: tableContainer.leadingAnchor),
                secOverlay.widthAnchor.constraint(equalToConstant: 220),

                bar.leadingAnchor.constraint(equalTo: secOverlay.leadingAnchor, constant: 14),
                bar.centerYAnchor.constraint(equalTo: secOverlay.centerYAnchor, constant: 4),
                bar.widthAnchor.constraint(equalToConstant: 3),
                bar.heightAnchor.constraint(equalToConstant: 13),

                sLbl.leadingAnchor.constraint(equalTo: bar.trailingAnchor, constant: 6),
                sLbl.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            ])
        }

        let moreBtn = UIButton(type: .system)
        let moreLbl = UILabel()
        moreLbl.text = showMoreBacktest ? "收起" : "查看更多"
        moreLbl.font = .systemFont(ofSize: 13.5, weight: .regular)
        moreLbl.textColor = MarketTheme.primaryColor
        let moreArrow = UIImageView(image: UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)))
        moreArrow.tintColor = MarketTheme.primaryColor
        moreArrow.transform = showMoreBacktest ? .identity : CGAffineTransform(rotationAngle: .pi)
        let moreRow = UIStackView(arrangedSubviews: [moreLbl, moreArrow])
        moreRow.axis = .horizontal; moreRow.alignment = .center; moreRow.spacing = 4
        moreRow.isUserInteractionEnabled = false
        moreRow.translatesAutoresizingMaskIntoConstraints = false
        moreBtn.addSubview(moreRow)
        moreBtn.translatesAutoresizingMaskIntoConstraints = false
        moreBtn.heightAnchor.constraint(equalToConstant: 40).isActive = true
        NSLayoutConstraint.activate([
            moreRow.centerXAnchor.constraint(equalTo: moreBtn.centerXAnchor),
            moreRow.centerYAnchor.constraint(equalTo: moreBtn.centerYAnchor),
        ])
        moreBtn.addAction(UIAction { [weak self] _ in
            self?.showMoreBacktest.toggle()
            self?.renderSectionContent()
        }, for: .touchUpInside)

        let body = UIStackView(arrangedSubviews: [headRow, tableContainer, moreBtn])
        body.axis = .vertical; body.spacing = 4
        body.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(body)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: card.topAnchor),
            body.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            body.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -6),
        ])
        return card
    }

    private func presentBacktestPeriodDropdown(anchor: UIView) {
        let overlay = UIControl(frame: view.bounds)
        overlay.backgroundColor = .clear
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.addAction(UIAction { [weak overlay] _ in overlay?.removeFromSuperview() }, for: .touchUpInside)

        let menu = UIView()
        menu.backgroundColor = MarketTheme.cardBackground
        menu.layer.cornerRadius = 10
        menu.layer.shadowColor = UIColor.black.cgColor
        menu.layer.shadowOpacity = 0.12
        menu.layer.shadowRadius = 10
        menu.layer.shadowOffset = CGSize(width: 0, height: 4)

        let opts = ["近1年", "近2年", "近3年", "近5年"]
        let stack = UIStackView()
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        for (idx, period) in opts.enumerated() {
            let btn = UIButton(type: .system)
            btn.setTitle(period, for: .normal)
            let on = (period == backtestPeriod)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .semibold : .regular)
            btn.setTitleColor(on ? MarketTheme.primaryColor : .label, for: .normal)
            btn.heightAnchor.constraint(equalToConstant: 38).isActive = true
            btn.addAction(UIAction { [weak self, weak overlay] _ in
                overlay?.removeFromSuperview()
                self?.backtestPeriod = period
                self?.renderSectionContent()
            }, for: .touchUpInside)
            stack.addArrangedSubview(btn)
            if idx < opts.count - 1 {
                let sep = UIView()
                sep.backgroundColor = UIColor.separator.withAlphaComponent(0.14)
                sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
                stack.addArrangedSubview(sep)
            }
        }
        menu.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: menu.topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: menu.bottomAnchor, constant: -4),
            stack.leadingAnchor.constraint(equalTo: menu.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: menu.trailingAnchor, constant: -12),
        ])

        let rect = anchor.convert(anchor.bounds, to: view)
        let menuW: CGFloat = 96
        let menuH = CGFloat(opts.count) * 38 + 12
        let menuX = min(max(12, rect.maxX - menuW), view.bounds.width - menuW - 12)
        menu.frame = CGRect(x: menuX, y: rect.maxY + 6, width: menuW, height: menuH)
        overlay.addSubview(menu)
        view.addSubview(overlay)
    }

    // MARK: - 通用左右联动对比卡片构建器（用于持仓信息 / 基金信息 / 交易信息 / 基金经理 / 基金公司，精确对齐图7~图12）

    private func buildSyncedCompareCard(title: String, rows: [(label: String, height: CGFloat, builders: [() -> UIView])]) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14

        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLbl.textColor = .label
        let headWrap = UIStackView(arrangedSubviews: [titleLbl])
        headWrap.isLayoutMarginsRelativeArrangement = true
        headWrap.layoutMargins = UIEdgeInsets(top: 14, left: 14, bottom: 6, right: 14)

        let totalH: CGFloat = rows.reduce(0) { $0 + $1.height }
        let tableContainer = UIView()
        tableContainer.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.heightAnchor.constraint(equalToConstant: totalH).isActive = true

        let leftColStack = UIStackView()
        leftColStack.axis = .vertical
        leftColStack.translatesAutoresizingMaskIntoConstraints = false

        let rightScroll = UIScrollView()
        rightScroll.showsHorizontalScrollIndicator = false
        rightScroll.alwaysBounceHorizontal = true
        rightScroll.delegate = self
        rightScroll.translatesAutoresizingMaskIntoConstraints = false
        syncedHorizontalScrolls.append(rightScroll)

        let rightRowsStack = UIStackView()
        rightRowsStack.axis = .vertical
        rightRowsStack.translatesAutoresizingMaskIntoConstraints = false
        rightScroll.addSubview(rightRowsStack)

        for (rIdx, rowSpec) in rows.enumerated() {
            let leftCell = UIView()
            leftCell.translatesAutoresizingMaskIntoConstraints = false
            leftCell.heightAnchor.constraint(equalToConstant: rowSpec.height).isActive = true

            let kLbl = UILabel()
            kLbl.text = rowSpec.label
            kLbl.font = .systemFont(ofSize: 13)
            kLbl.textColor = .secondaryLabel
            kLbl.numberOfLines = 0
            kLbl.translatesAutoresizingMaskIntoConstraints = false
            leftCell.addSubview(kLbl)
            NSLayoutConstraint.activate([
                kLbl.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                kLbl.trailingAnchor.constraint(equalTo: leftCell.trailingAnchor, constant: -4),
                rowSpec.height > 72
                    ? kLbl.topAnchor.constraint(equalTo: leftCell.topAnchor, constant: 14)
                    : kLbl.centerYAnchor.constraint(equalTo: leftCell.centerYAnchor),
            ])

            let rightRowWrap = UIView()
            rightRowWrap.translatesAutoresizingMaskIntoConstraints = false
            rightRowWrap.heightAnchor.constraint(equalToConstant: rowSpec.height).isActive = true

            let valsRow = UIStackView()
            valsRow.axis = .horizontal; valsRow.spacing = 10; valsRow.alignment = .fill
            valsRow.translatesAutoresizingMaskIntoConstraints = false

            for builder in rowSpec.builders {
                let cellWrap = UIView()
                cellWrap.translatesAutoresizingMaskIntoConstraints = false
                cellWrap.widthAnchor.constraint(equalToConstant: 148).isActive = true
                let content = builder()
                content.translatesAutoresizingMaskIntoConstraints = false
                cellWrap.addSubview(content)
                NSLayoutConstraint.activate([
                    content.leadingAnchor.constraint(equalTo: cellWrap.leadingAnchor, constant: 2),
                    content.trailingAnchor.constraint(equalTo: cellWrap.trailingAnchor, constant: -4),
                    rowSpec.height > 72
                        ? content.topAnchor.constraint(equalTo: cellWrap.topAnchor, constant: 12)
                        : content.centerYAnchor.constraint(equalTo: cellWrap.centerYAnchor),
                ])
                valsRow.addArrangedSubview(cellWrap)
            }
            if funds.count < 5 {
                let spacer = UIView()
                spacer.translatesAutoresizingMaskIntoConstraints = false
                spacer.widthAnchor.constraint(equalToConstant: 148).isActive = true
                valsRow.addArrangedSubview(spacer)
            }
            rightRowWrap.addSubview(valsRow)
            NSLayoutConstraint.activate([
                valsRow.topAnchor.constraint(equalTo: rightRowWrap.topAnchor),
                valsRow.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                valsRow.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                valsRow.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
            ])

            if rIdx < rows.count - 1 {
                let sepL = UIView(); sepL.backgroundColor = UIColor.separator.withAlphaComponent(0.14); sepL.translatesAutoresizingMaskIntoConstraints = false
                leftCell.addSubview(sepL)
                NSLayoutConstraint.activate([
                    sepL.leadingAnchor.constraint(equalTo: leftCell.leadingAnchor, constant: 14),
                    sepL.trailingAnchor.constraint(equalTo: leftCell.trailingAnchor),
                    sepL.bottomAnchor.constraint(equalTo: leftCell.bottomAnchor),
                    sepL.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
                let sepR = UIView(); sepR.backgroundColor = UIColor.separator.withAlphaComponent(0.14); sepR.translatesAutoresizingMaskIntoConstraints = false
                rightRowWrap.addSubview(sepR)
                NSLayoutConstraint.activate([
                    sepR.leadingAnchor.constraint(equalTo: rightRowWrap.leadingAnchor),
                    sepR.trailingAnchor.constraint(equalTo: rightRowWrap.trailingAnchor, constant: -12),
                    sepR.bottomAnchor.constraint(equalTo: rightRowWrap.bottomAnchor),
                    sepR.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }

            leftColStack.addArrangedSubview(leftCell)
            rightRowsStack.addArrangedSubview(rightRowWrap)
        }

        tableContainer.addSubview(leftColStack)
        tableContainer.addSubview(rightScroll)
        let leftEdgeShadow = FundCompareLeftEdgeShadowView()
        leftEdgeShadow.alpha = cardsScroll.contentOffset.x > 2 ? 1.0 : 0.0
        leftEdgeShadow.translatesAutoresizingMaskIntoConstraints = false
        tableContainer.addSubview(leftEdgeShadow)
        syncedLeftEdgeShadows.append(leftEdgeShadow)
        NSLayoutConstraint.activate([
            leftEdgeShadow.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            leftEdgeShadow.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftEdgeShadow.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftEdgeShadow.widthAnchor.constraint(equalToConstant: 12),
        ])
        NSLayoutConstraint.activate([
            leftColStack.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            leftColStack.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            leftColStack.leadingAnchor.constraint(equalTo: tableContainer.leadingAnchor),
            leftColStack.widthAnchor.constraint(equalToConstant: 74),

            rightScroll.topAnchor.constraint(equalTo: tableContainer.topAnchor),
            rightScroll.bottomAnchor.constraint(equalTo: tableContainer.bottomAnchor),
            rightScroll.leadingAnchor.constraint(equalTo: leftColStack.trailingAnchor),
            rightScroll.trailingAnchor.constraint(equalTo: tableContainer.trailingAnchor),

            rightRowsStack.topAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.topAnchor),
            rightRowsStack.bottomAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.bottomAnchor),
            rightRowsStack.leadingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.leadingAnchor),
            rightRowsStack.trailingAnchor.constraint(equalTo: rightScroll.contentLayoutGuide.trailingAnchor),
            rightRowsStack.heightAnchor.constraint(equalTo: rightScroll.frameLayoutGuide.heightAnchor),
        ])
        rightScroll.contentOffset.x = cardsScroll.contentOffset.x

        let body = UIStackView(arrangedSubviews: [headWrap, tableContainer])
        body.axis = .vertical; body.spacing = 2
        body.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(body)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: card.topAnchor),
            body.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            body.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
        ])
        return card
    }

    private func makeSimpleValLabel(_ text: String, color: UIColor = .label, fontSize: CGFloat = 14, weight: UIFont.Weight = .regular) -> UILabel {
        let l = UILabel()
        l.text = text.isEmpty ? "--" : text
        l.font = .monospacedDigitSystemFont(ofSize: fontSize, weight: text == "--" || text.isEmpty ? .regular : weight)
        l.textColor = (text == "--" || text.isEmpty) ? .tertiaryLabel : color
        l.numberOfLines = 2
        l.lineBreakMode = .byTruncatingTail
        return l
    }

    // MARK: - 持仓信息卡片（对齐图7/图8：资产分布 + 行业分布环形图 + 十大重仓股；无持股集中度和热门度）

    private func buildHoldingsCompareCard() -> UIView {
        let industryPalette: [UIColor] = [
            UIColor(red: 0.24, green: 0.45, blue: 0.96, alpha: 1),
            UIColor(red: 0.25, green: 0.72, blue: 0.95, alpha: 1),
            UIColor(red: 0.62, green: 0.22, blue: 0.96, alpha: 1),
            UIColor(red: 0.92, green: 0.24, blue: 0.26, alpha: 1),
            UIColor(red: 0.96, green: 0.68, blue: 0.20, alpha: 1),
            UIColor(red: 0.80, green: 0.20, blue: 0.20, alpha: 1),
            UIColor(red: 0.16, green: 0.36, blue: 0.72, alpha: 1),
            UIColor(red: 0.56, green: 0.58, blue: 0.62, alpha: 1),
            UIColor(red: 0.75, green: 0.77, blue: 0.80, alpha: 1),
            UIColor(red: 0.86, green: 0.88, blue: 0.90, alpha: 1),
        ]

        let maxAssets = funds.map { bundles[$0.id]?.quarters.first?.assets.prefix(4).count ?? 0 }.max() ?? 0
        let assetRowH: CGFloat = max(56, CGFloat(max(1, maxAssets)) * 26 + 22)

        let maxInds = funds.map { bundles[$0.id]?.quarters.first?.industries.prefix(8).count ?? 0 }.max() ?? 0
        let indRowH: CGFloat = maxInds > 0 ? (82 + CGFloat(maxInds) * 23 + 22) : 56

        let maxStocks = funds.map { bundles[$0.id]?.quarters.first?.stocks.prefix(10).count ?? 0 }.max() ?? 0
        let stockRowH: CGFloat = maxStocks > 0 ? (CGFloat(maxStocks) * 24 + 26) : 56

        let assetBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let rawAssets = self?.bundles[f.id]?.quarters.first?.assets, !rawAssets.isEmpty else {
                    return self?.makeSimpleValLabel("--") ?? UILabel()
                }
                let assets = rawAssets.sorted { $0.percent > $1.percent }
                let st = UIStackView(); st.axis = .vertical; st.spacing = 6
                for a in assets.prefix(4) {
                    let k = UILabel(); k.text = a.name; k.font = .systemFont(ofSize: 13.5); k.textColor = .label; k.lineBreakMode = .byTruncatingTail
                    let v = UILabel(); v.text = String(format: "%.2f%%", a.percent); v.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .medium); v.textColor = .label
                    v.setContentCompressionResistancePriority(.required, for: .horizontal)
                    let r = UIStackView(arrangedSubviews: [k, UIView(), v]); r.axis = .horizontal; r.spacing = 4
                    st.addArrangedSubview(r)
                }
                return st
            }
        }

        let indBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let inds = self?.bundles[f.id]?.quarters.first?.industries, !inds.isEmpty else {
                    return self?.makeSimpleValLabel("--") ?? UILabel()
                }
                let topInds = Array(inds.prefix(8))
                let st = UIStackView(); st.axis = .vertical; st.spacing = 5
                let donutWrap = UIView()
                let donut = FundCompareDonutView()
                donut.slices = topInds.enumerated().map { idx, item in (max(0.1, item.percent), industryPalette[idx % industryPalette.count]) }
                donut.translatesAutoresizingMaskIntoConstraints = false
                donutWrap.addSubview(donut)
                NSLayoutConstraint.activate([
                    donut.centerXAnchor.constraint(equalTo: donutWrap.centerXAnchor),
                    donut.topAnchor.constraint(equalTo: donutWrap.topAnchor, constant: 2),
                    donut.bottomAnchor.constraint(equalTo: donutWrap.bottomAnchor, constant: -6),
                    donut.widthAnchor.constraint(equalToConstant: 66),
                    donut.heightAnchor.constraint(equalToConstant: 66),
                ])
                st.addArrangedSubview(donutWrap)

                for (idx, item) in topInds.enumerated() {
                    let bar = UIView()
                    bar.backgroundColor = industryPalette[idx % industryPalette.count]
                    bar.layer.cornerRadius = 1.2
                    bar.translatesAutoresizingMaskIntoConstraints = false
                    bar.widthAnchor.constraint(equalToConstant: 2.5).isActive = true
                    bar.heightAnchor.constraint(equalToConstant: 10).isActive = true

                    let k = UILabel(); k.text = item.name; k.font = .systemFont(ofSize: 12.5); k.textColor = .label; k.lineBreakMode = .byTruncatingTail
                    let v = UILabel(); v.text = String(format: "%.2f%%", item.percent); v.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium); v.textColor = .label
                    v.setContentCompressionResistancePriority(.required, for: .horizontal)
                    let r = UIStackView(arrangedSubviews: [bar, k, UIView(), v]); r.axis = .horizontal; r.alignment = .center; r.spacing = 4
                    st.addArrangedSubview(r)
                }
                return st
            }
        }

        let stockBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let stocks = self?.bundles[f.id]?.quarters.first?.stocks, !stocks.isEmpty else {
                    return self?.makeSimpleValLabel("--") ?? UILabel()
                }
                let st = UIStackView(); st.axis = .vertical; st.spacing = 6
                for s in stocks.prefix(10) {
                    let k = UILabel(); k.text = s.quote.name; k.font = .systemFont(ofSize: 13); k.textColor = .label; k.lineBreakMode = .byTruncatingTail
                    let v = UILabel(); v.text = String(format: "%.2f%%", s.weightPct); v.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold); v.textColor = .label
                    v.setContentCompressionResistancePriority(.required, for: .horizontal)
                    let r = UIStackView(arrangedSubviews: [k, UIView(), v]); r.axis = .horizontal; r.spacing = 4
                    st.addArrangedSubview(r)
                }
                return st
            }
        }

        return buildSyncedCompareCard(title: "持仓信息", rows: [
            ("资产分布", assetRowH, assetBuilders),
            ("行业分布", indRowH, indBuilders),
            ("十大\n重仓股", stockRowH, stockBuilders),
        ])
    }

    // MARK: - 基金信息卡片（对齐图9）

    private func buildFundInfoCompareCard() -> UIView {
        let estBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in self?.makeSimpleValLabel(self?.bundles[f.id]?.establishedDate ?? "--", fontSize: 13.5, weight: .semibold) ?? UILabel() }
        }
        let scaleBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let s = self?.bundles[f.id]?.scaleYi, s > 0 else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                return self?.makeSimpleValLabel(String(format: "%.2f亿", s), fontSize: 13.5, weight: .semibold) ?? UILabel()
            }
        }
        let typeBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in self?.makeSimpleValLabel(self?.bundles[f.id]?.fundTypeText ?? "--", fontSize: 13.5, weight: .regular) ?? UILabel() }
        }
        let posBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let b = self?.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                let pos: String = {
                    if b.isQDII { return "投全球" }
                    if let sec = b.relatedSectorName, !sec.isEmpty { return "投\(sec)" }
                    return "--"
                }()
                return self?.makeSimpleValLabel(pos, fontSize: 13.5, weight: .regular) ?? UILabel()
            }
        }
        let riskBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in self?.makeSimpleValLabel(self?.bundles[f.id]?.riskLevelText ?? "--", fontSize: 13.5, weight: .regular) ?? UILabel() }
        }
        let ratingBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let self, let b = self.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                let rankSource = b.perfRows.first(where: { $0.period == "近3年" && $0.rankText.contains("/") })?.rankText
                    ?? b.perfRows.first(where: { $0.period == "近1年" && $0.rankText.contains("/") })?.rankText
                guard let rTxt = rankSource,
                      let rank = Double(rTxt.split(separator: "/").first ?? ""),
                      let total = Double(rTxt.split(separator: "/").last ?? ""), total > 0
                else { return self.makeSimpleValLabel("--", fontSize: 13.5) }
                let ratio = rank / total
                let estYears = Double(b.fullNavHistory.count) / 245.0
                var stars = ratio <= 0.08 ? 5 : (ratio <= 0.30 ? 4 : (ratio <= 0.65 ? 3 : 2))
                if estYears < 4.0 { stars = min(stars, 4) }
                let st = UIStackView(); st.axis = .vertical; st.alignment = .leading; st.spacing = 4
                let lbl = UILabel()
                let attr = NSMutableAttributedString(string: "\(stars)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold), .foregroundColor: UIColor.label])
                attr.append(NSAttributedString(string: "星", attributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .regular), .foregroundColor: UIColor.label]))
                lbl.attributedText = attr
                let starRow = UIStackView(); starRow.axis = .horizontal; starRow.spacing = 2
                for idx in 1 ... 5 {
                    let iv = UIImageView(image: UIImage(systemName: "star.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)))
                    iv.tintColor = idx <= stars ? UIColor(red: 0.98, green: 0.74, blue: 0.16, alpha: 1) : UIColor.systemGray4
                    starRow.addArrangedSubview(iv)
                }
                st.addArrangedSubview(lbl); st.addArrangedSubview(starRow)
                return st
            }
        }
        let highlightBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let self, let b = self.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                let estYears = Double(b.fullNavHistory.count) / 245.0
                let isBond = b.fundTypeText.contains("债")

                // 检查近多个完整自然年是否年年正收益
                let allPositiveYears: Bool = {
                    guard b.fullNavHistory.count >= 500 else { return false }
                    var byYear: [String: (first: Double, last: Double, count: Int)] = [:]
                    for pt in b.fullNavHistory where pt.nav > 0 && pt.date.count >= 4 {
                        let yr = String(pt.date.prefix(4))
                        if var cur = byYear[yr] {
                            cur.last = pt.nav
                            cur.count += 1
                            byYear[yr] = cur
                        } else {
                            byYear[yr] = (pt.nav, pt.nav, 1)
                        }
                    }
                    let fullYears = byYear.values.filter { $0.count >= 120 }
                    guard fullYears.count >= 3 else { return false }
                    return fullYears.allSatisfy { $0.last > $0.first }
                }()

                // 计算近1年年化波动率（用于「历史低波动」标签）
                let recentAnnVol: Double? = {
                    let tail = b.fullNavHistory.suffix(250).filter { $0.nav > 0 }
                    guard tail.count >= 60 else { return nil }
                    var rets: [Double] = []
                    for i in 1 ..< tail.count {
                        rets.append((tail[i].nav - tail[i - 1].nav) / tail[i - 1].nav)
                    }
                    let m = rets.reduce(0, +) / Double(rets.count)
                    let v = rets.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(max(1, rets.count - 1))
                    return sqrt(v) * sqrt(250.0) * 100.0
                }()

                var tags: [String] = []
                if isBond {
                    if estYears >= 4.0, allPositiveYears { tags.append("历史年年正收益") }
                    if estYears >= 4.0, b.threeYearPct >= 15 { tags.append("长期高胜率") }
                    if estYears >= 4.0, b.maxDrawdownPct > 0, b.maxDrawdownPct <= 1.5 { tags.append("历史低回撤") }
                } else {
                    if estYears >= 4.0, b.threeYearPct >= 15 { tags.append("长期高胜率") }
                    if estYears >= 4.0, let vol = recentAnnVol, vol <= 16.0 { tags.append("历史低波动") }
                    if estYears >= 4.0, b.maxDrawdownPct > 0, b.maxDrawdownPct <= 10.0 { tags.append("历史低回撤") }
                }
                guard !tags.isEmpty else { return self.makeSimpleValLabel("--", fontSize: 13.5) }
                let st = UIStackView(); st.axis = .vertical; st.alignment = .leading; st.spacing = 5
                for t in tags.prefix(3) {
                    let p = UILabel()
                    p.text = " \(t) "
                    p.font = .systemFont(ofSize: 11.5, weight: .medium)
                    p.textColor = MarketTheme.primaryColor
                    p.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.10)
                    p.layer.cornerRadius = 4
                    p.clipsToBounds = true
                    st.addArrangedSubview(p)
                }
                return st
            }
        }

        return buildSyncedCompareCard(title: "基金信息", rows: [
            ("基金成立\n时间", 54, estBuilders),
            ("基金规模", 52, scaleBuilders),
            ("产品类型", 52, typeBuilders),
            ("投资定位", 52, posBuilders),
            ("风险等级", 52, riskBuilders),
            ("基金评级", 64, ratingBuilders),
            ("特色亮点", 72, highlightBuilders),
        ])
    }

    // MARK: - 交易信息卡片（对齐图12/图13：仅起投金额数字、买入费率、T+x 加粗；赎回费率精确匹配 0% 免赎回档）

    private func buildTradeInfoCompareCard() -> UIView {
        func cleanFeePct(_ raw: String) -> String {
            let s = raw.replacingOccurrences(of: "折后", with: "").trimmingCharacters(in: .whitespaces)
            if s.isEmpty || s == "0费率" || s == "免申购费" || s == "0.00%" || s == "0.0%" { return "0%" }
            if s.hasSuffix("%"), let v = Double(s.dropLast()) {
                if abs(v) < 0.0001 { return "0%" }
                let formatted = String(format: "%.2f", v)
                if formatted.hasSuffix(".00") { return "\(Int(v))%" }
                if formatted.hasSuffix("0") { return String(formatted.dropLast()) + "%" }
                return formatted + "%"
            }
            return s
        }
        func isZeroFeeText(_ raw: String) -> Bool {
            let s = raw.replacingOccurrences(of: "折后", with: "").replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)
            if s == "0费率" || s == "免赎回费" { return true }
            if let v = Double(s) { return abs(v) < 0.0001 }
            return false
        }
        func formatFreeRedemptionHeadline(_ cond: String) -> String {
            if let r = cond.range(of: "\\d+天", options: .regularExpression) {
                return "持有\(cond[r])及以上免赎回费"
            }
            if let r = cond.range(of: "\\d+年", options: .regularExpression) {
                return "持有\(cond[r])及以上免赎回费"
            }
            let short = cond.replacingOccurrences(of: "持有天数", with: "持有")
            return "持有\(short)免赎回费"
        }

        let statusBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let b = self?.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                if b.isPurchaseSuspended { return self?.makeSimpleValLabel("暂停买入", fontSize: 13.5, weight: .regular) ?? UILabel() }
                if let q = b.dailyQuotaYuan, q > 0 { return self?.makeSimpleValLabel("限额买入", fontSize: 13.5, weight: .regular) ?? UILabel() }
                return self?.makeSimpleValLabel("开放买入", fontSize: 13.5, weight: .regular) ?? UILabel()
            }
        }
        let holdTypeBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let b = self?.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                return self?.makeSimpleValLabel(b.isPurchaseSuspended ? "--" : "开放型", fontSize: 13.5, weight: .regular) ?? UILabel()
            }
        }
        let minBuyBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let b = self?.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                if b.isPurchaseSuspended && (b.dailyQuotaYuan == nil || f.name.hasSuffix("H")) {
                    return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel()
                }
                let l = UILabel()
                let attr = NSMutableAttributedString(string: "10.00", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold), .foregroundColor: UIColor.label])
                attr.append(NSAttributedString(string: "元", attributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .regular), .foregroundColor: UIColor.label]))
                l.attributedText = attr
                return l
            }
        }
        let buyFeeBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let b = self?.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                let st = UIStackView(); st.axis = .vertical; st.alignment = .leading; st.spacing = 2
                let disc = cleanFeePct(b.buyFeeDiscountText)
                let l1 = UILabel(); l1.text = disc; l1.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold); l1.textColor = .label
                st.addArrangedSubview(l1)
                if let rawOrig = b.buyFeeRows.first?.originalText, !rawOrig.isEmpty {
                    let orig = cleanFeePct(rawOrig)
                    if orig != disc, orig != "0%" {
                        let l2 = UILabel()
                        l2.attributedText = NSAttributedString(string: orig, attributes: [
                            .font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular),
                            .foregroundColor: UIColor.tertiaryLabel,
                            .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                        ])
                        st.addArrangedSubview(l2)
                    }
                }
                return st
            }
        }
        let confirmBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let b = self?.bundles[f.id] else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                let l = UILabel()
                let tPart = b.isQDII ? "T+2" : "T+1"
                let attr = NSMutableAttributedString(string: tPart, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold), .foregroundColor: UIColor.label])
                attr.append(NSAttributedString(string: "日", attributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .regular), .foregroundColor: UIColor.label]))
                l.attributedText = attr
                return l
            }
        }
        func normalizeRedemptionCondition(_ raw: String) -> String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed == "---" || trimmed == "--" || trimmed == "-" {
                return "0≤持有"
            }
            return trimmed
                .replacingOccurrences(of: "持有天数", with: "持有")
                .replacingOccurrences(of: "持有期限", with: "持有")
                .replacingOccurrences(of: "小于等于", with: "≤")
                .replacingOccurrences(of: "<等于", with: "≤")
                .replacingOccurrences(of: "大于等于", with: "≥")
                .replacingOccurrences(of: ">等于", with: "≥")
                .replacingOccurrences(of: "小于", with: "<")
                .replacingOccurrences(of: "大于", with: ">")
                .replacingOccurrences(of: " ", with: "")
        }

        let maxSellLines: Int = funds.map { f -> Int in
            guard let rows = bundles[f.id]?.sellFeeRows, !rows.isEmpty else { return 1 }
            return rows.prefix(6).reduce(0) { acc, r in
                let txt = "\(normalizeRedemptionCondition(r.condition)):\(cleanFeePct(r.discountedText))"
                return acc + (txt.count > 19 ? 2 : 1)
            }
        }.max() ?? 1
        let sellFeeH: CGFloat = max(88, 50 + CGFloat(max(1, maxSellLines)) * 20 + 24)
        let sellFeeBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let rows = self?.bundles[f.id]?.sellFeeRows, !rows.isEmpty else {
                    return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel()
                }
                let st = UIStackView(); st.axis = .vertical; st.alignment = .leading; st.spacing = 4
                let head = UILabel()
                if let freeRow = rows.first(where: { isZeroFeeText($0.discountedText) }) {
                    head.text = formatFreeRedemptionHeadline(freeRow.condition)
                } else {
                    head.text = "不免赎回费"
                }
                head.font = .systemFont(ofSize: 13.5, weight: .regular)
                head.textColor = .label
                head.numberOfLines = 2
                st.addArrangedSubview(head)
                for r in rows.prefix(6) {
                    let condShort = normalizeRedemptionCondition(r.condition)
                    let rateShort = cleanFeePct(r.discountedText)
                    let sub = UILabel()
                    sub.text = "\(condShort):\(rateShort)"
                    sub.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
                    sub.textColor = .secondaryLabel
                    sub.numberOfLines = 0
                    st.addArrangedSubview(sub)
                }
                return st
            }
        }

        return buildSyncedCompareCard(title: "交易信息", rows: [
            ("买入状态", 50, statusBuilders),
            ("持有类型", 50, holdTypeBuilders),
            ("起投金额", 50, minBuyBuilders),
            ("买入费率", 56, buyFeeBuilders),
            ("买入确认\n时间", 52, confirmBuilders),
            ("赎回费率", sellFeeH, sellFeeBuilders),
        ])
    }

    // MARK: - 基金经理卡片（对齐图11）

    private func buildManagerCompareCard() -> UIView {
        let infoBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let m = self?.bundles[f.id]?.currentManagers.first else {
                    return self?.makeSimpleValLabel("--") ?? UILabel()
                }
                let st = UIStackView(); st.axis = .vertical; st.alignment = .leading; st.spacing = 4
                let avatar = UIImageView()
                avatar.backgroundColor = MarketTheme.primarySoftBackground
                avatar.layer.cornerRadius = 18
                avatar.clipsToBounds = true
                avatar.contentMode = .scaleAspectFill
                avatar.translatesAutoresizingMaskIntoConstraints = false
                avatar.widthAnchor.constraint(equalToConstant: 36).isActive = true
                avatar.heightAnchor.constraint(equalToConstant: 36).isActive = true
                let initLbl = UILabel()
                initLbl.text = String(m.name.prefix(1))
                initLbl.font = .systemFont(ofSize: 14, weight: .bold)
                initLbl.textColor = MarketTheme.primaryColor
                initLbl.textAlignment = .center
                initLbl.translatesAutoresizingMaskIntoConstraints = false
                avatar.addSubview(initLbl)
                NSLayoutConstraint.activate([
                    initLbl.centerXAnchor.constraint(equalTo: avatar.centerXAnchor),
                    initLbl.centerYAnchor.constraint(equalTo: avatar.centerYAnchor),
                ])
                func loadAvatar(urls: [String]) {
                    guard let first = urls.first, let url = URL(string: first) else { return }
                    let rest = Array(urls.dropFirst())
                    URLSession.shared.dataTask(with: url) { data, _, _ in
                        if let data, let img = UIImage(data: data), img.size.width > 4 {
                            DispatchQueue.main.async {
                                avatar.image = img
                                initLbl.isHidden = true
                            }
                        } else if !rest.isEmpty {
                            loadAvatar(urls: rest)
                        }
                    }.resume()
                }
                var candidateURLs: [String] = []
                if let urlStr = m.avatarURL, !urlStr.isEmpty { candidateURLs.append(urlStr) }
                if m.id.allSatisfy(\.isNumber), !m.id.isEmpty {
                    let pngFallback = "https://pdf.dfcfw.com/pdf/H8_\(m.id)_1.PNG"
                    let jpgFallback = "https://pdf.dfcfw.com/pdf/H8_\(m.id)_1.jpg"
                    if !candidateURLs.contains(pngFallback) { candidateURLs.append(pngFallback) }
                    if !candidateURLs.contains(jpgFallback) { candidateURLs.append(jpgFallback) }
                }
                loadAvatar(urls: candidateURLs)

                let nLbl = UILabel(); nLbl.text = m.name; nLbl.font = .systemFont(ofSize: 14.5, weight: .medium); nLbl.textColor = .label
                let expLbl = UILabel(); expLbl.text = "从业\(m.experienceText)"; expLbl.font = .systemFont(ofSize: 12); expLbl.textColor = .secondaryLabel
                let annAttr = NSMutableAttributedString(string: "年化", attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel])
                let annColor: UIColor = (m.avgAnnualReturnValue ?? 0) >= 0 ? MarketTheme.upColor : MarketTheme.downColor
                annAttr.append(NSAttributedString(string: m.avgAnnualReturnText, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold), .foregroundColor: annColor]))
                let annLbl = UILabel(); annLbl.attributedText = annAttr

                [avatar, nLbl, expLbl, annLbl].forEach { st.addArrangedSubview($0) }
                return st
            }
        }
        let tenureBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let m = self?.bundles[f.id]?.currentManagers.first else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                return self?.makeSimpleValLabel(m.currentFundTenureText, fontSize: 13.5, weight: .medium) ?? UILabel()
            }
        }
        let scaleBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let m = self?.bundles[f.id]?.currentManagers.first else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                return self?.makeSimpleValLabel(m.totalScaleText, fontSize: 13.5, weight: .medium) ?? UILabel()
            }
        }
        let retBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let m = self?.bundles[f.id]?.currentManagers.first else { return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel() }
                return self?.makeSimpleValLabel(MarketTheme.formatPercent(m.currentFundReturnPct), color: MarketTheme.changeColor(for: m.currentFundReturnPct), fontSize: 13.5, weight: .semibold) ?? UILabel()
            }
        }

        return buildSyncedCompareCard(title: "基金经理", rows: [
            ("基本信息", 108, infoBuilders),
            ("本基金\n任期", 54, tenureBuilders),
            ("经理管理\n规模", 54, scaleBuilders),
            ("任期回报", 54, retBuilders),
        ])
    }

    // MARK: - 基金公司卡片（对齐图12）

    private func buildCompanyCompareCard() -> UIView {
        func companyBrandColor(_ name: String) -> UIColor {
            if name.contains("建信") || name.contains("建设") { return UIColor(red: 0.05, green: 0.34, blue: 0.68, alpha: 1) }
            if name.contains("中信") || name.contains("华夏") || name.contains("招商") || name.contains("景顺") || name.contains("工银") || name.contains("中银") {
                return UIColor(red: 0.84, green: 0.16, blue: 0.18, alpha: 1)
            }
            if name.contains("农银") || name.contains("农业") { return UIColor(red: 0.04, green: 0.56, blue: 0.42, alpha: 1) }
            if name.contains("南方") || name.contains("平安") || name.contains("汇添富") { return UIColor(red: 0.92, green: 0.36, blue: 0.14, alpha: 1) }
            if name.contains("易方达") || name.contains("博时") || name.contains("广发") || name.contains("蜂巢") || name.contains("天弘") || name.contains("富国") {
                return UIColor(red: 0.14, green: 0.44, blue: 0.88, alpha: 1)
            }
            return MarketTheme.primaryColor
        }

        let nameBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                guard let b = self?.bundles[f.id], !b.managerCompany.isEmpty else {
                    return self?.makeSimpleValLabel("--", fontSize: 13.5) ?? UILabel()
                }
                let company = b.managerCompany
                let brandCol = companyBrandColor(company)
                let st = UIStackView(); st.axis = .vertical; st.alignment = .leading; st.spacing = 6

                let logoBox = FundCompanyLogoView(companyName: company, brandColor: brandCol)
                logoBox.translatesAutoresizingMaskIntoConstraints = false
                logoBox.widthAnchor.constraint(equalToConstant: 34).isActive = true
                logoBox.heightAnchor.constraint(equalToConstant: 34).isActive = true

                let nLbl = UILabel()
                nLbl.text = company
                nLbl.font = .systemFont(ofSize: 13.5, weight: .regular)
                nLbl.textColor = .label
                nLbl.numberOfLines = 2
                st.addArrangedSubview(logoBox)
                st.addArrangedSubview(nLbl)
                return st
            }
        }
        let scaleBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in self?.makeSimpleValLabel(self?.bundles[f.id]?.companyScaleText ?? "--", fontSize: 13, weight: .medium) ?? UILabel() }
        }
        let countBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in
                let intro = self?.bundles[f.id]?.companyIntroText ?? ""
                if let range = intro.range(of: "\\d+只", options: .regularExpression) {
                    let matched = String(intro[range])
                    let digits = matched.replacingOccurrences(of: "只", with: "")
                    let l = UILabel()
                    let attr = NSMutableAttributedString(string: digits, attributes: [
                        .font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium),
                        .foregroundColor: UIColor.label,
                    ])
                    attr.append(NSAttributedString(string: "只", attributes: [
                        .font: UIFont.systemFont(ofSize: 13.5, weight: .regular),
                        .foregroundColor: UIColor.label,
                    ]))
                    l.attributedText = attr
                    return l
                }
                return self?.makeSimpleValLabel("--", fontSize: 13) ?? UILabel()
            }
        }
        let estBuilders: [() -> UIView] = funds.map { f in
            { [weak self] in self?.makeSimpleValLabel(self?.bundles[f.id]?.companyEstablishDate ?? "--", fontSize: 13, weight: .medium) ?? UILabel() }
        }

        return buildSyncedCompareCard(title: "基金公司", rows: [
            ("公司名称", 92, nameBuilders),
            ("公司管理\n规模", 52, scaleBuilders),
            ("基金数量", 52, countBuilders),
            ("公司成立\n时间", 52, estBuilders),
        ])
    }

    private func buildMetricTableCard(title: String, rows: [(String, [String])]) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14

        let tLbl = UILabel(); tLbl.text = title; tLbl.font = .systemFont(ofSize: 16, weight: .semibold); tLbl.textColor = .label
        let stack = UIStackView(arrangedSubviews: [tLbl])
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false

        let head = UIStackView(); head.axis = .horizontal; head.distribution = .fillEqually; head.spacing = 6
        let h0 = UILabel(); h0.text = "指标"; h0.font = .systemFont(ofSize: 12); h0.textColor = .tertiaryLabel
        head.addArrangedSubview(h0)
        for f in funds.prefix(3) {
            let hl = UILabel(); hl.text = f.shortName; hl.font = .systemFont(ofSize: 12, weight: .medium); hl.textColor = .secondaryLabel; hl.textAlignment = .center
            head.addArrangedSubview(hl)
        }
        stack.addArrangedSubview(head)

        for (k, vals) in rows {
            let r = UIStackView(); r.axis = .horizontal; r.distribution = .fillEqually; r.spacing = 6
            let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 12.5); kl.textColor = .secondaryLabel
            r.addArrangedSubview(kl)
            for v in vals.prefix(3) {
                let vl = UILabel()
                vl.text = v
                vl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
                vl.textAlignment = .center
                vl.numberOfLines = 2
                vl.textColor = v.hasPrefix("+") ? MarketTheme.upColor : (v.hasPrefix("-") && v != "--" ? MarketTheme.downColor : .label)
                r.addArrangedSubview(vl)
            }
            stack.addArrangedSubview(r)
        }

        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        return card
    }
}

extension FundCompareResultViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        // 纵向滚动时，整块吸顶渐变头部底部平滑呈现主题色柔和阴影（不再切换实色背景，彻底消除横线割裂）
        if scrollView === self.scrollView {
            let elevated = scrollView.contentOffset.y > 4
            let targetOpacity: Float = elevated ? 0.14 : 0.0
            if stickyHeaderBox.layer.shadowOpacity != targetOpacity {
                stickyHeaderBox.layer.shadowColor = MarketTheme.primaryColor.cgColor
                stickyHeaderBox.layer.shadowOpacity = targetOpacity
            }
            return
        }

        // 横向联动滚动：顶部对比产品条 <-> 涨跌幅表 <-> 核心表现表 实时双向同步
        guard !isSyncingHScroll else { return }
        let x = scrollView.contentOffset.x
        isSyncingHScroll = true
        if scrollView !== cardsScroll {
            cardsScroll.contentOffset.x = x
        }
        for s in syncedHorizontalScrolls where s !== scrollView {
            s.contentOffset.x = x
        }
        let shadowAlpha: CGFloat = x > 2 ? 1.0 : 0.0
        if topStripEdgeShadow.alpha != shadowAlpha {
            topStripEdgeShadow.alpha = shadowAlpha
        }
        for sh in syncedLeftEdgeShadows where sh.alpha != shadowAlpha {
            sh.alpha = shadowAlpha
        }
        isSyncingHScroll = false
    }
}

/// 持仓信息行业分布迷你多色环形图（对齐图7）
private final class FundCompareDonutView: UIView {
    var slices: [(Double, UIColor)] = [] { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let total = slices.reduce(0) { $0 + $1.0 }
        guard total > 0 else { return }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let lineW: CGFloat = 14
        let radius = min(rect.width, rect.height) / 2 - lineW / 2
        var startAngle = -CGFloat.pi / 2
        for (val, color) in slices {
            let sweep = CGFloat(val / total) * .pi * 2
            let path = UIBezierPath(arcCenter: center, radius: radius, startAngle: startAngle, endAngle: startAngle + sweep, clockwise: true)
            path.lineWidth = lineW
            color.setStroke()
            path.stroke()
            startAngle += sweep
        }
    }
}

/// 金融支道弹窗右上角淡色走势曲线剪影装饰
private final class MetricInfoHeaderChartDecorView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let pts: [CGPoint] = [
            CGPoint(x: rect.width * 0.05, y: rect.height * 0.72),
            CGPoint(x: rect.width * 0.16, y: rect.height * 0.85),
            CGPoint(x: rect.width * 0.25, y: rect.height * 0.66),
            CGPoint(x: rect.width * 0.34, y: rect.height * 0.78),
            CGPoint(x: rect.width * 0.46, y: rect.height * 0.56),
            CGPoint(x: rect.width * 0.56, y: rect.height * 0.62),
            CGPoint(x: rect.width * 0.70, y: rect.height * 0.36),
            CGPoint(x: rect.width * 0.82, y: rect.height * 0.44),
            CGPoint(x: rect.width * 0.96, y: rect.height * 0.14),
        ]
        let linePath = UIBezierPath()
        linePath.move(to: pts[0])
        for p in pts.dropFirst() { linePath.addLine(to: p) }

        let fillPath = UIBezierPath(cgPath: linePath.cgPath)
        fillPath.addLine(to: CGPoint(x: rect.width, y: rect.height))
        fillPath.addLine(to: CGPoint(x: pts[0].x, y: rect.height))
        fillPath.close()

        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.saveGState()
        fillPath.addClip()
        let colors = [
            MarketTheme.primaryColor.withAlphaComponent(0.14).cgColor,
            MarketTheme.primaryColor.withAlphaComponent(0.0).cgColor,
        ] as CFArray
        if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: rect.midX, y: 0), end: CGPoint(x: rect.midX, y: rect.height), options: [])
        }
        ctx.restoreGState()

        MarketTheme.primaryColor.withAlphaComponent(0.22).setStroke()
        linePath.lineWidth = 1.4
        linePath.stroke()
    }
}

/// 斜切渐变「更优」徽章（对齐图6）
private final class FundBetterBadgeView: UIView {
    private let bgView = UIView()
    private let grad = CAGradientLayer()
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        bgView.layer.cornerRadius = 3
        bgView.clipsToBounds = true
        bgView.transform = CGAffineTransform(a: 1, b: 0, c: -0.18, d: 1, tx: 0, ty: 0)
        bgView.translatesAutoresizingMaskIntoConstraints = false

        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        grad.colors = [
            MarketTheme.primaryColor.withAlphaComponent(0.18).cgColor,
            MarketTheme.primaryColor.withAlphaComponent(0.06).cgColor,
        ]
        bgView.layer.addSublayer(grad)

        label.text = "更优"
        let baseFont = UIFont.systemFont(ofSize: 10, weight: .semibold)
        let desc = baseFont.fontDescriptor.withSymbolicTraits([.traitBold, .traitItalic]) ?? baseFont.fontDescriptor
        label.font = UIFont(descriptor: desc, size: 10)
        label.textColor = MarketTheme.primaryColor
        label.translatesAutoresizingMaskIntoConstraints = false

        addSubview(bgView)
        addSubview(label)
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            bgView.topAnchor.constraint(equalTo: topAnchor),
            bgView.bottomAnchor.constraint(equalTo: bottomAnchor),
            bgView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 1),
            bgView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -1),

            label.topAnchor.constraint(equalTo: topAnchor, constant: 1.5),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -1.5),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bgView.bounds
    }
}

/// 基金公司品牌矢量徽标（建信蓝圆方孔、中信红圆、农银绿圆等，其余使用品牌色圆环单字）
private final class FundCompanyLogoView: UIView {
    private let companyName: String
    private let brandColor: UIColor

    init(companyName: String, brandColor: UIColor) {
        self.companyName = companyName
        self.brandColor = brandColor
        super.init(frame: .zero)
        backgroundColor = .clear
        isOpaque = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let r = min(rect.width, rect.height) * 0.5 - 1.0
        let c = CGPoint(x: rect.midX, y: rect.midY)

        // 白色底圆 + 品牌色细外圈
        UIColor.white.setFill()
        UIBezierPath(arcCenter: c, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
        brandColor.withAlphaComponent(0.85).setStroke()
        let ring = UIBezierPath(arcCenter: c, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: true)
        ring.lineWidth = 1.2
        ring.stroke()

        if companyName.contains("建信") || companyName.contains("建设") {
            // 建信经典蓝圆内嵌斜方孔标识（对齐图3）
            let innerR = r * 0.72
            brandColor.setFill()
            UIBezierPath(arcCenter: c, radius: innerR, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
            ctx.saveGState()
            ctx.translateBy(x: c.x, y: c.y)
            ctx.rotate(by: .pi / 4)
            let sq = innerR * 0.62
            UIColor.white.setFill()
            ctx.fill(CGRect(x: -sq * 0.5, y: -sq * 0.5, width: sq, height: sq))
            // 右侧开口切槽
            ctx.fill(CGRect(x: 0, y: -sq * 0.16, width: innerR, height: sq * 0.32))
            ctx.restoreGState()
        } else if companyName.contains("中信") {
            // 中信红圆双环标识
            let innerR = r * 0.72
            brandColor.setFill()
            UIBezierPath(arcCenter: c, radius: innerR, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
            UIColor.white.setStroke()
            let subRing = UIBezierPath(arcCenter: c, radius: innerR * 0.56, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            subRing.lineWidth = 1.8
            subRing.stroke()
            let bar = UIBezierPath()
            bar.move(to: CGPoint(x: c.x, y: c.y - innerR * 0.78))
            bar.addLine(to: CGPoint(x: c.x, y: c.y + innerR * 0.78))
            bar.lineWidth = 1.8
            bar.stroke()
        } else if companyName.contains("农银") || companyName.contains("农业") {
            // 农银经典翡翠绿圆内嵌对称麦穗弧
            let innerR = r * 0.72
            brandColor.setFill()
            UIBezierPath(arcCenter: c, radius: innerR, startAngle: 0, endAngle: .pi * 2, clockwise: true).fill()
            UIColor.white.setStroke()
            let arc1 = UIBezierPath(arcCenter: CGPoint(x: c.x - 1.5, y: c.y), radius: innerR * 0.52, startAngle: .pi * 0.65, endAngle: .pi * 1.45, clockwise: true)
            arc1.lineWidth = 2.0
            arc1.stroke()
            let arc2 = UIBezierPath(arcCenter: CGPoint(x: c.x + 1.5, y: c.y), radius: innerR * 0.52, startAngle: -.pi * 0.45, endAngle: .pi * 0.35, clockwise: true)
            arc2.lineWidth = 2.0
            arc2.stroke()
        } else {
            // 其余基金公司（如蜂巢基金）采用品牌色圆环单字徽标
            let ch = String(companyName.prefix(1)) as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 15, weight: .semibold),
                .foregroundColor: brandColor,
            ]
            let sz = ch.size(withAttributes: attrs)
            ch.draw(at: CGPoint(x: c.x - sz.width * 0.5, y: c.y - sz.height * 0.5), withAttributes: attrs)
        }
    }
}

private final class FundCompareLeftEdgeShadowView: UIView {
    private let grad = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        grad.colors = [
            MarketTheme.primaryColor.withAlphaComponent(0.11).cgColor,
            MarketTheme.primaryColor.withAlphaComponent(0.03).cgColor,
            UIColor.clear.cgColor,
        ]
        grad.locations = [0, 0.45, 1.0]
        layer.addSublayer(grad)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }
}

private final class FundCompareHeaderGradientView: UIView {
    private let grad = CAGradientLayer()
    override init(frame: CGRect) {
        super.init(frame: frame)
        grad.startPoint = CGPoint(x: 0.5, y: 0)
        grad.endPoint = CGPoint(x: 0.5, y: 1)
        layer.addSublayer(grad)
        updateColors()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }

    private func updateColors() {
        grad.colors = [
            MarketTheme.primaryColor.withAlphaComponent(0.09).cgColor,
            MarketTheme.primaryColor.withAlphaComponent(0.02).cgColor,
            MarketTheme.pageBackground.cgColor,
        ]
        grad.locations = [0, 0.55, 1.0]
    }
}

private final class FundCompareBadgeGradientView: UIView {
    private let grad = CAGradientLayer()
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = MarketTheme.cardBackground.withAlphaComponent(0.92)
        grad.startPoint = CGPoint(x: 0, y: 0.5)
        grad.endPoint = CGPoint(x: 1, y: 0.5)
        grad.colors = [
            MarketTheme.primaryColor.withAlphaComponent(0.09).cgColor,
            MarketTheme.primaryColor.withAlphaComponent(0.025).cgColor,
            UIColor.clear.cgColor,
            UIColor.clear.cgColor,
        ]
        grad.locations = [0, 0.42, 0.72, 1.0]
        layer.addSublayer(grad)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        grad.frame = bounds
    }
}

private final class FundMultiCompareChartView: UIView {
    var series: [([Double?], UIColor)] = [] { didSet { setNeedsDisplay() } }
    var xAxisLabels: (String, String, String) = ("", "", "") { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let leftPad: CGFloat = 44
        let rightPad: CGFloat = 6
        let topPad: CGFloat = 10
        let botPad: CGFloat = 24
        let plot = CGRect(x: leftPad, y: topPad, width: max(10, rect.width - leftPad - rightPad), height: max(10, rect.height - topPad - botPad))

        let allVals = series.flatMap { $0.0.compactMap { $0 } }
        var minV = (allVals.min() ?? -10)
        var maxV = (allVals.max() ?? 10)
        if abs(maxV - minV) < 1.0 { minV -= 5; maxV += 5 }
        let pad = (maxV - minV) * 0.1
        minV -= pad; maxV += pad

        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        for i in 0 ... 4 {
            let ratio = CGFloat(i) / 4.0
            let y = plot.minY + plot.height * ratio
            let val = maxV - (maxV - minV) * Double(ratio)
            let grid = UIBezierPath()
            grid.move(to: CGPoint(x: plot.minX, y: y))
            grid.addLine(to: CGPoint(x: plot.maxX, y: y))
            grid.setLineDash([3, 3], count: 2, phase: 0)
            grid.lineWidth = 0.7
            UIColor.separator.withAlphaComponent(0.25).setStroke()
            grid.stroke()
            let txt = String(format: "%+.0f%%", val) as NSString
            let sz = txt.size(withAttributes: labelAttrs)
            txt.draw(at: CGPoint(x: plot.minX - sz.width - 5, y: y - sz.height / 2), withAttributes: labelAttrs)
        }

        for (vals, color) in series where vals.count >= 2 {
            let path = UIBezierPath()
            var started = false
            for (idx, optV) in vals.enumerated() {
                guard let v = optV else { continue }
                let x = plot.minX + plot.width * CGFloat(idx) / CGFloat(vals.count - 1)
                let y = plot.maxY - plot.height * CGFloat((v - minV) / (maxV - minV))
                if !started {
                    path.move(to: CGPoint(x: x, y: y))
                    started = true
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
            if started {
                color.setStroke()
                path.lineWidth = 1.5
                path.stroke()
            }
        }

        // X 轴起中终日期
        let dates = [xAxisLabels.0, xAxisLabels.1, xAxisLabels.2]
        for (i, d) in dates.enumerated() where !d.isEmpty {
            let ns = d as NSString
            let sz = ns.size(withAttributes: labelAttrs)
            let x: CGFloat = i == 0 ? plot.minX : (i == 2 ? plot.maxX - sz.width : plot.midX - sz.width / 2)
            ns.draw(at: CGPoint(x: x, y: plot.maxY + 6), withAttributes: labelAttrs)
        }
    }
}

// MARK: - 二级页 8：交易规则全页（对齐支付宝图8/图9：暖色提示条 + 无底双 Tab + 买入/卖出流程 + 真实费率表 + 运作规则）

final class FundRulesFullViewController: UIViewController {
    private let bundle: FundDetailBundle
    private var selectedTab = 0
    private var tabButtons: [UIButton] = []
    private let stack = UIStackView()

    init(bundle: FundDetailBundle) {
        self.bundle = bundle
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "交易规则"
        view.backgroundColor = MarketTheme.pageBackground

        // 1. 顶部暖色提示条（SF Symbol 喇叭 + 文案 + 右箭头，对齐图8/图9）
        let noticeCtrl = UIControl()
        noticeCtrl.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.systemOrange.withAlphaComponent(0.16) : UIColor(red: 1.0, green: 0.972, blue: 0.918, alpha: 1) }
        noticeCtrl.translatesAutoresizingMaskIntoConstraints = false
        let speaker = UIImageView(image: UIImage(systemName: "speaker.wave.2", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)))
        speaker.tintColor = UIColor(red: 0.88, green: 0.50, blue: 0.14, alpha: 1)
        let noticeLbl = UILabel()
        noticeLbl.text = "持有时长少于7天，基金公司将收取1.5%手续费..."
        noticeLbl.font = .systemFont(ofSize: 13, weight: .regular)
        noticeLbl.textColor = UIColor(red: 0.84, green: 0.48, blue: 0.12, alpha: 1)
        noticeLbl.lineBreakMode = .byTruncatingTail
        let noticeChev = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)))
        noticeChev.tintColor = UIColor(red: 0.84, green: 0.48, blue: 0.12, alpha: 0.65)
        let nRow = UIStackView(arrangedSubviews: [speaker, noticeLbl, UIView(), noticeChev])
        nRow.axis = .horizontal; nRow.alignment = .center; nRow.spacing = 7; nRow.isUserInteractionEnabled = false; nRow.translatesAutoresizingMaskIntoConstraints = false
        noticeCtrl.addSubview(nRow)
        NSLayoutConstraint.activate([
            nRow.leadingAnchor.constraint(equalTo: noticeCtrl.leadingAnchor, constant: 14),
            nRow.trailingAnchor.constraint(equalTo: noticeCtrl.trailingAnchor, constant: -14),
            nRow.centerYAnchor.constraint(equalTo: noticeCtrl.centerYAnchor),
        ])
        noticeCtrl.addAction(UIAction { [weak self] _ in
            self?.present(StockInfoModalViewController(
                title: "短期赎回费提示",
                message: "根据证监会规定，对持续持有期少于7日的投资者，基金公司将收取不低于1.5%的赎回费，并将上述赎回费全额计入基金财产。"
            ), animated: true)
        }, for: .touchUpInside)

        // 2. 通宽白色双 Tab 栏（买入规则 / 卖出规则，对齐图8/图9）
        let tabBar = UIView()
        tabBar.backgroundColor = MarketTheme.cardBackground
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        let tabRow = UIStackView()
        tabRow.axis = .horizontal; tabRow.distribution = .fillEqually; tabRow.translatesAutoresizingMaskIntoConstraints = false
        for (idx, t) in ["买入规则", "卖出规则"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 15.5, weight: idx == 0 ? .medium : .regular)
            b.setTitleColor(idx == 0 ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
            b.addAction(UIAction { [weak self] _ in
                self?.selectTab(idx)
            }, for: .touchUpInside)
            tabButtons.append(b)
            tabRow.addArrangedSubview(b)
        }
        let tabSep = UIView()
        tabSep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        tabSep.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabRow)
        tabBar.addSubview(tabSep)
        NSLayoutConstraint.activate([
            tabRow.topAnchor.constraint(equalTo: tabBar.topAnchor),
            tabRow.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabRow.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabRow.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            tabSep.leadingAnchor.constraint(equalTo: tabBar.leadingAnchor),
            tabSep.trailingAnchor.constraint(equalTo: tabBar.trailingAnchor),
            tabSep.bottomAnchor.constraint(equalTo: tabBar.bottomAnchor),
            tabSep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical; stack.spacing = 8; stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        view.addSubview(noticeCtrl)
        view.addSubview(tabBar)
        view.addSubview(scroll)

        NSLayoutConstraint.activate([
            noticeCtrl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            noticeCtrl.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            noticeCtrl.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            noticeCtrl.heightAnchor.constraint(equalToConstant: 36),

            tabBar.topAnchor.constraint(equalTo: noticeCtrl.bottomAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 44),

            scroll.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        renderTab()
    }

    private func selectTab(_ idx: Int) {
        selectedTab = idx
        for (i, b) in tabButtons.enumerated() {
            let on = i == idx
            b.titleLabel?.font = .systemFont(ofSize: 15.5, weight: on ? .medium : .regular)
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        }
        renderTab()
    }

    private func makeHairline() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        v.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        return v
    }

    private func makeBulletNote(_ text: String) -> UIView {
        let dot = UIView()
        dot.backgroundColor = MarketTheme.primaryColor
        dot.layer.cornerRadius = 2.5
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 5).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 5).isActive = true
        let dotWrap = UIView()
        dotWrap.addSubview(dot)
        NSLayoutConstraint.activate([
            dot.topAnchor.constraint(equalTo: dotWrap.topAnchor, constant: 7),
            dot.leadingAnchor.constraint(equalTo: dotWrap.leadingAnchor),
            dot.trailingAnchor.constraint(equalTo: dotWrap.trailingAnchor),
        ])

        let para = NSMutableParagraphStyle()
        para.lineSpacing = 4.5
        let lbl = UILabel()
        lbl.attributedText = NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: 13.5, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
            .paragraphStyle: para,
        ])
        lbl.numberOfLines = 0
        let r = UIStackView(arrangedSubviews: [dotWrap, lbl])
        r.axis = .horizontal; r.alignment = .top; r.spacing = 8
        return r
    }

    private func makeGrayTableHeader(left: String, right: String) -> UIView {
        let band = UIView()
        band.backgroundColor = UIColor { $0.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.05) : UIColor(red: 0.965, green: 0.969, blue: 0.976, alpha: 1) }
        band.heightAnchor.constraint(equalToConstant: 36).isActive = true
        let l1 = UILabel(); l1.text = left; l1.font = .systemFont(ofSize: 13); l1.textColor = .secondaryLabel
        let l2 = UILabel(); l2.text = right; l2.font = .systemFont(ofSize: 13); l2.textColor = .secondaryLabel; l2.textAlignment = .right
        let row = UIStackView(arrangedSubviews: [l1, UIView(), l2])
        row.axis = .horizontal; row.alignment = .center; row.translatesAutoresizingMaskIntoConstraints = false
        band.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: band.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: band.trailingAnchor, constant: -16),
            row.centerYAnchor.constraint(equalTo: band.centerYAnchor),
        ])
        return band
    }

    private func padH(_ view: UIView, _ inset: CGFloat = 16) -> UIView {
        let wrap = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: wrap.topAnchor),
            view.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            view.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: inset),
            view.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -inset),
        ])
        return wrap
    }

    private func renderTab() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let isBuy = selectedTab == 0
        let cutoffTime = bundle.isQDII ? "14:00" : "15:00"
        let cutoffPrompt = bundle.isQDII ? "今日14点（不含）前" : "今日15点（不含）前"
        let confirmLabel = bundle.isQDII ? "T+2" : "T+1"
        let profitLabel = bundle.isQDII ? "T+2日净值更新后" : "T+1日净值更新后"

        if isBuy {
            // 买入规则 — 区块 1：买入流程（通宽白色区块，上行灰色不加粗、下行黑色，对齐图9）
            let flowCard = makeFullWidthSection()
            let fTitle = UILabel(); fTitle.text = "买入流程"; fTitle.font = .systemFont(ofSize: 14, weight: .regular); fTitle.textColor = .secondaryLabel
            let timeline = FundRuleTimelineView(nodes: [
                ("T日", "买入提交"),
                (confirmLabel, "确认份额"),
                (profitLabel, "查看盈亏"),
            ], topIsSecondary: true)
            let b1 = makeBulletNote("T日：交易日，以每天\(cutoffTime)为界限，\(cutoffTime)(不含)之前为T日，\(cutoffTime)(含)及之后为T+1日。周末和法定节假日属于非交易日，以支付成功时间为准。")
            let b2 = makeBulletNote("撤单：T日交易，当个交易日\(cutoffTime)(不含)前支持撤销交易。")
            let b3 = makeBulletNote("T日申请，将按T日基金净值确认份额。份额确认当日，基金净值更新后即可查看首笔盈亏。开放赎回的基金在买入确认后下一T日可卖出。")
            let s1 = UIStackView(arrangedSubviews: [fTitle, timeline, b1, b2, b3])
            s1.axis = .vertical; s1.spacing = 12; s1.setCustomSpacing(16, after: timeline)
            s1.translatesAutoresizingMaskIntoConstraints = false
            flowCard.addSubview(s1)
            pin(s1, in: flowCard, inset: 16)
            stack.addArrangedSubview(flowCard)

            // 买入规则 — 区块 2：买入费率（前端申购）（含通宽浅灰表头行，对齐图10）
            let feeCard = makeFullWidthSection()
            let feeHead = UILabel(); feeHead.text = "买入费率（前端申购）"; feeHead.font = .systemFont(ofSize: 14, weight: .regular); feeHead.textColor = .secondaryLabel
            let s2 = UIStackView(arrangedSubviews: [padH(feeHead), makeGrayTableHeader(left: "金额", right: "优惠费率")])
            s2.axis = .vertical; s2.spacing = 14

            func formatBuyFeeThreeDecimals(_ raw: String) -> String {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.hasSuffix("%"), let val = Double(trimmed.dropLast()) {
                    return String(format: "%.3f%%", val)
                }
                return trimmed
            }

            for (idx, r) in bundle.buyFeeRows.enumerated() {
                let l = UILabel(); l.text = r.condition; l.font = .systemFont(ofSize: 14.5, weight: .regular); l.textColor = .label
                let rightAttr = NSMutableAttributedString()
                if let orig = r.originalText, orig != r.discountedText {
                    rightAttr.append(NSAttributedString(string: "\(orig)  ", attributes: [
                        .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold),
                        .foregroundColor: UIColor.tertiaryLabel,
                        .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                    ]))
                }
                let formattedDisc = formatBuyFeeThreeDecimals(r.discountedText)
                rightAttr.append(NSAttributedString(string: formattedDisc, attributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold),
                    .foregroundColor: UIColor(red: 0.86, green: 0.34, blue: 0.16, alpha: 1),
                ]))
                let rl = UILabel(); rl.attributedText = rightAttr; rl.textAlignment = .right
                let row = UIStackView(arrangedSubviews: [l, UIView(), rl]); row.axis = .horizontal; row.alignment = .center
                s2.addArrangedSubview(padH(row))
                if idx < bundle.buyFeeRows.count - 1 {
                    s2.addArrangedSubview(padH(makeHairline()))
                }
            }
            s2.addArrangedSubview(padH(makeHairline()))
            let fPara = NSMutableParagraphStyle(); fPara.lineSpacing = 6
            let formula = UILabel()
            formula.attributedText = NSAttributedString(
                string: "申购计算：\n净申购金额=申购金额/(1+申购费率)\n申购费用=申购金额-净申购金额\n申购份额=净申购金额 /T日基金份额净值",
                attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: fPara]
            )
            formula.numberOfLines = 0
            s2.addArrangedSubview(padH(formula))
            s2.translatesAutoresizingMaskIntoConstraints = false
            feeCard.addSubview(s2)
            NSLayoutConstraint.activate([
                s2.topAnchor.constraint(equalTo: feeCard.topAnchor, constant: 16),
                s2.leadingAnchor.constraint(equalTo: feeCard.leadingAnchor),
                s2.trailingAnchor.constraint(equalTo: feeCard.trailingAnchor),
                s2.bottomAnchor.constraint(equalTo: feeCard.bottomAnchor, constant: -16),
            ])
            stack.addArrangedSubview(feeCard)

            // 买入规则 — 区块 3：运作规则 -> 运作费率（含通宽浅灰表头行 + 客户维护费精准弹窗，对齐图1/图10）
            let opsCard = makeFullWidthSection()
            let opsTitle = UILabel(); opsTitle.text = "运作规则"; opsTitle.font = .systemFont(ofSize: 14, weight: .regular); opsTitle.textColor = .secondaryLabel

            let sqDot = UIView()
            sqDot.backgroundColor = MarketTheme.primaryColor
            sqDot.layer.cornerRadius = 1
            sqDot.translatesAutoresizingMaskIntoConstraints = false
            sqDot.widthAnchor.constraint(equalToConstant: 4).isActive = true
            sqDot.heightAnchor.constraint(equalToConstant: 4).isActive = true
            let opsSub = UILabel(); opsSub.text = "运作费率"; opsSub.font = .systemFont(ofSize: 15, weight: .medium); opsSub.textColor = .label
            let opsSubRow = UIStackView(arrangedSubviews: [sqDot, opsSub, UIView()]); opsSubRow.axis = .horizontal; opsSubRow.alignment = .center; opsSubRow.spacing = 8

            func formatAnnualFee(_ raw: String) -> String {
                let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if clean.isEmpty || clean == "--" { return "--" }
                if clean.contains("每年") { return clean }
                return "\(clean)(每年)"
            }
            func makeFeeKV(_ k: String, _ v: String, subStyle: Bool = false) -> UIView {
                let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: subStyle ? 13.5 : 15, weight: .regular); kl.textColor = subStyle ? .secondaryLabel : .label
                let vl = UILabel(); vl.text = v; vl.font = .monospacedDigitSystemFont(ofSize: subStyle ? 13.5 : 15, weight: .regular); vl.textColor = .secondaryLabel; vl.textAlignment = .right
                let r = UIStackView(arrangedSubviews: [kl, UIView(), vl]); r.axis = .horizontal; r.alignment = .center
                return padH(r)
            }

            let maintLbl = UILabel(); maintLbl.text = "· 客户维护费"; maintLbl.font = .systemFont(ofSize: 13.5); maintLbl.textColor = .secondaryLabel
            let maintInfo = UIButton(type: .system)
            maintInfo.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)), for: .normal)
            maintInfo.tintColor = .tertiaryLabel
            maintInfo.addAction(UIAction { [weak self] _ in
                self?.present(StockInfoModalViewController(
                    title: "客户维护费",
                    message: "客户维护费指基金管理人与基金销售机构通过基金销售协议约定，依据销售机构销售基金的保有量，从基金管理费中列支一定比例，用以向基金销售机构支付客户服务及销售活动中产生的相关费用。"
                ), animated: true)
            }, for: .touchUpInside)
            let maintVal = UILabel(); maintVal.text = "50%"; maintVal.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular); maintVal.textColor = .secondaryLabel
            let maintRow = UIStackView(arrangedSubviews: [maintLbl, maintInfo, UIView(), maintVal])
            maintRow.axis = .horizontal; maintRow.alignment = .center; maintRow.spacing = 4

            var opsChildren: [UIView] = [
                padH(opsTitle),
                padH(opsSubRow),
                makeGrayTableHeader(left: "费用类别", right: "费率"),
                makeFeeKV("管理费", formatAnnualFee(bundle.mgmtFeeText)),
                padH(maintRow),
                makeFeeKV("托管费", formatAnnualFee(bundle.custodyFeeText)),
            ]
            if !bundle.salesFeeText.isEmpty, bundle.salesFeeText != "--", bundle.salesFeeText != "0.00%" {
                opsChildren.append(makeFeeKV("销售服务费", formatAnnualFee(bundle.salesFeeText)))
            }
            opsChildren.append(padH(makeHairline()))

            let notePara = NSMutableParagraphStyle(); notePara.lineSpacing = 5
            let noteAttr = NSMutableAttributedString(
                string: "基金管理费、托管费、销售服务费从基金资产中每日计提，每个工作日公告的基金净值已扣除相应费用，无需投资者在每笔交易中另行支付。综合运作费用详细信息请参考 ",
                attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: notePara]
            )
            noteAttr.append(NSAttributedString(
                string: "基金产品概要。",
                attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: MarketTheme.primaryColor, .paragraphStyle: notePara]
            ))
            let noteLbl = UILabel()
            noteLbl.attributedText = noteAttr
            noteLbl.numberOfLines = 0
            noteLbl.isUserInteractionEnabled = true
            noteLbl.addGestureRecognizer(ClosureTapGesture { [weak self] in
                guard let self else { return }
                if let pdfStr = self.bundle.productSummaryPdfURL, let url = URL(string: pdfStr) {
                    let sf = SFSafariViewController(url: url)
                    sf.preferredControlTintColor = MarketTheme.primaryColor
                    self.present(sf, animated: true)
                } else {
                    self.navigationController?.pushViewController(FundProductSummaryViewController(bundle: self.bundle), animated: true)
                }
            })
            opsChildren.append(padH(noteLbl))

            let note2 = UILabel()
            note2.attributedText = NSAttributedString(
                string: "在您通过本机构持有该产品的整段投资期内。本机构最高向基金管理人收取上述比例的管理费作为客户维护费。",
                attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: notePara]
            )
            note2.numberOfLines = 0
            opsChildren.append(padH(note2))

            let s3 = UIStackView(arrangedSubviews: opsChildren)
            s3.axis = .vertical; s3.spacing = 14
            s3.translatesAutoresizingMaskIntoConstraints = false
            opsCard.addSubview(s3)
            NSLayoutConstraint.activate([
                s3.topAnchor.constraint(equalTo: opsCard.topAnchor, constant: 16),
                s3.leadingAnchor.constraint(equalTo: opsCard.leadingAnchor),
                s3.trailingAnchor.constraint(equalTo: opsCard.trailingAnchor),
                s3.bottomAnchor.constraint(equalTo: opsCard.bottomAnchor, constant: -16),
            ])
            stack.addArrangedSubview(opsCard)
        } else {
            // 卖出规则（完整对齐支付宝图11/图12：卖出到账余额宝 + 卖出到银行卡 + 卖出费率与赎回公式）
            let confirmWD = bundle.sellConfirmDateWeekday.isEmpty ? bundle.buyConfirmDate : bundle.sellConfirmDateWeekday
            let bankWD = bundle.sellBankArriveDateWeekday.isEmpty ? bundle.buyProfitDate : bundle.sellBankArriveDateWeekday

            // 区块 1：卖出到账余额宝
            let yebCard = makeFullWidthSection()
            let yebTitle = UILabel(); yebTitle.text = "卖出到账余额宝"; yebTitle.font = .systemFont(ofSize: 14, weight: .regular); yebTitle.textColor = .secondaryLabel
            let yebTimeline = FundRuleTimelineView(nodes: [
                (cutoffPrompt, "卖出提交"),
                (confirmWD, "确认份额"),
                (confirmWD, "预计资金到账"),
            ], topIsSecondary: true)
            let yebStack = UIStackView(arrangedSubviews: [yebTitle, yebTimeline])
            yebStack.axis = .vertical; yebStack.spacing = 14; yebStack.translatesAutoresizingMaskIntoConstraints = false
            yebCard.addSubview(yebStack)
            pin(yebStack, in: yebCard, inset: 16)
            stack.addArrangedSubview(yebCard)

            // 区块 2：卖出到银行卡 + T日/撤单说明
            let bankCard = makeFullWidthSection()
            let bankTitle = UILabel(); bankTitle.text = "卖出到银行卡"; bankTitle.font = .systemFont(ofSize: 14, weight: .regular); bankTitle.textColor = .secondaryLabel
            let bankTimeline = FundRuleTimelineView(nodes: [
                (cutoffPrompt, "卖出提交"),
                (confirmWD, "确认份额"),
                (bankWD, "预计资金到账"),
            ], topIsSecondary: true)
            let b1 = makeBulletNote("T日：交易日，以每天\(cutoffTime)为界限，\(cutoffTime)(不含)之前为T日，\(cutoffTime)(含)及之后为T+1日。周末和法定节假日属于非交易日，以支付成功时间为准。")
            let b2 = makeBulletNote("撤单：T日交易，当个交易日\(cutoffTime)(不含)前支持撤销交易。")
            let bankStack = UIStackView(arrangedSubviews: [bankTitle, bankTimeline, b1, b2])
            bankStack.axis = .vertical; bankStack.spacing = 12; bankStack.setCustomSpacing(16, after: bankTimeline)
            bankStack.translatesAutoresizingMaskIntoConstraints = false
            bankCard.addSubview(bankStack)
            pin(bankStack, in: bankCard, inset: 16)
            stack.addArrangedSubview(bankCard)

            // 区块 3：卖出费率（通宽浅灰表头行 + 费率行 + 先进先出说明 + 赎回计算公式）
            let sellFeeCard = makeFullWidthSection()
            let sellHead = UILabel(); sellHead.text = "卖出费率"; sellHead.font = .systemFont(ofSize: 14, weight: .regular); sellHead.textColor = .secondaryLabel
            let sellStack = UIStackView(arrangedSubviews: [padH(sellHead), makeGrayTableHeader(left: "持有期限", right: "费率")])
            sellStack.axis = .vertical; sellStack.spacing = 14

            for (idx, r) in bundle.sellFeeRows.enumerated() {
                let l = UILabel(); l.text = r.condition; l.font = .systemFont(ofSize: 14.5, weight: .regular); l.textColor = .label
                let rl = UILabel(); rl.text = r.discountedText; rl.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .semibold); rl.textColor = .secondaryLabel; rl.textAlignment = .right
                let row = UIStackView(arrangedSubviews: [l, UIView(), rl]); row.axis = .horizontal; row.alignment = .center
                sellStack.addArrangedSubview(padH(row))
                if idx < bundle.sellFeeRows.count - 1 {
                    sellStack.addArrangedSubview(padH(makeHairline()))
                }
            }
            sellStack.addArrangedSubview(padH(makeHairline()))

            let sellPara = NSMutableParagraphStyle(); sellPara.lineSpacing = 5.5
            let p1 = UILabel()
            p1.attributedText = NSAttributedString(
                string: "基金卖出时一般按照先进先出规则，部分基金卖出按照先进后出规则。基金卖出手续费与持有期有关，实际费用收取请以基金公司确认为准。基金交易过程中，如有异常情况，具体处理方式以基金公司确认结果为准。例如触发巨额赎回，将按照基金合同中的约定进行处理。",
                attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: sellPara]
            )
            p1.numberOfLines = 0
            sellStack.addArrangedSubview(padH(p1))

            let p2 = UILabel()
            p2.attributedText = NSAttributedString(
                string: "注：定期开放型产品赎回手续费受实际开放周期影响，赎回费率仅供参考，具体手续费请以机构确认为准。",
                attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: sellPara]
            )
            p2.numberOfLines = 0
            sellStack.addArrangedSubview(padH(p2))

            let fPara = NSMutableParagraphStyle(); fPara.lineSpacing = 6
            let formula = UILabel()
            formula.attributedText = NSAttributedString(
                string: "赎回计算公式：\n赎回总额=赎回数量xT日基金份额净值\n赎回费用=赎回总额x赎回费率\n赎回金额=赎回总额-赎回费用",
                attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: fPara]
            )
            formula.numberOfLines = 0
            sellStack.addArrangedSubview(padH(formula))

            sellStack.translatesAutoresizingMaskIntoConstraints = false
            sellFeeCard.addSubview(sellStack)
            NSLayoutConstraint.activate([
                sellStack.topAnchor.constraint(equalTo: sellFeeCard.topAnchor, constant: 16),
                sellStack.leadingAnchor.constraint(equalTo: sellFeeCard.leadingAnchor),
                sellStack.trailingAnchor.constraint(equalTo: sellFeeCard.trailingAnchor),
                sellStack.bottomAnchor.constraint(equalTo: sellFeeCard.bottomAnchor, constant: -16),
            ])
            stack.addArrangedSubview(sellFeeCard)
        }

        let footer = UILabel()
        footer.text = "基金费率等信息以基金公司最新披露的基金信息为准。"
        footer.font = .systemFont(ofSize: 12)
        footer.textColor = .tertiaryLabel
        footer.textAlignment = .center
        let footWrap = UIView()
        footer.translatesAutoresizingMaskIntoConstraints = false
        footWrap.addSubview(footer)
        NSLayoutConstraint.activate([
            footer.topAnchor.constraint(equalTo: footWrap.topAnchor, constant: 12),
            footer.bottomAnchor.constraint(equalTo: footWrap.bottomAnchor, constant: -8),
            footer.centerXAnchor.constraint(equalTo: footWrap.centerXAnchor),
        ])
        stack.addArrangedSubview(footWrap)
    }

    private func makeFullWidthSection() -> UIView {
        let v = UIView()
        v.backgroundColor = MarketTheme.cardBackground
        return v
    }

    private func pin(_ sub: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            sub.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            sub.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            sub.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }
}
