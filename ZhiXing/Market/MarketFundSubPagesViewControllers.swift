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

final class FundHoldingBondRowView: UIView {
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
        wLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        wLbl.textColor = .label
        wLbl.textAlignment = .center

        let dLbl = UILabel()
        dLbl.attributedText = FundHoldingDeltaHelper.attributedDelta(from: item.quarterDeltaText)
        dLbl.textAlignment = .right

        let row = UIStackView(arrangedSubviews: [leftCol, wLbl, dLbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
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
        wLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        wLbl.textColor = .label
        wLbl.textAlignment = .center

        let dLbl = UILabel()
        dLbl.attributedText = FundHoldingDeltaHelper.attributedDelta(from: item.quarterDeltaText)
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
        pLbl.text = MarketTheme.formatPercent(item.quote.changePercent)
        pLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        pLbl.textColor = MarketTheme.changeColor(for: item.quote.changePercent)
        pLbl.textAlignment = .right

        let wLbl = UILabel()
        wLbl.text = String(format: "%.2f%%", item.weightPct)
        wLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        wLbl.textColor = .label
        wLbl.textAlignment = .right

        let dLbl = UILabel()
        dLbl.attributedText = FundHoldingDeltaHelper.attributedDelta(from: item.quarterDeltaText, font: .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium))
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
    init(nodes: [(String, String)]) {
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
            t1.font = .systemFont(ofSize: 12.5, weight: .bold)
            let t2 = UILabel()
            t2.text = node.1
            t2.font = .systemFont(ofSize: 11)
            t2.textColor = .secondaryLabel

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
            let col3Title = hasTrack ? (useTrackingIndex ? "跟踪指数" : "同类平均") : "同类平均"
            let headRow = makePerfHeaderRow(
                col3Title: col3Title,
                showChevron: hasTrack && onTapBenchmarkHeader != nil,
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
                let col3Text = (hasTrack && useTrackingIndex) ? r.indexText : r.peerAvgText
                let col3Color: UIColor = {
                    if col3Text.hasPrefix("+") { return MarketTheme.upColor }
                    if col3Text.hasPrefix("-"), col3Text != "--" { return MarketTheme.downColor }
                    return .secondaryLabel
                }()
                let rowView = makePerfDataRow(
                    period: r.period,
                    changePct: r.changePct,
                    col3Text: col3Text,
                    col3Color: col3Color,
                    rankText: r.rankText,
                    showBadge: true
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
                let rowView = makeRow(vals, colors: nil, isHeader: false)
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

    private static func makePerfHeaderRow(col3Title: String, showChevron: Bool, onTapCol3: ((UIView) -> Void)?) -> UIView {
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
        l3.text = "同类排名"
        l3.font = .systemFont(ofSize: 12)
        l3.textColor = .secondaryLabel
        l3.textAlignment = .right

        [l0, l1, col3Ctrl, l3].forEach { row.addArrangedSubview($0) }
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
        neverBtn.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)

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
        let hasTrack = bundle.trackingIndexName != nil && !bundle.trackingIndexHistory.isEmpty
        useTrackingIndex = hasTrack ? (initialUseTrackingIndex ?? true) : false
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "历史业绩"
        view.backgroundColor = MarketTheme.pageBackground

        // 顶部下划线样式 3-Tab 栏（对齐图3：历史业绩 / 历史净值 / 历史分红）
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
        tabSep.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
        tabSep.translatesAutoresizingMaskIntoConstraints = false
        tabBar.addSubview(tabSep)

        // 非净值 Tab 滚动容器（历史业绩 / 历史分红）
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(card)

        bodyStack.axis = .vertical
        bodyStack.spacing = 10
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(bodyStack)

        // 历史净值分页容器（支持向下滚动自动加载下一页，仅顶部圆角、白底贴到底部）
        navCard.backgroundColor = MarketTheme.cardBackground
        navCard.layer.cornerRadius = 14
        navCard.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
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
        selectedTab = sender.tag
        indicatorCenterX?.isActive = false
        let next = indicatorBar.centerXAnchor.constraint(equalTo: sender.centerXAnchor)
        indicatorCenterX = next
        next.isActive = true
        UIView.animate(withDuration: 0.2) { self.view.layoutIfNeeded() }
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
        guard let trackName = bundle.trackingIndexName, !bundle.trackingIndexHistory.isEmpty else { return }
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
            ("跟踪指数: \(trackName)", useTrackingIndex),
            ("同类平均: \(bundle.fundTypeText)基金平均", !useTrackingIndex),
        ]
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
        let lbl = UILabel()
        lbl.text = "正在加载 \(selectedDate) 持仓数据..."
        lbl.font = .systemFont(ofSize: 13)
        lbl.textColor = .secondaryLabel
        lbl.textAlignment = .center
        lbl.heightAnchor.constraint(equalToConstant: 120).isActive = true
        contentStack.addArrangedSubview(lbl)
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
                if isTianxiang {
                    name.widthAnchor.constraint(equalToConstant: 34).isActive = true
                } else {
                    name.widthAnchor.constraint(equalToConstant: 196).isActive = true
                }

                let barWrap = UIView()
                barWrap.translatesAutoresizingMaskIntoConstraints = false
                let pctLbl = UILabel()
                pctLbl.text = String(format: "%.2f%%", ind.percent)
                pctLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: idx == 0 ? .semibold : .regular)
                pctLbl.textColor = idx == 0 ? .label : .secondaryLabel
                pctLbl.translatesAutoresizingMaskIntoConstraints = false
                barWrap.addSubview(pctLbl)

                if ind.percent > 0.005 {
                    let bar = UIView()
                    bar.backgroundColor = ind.color
                    bar.layer.cornerRadius = 3
                    bar.translatesAutoresizingMaskIntoConstraints = false
                    barWrap.addSubview(bar)

                    let maxRatio: CGFloat = isTianxiang ? 0.72 : 0.44
                    let ratio = max(0.025, CGFloat(ind.percent / maxPct) * maxRatio)
                    NSLayoutConstraint.activate([
                        bar.leadingAnchor.constraint(equalTo: barWrap.leadingAnchor),
                        bar.centerYAnchor.constraint(equalTo: barWrap.centerYAnchor),
                        bar.heightAnchor.constraint(equalToConstant: 16),
                        bar.widthAnchor.constraint(equalTo: barWrap.widthAnchor, multiplier: ratio),

                        pctLbl.leadingAnchor.constraint(equalTo: bar.trailingAnchor, constant: 6),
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
                row.onTap = { [weak self] in
                    self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: item.quote), animated: true)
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
            bStack.translatesAutoresizingMaskIntoConstraints = false
            bondCard.addSubview(bStack)
            pin(bStack, in: bondCard, inset: 14)
            contentStack.addArrangedSubview(bondCard)
        }
    }

    private func buildTianxiangIndustries(from q: FundQuarterHoldings) -> [FundIndustryItem] {
        Self.computeTianxiangIndustries(from: q)
    }

    static func computeTianxiangIndustries(from q: FundQuarterHoldings) -> [FundIndustryItem] {
        var buckets: [String: Double] = [
            "制造": 0, "科技": 0, "资源": 0, "医药": 0, "消费": 0, "金融": 0, "其他": 0,
        ]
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
        let overlay = UIControl(frame: view.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        overlay.alpha = 0
        view.addSubview(overlay)

        let close: () -> Void = { [weak overlay] in
            UIView.animate(withDuration: 0.18, animations: { overlay?.alpha = 0 }) { _ in
                overlay?.removeFromSuperview()
            }
        }
        overlay.addAction(UIAction { _ in close() }, for: .touchUpInside)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(card)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .medium)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addAction(UIAction { _ in close() }, for: .touchUpInside)
        card.addSubview(closeBtn)

        let msg = UILabel()
        let text = "资产分布数据取自季度报告披露的各类资产在资产净值中的占比。由于基金运作过程中可能存在负债，扣除负债后的资产净值小于各类资产的加总，因此比例加总会超过100%"
        msg.numberOfLines = 0
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 5
        msg.attributedText = NSAttributedString(string: text, attributes: [.paragraphStyle: para, .font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.label])
        msg.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(msg)

        let sep = UIView()
        sep.backgroundColor = UIColor.separator.withAlphaComponent(0.25)
        sep.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(sep)

        let okBtn = UIButton(type: .system)
        okBtn.setTitle("知道了", for: .normal)
        okBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        okBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        okBtn.translatesAutoresizingMaskIntoConstraints = false
        okBtn.addAction(UIAction { _ in close() }, for: .touchUpInside)
        card.addSubview(okBtn)

        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            card.widthAnchor.constraint(equalTo: overlay.widthAnchor, constant: -56),

            closeBtn.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            closeBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            closeBtn.widthAnchor.constraint(equalToConstant: 28),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            msg.topAnchor.constraint(equalTo: closeBtn.bottomAnchor, constant: 4),
            msg.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            msg.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),

            sep.topAnchor.constraint(equalTo: msg.bottomAnchor, constant: 20),
            sep.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            okBtn.topAnchor.constraint(equalTo: sep.bottomAnchor),
            okBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            okBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            okBtn.heightAnchor.constraint(equalToConstant: 48),
            okBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        UIView.animate(withDuration: 0.18) { overlay.alpha = 1 }
    }

    private func makeCard() -> UIView {
        let v = UIView(); v.backgroundColor = MarketTheme.cardBackground; v.layer.cornerRadius = 15; return v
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
        selectedTab = sender.tag
        indicatorCenterX?.isActive = false
        let next = indicatorBar.centerXAnchor.constraint(equalTo: sender.centerXAnchor)
        indicatorCenterX = next
        next.isActive = true
        UIView.animate(withDuration: 0.2) { self.view.layoutIfNeeded() }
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
                          let url = URL(string: "https://fundf10.eastmoney.com/jjgg_\(self.bundle.quote.code)_\(n.noticeId).html")
                    else { return }
                    let safari = SFSafariViewController(url: url)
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
        let v = UIView(); v.backgroundColor = MarketTheme.cardBackground; v.layer.cornerRadius = 15; return v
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

        let h1 = UILabel(); h1.text = "现任基金经理"; h1.font = .systemFont(ofSize: 13, weight: .semibold); h1.textColor = .secondaryLabel
        stack.addArrangedSubview(h1)

        let curCard = UIView(); curCard.backgroundColor = MarketTheme.cardBackground; curCard.layer.cornerRadius = 15
        let curStack = UIStackView(); curStack.axis = .vertical; curStack.spacing = 14; curStack.translatesAutoresizingMaskIntoConstraints = false
        for (i, m) in bundle.currentManagers.enumerated() {
            if i > 0 {
                let d = UIView(); d.backgroundColor = .separator; d.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                curStack.addArrangedSubview(d)
            }
            curStack.addArrangedSubview(makeCurrentManagerRow(m))
        }
        curCard.addSubview(curStack)
        NSLayoutConstraint.activate([
            curStack.topAnchor.constraint(equalTo: curCard.topAnchor, constant: 14),
            curStack.leadingAnchor.constraint(equalTo: curCard.leadingAnchor, constant: 14),
            curStack.trailingAnchor.constraint(equalTo: curCard.trailingAnchor, constant: -14),
            curStack.bottomAnchor.constraint(equalTo: curCard.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(curCard)

        let h2 = UILabel(); h2.text = "历任基金经理"; h2.font = .systemFont(ofSize: 13, weight: .semibold); h2.textColor = .secondaryLabel
        stack.addArrangedSubview(h2)

        let histCard = UIView(); histCard.backgroundColor = MarketTheme.cardBackground; histCard.layer.cornerRadius = 15
        let histStack = UIStackView(); histStack.axis = .vertical; histStack.spacing = 16; histStack.translatesAutoresizingMaskIntoConstraints = false
        let mgrMap = Dictionary(uniqueKeysWithValues: bundle.currentManagers.map { ($0.id, $0) })

        for t in bundle.tenureHistory {
            let dot = UIView()
            dot.backgroundColor = t.isCurrent ? MarketTheme.primaryColor : .systemGray3
            dot.layer.cornerRadius = 5
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.widthAnchor.constraint(equalToConstant: 10).isActive = true
            dot.heightAnchor.constraint(equalToConstant: 10).isActive = true

            let rangeLbl = UILabel(); rangeLbl.text = t.rangeText; rangeLbl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
            let subAttr = NSMutableAttributedString(string: "\(t.durationText)，期间基金回报 ", attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel])
            subAttr.append(NSAttributedString(string: MarketTheme.formatPercent(t.periodReturnPct), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold), .foregroundColor: MarketTheme.changeColor(for: t.periodReturnPct)]))
            let subLbl = UILabel(); subLbl.attributedText = subAttr

            let peopleRow = UIStackView(); peopleRow.axis = .horizontal; peopleRow.spacing = 14
            for pid in t.managerIds {
                guard let m = mgrMap[pid] else { continue }
                let chip = UIControl()
                let av = MarketManagerAvatarView(text: m.avatarText, hex: m.avatarColorHex, imageURL: m.avatarURL, size: 32, cornerRadius: 7)
                let nl = UILabel(); nl.text = m.name; nl.font = .systemFont(ofSize: 13.5, weight: .semibold)
                let rs = UIStackView(arrangedSubviews: [av, nl]); rs.axis = .horizontal; rs.alignment = .center; rs.spacing = 6; rs.isUserInteractionEnabled = false; rs.translatesAutoresizingMaskIntoConstraints = false
                chip.addSubview(rs)
                NSLayoutConstraint.activate([rs.topAnchor.constraint(equalTo: chip.topAnchor), rs.leadingAnchor.constraint(equalTo: chip.leadingAnchor), rs.trailingAnchor.constraint(equalTo: chip.trailingAnchor), rs.bottomAnchor.constraint(equalTo: chip.bottomAnchor)])
                chip.addAction(UIAction { [weak self] _ in
                    self?.navigationController?.pushViewController(FundManagerDetailViewController(manager: m), animated: true)
                }, for: .touchUpInside)
                peopleRow.addArrangedSubview(chip)
            }
            peopleRow.addArrangedSubview(UIView())

            let rightCol = UIStackView(arrangedSubviews: [rangeLbl, subLbl, peopleRow])
            rightCol.axis = .vertical; rightCol.spacing = 5
            let row = UIStackView(arrangedSubviews: [dot, rightCol])
            row.axis = .horizontal; row.alignment = .top; row.spacing = 10
            histStack.addArrangedSubview(row)
        }
        histCard.addSubview(histStack)
        NSLayoutConstraint.activate([
            histStack.topAnchor.constraint(equalTo: histCard.topAnchor, constant: 14),
            histStack.leadingAnchor.constraint(equalTo: histCard.leadingAnchor, constant: 14),
            histStack.trailingAnchor.constraint(equalTo: histCard.trailingAnchor, constant: -14),
            histStack.bottomAnchor.constraint(equalTo: histCard.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(histCard)
    }

    private func makeCurrentManagerRow(_ m: FundManagerProfile) -> UIView {
        let ctrl = UIControl()
        let av = MarketManagerAvatarView(text: m.avatarText, hex: m.avatarColorHex, imageURL: m.avatarURL, size: 52, cornerRadius: 10)
        let n = UILabel(); n.text = m.name; n.font = .systemFont(ofSize: 16, weight: .bold)
        let exp = UILabel(); exp.text = "从业\(m.experienceText)，从业年均回报\(m.avgAnnualReturnText)"; exp.font = .systemFont(ofSize: 11.5); exp.textColor = .secondaryLabel

        let tLeft = UILabel(); tLeft.text = "本基金任期\n\(m.currentFundTenureRange)"; tLeft.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold); tLeft.numberOfLines = 2
        let tRight = UILabel(); tRight.text = "任期回报\n\(MarketTheme.formatPercent(m.currentFundReturnPct))"; tRight.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold); tRight.textColor = MarketTheme.changeColor(for: m.currentFundReturnPct); tRight.numberOfLines = 2; tRight.textAlignment = .right
        let bot = UIStackView(arrangedSubviews: [tLeft, UIView(), tRight]); bot.axis = .horizontal

        let col = UIStackView(arrangedSubviews: [n, exp, bot]); col.axis = .vertical; col.spacing = 4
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

        let avatar = MarketManagerAvatarView(text: manager.avatarText, hex: manager.avatarColorHex, imageURL: manager.avatarURL, size: 68, cornerRadius: 34)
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
        nameLbl.translatesAutoresizingMaskIntoConstraints = false
        profileCard.addSubview(nameLbl)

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

            nameLbl.leadingAnchor.constraint(equalTo: avatar.trailingAnchor, constant: 14),
            nameLbl.centerYAnchor.constraint(equalTo: avatar.centerYAnchor, constant: 4),
            nameLbl.trailingAnchor.constraint(lessThanOrEqualTo: profileCard.trailingAnchor, constant: -14),

            pStack.topAnchor.constraint(equalTo: avatar.bottomAnchor, constant: 12),
            pStack.leadingAnchor.constraint(equalTo: profileCard.leadingAnchor, constant: 14),
            pStack.trailingAnchor.constraint(equalTo: profileCard.trailingAnchor, constant: -14),
            pStack.bottomAnchor.constraint(equalTo: profileCard.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(profileWrapper)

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

    private func makeTitle(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 15, weight: .bold); return l }
    private func makeSub(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 11.5); l.textColor = .secondaryLabel; return l }
    private func makeCard() -> UIView { let v = UIView(); v.backgroundColor = MarketTheme.cardBackground; v.layer.cornerRadius = 14; return v }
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

final class FundCompareSelectViewController: UIViewController {
    private let searchBar = UISearchBar()
    private let tabSeg = UISegmentedControl(items: ["自选", "最近浏览"])
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let chipsStack = UIStackView()
    private let countLabel = UILabel()
    private let startButton = UIButton(type: .system)

    private var selectedFunds: [MarketQuote] = []
    private var displayedFunds: [MarketQuote] = []
    private var keyword = ""

    init(preselectedFund: MarketQuote) {
        selectedFunds = [preselectedFund]
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "选择要对比的基金"
        view.backgroundColor = MarketTheme.pageBackground

        searchBar.placeholder = "搜索要对比的基金名称或代码"
        searchBar.searchBarStyle = .minimal
        searchBar.delegate = self
        searchBar.translatesAutoresizingMaskIntoConstraints = false

        tabSeg.selectedSegmentIndex = 1
        tabSeg.addTarget(self, action: #selector(reloadList), for: .valueChanged)
        tabSeg.translatesAutoresizingMaskIntoConstraints = false

        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        // 底部固定栏
        let bottomBar = UIView()
        bottomBar.backgroundColor = MarketTheme.cardBackground
        bottomBar.translatesAutoresizingMaskIntoConstraints = false

        let chipScroll = UIScrollView()
        chipScroll.showsHorizontalScrollIndicator = false
        chipScroll.translatesAutoresizingMaskIntoConstraints = false
        chipScroll.heightAnchor.constraint(equalToConstant: 44).isActive = true

        chipsStack.axis = .horizontal; chipsStack.spacing = 8; chipsStack.translatesAutoresizingMaskIntoConstraints = false
        chipScroll.addSubview(chipsStack)
        NSLayoutConstraint.activate([
            chipsStack.topAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.topAnchor),
            chipsStack.leadingAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.leadingAnchor),
            chipsStack.trailingAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.trailingAnchor),
            chipsStack.bottomAnchor.constraint(equalTo: chipScroll.contentLayoutGuide.bottomAnchor),
            chipsStack.heightAnchor.constraint(equalTo: chipScroll.frameLayoutGuide.heightAnchor),
        ])

        countLabel.font = .systemFont(ofSize: 14.5, weight: .bold)
        let maxLbl = UILabel(); maxLbl.text = "最多选择5只"; maxLbl.font = .systemFont(ofSize: 11.5); maxLbl.textColor = .secondaryLabel
        let leftInfo = UIStackView(arrangedSubviews: [countLabel, maxLbl]); leftInfo.axis = .vertical; leftInfo.spacing = 2

        startButton.setTitle("开始对比", for: .normal)
        startButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        startButton.setTitleColor(.white, for: .normal)
        startButton.backgroundColor = MarketTheme.primaryColor
        startButton.layer.cornerRadius = 21
        startButton.applyContentInsets(UIEdgeInsets(top: 10, left: 28, bottom: 10, right: 28))
        startButton.addTarget(self, action: #selector(startCompareTapped), for: .touchUpInside)

        let actionRow = UIStackView(arrangedSubviews: [leftInfo, UIView(), startButton])
        actionRow.axis = .horizontal; actionRow.alignment = .center

        let botStack = UIStackView(arrangedSubviews: [chipScroll, actionRow])
        botStack.axis = .vertical; botStack.spacing = 10; botStack.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(botStack)

        view.addSubview(searchBar)
        view.addSubview(tabSeg)
        view.addSubview(tableView)
        view.addSubview(bottomBar)

        NSLayoutConstraint.activate([
            searchBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            searchBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            searchBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),

            tabSeg.topAnchor.constraint(equalTo: searchBar.bottomAnchor, constant: 4),
            tabSeg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            tabSeg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            tableView.topAnchor.constraint(equalTo: tabSeg.bottomAnchor, constant: 8),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            botStack.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            botStack.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 14),
            botStack.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -14),
            botStack.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -10),
        ])

        reloadList()
    }

    @objc private func reloadList() {
        let allFunds = MarketService.shared.hotFundsCatalog
        let base: [MarketQuote]
        if !keyword.isEmpty {
            base = allFunds.filter { $0.name.localizedCaseInsensitiveContains(keyword) || $0.code.contains(keyword) }
        } else if tabSeg.selectedSegmentIndex == 0 {
            base = MarketStore.shared.watchlist.filter { $0.kind == .fund }
        } else {
            base = allFunds
        }
        displayedFunds = base
        tableView.reloadData()
        renderBottomBar()
    }

    private func renderBottomBar() {
        chipsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for f in selectedFunds {
            let chip = UIButton(type: .system)
            chip.setTitle("\(f.shortName) ✕", for: .normal)
            chip.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            chip.setTitleColor(.label, for: .normal)
            chip.backgroundColor = MarketTheme.softFill
            chip.layer.cornerRadius = 10
            chip.applyContentInsets(UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10))
            chip.addAction(UIAction { [weak self] _ in
                self?.selectedFunds.removeAll { $0.id == f.id }
                self?.reloadList()
            }, for: .touchUpInside)
            chipsStack.addArrangedSubview(chip)
        }
        countLabel.text = "已选择 \(selectedFunds.count) 只基金"
        let ready = selectedFunds.count >= 2
        startButton.isEnabled = ready
        startButton.alpha = ready ? 1.0 : 0.45
    }

    @objc private func startCompareTapped() {
        guard selectedFunds.count >= 2 else { return }
        navigationController?.pushViewController(FundCompareResultViewController(funds: selectedFunds), animated: true)
    }
}

extension FundCompareSelectViewController: UISearchBarDelegate {
    func searchBar(_: UISearchBar, textDidChange searchText: String) {
        keyword = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        reloadList()
    }
}

extension FundCompareSelectViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int { displayedFunds.count }

    func tableView(_: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        let f = displayedFunds[indexPath.row]
        let checked = selectedFunds.contains { $0.id == f.id }
        cell.imageView?.image = UIImage(systemName: checked ? "checkmark.circle.fill" : "circle")
        cell.imageView?.tintColor = checked ? MarketTheme.primaryColor : .tertiaryLabel
        cell.textLabel?.text = f.name
        cell.textLabel?.font = .systemFont(ofSize: 14.5, weight: .semibold)
        cell.detailTextLabel?.text = "\(f.code) · 偏股/混合"
        cell.detailTextLabel?.textColor = .secondaryLabel
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let f = displayedFunds[indexPath.row]
        if let idx = selectedFunds.firstIndex(where: { $0.id == f.id }) {
            selectedFunds.remove(at: idx)
        } else if selectedFunds.count < 5 {
            selectedFunds.append(f)
        }
        reloadList()
    }
}

final class FundCompareResultViewController: UIViewController {
    private let funds: [MarketQuote]

    init(funds: [MarketQuote]) {
        self.funds = funds
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金 PK 对比"
        view.backgroundColor = MarketTheme.pageBackground

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 15
        card.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(card)

        let bundles = funds.map { MarketService.shared.fundDetailBundle(for: $0) }
        let rows: [(String, [String])] = [
            ("基金名称", funds.map(\.shortName)),
            ("今日估值", funds.map { MarketTheme.formatPercent($0.changePercent) }),
            ("近 1 年", bundles.map { MarketTheme.formatPercent($0.oneYearPct) }),
            ("近 3 年", bundles.map { MarketTheme.formatPercent($0.threeYearPct) }),
            ("基金规模", bundles.map { String(format: "%.1f亿", $0.scaleYi) }),
            ("股票仓位", bundles.map { String(format: "%.1f%%", $0.quarters.first?.assets.first?.percent ?? 0) }),
            ("第一重仓", bundles.map { $0.quarters.first?.stocks.first?.quote.name ?? "--" }),
        ]

        let stack = UIStackView()
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false
        for (rowIdx, (metric, vals)) in rows.enumerated() {
            let r = UIStackView(); r.axis = .horizontal; r.distribution = .fillEqually; r.spacing = 6
            let mLbl = UILabel(); mLbl.text = metric; mLbl.font = .systemFont(ofSize: 12.5); mLbl.textColor = .secondaryLabel
            r.addArrangedSubview(mLbl)
            for v in vals {
                let vl = UILabel()
                vl.text = v
                vl.font = rowIdx == 0 ? .systemFont(ofSize: 13, weight: .bold) : .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
                vl.textAlignment = .center
                vl.textColor = rowIdx == 0 ? MarketTheme.primaryColor : (v.hasPrefix("+") ? MarketTheme.upColor : (v.hasPrefix("-") ? MarketTheme.downColor : .label))
                r.addArrangedSubview(vl)
            }
            stack.addArrangedSubview(r)
        }
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            card.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 12),
            card.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            card.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
    }
}

// MARK: - 二级页 8：交易规则全页（买入规则 / 卖出规则双 Tab + 费率阶梯表）

final class FundRulesFullViewController: UIViewController {
    private let bundle: FundDetailBundle
    private let seg = UISegmentedControl(items: ["买入规则", "卖出规则"])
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

        let noticeBar = UILabel()
        noticeBar.text = "  📢 持有时长少于7天，基金公司将收取1.5%手续费"
        noticeBar.font = .systemFont(ofSize: 12, weight: .medium)
        noticeBar.textColor = .systemOrange
        noticeBar.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.12)
        noticeBar.translatesAutoresizingMaskIntoConstraints = false

        seg.selectedSegmentIndex = 0
        seg.addTarget(self, action: #selector(renderTab), for: .valueChanged)
        seg.translatesAutoresizingMaskIntoConstraints = false

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        view.addSubview(noticeBar)
        view.addSubview(seg)
        view.addSubview(scroll)

        NSLayoutConstraint.activate([
            noticeBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            noticeBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            noticeBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            noticeBar.heightAnchor.constraint(equalToConstant: 34),

            seg.topAnchor.constraint(equalTo: noticeBar.bottomAnchor, constant: 10),
            seg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            seg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        renderTab()
    }

    @objc private func renderTab() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let isBuy = seg.selectedSegmentIndex == 0

        // 流程卡片
        let flowCard = makeCard()
        let fTitle = UILabel(); fTitle.text = isBuy ? "买入流程" : "卖出到银行卡 / 资金账户"; fTitle.font = .systemFont(ofSize: 13.5, weight: .semibold); fTitle.textColor = .secondaryLabel
        let timeline = FundRuleTimelineView(nodes: isBuy
            ? [("T日", "买入提交"), ("T+1", "确认份额"), ("T+1净值更新后", "查看盈亏")]
            : [("今日", "卖出提交"), (bundle.buyConfirmDate, "确认份额"), ("预计T+3~4", "资金到账")])
        let notes = UILabel()
        notes.text = isBuy
            ? "• T日：交易日，普通基金以每天15:00为界限，15:00(不含)之前为T日，15:00(含)之后为T+1日。\n• 撤单：T日交易，当个交易日15:00(不含)前支持撤销交易。\n• T日申请，将按T日基金净值确认份额。确认后下一T日可卖出。"
            : "• T日：交易日，普通基金以每天15:00为界限，15:00(不含)之前为T日，15:00(含)之后为T+1日。\n• 撤单：T日交易，当个交易日15:00(不含)前支持撤销交易。"
        notes.font = .systemFont(ofSize: 12.5)
        notes.textColor = .secondaryLabel
        notes.numberOfLines = 0

        let s1 = UIStackView(arrangedSubviews: [fTitle, timeline, notes])
        s1.axis = .vertical; s1.spacing = 12; s1.translatesAutoresizingMaskIntoConstraints = false
        flowCard.addSubview(s1)
        pin(s1, in: flowCard, inset: 14)
        stack.addArrangedSubview(flowCard)

        // 费率表卡片
        let feeCard = makeCard()
        let feeHead = UILabel(); feeHead.text = isBuy ? "买入费率（前端申购）" : "卖出费率"; feeHead.font = .systemFont(ofSize: 14, weight: .bold)
        let s2 = UIStackView(arrangedSubviews: [feeHead])
        s2.axis = .vertical; s2.spacing = 12

        let rows = isBuy ? bundle.buyFeeRows : bundle.sellFeeRows
        for r in rows {
            let l = UILabel(); l.text = r.condition; l.font = .systemFont(ofSize: 13)
            let rightAttr = NSMutableAttributedString()
            if let orig = r.originalText, orig != r.discountedText {
                rightAttr.append(NSAttributedString(string: "\(orig)  ", attributes: [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .regular),
                    .foregroundColor: UIColor.secondaryLabel,
                    .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                ]))
            }
            rightAttr.append(NSAttributedString(string: r.discountedText, attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold),
                .foregroundColor: isBuy ? UIColor.systemOrange : UIColor.secondaryLabel,
            ]))
            let rl = UILabel(); rl.attributedText = rightAttr; rl.textAlignment = .right
            let row = UIStackView(arrangedSubviews: [l, UIView(), rl]); row.axis = .horizontal
            s2.addArrangedSubview(row)
        }
        if isBuy {
            let formula = UILabel()
            formula.text = "申购计算：\n净申购金额 = 申购金额 / (1 + 申购费率)\n申购费用 = 申购金额 - 净申购金额"
            formula.font = .systemFont(ofSize: 11.5); formula.textColor = .tertiaryLabel; formula.numberOfLines = 0
            s2.addArrangedSubview(formula)
        }
        s2.translatesAutoresizingMaskIntoConstraints = false
        feeCard.addSubview(s2)
        pin(s2, in: feeCard, inset: 14)
        stack.addArrangedSubview(feeCard)
    }

    private func makeCard() -> UIView { let v = UIView(); v.backgroundColor = MarketTheme.cardBackground; v.layer.cornerRadius = 15; return v }
    private func pin(_ sub: UIView, in parent: UIView, inset: CGFloat) {
        NSLayoutConstraint.activate([
            sub.topAnchor.constraint(equalTo: parent.topAnchor, constant: inset),
            sub.leadingAnchor.constraint(equalTo: parent.leadingAnchor, constant: inset),
            sub.trailingAnchor.constraint(equalTo: parent.trailingAnchor, constant: -inset),
            sub.bottomAnchor.constraint(equalTo: parent.bottomAnchor, constant: -inset),
        ])
    }
}
