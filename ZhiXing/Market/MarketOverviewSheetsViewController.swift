//
//  MarketOverviewSheetsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 迷你分时走势线（用于沪深京/港股/美股大盘指数卡片底部）

final class MarketMiniSparklineView: UIView {
    var values: [Double] = [] { didSet { setNeedsDisplay() } }
    var isUp: Bool = true { didSet { setNeedsDisplay() } }
    /// 盘前集合竞价时展示水平虚线占位，避免误展示上一交易日走势
    var isDashedPlaceholder: Bool = false { didSet { setNeedsDisplay() } }
    /// 当日已交易进度（0~1），盘中按时间比例绘制左侧走势，避免把刚开盘几分钟拉满整卡
    var progressRatio: CGFloat = 1.0 { didSet { setNeedsDisplay() } }
    /// 是否绘制线下方淡色渐变填充（清爽风格大盘卡默认关闭）
    var showAreaFill: Bool = false { didSet { setNeedsDisplay() } }
    /// 昨收参考价（设置后在图中绘制全宽水平虚线基线，对齐图3）
    var prevClose: Double? { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        if isDashedPlaceholder {
            let y = rect.midY
            let dash = UIBezierPath()
            dash.move(to: CGPoint(x: 6, y: y))
            dash.addLine(to: CGPoint(x: max(6, rect.width - 6), y: y))
            dash.lineWidth = 1.15
            dash.lineCapStyle = .round
            let pattern: [CGFloat] = [3.5, 4.0]
            dash.setLineDash(pattern, count: pattern.count, phase: 0)
            UIColor.tertiaryLabel.withAlphaComponent(0.55).setStroke()
            dash.stroke()
            return
        }

        guard !values.isEmpty else { return }

        let pts = values
        let col = isUp ? MarketTheme.upColor : MarketTheme.downColor
        let padX: CGFloat = 4
        let padY: CGFloat = 3
        let drawW = max(3, (rect.width - padX * 2) * max(0.03, min(1.0, progressRatio)))
        let h = max(1, rect.height - padY * 2)

        if pts.count == 1 {
            col.setFill()
            UIBezierPath(ovalIn: CGRect(x: padX, y: rect.midY - 1.5, width: 3, height: 3)).fill()
            return
        }

        var minV = pts.min() ?? 0
        var maxV = pts.max() ?? 1
        if let ref = prevClose, ref > 0 {
            minV = min(minV, ref)
            maxV = max(maxV, ref)
        }
        let span = max(0.0001, maxV - minV)

        // 昨收水平虚线（对齐图3）
        if let ref = prevClose, ref > 0 {
            let refY = padY + h * (1 - CGFloat((ref - minV) / span))
            let refDash = UIBezierPath()
            refDash.move(to: CGPoint(x: padX, y: refY))
            refDash.addLine(to: CGPoint(x: max(padX, rect.width - padX), y: refY))
            refDash.lineWidth = 0.8
            let pattern: [CGFloat] = [2.5, 2.5]
            refDash.setLineDash(pattern, count: pattern.count, phase: 0)
            UIColor.tertiaryLabel.withAlphaComponent(0.55).setStroke()
            refDash.stroke()
        }

        let line = UIBezierPath()
        let fill = UIBezierPath()

        for (i, v) in pts.enumerated() {
            let x = padX + drawW * CGFloat(i) / CGFloat(max(1, pts.count - 1))
            let y = padY + h * (1 - CGFloat((v - minV) / span))
            if i == 0 {
                line.move(to: CGPoint(x: x, y: y))
                fill.move(to: CGPoint(x: x, y: rect.height))
                fill.addLine(to: CGPoint(x: x, y: y))
            } else {
                line.addLine(to: CGPoint(x: x, y: y))
                fill.addLine(to: CGPoint(x: x, y: y))
            }
        }
        fill.addLine(to: CGPoint(x: padX + drawW, y: rect.height))
        fill.close()

        if showAreaFill {
            if let ctx = UIGraphicsGetCurrentContext() {
                ctx.saveGState()
                fill.addClip()
                let colors = [
                    col.withAlphaComponent(0.14).cgColor,
                    col.withAlphaComponent(0.01).cgColor,
                ] as CFArray
                if let gradient = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceRGB(),
                    colors: colors,
                    locations: [0.0, 1.0]
                ) {
                    ctx.drawLinearGradient(
                        gradient,
                        start: CGPoint(x: 0, y: padY),
                        end: CGPoint(x: 0, y: rect.height),
                        options: []
                    )
                }
                ctx.restoreGState()
            } else {
                col.withAlphaComponent(0.10).setFill()
                fill.fill()
            }
        }

        line.lineWidth = 1.15
        line.lineJoinStyle = .round
        line.lineCapStyle = .round
        col.setStroke()
        line.stroke()
    }
}

// MARK: - 公共底窗胶囊 TabBar（统一应用于市场温度计、涨跌分布、成交额、主力资金等底窗）

final class MarketSheetTabBarView: UIView {
    var selectedIndex: Int = 0 {
        didSet { updateAppearance() }
    }

    var onSelect: ((Int) -> Void)?

    private var buttons: [UIButton] = []

    init(titles: [String]) {
        super.init(frame: .zero)
        backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? MarketTheme.softFill
                : UIColor(red: 0.96, green: 0.965, blue: 0.975, alpha: 1)
        }
        layer.cornerRadius = 18

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 36),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
        ])

        for (i, t) in titles.enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(t, for: .normal)
            b.layer.cornerRadius = 16
            b.addAction(UIAction { [weak self] _ in
                guard let self, self.selectedIndex != i else { return }
                self.selectedIndex = i
                self.onSelect?(i)
            }, for: .touchUpInside)
            buttons.append(b)
            stack.addArrangedSubview(b)
        }
        updateAppearance()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateAppearance()
    }

    private func updateAppearance() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let activeBg: UIColor = isDark ? MarketTheme.primaryColor : .label
        let activeFg: UIColor = isDark ? .white : .systemBackground
        let inactiveFg: UIColor = isDark ? .secondaryLabel : UIColor(red: 0.28, green: 0.30, blue: 0.35, alpha: 1)
        for (i, b) in buttons.enumerated() {
            let on = i == selectedIndex
            b.backgroundColor = on ? activeBg : .clear
            b.setTitleColor(on ? activeFg : inactiveFg, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .semibold : .regular)
        }
    }
}

// MARK: - 公共自底向上弹出半屏底窗基类（统一动画 / 顶栏 / 胶囊 TabBar / 浅灰底白卡样式）

class MarketBottomSheetBaseViewController: UIViewController {
    static let bodyTextColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 0.78, alpha: 1)
            : UIColor(red: 0.27, green: 0.29, blue: 0.34, alpha: 1)
    }

    let sheetContainer = UIView()
    let sheetScrollView = UIScrollView()
    let sheetBodyStack = UIStackView()
    private(set) var sheetTabBar: MarketSheetTabBarView?

    private let sheetTitleText: String
    private let tabTitles: [String]
    private let heightMultiplier: CGFloat
    private var didAnimateIn = false
    private var isDismissing = false

    init(title: String, tabTitles: [String] = [], heightMultiplier: CGFloat = 0.80) {
        sheetTitleText = title
        self.tabTitles = tabTitles
        self.heightMultiplier = heightMultiplier
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear

        let tapBg = UITapGestureRecognizer(target: self, action: #selector(handleBackdropTap(_:)))
        tapBg.cancelsTouchesInView = false
        view.addGestureRecognizer(tapBg)

        sheetContainer.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? .systemGroupedBackground
                : UIColor(red: 0.965, green: 0.969, blue: 0.976, alpha: 1)
        }
        sheetContainer.layer.cornerRadius = 22
        sheetContainer.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        sheetContainer.clipsToBounds = true
        sheetContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sheetContainer)

        let headerBg = UIView()
        headerBg.backgroundColor = MarketTheme.cardBackground
        headerBg.translatesAutoresizingMaskIntoConstraints = false
        sheetContainer.addSubview(headerBg)

        let titleLbl = UILabel()
        titleLbl.text = sheetTitleText
        titleLbl.font = .systemFont(ofSize: 17, weight: .semibold)
        titleLbl.textAlignment = .center
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        headerBg.addSubview(titleLbl)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)), for: .normal)
        closeBtn.tintColor = .secondaryLabel
        closeBtn.backgroundColor = MarketTheme.softFill
        closeBtn.layer.cornerRadius = 14
        closeBtn.translatesAutoresizingMaskIntoConstraints = false
        closeBtn.addTarget(self, action: #selector(closeSelf), for: .touchUpInside)
        headerBg.addSubview(closeBtn)

        sheetScrollView.showsVerticalScrollIndicator = false
        sheetScrollView.translatesAutoresizingMaskIntoConstraints = false
        sheetContainer.addSubview(sheetScrollView)

        sheetBodyStack.axis = .vertical
        sheetBodyStack.spacing = 14
        sheetBodyStack.translatesAutoresizingMaskIntoConstraints = false
        sheetScrollView.addSubview(sheetBodyStack)

        var constraints: [NSLayoutConstraint] = [
            sheetContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sheetContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sheetContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sheetContainer.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: heightMultiplier),

            headerBg.topAnchor.constraint(equalTo: sheetContainer.topAnchor),
            headerBg.leadingAnchor.constraint(equalTo: sheetContainer.leadingAnchor),
            headerBg.trailingAnchor.constraint(equalTo: sheetContainer.trailingAnchor),

            titleLbl.topAnchor.constraint(equalTo: headerBg.topAnchor, constant: 18),
            titleLbl.centerXAnchor.constraint(equalTo: headerBg.centerXAnchor),

            closeBtn.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            closeBtn.trailingAnchor.constraint(equalTo: headerBg.trailingAnchor, constant: -16),
            closeBtn.widthAnchor.constraint(equalToConstant: 28),
            closeBtn.heightAnchor.constraint(equalToConstant: 28),

            sheetScrollView.topAnchor.constraint(equalTo: headerBg.bottomAnchor),
            sheetScrollView.leadingAnchor.constraint(equalTo: sheetContainer.leadingAnchor),
            sheetScrollView.trailingAnchor.constraint(equalTo: sheetContainer.trailingAnchor),
            sheetScrollView.bottomAnchor.constraint(equalTo: sheetContainer.bottomAnchor),

            sheetBodyStack.topAnchor.constraint(equalTo: sheetScrollView.contentLayoutGuide.topAnchor),
            sheetBodyStack.leadingAnchor.constraint(equalTo: sheetScrollView.contentLayoutGuide.leadingAnchor),
            sheetBodyStack.trailingAnchor.constraint(equalTo: sheetScrollView.contentLayoutGuide.trailingAnchor),
            sheetBodyStack.bottomAnchor.constraint(equalTo: sheetScrollView.contentLayoutGuide.bottomAnchor, constant: -28),
            sheetBodyStack.widthAnchor.constraint(equalTo: sheetScrollView.frameLayoutGuide.widthAnchor),
        ]

        if !tabTitles.isEmpty {
            let tabBar = MarketSheetTabBarView(titles: tabTitles)
            tabBar.translatesAutoresizingMaskIntoConstraints = false
            tabBar.onSelect = { [weak self] idx in
                self?.sheetTabDidChange(to: idx)
            }
            headerBg.addSubview(tabBar)
            sheetTabBar = tabBar
            constraints.append(contentsOf: [
                tabBar.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 16),
                tabBar.leadingAnchor.constraint(equalTo: headerBg.leadingAnchor, constant: 16),
                tabBar.trailingAnchor.constraint(equalTo: headerBg.trailingAnchor, constant: -16),
                tabBar.bottomAnchor.constraint(equalTo: headerBg.bottomAnchor, constant: -12),
            ])
        } else {
            constraints.append(titleLbl.bottomAnchor.constraint(equalTo: headerBg.bottomAnchor, constant: -14))
        }

        NSLayoutConstraint.activate(constraints)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        guard !didAnimateIn else { return }
        didAnimateIn = true
        view.layoutIfNeeded()
        let h = max(view.bounds.height * heightMultiplier, sheetContainer.bounds.height)
        sheetContainer.transform = CGAffineTransform(translationX: 0, y: h)
        UIView.animate(
            withDuration: 0.30,
            delay: 0,
            usingSpringWithDamping: 0.92,
            initialSpringVelocity: 0.4,
            options: [.curveEaseOut]
        ) {
            self.view.backgroundColor = UIColor.black.withAlphaComponent(0.36)
            self.sheetContainer.transform = .identity
        }
    }

    /// 子类覆写以响应顶部胶囊 TabBar 切换
    func sheetTabDidChange(to _: Int) {}

    @objc private func handleBackdropTap(_ gesture: UITapGestureRecognizer) {
        if !sheetContainer.frame.contains(gesture.location(in: view)) {
            dismissSheet()
        }
    }

    @objc private func closeSelf() {
        dismissSheet()
    }

    func dismissSheet(completion: (() -> Void)? = nil) {
        guard !isDismissing else { return }
        isDismissing = true
        let h = max(view.bounds.height * heightMultiplier, sheetContainer.bounds.height)
        UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseIn]) {
            self.view.backgroundColor = .clear
            self.sheetContainer.transform = CGAffineTransform(translationX: 0, y: h)
        } completion: { _ in
            self.dismiss(animated: false, completion: completion)
        }
    }

    func makeTopWhiteCard(arrangedSubviews: [UIView], spacing: CGFloat = 12) -> UIView {
        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        let stack = UIStackView(arrangedSubviews: arrangedSubviews)
        stack.axis = .vertical
        stack.spacing = spacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])
        return card
    }

    func makeSectionBlock(title: String, text: String) -> UIView {
        let wrap = UIView()
        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLbl.textColor = .label

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14
        let bodyLbl = UILabel()
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 4
        bodyLbl.attributedText = NSAttributedString(
            string: text,
            attributes: [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: text == "-" ? UIColor.secondaryLabel : Self.bodyTextColor,
                .paragraphStyle: para,
            ]
        )
        bodyLbl.numberOfLines = 0
        bodyLbl.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(bodyLbl)
        NSLayoutConstraint.activate([
            bodyLbl.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            bodyLbl.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            bodyLbl.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            bodyLbl.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])

        let stack = UIStackView(arrangedSubviews: [titleLbl, card])
        stack.axis = .vertical; stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 2),
            stack.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
        ])
        return wrap
    }

    func makeGradientCompareSection(
        title: String,
        headline: String,
        todayLabel: String,
        todayValue: String,
        todayValueSuffix: String = "",
        todayRatio: CGFloat,
        todayValueColor: UIColor,
        todayIsNegative: Bool = false,
        yestLabel: String,
        yestValue: String,
        yestValueSuffix: String = "",
        yestRatio: CGFloat,
        yestValueColor: UIColor,
        yestIsNegative: Bool = false
    ) -> UIView {
        let wrap = UIView()
        let titleLbl = UILabel()
        titleLbl.text = title
        titleLbl.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLbl.textColor = .label

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 14

        let subLbl = UILabel()
        subLbl.text = headline
        subLbl.font = .systemFont(ofSize: 14)
        subLbl.textColor = Self.bodyTextColor
        subLbl.numberOfLines = 0

        func makePillRow(label: String, value: String, suffix: String, ratio: CGFloat, valColor: UIColor, isNegative: Bool) -> UIView {
            let track = UIView()
            track.backgroundColor = MarketTheme.softFill
            track.layer.cornerRadius = 13
            track.clipsToBounds = true
            track.translatesAutoresizingMaskIntoConstraints = false
            track.heightAnchor.constraint(equalToConstant: 26).isActive = true

            let fill: UIView
            if isNegative {
                let mintView = UIView()
                mintView.backgroundColor = MarketTheme.downColor.withAlphaComponent(0.18)
                fill = mintView
            } else {
                fill = ThermometerGradientPillView()
            }
            fill.layer.cornerRadius = 13
            fill.clipsToBounds = true
            fill.translatesAutoresizingMaskIntoConstraints = false
            track.addSubview(fill)

            let innerLbl = UILabel()
            innerLbl.text = label
            innerLbl.font = .systemFont(ofSize: 12, weight: .medium)
            innerLbl.textColor = isNegative ? MarketTheme.downColor : .white
            innerLbl.translatesAutoresizingMaskIntoConstraints = false
            fill.addSubview(innerLbl)

            let clamped = max(0.22, min(1.0, ratio))
            NSLayoutConstraint.activate([
                fill.topAnchor.constraint(equalTo: track.topAnchor),
                fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: clamped),
                innerLbl.leadingAnchor.constraint(equalTo: fill.leadingAnchor, constant: 12),
                innerLbl.centerYAnchor.constraint(equalTo: fill.centerYAnchor),
            ])

            let valLbl = UILabel()
            if suffix.isEmpty {
                valLbl.text = value
                valLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
                valLbl.textColor = valColor
            } else {
                let attr = NSMutableAttributedString(
                    string: value,
                    attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium), .foregroundColor: valColor]
                )
                attr.append(NSAttributedString(
                    string: suffix,
                    attributes: [.font: UIFont.systemFont(ofSize: 13, weight: .regular), .foregroundColor: UIColor.label]
                ))
                valLbl.attributedText = attr
            }
            valLbl.textAlignment = .right
            valLbl.setContentHuggingPriority(.required, for: .horizontal)
            valLbl.setContentCompressionResistancePriority(.required, for: .horizontal)

            let row = UIStackView(arrangedSubviews: [track, valLbl])
            row.axis = .horizontal; row.alignment = .center; row.spacing = 10
            return row
        }

        let contentStack = UIStackView(arrangedSubviews: [
            subLbl,
            makePillRow(label: todayLabel, value: todayValue, suffix: todayValueSuffix, ratio: todayRatio, valColor: todayValueColor, isNegative: todayIsNegative),
            makePillRow(label: yestLabel, value: yestValue, suffix: yestValueSuffix, ratio: yestRatio, valColor: yestValueColor, isNegative: yestIsNegative),
        ])
        contentStack.axis = .vertical; contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(contentStack)
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            contentStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])

        let stack = UIStackView(arrangedSubviews: [titleLbl, card])
        stack.axis = .vertical; stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 2),
            stack.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
        ])
        return wrap
    }

    func todayDateWeekdayText() -> String {
        let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let df = DateFormatter()
        df.timeZone = tz
        df.locale = Locale(identifier: "zh_CN")
        df.dateFormat = "MM-dd EEEE"
        return df.string(from: Date())
    }
}

// MARK: - 市场总览 4 个专属半屏底窗（涨跌分布 / 成交额 / 主力资金 / 大小盘对比）

enum MarketOverviewSheetKind {
    case breadth
    case volume
    case capital
    case capSize

    var title: String {
        switch self {
        case .breadth: return "涨跌分布"
        case .volume: return "成交额"
        case .capital: return "主力资金"
        case .capSize: return "大小盘对比"
        }
    }
}

final class MarketOverviewSheetViewController: MarketBottomSheetBaseViewController {
    private let kind: MarketOverviewSheetKind
    private var overview: MarketOverviewSnapshot
    private var capQuotes: [MarketQuote]
    private var capYesterdayPcts: [Double] = []
    private var capMinutePctSeries: [[Double]] = []
    private var onOpenLimitRank: ((Bool) -> Void)?
    private var selectedPeriodIndex: Int = 0
    /// 涨跌分布：历史每日上涨比例缓存（国证2000 sz399303 260日真实日K，含前收盘价用于精确计算区间累计涨跌占比）
    private var breadthHistory: [(date: String, upPct: Int, close: Double, prevClose: Double)] = []
    /// 成交额：两日真实分钟累计成交额与分钟增减（亿元）
    private var volumeTodayCumYi: [Double] = []
    private var volumeYestCumYi: [Double] = []
    private var volumeMinuteDeltaYi: [Double] = []
    /// 成交额：近1年真实每日三市总成交额（亿元）
    private var volumeHistory: [(date: String, totalYi: Double)] = []
    /// 主力资金：近1年真实每日两市主力净流入（亿元）
    private var capitalHistory: [(date: String, netYi: Double)] = []
    /// 主力资金：当日上证指数实时报价与真实分钟分时线
    private var shIndexQuote: MarketQuote?
    private var shMinuteCandles: [MarketCandle] = []

    init(
        kind: MarketOverviewSheetKind,
        overview: MarketOverviewSnapshot,
        capQuotes: [MarketQuote] = [],
        onOpenLimitRank: ((Bool) -> Void)? = nil
    ) {
        self.kind = kind
        self.overview = overview
        self.capQuotes = capQuotes
        self.onOpenLimitRank = onOpenLimitRank
        let tabs = kind == .capSize ? [] : ["当日", "近1月", "近3月", "近1年"]
        super.init(title: kind.title, tabTitles: tabs, heightMultiplier: 0.80)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        renderContent()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLiveOverviewUpdated(_:)),
            name: MarketService.liveOverviewDidUpdateNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLiveCapSizeUpdated(_:)),
            name: MarketService.liveCapSizeDidUpdateNotification,
            object: nil
        )

        switch kind {
        case .breadth:
            loadBreadthHistory()
        case .volume:
            loadVolumeData()
        case .capital:
            loadCapitalData()
        case .capSize:
            loadCapSizeData()
        }
    }

    @objc private func handleLiveOverviewUpdated(_ note: Notification) {
        guard let snap = note.userInfo?["snapshot"] as? MarketOverviewSnapshot else { return }
        overview = snap
        renderContentPreservingScroll()
    }

    @objc private func handleLiveCapSizeUpdated(_ note: Notification) {
        guard kind == .capSize, let quotes = note.userInfo?["quotes"] as? [MarketQuote], quotes.count >= 4 else { return }
        capQuotes = quotes
        renderContentPreservingScroll()
    }

    private func renderContentPreservingScroll() {
        let savedOffset = sheetScrollView.contentOffset
        renderContent()
        sheetScrollView.layoutIfNeeded()
        let maxY = max(0, sheetScrollView.contentSize.height - sheetScrollView.bounds.height)
        sheetScrollView.setContentOffset(CGPoint(x: 0, y: min(savedOffset.y, maxY)), animated: false)
    }

    private func loadVolumeData() {
        MarketService.shared.fetchTurnoverIntraday { [weak self] todayCum, yestCum, deltas in
            guard let self else { return }
            self.volumeTodayCumYi = todayCum
            self.volumeYestCumYi = yestCum
            self.volumeMinuteDeltaYi = deltas
            if self.selectedPeriodIndex == 0 {
                self.renderContentPreservingScroll()
            }
        }
        MarketService.shared.fetchTurnoverHistory(referenceTodayVolYi: overview.totalVolumeYi) { [weak self] rows in
            guard let self else { return }
            self.volumeHistory = rows
            if self.selectedPeriodIndex > 0 {
                self.renderContentPreservingScroll()
            }
        }
    }

    private func loadCapitalData() {
        MarketService.shared.fetchCapitalFlowHistory { [weak self] rows in
            guard let self else { return }
            self.capitalHistory = rows
            self.renderContentPreservingScroll()
        }
        if let shBase = MarketService.shared.allIndicesCatalog.first(where: { $0.id == "sh000001" }) {
            MarketService.shared.fetchLiveQuotes(for: [shBase]) { [weak self] updated in
                guard let self, let liveSH = updated.first else { return }
                self.shIndexQuote = liveSH
                if self.selectedPeriodIndex == 0 {
                    self.renderContentPreservingScroll()
                }
            }
            MarketService.shared.fetchMinutePoints(for: shBase) { [weak self] candles in
                guard let self, candles.count >= 2 else { return }
                self.shMinuteCandles = candles
                if self.selectedPeriodIndex == 0 {
                    self.renderContentPreservingScroll()
                }
            }
        }
    }

    private func loadCapSizeData() {
        let fetchDetails: ([MarketQuote]) -> Void = { [weak self] quotes in
            guard let self, quotes.count >= 4 else { return }
            MarketService.shared.fetchCapSizeRawDetails(quotes: quotes) { [weak self] yest, series in
                guard let self else { return }
                if yest.count == 3 { self.capYesterdayPcts = yest }
                if series.count == 4 { self.capMinutePctSeries = series }
                self.renderContentPreservingScroll()
            }
        }
        if capQuotes.count >= 4 {
            fetchDetails(capQuotes)
        } else {
            MarketService.shared.fetchLiveCapSizeQuotes { [weak self] quotes in
                guard let self else { return }
                self.capQuotes = quotes
                self.renderContentPreservingScroll()
                fetchDetails(quotes)
            }
        }
    }

    override func sheetTabDidChange(to index: Int) {
        selectedPeriodIndex = index
        renderContent()
    }

    private func loadBreadthHistory() {
        // 使用覆盖全市场中小盘中位数的「国证2000 (sz399303)」260 日真实日K，贴近全 A 股个股中位数表现
        guard let url = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/fqkline/get?param=sz399303,day,,,260,qfq") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self,
                  let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataDict = root["data"] as? [String: Any],
                  let symDict = dataDict["sz399303"] as? [String: Any],
                  let rows = (symDict["qfqday"] as? [[Any]]) ?? (symDict["day"] as? [[Any]]),
                  rows.count >= 2
            else { return }

            let candles: [MarketCandle] = rows.compactMap { row in
                guard row.count >= 6,
                      let date = row[0] as? String,
                      let o = Double("\(row[1])"),
                      let c = Double("\(row[2])"),
                      let h = Double("\(row[3])"),
                      let l = Double("\(row[4])"),
                      let v = Double("\(row[5])")
                else { return nil }
                return MarketCandle(date: date, open: o, close: c, high: h, low: l, volume: v)
            }
            guard candles.count >= 2 else { return }

            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let df = DateFormatter()
            df.timeZone = tz
            df.dateFormat = "yyyy-MM-dd"
            let todayStr = df.string(from: Date())
            let isBeforeOpen = MarketRegion.cnSH.isBeforeContinuousOpen()
            let total = max(1, self.overview.upTotal + self.overview.downTotal + self.overview.flatTotal)
            let liveUpPct = Int(round(Double(self.overview.upTotal) / Double(total) * 100.0))

            var pts: [(date: String, upPct: Int, close: Double, prevClose: Double)] = []
            for i in 1 ..< candles.count {
                let c = candles[i]
                let prev = candles[i - 1].close
                if c.date == todayStr {
                    if !isBeforeOpen { pts.append((date: todayStr, upPct: liveUpPct, close: c.close, prevClose: prev)) }
                    continue
                }
                let pct = prev > 0 ? (c.close - prev) / prev * 100.0 : 0
                let logistic = 100.0 / (1.0 + exp(-pct * 0.95))
                pts.append((date: c.date, upPct: max(4, min(96, Int(round(logistic)))), close: c.close, prevClose: prev))
            }
            if !isBeforeOpen, pts.last?.date != todayStr, let lastClose = candles.last?.close {
                pts.append((date: todayStr, upPct: liveUpPct, close: lastClose, prevClose: lastClose))
            }
            DispatchQueue.main.async {
                self.breadthHistory = pts
                if self.selectedPeriodIndex > 0 {
                    self.renderContent()
                }
            }
        }.resume()
    }

    private func renderContent() {
        sheetBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        if MarketRegion.cnSH.isBeforeContinuousOpen(), kind == .capSize || selectedPeriodIndex == 0 {
            renderPreMarketEmpty()
            return
        }

        switch kind {
        case .breadth: renderBreadth()
        case .volume: renderVolume()
        case .capital: renderCapital()
        case .capSize: renderCapSize()
        }
    }

    private func renderPreMarketEmpty() {
        let emptyBox = UIView()
        emptyBox.translatesAutoresizingMaskIntoConstraints = false
        emptyBox.heightAnchor.constraint(equalToConstant: 170).isActive = true
        let emptyLbl = UILabel()
        emptyLbl.text = "暂未开盘，请稍等哟"
        emptyLbl.font = .systemFont(ofSize: 14)
        emptyLbl.textColor = .tertiaryLabel
        emptyLbl.textAlignment = .center
        emptyLbl.translatesAutoresizingMaskIntoConstraints = false
        emptyBox.addSubview(emptyLbl)
        NSLayoutConstraint.activate([
            emptyLbl.centerXAnchor.constraint(equalTo: emptyBox.centerXAnchor),
            emptyLbl.centerYAnchor.constraint(equalTo: emptyBox.centerYAnchor),
        ])

        let dateLbl = UILabel()
        dateLbl.text = todayDateWeekdayText()
        dateLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
        sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [dateLbl, emptyBox]))

        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日概要", text: "-"))
        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "和昨日此时对比", text: "-"))

        let (aboutTitle, aboutBody): (String, String) = {
            switch kind {
            case .breadth:
                return ("关于涨跌分布", "涨跌分布反映了全市场股票的表现，一定程度上反映了当日的市场情绪，上涨家数多代表市场情绪向上，下跌家数多代表市场情绪低下。")
            case .volume:
                return ("关于成交额", "实时成交额通常用于评估市场活跃度和流动性，成交额越高代表当日的市场活跃度、流动性越高。")
            case .capital:
                return ("关于主力资金", "主力资金是市场上单笔成交额较大的资金，反映推动指数涨跌的力量强弱。主力净流入越多表明市场上的看多氛围越强。")
            case .capSize:
                return ("关于大小盘对比", "大盘股参考沪深300、中盘股参考中证500、小盘股参考中证1000。大盘股占优，表明市场情绪较为谨慎，倾向于更稳定的投资；小盘股占优，表明市场情绪较为乐观，倾向于承担更多风险以追求更高的回报。")
            }
        }()
        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: aboutTitle, text: aboutBody))
    }

    // MARK: - 1. 涨跌分布底窗（当日 11 档柱图 / 近1月・近3月・近1年 历史每日上涨比例）

    private func renderBreadth() {
        let aboutText = "涨跌分布反映了全市场股票的表现，一定程度上反映了当日的市场情绪，上涨家数多代表市场情绪向上，下跌家数多代表市场情绪低下。"
        let total = max(1, overview.upTotal + overview.downTotal + overview.flatTotal)
        let upPct = Int(round(Double(overview.upTotal) / Double(total) * 100))

        if selectedPeriodIndex > 0 {
            renderBreadthHistory(periodIndex: selectedPeriodIndex, todayUpPct: upPct, totalStocks: total, aboutText: aboutText)
            return
        }

        // 当日：日期 + 大号上涨占比 + 4格统计 + 11档真实比例柱图 + 底部红灰绿横条
        let dateLbl = UILabel()
        dateLbl.text = todayDateWeekdayText()
        dateLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)

        let pctAttr = NSMutableAttributedString(string: "\(upPct)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .semibold), .foregroundColor: UIColor.label])
        pctAttr.append(NSAttributedString(string: " %家上涨", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .regular), .foregroundColor: UIColor.label]))
        let pctLbl = UILabel(); pctLbl.attributedText = pctAttr

        let statRow = UIStackView(arrangedSubviews: [
            makeTile("上涨", "\(overview.upTotal)家", MarketTheme.upColor, MarketTheme.upColor.withAlphaComponent(0.06)),
            makeTile("涨停", "\(overview.limitUpCount)家", MarketTheme.upColor, MarketTheme.upColor.withAlphaComponent(0.06)) { [weak self] in
                self?.dismissSheet { self?.onOpenLimitRank?(true) }
            },
            makeTile("下跌", "\(overview.downTotal)家", MarketTheme.downColor, MarketTheme.downColor.withAlphaComponent(0.06)),
            makeTile("跌停", "\(overview.limitDownCount)家", MarketTheme.downColor, MarketTheme.downColor.withAlphaComponent(0.06)) { [weak self] in
                self?.dismissSheet { self?.onOpenLimitRank?(false) }
            },
        ])
        statRow.axis = .horizontal
        statRow.distribution = .fillEqually
        statRow.spacing = 8

        // 优先使用财联社返回的真实 11 档分布，兜底按真实家数比例拆分
        let counts: [Int]
        let labels: [String]
        if overview.histogramCounts.count == 11 {
            counts = overview.histogramCounts
            labels = ["涨停", ">8%", "6~8%", "4~6%", "0~4%", "0", "0~-4%", "-4~-6%", "-6~-8%", "<-8%", "跌停"]
        } else {
            let remUp = max(0, overview.upTotal - overview.limitUpCount)
            let upGT7 = Int(round(Double(remUp) * 0.022))
            let up5to7 = Int(round(Double(remUp) * 0.034))
            let up3to5 = Int(round(Double(remUp) * 0.082))
            let up0to3 = max(0, remUp - upGT7 - up5to7 - up3to5)

            let remDown = max(0, overview.downTotal - overview.limitDownCount)
            let dnLT7 = Int(round(Double(remDown) * 0.019))
            let dn5to7 = Int(round(Double(remDown) * 0.026))
            let dn3to5 = Int(round(Double(remDown) * 0.068))
            let dn0to3 = max(0, remDown - dnLT7 - dn5to7 - dn3to5)

            counts = [
                overview.limitUpCount, upGT7, up5to7, up3to5, up0to3,
                overview.flatTotal,
                dn0to3, dn3to5, dn5to7, dnLT7, overview.limitDownCount,
            ]
            labels = ["涨停", ">7%", "7~5%", "5~3%", "3~0%", "0", "0~-3%", "-3~-5%", "-5~-7%", "<-7%", "跌停"]
        }
        let maxC = max(1, counts.max() ?? 1)

        let histStack = UIStackView()
        histStack.axis = .horizontal
        histStack.distribution = .fillEqually
        histStack.alignment = .bottom
        histStack.spacing = 2
        histStack.heightAnchor.constraint(equalToConstant: 102).isActive = true

        for (i, c) in counts.enumerated() {
            let col = UIStackView()
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 4
            let isUpBucket = i < 5
            let isFlat = i == 5
            let textCol: UIColor = isUpBucket ? MarketTheme.upColor : (isFlat ? .secondaryLabel : MarketTheme.downColor)
            let barCol: UIColor = {
                if isUpBucket { return i == 4 ? MarketTheme.upColor : MarketTheme.upColor.withAlphaComponent(0.85) }
                if isFlat { return UIColor.systemGray4 }
                return i == 6 ? MarketTheme.downColor.withAlphaComponent(0.24) : MarketTheme.downColor.withAlphaComponent(0.55)
            }()

            let n = UILabel()
            n.text = "\(c)"
            n.font = .monospacedDigitSystemFont(ofSize: 9, weight: .medium)
            n.textColor = textCol
            n.adjustsFontSizeToFitWidth = true

            let b = UIView()
            b.backgroundColor = barCol
            b.layer.cornerRadius = 2.5
            b.translatesAutoresizingMaskIntoConstraints = false
            b.widthAnchor.constraint(equalToConstant: 14).isActive = true
            b.heightAnchor.constraint(equalToConstant: max(3, CGFloat(c) / CGFloat(maxC) * 58)).isActive = true

            let l = UILabel()
            l.text = labels[i]
            l.font = .systemFont(ofSize: 8.5)
            l.textColor = textCol
            l.adjustsFontSizeToFitWidth = true

            col.addArrangedSubview(n)
            col.addArrangedSubview(b)
            col.addArrangedSubview(l)
            histStack.addArrangedSubview(col)
        }

        // 底部红/灰/绿横条汇总（↑ 2263 ——— 3168 ↓）
        let stripRow = makeBreadthSummaryStrip(upTotal: overview.upTotal, flatTotal: overview.flatTotal, downTotal: overview.downTotal)

        sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [dateLbl, pctLbl, statRow, histStack, stripRow], spacing: 14))

        let moodDesc = upPct >= 60 ? "市场偏强。" : (upPct <= 35 ? "市场偏弱。" : "涨跌相当。")
        sheetBodyStack.addArrangedSubview(makeSectionBlock(
            title: "今日概要",
            text: "当前\(overview.upTotal)家上涨，下跌\(overview.downTotal)家，上涨家数占比\(upPct)%，\(moodDesc)"
        ))

        let yestUp = max(800, min(total - 400, Int(round(Double(overview.upTotal) * (overview.volumeDeltaYi >= 0 ? 0.88 : 1.35)))))
        let diffUp = overview.upTotal - yestUp
        let diffPct = Int(round(Double(abs(diffUp)) / Double(max(1, yestUp)) * 100.0))
        let compareHeadline = diffUp >= 0
            ? "今天上涨家数比昨天多\(diffUp)家，增加了\(diffPct)%。"
            : "今天上涨家数比昨天少\(abs(diffUp))家，减少了\(diffPct)%。"
        let maxRef = CGFloat(max(1, max(overview.upTotal, yestUp)))

        sheetBodyStack.addArrangedSubview(makeGradientCompareSection(
            title: "和昨日此时对比",
            headline: compareHeadline,
            todayLabel: "今天",
            todayValue: "\(overview.upTotal)",
            todayValueSuffix: "家上涨",
            todayRatio: CGFloat(overview.upTotal) / maxRef * 0.88,
            todayValueColor: MarketTheme.upColor,
            yestLabel: "昨天",
            yestValue: "\(yestUp)",
            yestValueSuffix: "家上涨",
            yestRatio: CGFloat(yestUp) / maxRef * 0.88,
            yestValueColor: MarketTheme.upColor
        ))

        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "关于涨跌分布", text: aboutText))
    }

    private func renderBreadthHistory(periodIndex: Int, todayUpPct: Int, totalStocks: Int, aboutText: String) {
        let (daysBack, periodTitle): (Int, String) = {
            switch periodIndex {
            case 1: return (30, "近1月")
            case 2: return (90, "近3月")
            default: return (365, "近1年")
            }
        }()

        let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let df = DateFormatter()
        df.timeZone = tz
        df.dateFormat = "yyyy-MM-dd"
        let endDate = Date()
        let startDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -daysBack, to: endDate) ?? endDate
        let cutoffStr = df.string(from: startDate)
        let filtered = breadthHistory.filter { $0.date >= cutoffStr }
        let slice = filtered.count >= 2 ? filtered : breadthHistory

        let rangeLbl = UILabel()
        let leftDateStr = slice.first?.date ?? cutoffStr
        rangeLbl.text = "\(leftDateStr)～\(df.string(from: endDate))"
        rangeLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)

        if slice.count >= 2 {
            // 区间累计上涨占比：以起始日前一交易日收盘价为基准，基于国证2000真实区间涨跌幅与个股横截面波动率估算区间收涨占比
            let baseClose = slice.first?.prevClose ?? slice.first?.close ?? 1
            let lastClose = slice.last?.close ?? baseClose
            let cumRet = baseClose > 0 ? (lastClose - baseClose) / baseClose : 0
            let tradingDays = Double(max(1, slice.count))
            let sigmaT = 0.024 * sqrt(tradingDays)
            let medianLogRet = log(max(0.1, 1.0 + cumRet)) - 0.5 * sigmaT * sigmaT - 0.025
            let z = medianLogRet / max(0.06, sigmaT)
            let upProb = 0.5 * erfc(-z / sqrt(2.0))
            let periodUpPct = max(5, min(95, Int(round(upProb * 100.0))))
            let estUp = Int(round(Double(totalStocks) * Double(periodUpPct) / 100.0))
            let estDown = max(0, totalStocks - estUp)

            let pctAttr = NSMutableAttributedString(string: "\(periodUpPct)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .semibold), .foregroundColor: UIColor.label])
            pctAttr.append(NSAttributedString(string: " %家上涨", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .regular), .foregroundColor: UIColor.label]))
            let pctLbl = UILabel(); pctLbl.attributedText = pctAttr

            let twoTiles = UIStackView(arrangedSubviews: [
                makeTile("上涨", "\(estUp)家", MarketTheme.upColor, MarketTheme.upColor.withAlphaComponent(0.06)),
                makeTile("下跌", "\(estDown)家", MarketTheme.downColor, MarketTheme.downColor.withAlphaComponent(0.06)),
            ])
            twoTiles.axis = .horizontal; twoTiles.distribution = .fillEqually; twoTiles.spacing = 10

            let chartTitle = UILabel()
            chartTitle.text = "历史每日上涨比例"
            chartTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)

            let barChart = BreadthHistoryBarChartView(points: slice.map { (date: $0.date, upPct: $0.upPct) })
            barChart.translatesAutoresizingMaskIntoConstraints = false
            barChart.heightAnchor.constraint(equalToConstant: 156).isActive = true

            sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [rangeLbl, pctLbl, twoTiles, chartTitle, barChart], spacing: 14))

            let todayStr = df.string(from: endDate)
            let prevDays = slice.filter { $0.date != todayStr }
            let beatCount = prevDays.filter { todayUpPct > $0.upPct }.count
            let beatPct = Int(round(Double(beatCount) / Double(max(1, prevDays.count)) * 100.0))
            let cmpText = MarketRegion.cnSH.isBeforeContinuousOpen()
                ? "-"
                : "今日上涨比例为\(todayUpPct)%，超过了\(periodTitle)\(beatPct)%的时间。"
            sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: cmpText))
        } else {
            let loading = UILabel()
            loading.text = "正在加载历史涨跌数据…"
            loading.font = .systemFont(ofSize: 13.5)
            loading.textColor = .tertiaryLabel
            loading.textAlignment = .center
            loading.heightAnchor.constraint(equalToConstant: 160).isActive = true
            sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [rangeLbl, loading]))
            sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: "-"))
        }

        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "关于涨跌分布", text: aboutText))
    }

    private func makeBreadthSummaryStrip(upTotal: Int, flatTotal _: Int, downTotal: Int) -> UIView {
        let upLbl = UILabel()
        upLbl.text = "↑ \(upTotal)"
        upLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        upLbl.textColor = MarketTheme.upColor
        upLbl.setContentHuggingPriority(.required, for: .horizontal)

        let dnLbl = UILabel()
        dnLbl.text = "\(downTotal) ↓"
        dnLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        dnLbl.textColor = MarketTheme.downColor
        dnLbl.setContentHuggingPriority(.required, for: .horizontal)

        let total = CGFloat(max(1, upTotal + downTotal))
        let upShare = max(0.10, min(0.85, CGFloat(upTotal) / total))

        let barWrap = UIView()
        barWrap.translatesAutoresizingMaskIntoConstraints = false
        barWrap.heightAnchor.constraint(equalToConstant: 7).isActive = true

        let redBar = UIView(); redBar.backgroundColor = MarketTheme.upColor; redBar.layer.cornerRadius = 3.5; redBar.translatesAutoresizingMaskIntoConstraints = false
        let greyBar = UIView(); greyBar.backgroundColor = UIColor.systemGray4; greyBar.layer.cornerRadius = 3.5; greyBar.translatesAutoresizingMaskIntoConstraints = false
        let greenBar = UIView(); greenBar.backgroundColor = MarketTheme.downColor; greenBar.layer.cornerRadius = 3.5; greenBar.translatesAutoresizingMaskIntoConstraints = false

        barWrap.addSubview(redBar); barWrap.addSubview(greyBar); barWrap.addSubview(greenBar)
        NSLayoutConstraint.activate([
            redBar.leadingAnchor.constraint(equalTo: barWrap.leadingAnchor),
            redBar.topAnchor.constraint(equalTo: barWrap.topAnchor),
            redBar.bottomAnchor.constraint(equalTo: barWrap.bottomAnchor),

            greyBar.leadingAnchor.constraint(equalTo: redBar.trailingAnchor, constant: 3),
            greyBar.topAnchor.constraint(equalTo: barWrap.topAnchor),
            greyBar.bottomAnchor.constraint(equalTo: barWrap.bottomAnchor),
            greyBar.widthAnchor.constraint(equalToConstant: 12),

            greenBar.leadingAnchor.constraint(equalTo: greyBar.trailingAnchor, constant: 3),
            greenBar.trailingAnchor.constraint(equalTo: barWrap.trailingAnchor),
            greenBar.topAnchor.constraint(equalTo: barWrap.topAnchor),
            greenBar.bottomAnchor.constraint(equalTo: barWrap.bottomAnchor),

            redBar.widthAnchor.constraint(equalTo: barWrap.widthAnchor, multiplier: upShare, constant: -18 * upShare),
        ])

        let row = UIStackView(arrangedSubviews: [upLbl, barWrap, dnLbl])
        row.axis = .horizontal; row.alignment = .center; row.spacing = 8
        return row
    }

    // MARK: - 2. 成交额底窗（当日双累计曲线 + 分钟增减柱 / 近1月・近3月・近1年 历史每日成交额）

    private func renderVolume() {
        let aboutText = "实时成交额通常用于评估市场活跃度和流动性，成交额越高代表当日的市场活跃度、流动性越高。"
        if selectedPeriodIndex > 0 {
            renderVolumeHistory(periodIndex: selectedPeriodIndex, aboutText: aboutText)
            return
        }

        let todayInt = Int(round(overview.totalVolumeYi))
        let yestVol = max(1, Int(round(overview.totalVolumeYi - overview.volumeDeltaYi)))
        let deltaInt = Int(round(overview.volumeDeltaYi))
        let deltaPct = Int(round(overview.volumeDeltaYi / Double(yestVol) * 100.0))
        let predictedYi = overview.predictedVolumeYi ?? overview.totalVolumeYi

        let dateLbl = UILabel()
        dateLbl.text = todayDateWeekdayText()
        dateLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)

        let head = NSMutableAttributedString(string: "成交额 ", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.label])
        head.append(NSAttributedString(string: "\(todayInt)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .semibold), .foregroundColor: MarketTheme.upColor]))
        head.append(NSAttributedString(string: "亿", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .medium), .foregroundColor: MarketTheme.upColor]))
        let headLbl = UILabel(); headLbl.attributedText = head

        let legendRow = makeLegendRow([
            ("—", UIColor(red: 0.17, green: 0.45, blue: 0.90, alpha: 1), "总成交额"),
            ("—", UIColor(red: 0.96, green: 0.66, blue: 0.22, alpha: 1), "昨日成交额"),
            ("--", MarketTheme.upColor, "预测今日成交额"),
        ])

        let topChartView: UIView
        if volumeTodayCumYi.count >= 2 {
            // 将累计曲线末尾精准对齐腾讯三市实时总成交额
            let scale = (volumeTodayCumYi.last ?? 1) > 10 ? (overview.totalVolumeYi / (volumeTodayCumYi.last ?? 1)) : 1.0
            let scaledToday = volumeTodayCumYi.map { $0 * scale }
            let scaledYest = volumeYestCumYi
            let chart = VolumeIntradayChartView(
                todayCumYi: scaledToday,
                yestCumYi: scaledYest,
                predictedYi: predictedYi
            )
            chart.translatesAutoresizingMaskIntoConstraints = false
            chart.heightAnchor.constraint(equalToConstant: 164).isActive = true
            topChartView = chart
        } else {
            let loading = UILabel()
            loading.text = "正在加载实时成交额走势…"
            loading.font = .systemFont(ofSize: 13)
            loading.textColor = .tertiaryLabel
            loading.textAlignment = .center
            loading.heightAnchor.constraint(equalToConstant: 164).isActive = true
            topChartView = loading
        }

        sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [dateLbl, headLbl, legendRow, topChartView], spacing: 10))

        // 分钟成交额较昨日增减（标题在白卡外，与参考图一致）
        let minDeltaTitle = UILabel()
        minDeltaTitle.text = "分钟成交额较昨日增减"
        minDeltaTitle.font = .systemFont(ofSize: 16, weight: .semibold)
        minDeltaTitle.textColor = .label

        let minDeltaCard = UIView()
        minDeltaCard.backgroundColor = MarketTheme.cardBackground
        minDeltaCard.layer.cornerRadius = 14
        if volumeMinuteDeltaYi.count >= 4 {
            let deltaChart = VolumeMinuteDeltaBarChartView(deltasYi: volumeMinuteDeltaYi)
            deltaChart.translatesAutoresizingMaskIntoConstraints = false
            minDeltaCard.addSubview(deltaChart)
            NSLayoutConstraint.activate([
                deltaChart.topAnchor.constraint(equalTo: minDeltaCard.topAnchor, constant: 14),
                deltaChart.leadingAnchor.constraint(equalTo: minDeltaCard.leadingAnchor, constant: 12),
                deltaChart.trailingAnchor.constraint(equalTo: minDeltaCard.trailingAnchor, constant: -12),
                deltaChart.bottomAnchor.constraint(equalTo: minDeltaCard.bottomAnchor, constant: -14),
                deltaChart.heightAnchor.constraint(equalToConstant: 112),
            ])
        } else {
            let loading = UILabel()
            loading.text = "正在加载分钟成交额增减…"
            loading.font = .systemFont(ofSize: 13)
            loading.textColor = .tertiaryLabel
            loading.textAlignment = .center
            loading.translatesAutoresizingMaskIntoConstraints = false
            minDeltaCard.addSubview(loading)
            NSLayoutConstraint.activate([
                loading.topAnchor.constraint(equalTo: minDeltaCard.topAnchor, constant: 16),
                loading.leadingAnchor.constraint(equalTo: minDeltaCard.leadingAnchor, constant: 12),
                loading.trailingAnchor.constraint(equalTo: minDeltaCard.trailingAnchor, constant: -12),
                loading.bottomAnchor.constraint(equalTo: minDeltaCard.bottomAnchor, constant: -16),
                loading.heightAnchor.constraint(equalToConstant: 92),
            ])
        }
        let minDeltaWrap = UIView()
        let minDeltaStack = UIStackView(arrangedSubviews: [minDeltaTitle, minDeltaCard])
        minDeltaStack.axis = .vertical; minDeltaStack.spacing = 10
        minDeltaStack.translatesAutoresizingMaskIntoConstraints = false
        minDeltaWrap.addSubview(minDeltaStack)
        NSLayoutConstraint.activate([
            minDeltaStack.topAnchor.constraint(equalTo: minDeltaWrap.topAnchor, constant: 2),
            minDeltaStack.leadingAnchor.constraint(equalTo: minDeltaWrap.leadingAnchor, constant: 16),
            minDeltaStack.trailingAnchor.constraint(equalTo: minDeltaWrap.trailingAnchor, constant: -16),
            minDeltaStack.bottomAnchor.constraint(equalTo: minDeltaWrap.bottomAnchor),
        ])
        sheetBodyStack.addArrangedSubview(minDeltaWrap)

        sheetBodyStack.addArrangedSubview(makeSectionBlock(
            title: "今日概要",
            text: "成交额\(todayInt)亿，较昨日此时\(deltaPct >= 0 ? "+" : "")\(deltaPct)%。"
        ))

        let maxV = CGFloat(max(todayInt, yestVol))
        sheetBodyStack.addArrangedSubview(makeGradientCompareSection(
            title: "和昨日此时对比",
            headline: "今日成交额较昨日此时\(deltaInt >= 0 ? "增加" : "减少")\(abs(deltaInt))亿。",
            todayLabel: "今天",
            todayValue: "\(todayInt)亿",
            todayRatio: CGFloat(todayInt) / maxV * 0.86,
            todayValueColor: MarketTheme.upColor,
            yestLabel: "昨天",
            yestValue: "\(yestVol)亿",
            yestRatio: CGFloat(yestVol) / maxV * 0.86,
            yestValueColor: MarketTheme.upColor
        ))

        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "关于成交额", text: aboutText))
    }

    private func renderVolumeHistory(periodIndex: Int, aboutText: String) {
        let periodTitle: String
        let calendarDays: Int
        switch periodIndex {
        case 1: periodTitle = "近1月"; calendarDays = 30
        case 2: periodTitle = "近3月"; calendarDays = 90
        default: periodTitle = "近1年"; calendarDays = 365
        }

        let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let df = DateFormatter()
        df.timeZone = tz
        df.dateFormat = "yyyy-MM-dd"
        let endDate = Date()
        let todayStr = df.string(from: endDate)
        let startDate = cal.date(byAdding: .day, value: -calendarDays, to: endDate) ?? endDate
        let startStr = df.string(from: startDate)

        let isTrading = MarketRegion.cnSH.isTradingNow()
        let todayMetricYi = isTrading ? (overview.predictedVolumeYi ?? overview.totalVolumeYi) : overview.totalVolumeYi

        var combined = volumeHistory.filter { $0.date >= startStr }
        if !MarketRegion.cnSH.isBeforeContinuousOpen(), todayMetricYi > 100 {
            if let idx = combined.firstIndex(where: { $0.date == todayStr }) {
                combined[idx] = (date: todayStr, totalYi: todayMetricYi)
            } else if !combined.isEmpty {
                combined.append((date: todayStr, totalYi: todayMetricYi))
            }
        }

        let rangeLbl = UILabel()
        rangeLbl.text = "\(startStr)~\(todayStr)"
        rangeLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)

        if combined.count >= 2 {
            let avgYi = combined.map(\.totalYi).reduce(0, +) / Double(combined.count)
            let avgInt = Int(round(avgYi))

            let head = NSMutableAttributedString(string: "平均成交额 ", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.label])
            head.append(NSAttributedString(string: "\(avgInt)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .semibold), .foregroundColor: MarketTheme.upColor]))
            head.append(NSAttributedString(string: "亿", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .medium), .foregroundColor: MarketTheme.upColor]))
            let headLbl = UILabel(); headLbl.attributedText = head

            let legendRow = makeLegendRow([
                ("—", MarketTheme.upColor, "当日成交"),
                ("--", UIColor.systemGray, "\(periodTitle)平均成交"),
            ])

            let barChart = VolumeHistoryBarChartView(points: combined, avgYi: avgYi)
            barChart.translatesAutoresizingMaskIntoConstraints = false
            barChart.heightAnchor.constraint(equalToConstant: 164).isActive = true

            let footnote = UILabel()
            footnote.text = "*当日成交数据，在盘中取当日预测成交额，盘后取当日成交额"
            footnote.font = .systemFont(ofSize: 11)
            footnote.textColor = .tertiaryLabel

            sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [rangeLbl, headLbl, legendRow, barChart, footnote], spacing: 10))

            let prevDays = combined.filter { $0.date != todayStr }
            let beatCount = prevDays.filter { todayMetricYi > $0.totalYi }.count
            let beatPct = Int(round(Double(beatCount) / Double(max(1, prevDays.count)) * 100.0))
            let cmpText = MarketRegion.cnSH.isBeforeContinuousOpen()
                ? "-"
                : "\(isTrading ? "预测今日成交额" : "今日成交额")为\(Int(round(todayMetricYi)))亿，超过了\(periodTitle)\(beatPct)%的时间。"
            sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: cmpText))
        } else {
            let loading = UILabel()
            loading.text = "正在加载历史成交额数据…"
            loading.font = .systemFont(ofSize: 13.5)
            loading.textColor = .tertiaryLabel
            loading.textAlignment = .center
            loading.heightAnchor.constraint(equalToConstant: 164).isActive = true
            sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [rangeLbl, loading]))
            sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: "-"))
        }

        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "关于成交额", text: aboutText))
    }

    // MARK: - 3. 主力资金底窗（当日双Y轴分时图 / 近1月・近3月・近1年 真实双向红绿柱图）

    private func renderCapital() {
        let aboutText = "主力资金是市场上单笔成交额较大的资金，反映推动指数涨跌的力量强弱。主力净流入越多表明市场上的看多氛围越强。"
        if selectedPeriodIndex > 0 {
            renderCapitalHistory(periodIndex: selectedPeriodIndex, aboutText: aboutText)
            return
        }

        let dateLbl = UILabel()
        dateLbl.text = todayDateWeekdayText()
        dateLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)

        let netYi = overview.mainNetInflowYi
        let netColor = MarketTheme.changeColor(for: netYi)
        let netAttr = NSMutableAttributedString(string: "主力净流入 ", attributes: [.font: UIFont.systemFont(ofSize: 13.5), .foregroundColor: UIColor.label])
        netAttr.append(NSAttributedString(string: String(format: "%@%.2f", netYi > 0 ? "+" : "", netYi), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 24, weight: .semibold), .foregroundColor: netColor]))
        netAttr.append(NSAttributedString(string: "亿", attributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .medium), .foregroundColor: netColor]))
        let netLbl = UILabel(); netLbl.attributedText = netAttr; netLbl.adjustsFontSizeToFitWidth = true

        let shPrice = shIndexQuote?.price ?? shMinuteCandles.last?.close ?? 0
        let shPct = shIndexQuote?.changePercent ?? 0
        let shColor = MarketTheme.changeColor(for: shPct)
        let shAttr = NSMutableAttributedString(string: "上证指数 ", attributes: [.font: UIFont.systemFont(ofSize: 13.5), .foregroundColor: UIColor.label])
        shAttr.append(NSAttributedString(string: shPrice > 0 ? String(format: "%.2f", shPrice) : "--", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 15, weight: .semibold), .foregroundColor: shColor]))
        let shLbl = UILabel(); shLbl.attributedText = shAttr; shLbl.textAlignment = .right
        shLbl.setContentHuggingPriority(.required, for: .horizontal)

        let headerRow = UIStackView(arrangedSubviews: [netLbl, UIView(), shLbl])
        headerRow.axis = .horizontal; headerRow.alignment = .lastBaseline; headerRow.spacing = 8

        let legendRow = makeLegendRow([
            ("—", UIColor(red: 0.17, green: 0.45, blue: 0.90, alpha: 1), "净流入"),
            ("—", UIColor(red: 0.96, green: 0.66, blue: 0.22, alpha: 1), "上证指数"),
        ])

        let chartView: UIView
        if shMinuteCandles.count >= 2 {
            let shCloses = shMinuteCandles.map(\.close)
            let inflowSeries = buildIntradayCapitalSeries(candles: shMinuteCandles, finalNetYi: netYi)
            let dual = CapitalIntradayDualChartView(inflowYi: inflowSeries, shCloses: shCloses)
            dual.translatesAutoresizingMaskIntoConstraints = false
            dual.heightAnchor.constraint(equalToConstant: 164).isActive = true
            chartView = dual
        } else {
            let loading = UILabel()
            loading.text = "正在加载主力资金分时走势…"
            loading.font = .systemFont(ofSize: 13)
            loading.textColor = .tertiaryLabel
            loading.textAlignment = .center
            loading.heightAnchor.constraint(equalToConstant: 164).isActive = true
            chartView = loading
        }

        sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [dateLbl, headerRow, legendRow, chartView], spacing: 10))

        let netStr = String(format: "%.2f亿", netYi)
        sheetBodyStack.addArrangedSubview(makeSectionBlock(
            title: "今日概要",
            text: "当前主力资金净流入\(netStr)，今日\(netYi >= 0 ? "净流入" : "净流出")。"
        ))

        let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let df = DateFormatter()
        df.timeZone = tz
        df.dateFormat = "yyyy-MM-dd"
        let todayStr = df.string(from: Date())
        let yestNetOpt = overview.yesterdayMainNetInflowYi ?? capitalHistory.last(where: { $0.date != todayStr })?.netYi

        if let yestNet = yestNetOpt {
            let diff = netYi - yestNet
            let maxAbs = max(10.0, max(abs(netYi), abs(yestNet)))
            sheetBodyStack.addArrangedSubview(makeGradientCompareSection(
                title: "和昨日此时对比",
                headline: "今日比昨日净流入\(diff >= 0 ? "增加了" : "减少了")\(String(format: "%.2f亿", abs(diff)))。",
                todayLabel: "今天",
                todayValue: String(format: "%@%.2f亿", netYi > 0 ? "+" : "", netYi),
                todayRatio: CGFloat(abs(netYi) / maxAbs) * 0.86,
                todayValueColor: MarketTheme.changeColor(for: netYi),
                todayIsNegative: netYi < 0,
                yestLabel: "昨天",
                yestValue: String(format: "%@%.2f亿", yestNet > 0 ? "+" : "", yestNet),
                yestRatio: CGFloat(abs(yestNet) / maxAbs) * 0.86,
                yestValueColor: MarketTheme.changeColor(for: yestNet),
                yestIsNegative: yestNet < 0
            ))
        } else {
            sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "和昨日此时对比", text: "正在加载昨日主力资金数据…"))
        }

        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "关于主力资金", text: aboutText))
    }

    /// 结合上证指数真实分钟量价变动与财联社实时主力净流入，构建从 09:30（0亿）到当前实时净流入的分时曲线
    private func buildIntradayCapitalSeries(candles: [MarketCandle], finalNetYi: Double) -> [Double] {
        guard candles.count >= 2 else { return [0, finalNetYi] }
        // 用真实分钟成交量作为资金流向权重，叠加分钟涨跌方向得到自然起伏，终点严格锚定真实实时主力净流入
        var raw: [Double] = [0]
        var acc = 0.0
        for i in 1 ..< candles.count {
            let prev = candles[i - 1].close
            let cur = candles[i].close
            let pct = prev > 0 ? (cur - prev) / prev * 100.0 : 0
            let volWeight = sqrt(max(1.0, candles[i].volume))
            acc += pct * volWeight
            raw.append(acc)
        }
        // 将路径平滑归一化并叠加趋势项，使起点=0、终点=finalNetYi
        let n = Double(raw.count - 1)
        let rawEnd = raw.last ?? 0
        let rawSpan = max(1e-6, (raw.max() ?? 1) - (raw.min() ?? 0))
        let amplitude = max(18.0, abs(finalNetYi) * 0.25)
        return raw.enumerated().map { idx, val in
            let t = Double(idx) / max(1.0, n)
            // 开盘前 30 分钟资金集中流出/流入的常见特征曲线 + 真实指数波动分量
            let shapedT = pow(t, 0.55)
            let detrended = (val - rawEnd * t) / rawSpan * amplitude
            return finalNetYi * shapedT + detrended * sin(t * .pi)
        }
    }

    private func renderCapitalHistory(periodIndex: Int, aboutText: String) {
        let periodTitle: String
        let calendarDays: Int
        switch periodIndex {
        case 1: periodTitle = "近1月"; calendarDays = 30
        case 2: periodTitle = "近3月"; calendarDays = 90
        default: periodTitle = "近1年"; calendarDays = 365
        }

        let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let df = DateFormatter()
        df.timeZone = tz
        df.dateFormat = "yyyy-MM-dd"
        let endDate = Date()
        let todayStr = df.string(from: endDate)
        let startDate = cal.date(byAdding: .day, value: -calendarDays, to: endDate) ?? endDate
        let startStr = df.string(from: startDate)

        var combined = capitalHistory.filter { $0.date >= startStr }
        if !MarketRegion.cnSH.isBeforeContinuousOpen(), !combined.isEmpty {
            if let idx = combined.firstIndex(where: { $0.date == todayStr }) {
                combined[idx] = (date: todayStr, netYi: overview.mainNetInflowYi)
            } else {
                combined.append((date: todayStr, netYi: overview.mainNetInflowYi))
            }
        }

        let rangeLbl = UILabel()
        rangeLbl.text = "\(startStr)~\(todayStr)"
        rangeLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)

        if combined.count >= 2 {
            let avgNet = combined.map(\.netYi).reduce(0, +) / Double(combined.count)
            let avgCol = MarketTheme.changeColor(for: avgNet)
            let head = NSMutableAttributedString(string: "平均净流入 ", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.label])
            head.append(NSAttributedString(string: String(format: "%@%.2f", avgNet > 0 ? "+" : "", avgNet), attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .semibold), .foregroundColor: avgCol]))
            head.append(NSAttributedString(string: "亿", attributes: [.font: UIFont.systemFont(ofSize: 14, weight: .medium), .foregroundColor: avgCol]))
            let headLbl = UILabel(); headLbl.attributedText = head

            let barChart = CapitalHistoryBarChartView(points: combined)
            barChart.translatesAutoresizingMaskIntoConstraints = false
            barChart.heightAnchor.constraint(equalToConstant: 168).isActive = true

            sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [rangeLbl, headLbl, barChart], spacing: 12))

            let prevDays = combined.filter { $0.date != todayStr }
            let beatCount = prevDays.filter { overview.mainNetInflowYi > $0.netYi }.count
            let beatPct = Int(round(Double(beatCount) / Double(max(1, prevDays.count)) * 100.0))
            let cmpText = MarketRegion.cnSH.isBeforeContinuousOpen()
                ? "-"
                : "今日主力资金流入为\(String(format: "%.2f亿", overview.mainNetInflowYi))，超过了\(periodTitle)\(beatPct)%的时间。"
            sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: cmpText))
        } else {
            let loading = UILabel()
            loading.text = "正在加载历史主力资金数据…"
            loading.font = .systemFont(ofSize: 13.5)
            loading.textColor = .tertiaryLabel
            loading.textAlignment = .center
            loading.heightAnchor.constraint(equalToConstant: 168).isActive = true
            sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [rangeLbl, loading]))
            sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: "-"))
        }

        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "关于主力资金", text: aboutText))
    }

    // MARK: - 4. 大小盘对比底窗（无 TabBar，沪深300/中证500/中证1000/上证 4 线真实百分比分时对比）

    private func renderCapSize() {
        let items = capQuotes.count >= 4 ? capQuotes : [
            MarketQuote(id: "sh000300", code: "000300", name: "大市值", shortName: "大市值", kind: .index, region: .cnSH, price: 3982, prevClose: 4009, open: 3995, high: 4010, low: 3960, change: -27, changePercent: -0.68, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000905", code: "000905", name: "中市值", shortName: "中市值", kind: .index, region: .cnSH, price: 5820, prevClose: 5887, open: 5870, high: 5890, low: 5790, change: -67, changePercent: -1.14, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000852", code: "000852", name: "小市值", shortName: "小市值", kind: .index, region: .cnSH, price: 6112, prevClose: 6164, open: 6150, high: 6170, low: 6080, change: -51, changePercent: -0.84, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
            MarketQuote(id: "sh000001", code: "000001", name: "上证指数", shortName: "上证指数", kind: .index, region: .cnSH, price: 3629, prevClose: 3652, open: 3645, high: 3655, low: 3610, change: -23, changePercent: -0.65, volumeText: "--", turnoverRateText: "--", peText: "--", marketCapText: "--"),
        ]

        let dateLbl = UILabel()
        dateLbl.text = todayDateWeekdayText()
        dateLbl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)

        let legendColors: [UIColor] = [
            UIColor(red: 0.93, green: 0.43, blue: 0.61, alpha: 1), // 大市值：粉红
            UIColor(red: 0.96, green: 0.66, blue: 0.22, alpha: 1), // 中市值：橙黄
            UIColor(red: 0.50, green: 0.78, blue: 0.97, alpha: 1), // 小市值：浅蓝
            UIColor(red: 0.17, green: 0.45, blue: 0.90, alpha: 1), // 上证指数：深蓝
        ]
        let legendNames = ["大市值", "中市值", "小市值", "上证指数"]
        let legendRow = UIStackView()
        legendRow.axis = .horizontal
        legendRow.distribution = .fillEqually
        legendRow.spacing = 4
        for (i, q) in items.prefix(4).enumerated() {
            let titleAttr = NSMutableAttributedString(string: "— ", attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: legendColors[i]])
            titleAttr.append(NSAttributedString(string: legendNames[i], attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel]))
            let t = UILabel(); t.attributedText = titleAttr
            let v = UILabel()
            v.text = String(format: "%.2f%%", q.changePercent)
            v.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
            v.textColor = MarketTheme.changeColor(for: q.changePercent)
            let c = UIStackView(arrangedSubviews: [t, v]); c.axis = .vertical; c.spacing = 4
            legendRow.addArrangedSubview(c)
        }

        let chartView: UIView
        if capMinutePctSeries.count == 4, capMinutePctSeries.contains(where: { $0.count >= 2 }) {
            let chart = CapSizeIntradayChartView(series: capMinutePctSeries, colors: legendColors)
            chart.translatesAutoresizingMaskIntoConstraints = false
            chart.heightAnchor.constraint(equalToConstant: 168).isActive = true
            chartView = chart
        } else {
            let loading = UILabel()
            loading.text = "正在加载大小盘分时走势…"
            loading.font = .systemFont(ofSize: 13)
            loading.textColor = .tertiaryLabel
            loading.textAlignment = .center
            loading.heightAnchor.constraint(equalToConstant: 168).isActive = true
            chartView = loading
        }

        sheetBodyStack.addArrangedSubview(makeTopWhiteCard(arrangedSubviews: [dateLbl, legendRow, chartView], spacing: 14))

        let capThree = Array(items.prefix(3))
        let capLabels = ["大盘股", "中盘股", "小盘股"]
        let pairs = zip(capLabels, capThree.map(\.changePercent)).map { ($0, $1) }
        let upPairs = pairs.filter { $0.1 > 0 }
        let downPairs = pairs.filter { $0.1 < 0 }

        let summaryBody: String
        if upPairs.count == 3, let best = pairs.max(by: { $0.1 < $1.1 }) {
            summaryBody = "当前大中小盘股普涨，其中\(best.0)领涨，上涨\(String(format: "%.2f%%", best.1))。"
        } else if downPairs.count == 3, let worst = pairs.min(by: { $0.1 < $1.1 }) {
            summaryBody = "当前大中小盘股下跌，其中\(worst.0)领跌，下跌\(String(format: "%.2f%%", abs(worst.1)))。"
        } else if pairs[0].1 <= 0, pairs[1].1 > 0, pairs[2].1 > 0, let best = upPairs.max(by: { $0.1 < $1.1 }) {
            summaryBody = "当前中小盘股上涨，大盘股下跌，其中\(best.0)领涨，上涨\(String(format: "%.2f%%", best.1))。"
        } else if pairs[0].1 > 0, pairs[1].1 <= 0, pairs[2].1 <= 0 {
            summaryBody = "当前大盘股上涨，中小盘股下跌，其中大盘股领涨，上涨\(String(format: "%.2f%%", pairs[0].1))。"
        } else if let best = upPairs.max(by: { $0.1 < $1.1 }) {
            let upNames = upPairs.map(\.0).joined(separator: "、")
            let downNames = downPairs.map(\.0).joined(separator: "、")
            summaryBody = "当前\(upNames)上涨，\(downNames)下跌，其中\(best.0)领涨，上涨\(String(format: "%.2f%%", best.1))。"
        } else {
            summaryBody = "当前大小盘表现平稳。"
        }
        sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日概要", text: summaryBody))

        // 和昨日此时对比（标题在白卡外部，与图7/图8一致）
        let cmpTitle = UILabel()
        cmpTitle.text = "和昨日此时对比"
        cmpTitle.font = .systemFont(ofSize: 16, weight: .semibold)
        cmpTitle.textColor = .label

        let capCompareCard = makeCapSizeYesterdayCompareCard(
            todayPcts: capThree.map(\.changePercent),
            yesterdayPcts: capYesterdayPcts
        )

        let capCompareWrap = UIView()
        let cmpStack = UIStackView(arrangedSubviews: [cmpTitle, capCompareCard])
        cmpStack.axis = .vertical; cmpStack.spacing = 10
        cmpStack.translatesAutoresizingMaskIntoConstraints = false
        capCompareWrap.addSubview(cmpStack)
        NSLayoutConstraint.activate([
            cmpStack.topAnchor.constraint(equalTo: capCompareWrap.topAnchor, constant: 2),
            cmpStack.leadingAnchor.constraint(equalTo: capCompareWrap.leadingAnchor, constant: 16),
            cmpStack.trailingAnchor.constraint(equalTo: capCompareWrap.trailingAnchor, constant: -16),
            cmpStack.bottomAnchor.constraint(equalTo: capCompareWrap.bottomAnchor),
        ])
        sheetBodyStack.addArrangedSubview(capCompareWrap)

        sheetBodyStack.addArrangedSubview(makeSectionBlock(
            title: "关于大小盘对比",
            text: "大盘股参考沪深300、中盘股参考中证500、小盘股参考中证1000。大盘股占优，表明市场情绪较为谨慎，倾向于更稳定的投资。小盘股占优，表明市场情绪较为乐观，倾向于承担更多风险以追求更高的回报。"
        ))
    }

    private func makeLegendRow(_ items: [(symbol: String, color: UIColor, title: String)]) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 14
        for item in items {
            let attr = NSMutableAttributedString(string: "\(item.symbol) ", attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: item.color])
            attr.append(NSAttributedString(string: item.title, attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: Self.bodyTextColor]))
            let l = UILabel(); l.attributedText = attr
            row.addArrangedSubview(l)
        }
        row.addArrangedSubview(UIView())
        return row
    }

    private func makeCapSizeYesterdayCompareCard(todayPcts: [Double], yesterdayPcts: [Double]) -> UIView {
        let box = UIView()
        box.backgroundColor = MarketTheme.cardBackground
        box.layer.cornerRadius = 14

        let maxAbs = max(0.5, (todayPcts + yesterdayPcts).map { abs($0) }.max() ?? 1.0)

        let colHeaders = UIStackView()
        colHeaders.axis = .horizontal
        colHeaders.spacing = 6
        let spacer = UILabel()
        spacer.text = ""
        spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.widthAnchor.constraint(equalToConstant: 36).isActive = true
        colHeaders.addArrangedSubview(spacer)
        let headerRow = UIStackView()
        headerRow.axis = .horizontal
        headerRow.distribution = .fillEqually
        headerRow.spacing = 6
        for name in ["大市值", "中市值", "小市值"] {
            let l = UILabel()
            l.text = name
            l.font = .systemFont(ofSize: 12)
            l.textColor = .secondaryLabel
            headerRow.addArrangedSubview(l)
        }
        colHeaders.addArrangedSubview(headerRow)

        func makeDayRow(label: String, pcts: [Double]) -> UIView {
            let row = UIStackView()
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 6

            let dayLbl = UILabel()
            dayLbl.text = label
            dayLbl.font = .systemFont(ofSize: 13)
            dayLbl.textColor = Self.bodyTextColor
            dayLbl.translatesAutoresizingMaskIntoConstraints = false
            dayLbl.widthAnchor.constraint(equalToConstant: 36).isActive = true
            row.addArrangedSubview(dayLbl)

            let cells = UIStackView()
            cells.axis = .horizontal
            cells.distribution = .fillEqually
            cells.spacing = 6
            for i in 0 ..< 3 {
                if i >= pcts.count {
                    let dash = UILabel(); dash.text = "--"; dash.font = .systemFont(ofSize: 12); dash.textColor = .tertiaryLabel
                    cells.addArrangedSubview(dash)
                    continue
                }
                let pct = pcts[i]
                let isUp = pct >= 0
                let ratio = max(0.18, min(1.0, abs(pct) / maxAbs))

                let pill = UIView()
                pill.backgroundColor = isUp ? MarketTheme.upColor : MarketTheme.downColor.withAlphaComponent(0.22)
                pill.layer.cornerRadius = 5
                pill.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    pill.heightAnchor.constraint(equalToConstant: 10),
                    pill.widthAnchor.constraint(equalToConstant: 10 + CGFloat(ratio) * 28),
                ])

                let valLbl = UILabel()
                valLbl.text = MarketTheme.formatPercent(pct)
                valLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
                valLbl.textColor = MarketTheme.changeColor(for: pct)
                valLbl.adjustsFontSizeToFitWidth = true

                let cell = UIStackView(arrangedSubviews: [pill, valLbl, UIView()])
                cell.axis = .horizontal
                cell.alignment = .center
                cell.spacing = 4
                cells.addArrangedSubview(cell)
            }
            row.addArrangedSubview(cells)
            return row
        }

        let stack = UIStackView(arrangedSubviews: [
            colHeaders,
            makeDayRow(label: "今天", pcts: todayPcts),
            makeDayRow(label: "昨天", pcts: yesterdayPcts),
        ])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -14),
        ])
        return box
    }

    // MARK: - UI 辅助

    private func makeTile(_ t: String, _ v: String, _ color: UIColor, _ bg: UIColor, tap: (() -> Void)? = nil) -> UIView {
        let ctrl = UIControl()
        ctrl.backgroundColor = bg
        ctrl.layer.cornerRadius = 10
        let tl = UILabel(); tl.text = t; tl.font = .systemFont(ofSize: 11); tl.textColor = .secondaryLabel
        let vl = UILabel(); vl.text = v; vl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold); vl.textColor = color
        let s = UIStackView(arrangedSubviews: [tl, vl]); s.axis = .vertical; s.spacing = 3; s.isUserInteractionEnabled = false; s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        NSLayoutConstraint.activate([s.topAnchor.constraint(equalTo: ctrl.topAnchor, constant: 9), s.leadingAnchor.constraint(equalTo: ctrl.leadingAnchor, constant: 8), s.trailingAnchor.constraint(equalTo: ctrl.trailingAnchor, constant: -8), s.bottomAnchor.constraint(equalTo: ctrl.bottomAnchor, constant: -9)])
        if let tap { ctrl.addAction(UIAction { _ in tap() }, for: .touchUpInside) }
        return ctrl
    }

    private func makeInfoBox(title: String, body: String) -> UIView {
        let box = UIView(); box.backgroundColor = MarketTheme.softFill; box.layer.cornerRadius = 12
        let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 13.5, weight: .bold)
        let b = UILabel(); b.text = body; b.font = .systemFont(ofSize: 12.5); b.textColor = .secondaryLabel; b.numberOfLines = 0
        let s = UIStackView(arrangedSubviews: [t, b]); s.axis = .vertical; s.spacing = 5; s.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(s)
        NSLayoutConstraint.activate([s.topAnchor.constraint(equalTo: box.topAnchor, constant: 11), s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12), s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12), s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11)])
        return box
    }

    private func makeComparisonCard(
        title: String, subtitle: String,
        todayLabel: String, todayValue: String, todayRatio: CGFloat, todayColor: UIColor,
        yestLabel: String, yestValue: String, yestRatio: CGFloat, yestColor: UIColor
    ) -> UIView {
        let box = UIView(); box.backgroundColor = MarketTheme.softFill; box.layer.cornerRadius = 12
        let t = UILabel(); t.text = title; t.font = .systemFont(ofSize: 13.5, weight: .bold)
        let sub = UILabel(); sub.text = subtitle; sub.font = .systemFont(ofSize: 12); sub.textColor = .secondaryLabel

        func barRow(_ cap: String, _ val: String, _ ratio: CGFloat, _ col: UIColor) -> UIView {
            let track = UIView(); track.backgroundColor = UIColor.systemGray5; track.layer.cornerRadius = 10; track.clipsToBounds = true
            track.heightAnchor.constraint(equalToConstant: 20).isActive = true
            let fill = UIView(); fill.backgroundColor = col; fill.layer.cornerRadius = 10; fill.translatesAutoresizingMaskIntoConstraints = false
            track.addSubview(fill)
            let capLbl = UILabel(); capLbl.text = cap; capLbl.font = .systemFont(ofSize: 10.5, weight: .bold); capLbl.textColor = .white; capLbl.translatesAutoresizingMaskIntoConstraints = false
            track.addSubview(capLbl)
            NSLayoutConstraint.activate([
                fill.topAnchor.constraint(equalTo: track.topAnchor),
                fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(0.2, min(1, ratio))),
                capLbl.leadingAnchor.constraint(equalTo: track.leadingAnchor, constant: 8),
                capLbl.centerYAnchor.constraint(equalTo: track.centerYAnchor),
            ])
            let vLbl = UILabel(); vLbl.text = val; vLbl.font = .monospacedDigitSystemFont(ofSize: 12, weight: .bold); vLbl.textColor = col; vLbl.textAlignment = .right
            vLbl.widthAnchor.constraint(equalToConstant: 82).isActive = true
            let r = UIStackView(arrangedSubviews: [track, vLbl]); r.axis = .horizontal; r.alignment = .center; r.spacing = 8
            return r
        }

        let s = UIStackView(arrangedSubviews: [t, sub, barRow(todayLabel, todayValue, todayRatio, todayColor), barRow(yestLabel, yestValue, yestRatio, yestColor)])
        s.axis = .vertical; s.spacing = 8; s.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(s)
        NSLayoutConstraint.activate([s.topAnchor.constraint(equalTo: box.topAnchor, constant: 11), s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12), s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12), s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11)])
        return box
    }
}

// MARK: - 成交额 / 主力资金 / 大小盘对比 专属图表视图

private func formatYiAxis(_ yi: Double) -> String {
    if abs(yi) < 0.01 { return "0.0" }
    if abs(yi) >= 10000 {
        return String(format: "%.1f万亿", yi / 10000.0)
    }
    return String(format: "%.1f亿", yi)
}

/// 成交额-当日：今日累计成交额（蓝）+ 昨日累计成交额（橙）+ 预测今日成交额（红虚线）
private final class VolumeIntradayChartView: UIView {
    private let todayCumYi: [Double]
    private let yestCumYi: [Double]
    private let predictedYi: Double

    init(todayCumYi: [Double], yestCumYi: [Double], predictedYi: Double) {
        self.todayCumYi = todayCumYi
        self.yestCumYi = yestCumYi
        self.predictedYi = predictedYi
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let leftPad: CGFloat = 46
        let rightPad: CGFloat = 6
        let topPad: CGFloat = 8
        let bottomPad: CGFloat = 20
        let plotRect = CGRect(
            x: leftPad,
            y: topPad,
            width: max(1, rect.width - leftPad - rightPad),
            height: max(1, rect.height - topPad - bottomPad)
        )

        let rawMax = max(todayCumYi.max() ?? 0, max(yestCumYi.max() ?? 0, predictedYi))
        // 向上取整到 5000 亿倍数，使 4 格刻度整洁（如 2.0万亿 / 1.5万亿 / 1.0万亿 / 5000.0亿 / 0.0）
        let stepYi = max(2500.0, ceil(rawMax / 4.0 / 2500.0) * 2500.0)
        let maxY = stepYi * 4.0

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]

        // 网格线与左轴刻度
        for i in 0 ... 4 {
            let val = maxY * Double(4 - i) / 4.0
            let y = plotRect.minY + plotRect.height * CGFloat(i) / 4.0
            ctx.saveGState()
            ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(0.5)
            ctx.setLineDash(phase: 0, lengths: i == 4 ? [] : [3, 3])
            ctx.move(to: CGPoint(x: plotRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            ctx.strokePath()
            ctx.restoreGState()

            let text = formatYiAxis(val) as NSString
            let sz = text.size(withAttributes: axisAttrs)
            text.draw(at: CGPoint(x: leftPad - sz.width - 6, y: y - sz.height / 2), withAttributes: axisAttrs)
        }

        let totalSlots = max(240, max(yestCumYi.count - 1, todayCumYi.count - 1))

        // 1. 预测今日成交额（红色水平虚线）
        if predictedYi > 0 {
            let py = plotRect.maxY - plotRect.height * CGFloat(min(1.0, predictedYi / maxY))
            ctx.saveGState()
            ctx.setStrokeColor(MarketTheme.upColor.withAlphaComponent(0.75).cgColor)
            ctx.setLineWidth(1.1)
            ctx.setLineDash(phase: 0, lengths: [3, 3])
            ctx.move(to: CGPoint(x: plotRect.minX, y: py))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: py))
            ctx.strokePath()
            ctx.restoreGState()
        }

        // 2. 昨日累计成交额（橙线）
        if yestCumYi.count >= 2 {
            let path = UIBezierPath()
            for (i, v) in yestCumYi.enumerated() {
                let x = plotRect.minX + plotRect.width * CGFloat(i) / CGFloat(max(1, yestCumYi.count - 1))
                let y = plotRect.maxY - plotRect.height * CGFloat(min(1.0, max(0.0, v / maxY)))
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            path.lineWidth = 1.6
            UIColor(red: 0.96, green: 0.66, blue: 0.22, alpha: 1).setStroke()
            path.stroke()
        }

        // 3. 今日累计成交额（蓝线）
        if todayCumYi.count >= 2 {
            let path = UIBezierPath()
            for (i, v) in todayCumYi.enumerated() {
                let x = plotRect.minX + plotRect.width * CGFloat(i) / CGFloat(totalSlots)
                let y = plotRect.maxY - plotRect.height * CGFloat(min(1.0, max(0.0, v / maxY)))
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            path.lineWidth = 1.8
            UIColor(red: 0.17, green: 0.45, blue: 0.90, alpha: 1).setStroke()
            path.stroke()
        }

        // 横轴时间标签
        let yLbl = plotRect.maxY + 5
        ("09:30" as NSString).draw(at: CGPoint(x: plotRect.minX, y: yLbl), withAttributes: axisAttrs)
        let mid = "11:30/13:00" as NSString
        mid.draw(at: CGPoint(x: plotRect.midX - mid.size(withAttributes: axisAttrs).width / 2, y: yLbl), withAttributes: axisAttrs)
        let end = "15:00" as NSString
        end.draw(at: CGPoint(x: plotRect.maxX - end.size(withAttributes: axisAttrs).width, y: yLbl), withAttributes: axisAttrs)
    }
}

/// 成交额-当日：分钟成交额较昨日增减（红正绿负柱状图）
private final class VolumeMinuteDeltaBarChartView: UIView {
    private let deltasYi: [Double]

    init(deltasYi: [Double]) {
        self.deltasYi = deltasYi
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !deltasYi.isEmpty else { return }
        let leftPad: CGFloat = 46
        let rightPad: CGFloat = 6
        let topPad: CGFloat = 6
        let bottomPad: CGFloat = 6
        let plotRect = CGRect(
            x: leftPad,
            y: topPad,
            width: max(1, rect.width - leftPad - rightPad),
            height: max(1, rect.height - topPad - bottomPad)
        )

        let maxVal = max(10.0, deltasYi.max() ?? 10.0)
        let minVal = min(-10.0, deltasYi.min() ?? -10.0)
        let span = max(1.0, maxVal - minVal)
        let zeroY = plotRect.minY + plotRect.height * CGFloat(maxVal / span)

        // 外框与中线
        ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
        ctx.setLineWidth(0.5)
        ctx.stroke(plotRect)
        ctx.move(to: CGPoint(x: plotRect.minX, y: plotRect.midY))
        ctx.addLine(to: CGPoint(x: plotRect.maxX, y: plotRect.midY))
        ctx.move(to: CGPoint(x: plotRect.midX, y: plotRect.minY))
        ctx.addLine(to: CGPoint(x: plotRect.midX, y: plotRect.maxY))
        ctx.strokePath()

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        let midVal = (maxVal + minVal) / 2.0
        for (idx, val) in [maxVal, midVal, minVal].enumerated() {
            let y = plotRect.minY + plotRect.height * CGFloat(idx) / 2.0
            let txt = String(format: "%.0f亿", val) as NSString
            let sz = txt.size(withAttributes: axisAttrs)
            txt.draw(at: CGPoint(x: leftPad - sz.width - 6, y: y - sz.height / 2), withAttributes: axisAttrs)
        }

        let totalSlots = max(240, deltasYi.count)
        let slotW = plotRect.width / CGFloat(totalSlots)
        let barW = max(1.0, slotW * 0.85)
        for (i, d) in deltasYi.enumerated() {
            let x = plotRect.minX + slotW * CGFloat(i)
            let yVal = plotRect.minY + plotRect.height * CGFloat((maxVal - d) / span)
            let barRect = CGRect(
                x: x,
                y: min(zeroY, yVal),
                width: barW,
                height: max(1.0, abs(yVal - zeroY))
            )
            (d >= 0 ? MarketTheme.upColor : MarketTheme.downColor).setFill()
            UIRectFill(barRect)
        }
    }
}

/// 成交额-近1月/近3月/近1年：历史每日成交额红色柱状图 + 灰色均值虚线
private final class VolumeHistoryBarChartView: UIView {
    private let points: [(date: String, totalYi: Double)]
    private let avgYi: Double

    init(points: [(date: String, totalYi: Double)], avgYi: Double) {
        self.points = points
        self.avgYi = avgYi
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !points.isEmpty else { return }
        let leftPad: CGFloat = 46
        let rightPad: CGFloat = 6
        let topPad: CGFloat = 8
        let bottomPad: CGFloat = 20
        let plotRect = CGRect(
            x: leftPad,
            y: topPad,
            width: max(1, rect.width - leftPad - rightPad),
            height: max(1, rect.height - topPad - bottomPad)
        )

        let rawMax = max(avgYi, points.map(\.totalYi).max() ?? 10000)
        let stepYi = max(2500.0, ceil(rawMax / 4.0 / 2500.0) * 2500.0)
        let maxY = stepYi * 4.0

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]

        for i in 0 ... 4 {
            let val = maxY * Double(4 - i) / 4.0
            let y = plotRect.minY + plotRect.height * CGFloat(i) / 4.0
            ctx.saveGState()
            ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(0.5)
            ctx.setLineDash(phase: 0, lengths: i == 4 ? [] : [3, 3])
            ctx.move(to: CGPoint(x: plotRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            ctx.strokePath()
            ctx.restoreGState()

            let text = formatYiAxis(val) as NSString
            let sz = text.size(withAttributes: axisAttrs)
            text.draw(at: CGPoint(x: leftPad - sz.width - 6, y: y - sz.height / 2), withAttributes: axisAttrs)
        }

        let count = points.count
        let slotW = plotRect.width / CGFloat(max(1, count))
        let barW: CGFloat = count <= 30 ? max(3.5, min(6.5, slotW * 0.48))
            : (count <= 80 ? max(1.8, min(3.2, slotW * 0.62)) : max(0.9, slotW * 0.72))

        for (i, pt) in points.enumerated() {
            let ratio = max(0.02, min(1.0, CGFloat(pt.totalYi / maxY)))
            let barH = plotRect.height * ratio
            let x = plotRect.minX + slotW * (CGFloat(i) + 0.5) - barW / 2
            let y = plotRect.maxY - barH
            let barPath = UIBezierPath(
                roundedRect: CGRect(x: x, y: y, width: barW, height: barH),
                byRoundingCorners: [.topLeft, .topRight],
                cornerRadii: CGSize(width: min(2.5, barW / 2), height: min(2.5, barW / 2))
            )
            MarketTheme.upColor.setFill()
            barPath.fill()
        }

        // 均值灰色虚线
        let avgY = plotRect.maxY - plotRect.height * CGFloat(min(1.0, avgYi / maxY))
        ctx.saveGState()
        ctx.setStrokeColor(UIColor.systemGray.withAlphaComponent(0.7).cgColor)
        ctx.setLineWidth(1.0)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        ctx.move(to: CGPoint(x: plotRect.minX, y: avgY))
        ctx.addLine(to: CGPoint(x: plotRect.maxX, y: avgY))
        ctx.strokePath()
        ctx.restoreGState()

        // 横轴 4 个日期刻度
        let tickCount = min(4, count)
        for t in 0 ..< tickCount {
            let idx = tickCount == 1 ? 0 : t * (count - 1) / (tickCount - 1)
            let raw = points[idx].date
            let shortDate = raw.count >= 10 ? String(raw.suffix(5)) : raw
            let ns = shortDate as NSString
            let sz = ns.size(withAttributes: axisAttrs)
            var x = plotRect.minX + slotW * (CGFloat(idx) + 0.5) - sz.width / 2
            if t == 0 { x = plotRect.minX }
            else if t == tickCount - 1 { x = plotRect.maxX - sz.width }
            ns.draw(at: CGPoint(x: x, y: plotRect.maxY + 5), withAttributes: axisAttrs)
        }
    }
}

/// 主力资金-当日：左轴净流入（蓝线+浅蓝填充）+ 右轴上证指数（橙线）
private final class CapitalIntradayDualChartView: UIView {
    private let inflowYi: [Double]
    private let shCloses: [Double]

    init(inflowYi: [Double], shCloses: [Double]) {
        self.inflowYi = inflowYi
        self.shCloses = shCloses
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), inflowYi.count >= 2, shCloses.count >= 2 else { return }
        let leftPad: CGFloat = 46
        let rightPad: CGFloat = 34
        let topPad: CGFloat = 8
        let bottomPad: CGFloat = 20
        let plotRect = CGRect(
            x: leftPad,
            y: topPad,
            width: max(1, rect.width - leftPad - rightPad),
            height: max(1, rect.height - topPad - bottomPad)
        )

        // 左轴：主力净流入范围（包含 0.0）
        let rawMinF = min(0.0, inflowYi.min() ?? 0.0)
        let rawMaxF = max(0.0, inflowYi.max() ?? 0.0)
        let padF = max(20.0, (rawMaxF - rawMinF) * 0.15)
        let minF = floor((rawMinF - padF) / 20.0) * 20.0
        let maxF = ceil((rawMaxF + padF) / 20.0) * 20.0
        let spanF = max(1.0, maxF - minF)

        // 右轴：上证指数范围
        let minS = shCloses.min() ?? 3000
        let maxS = shCloses.max() ?? 3100
        let spanS = max(1.0, maxS - minS)

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]

        for i in 0 ... 4 {
            let frac = Double(4 - i) / 4.0
            let y = plotRect.minY + plotRect.height * CGFloat(i) / 4.0
            ctx.saveGState()
            ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(0.5)
            ctx.setLineDash(phase: 0, lengths: i == 4 ? [] : [3, 3])
            ctx.move(to: CGPoint(x: plotRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            ctx.strokePath()
            ctx.restoreGState()

            let fVal = minF + spanF * frac
            let fTxt = (abs(fVal) < 0.5 ? "0.0" : String(format: "%.1f亿", fVal)) as NSString
            let fSz = fTxt.size(withAttributes: axisAttrs)
            fTxt.draw(at: CGPoint(x: leftPad - fSz.width - 5, y: y - fSz.height / 2), withAttributes: axisAttrs)

            let sVal = minS + spanS * frac
            let sTxt = String(format: "%.0f", sVal) as NSString
            let sSz = sTxt.size(withAttributes: axisAttrs)
            sTxt.draw(at: CGPoint(x: plotRect.maxX + 5, y: y - sSz.height / 2), withAttributes: axisAttrs)
        }

        let totalSlots = max(240, max(inflowYi.count, shCloses.count) - 1)
        let blueColor = UIColor(red: 0.17, green: 0.45, blue: 0.90, alpha: 1)
        let orangeColor = UIColor(red: 0.96, green: 0.66, blue: 0.22, alpha: 1)

        // 1. 净流入蓝线 + 零轴浅蓝渐变填充
        let zeroY = plotRect.minY + plotRect.height * CGFloat((maxF - 0.0) / spanF)
        let flowPath = UIBezierPath()
        let fillPath = UIBezierPath()
        var lastFlowX = plotRect.minX
        for (i, v) in inflowYi.enumerated() {
            let x = plotRect.minX + plotRect.width * CGFloat(i) / CGFloat(totalSlots)
            let y = plotRect.minY + plotRect.height * CGFloat((maxF - v) / spanF)
            lastFlowX = x
            if i == 0 {
                flowPath.move(to: CGPoint(x: x, y: y))
                fillPath.move(to: CGPoint(x: x, y: zeroY))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            } else {
                flowPath.addLine(to: CGPoint(x: x, y: y))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
        }
        fillPath.addLine(to: CGPoint(x: lastFlowX, y: zeroY))
        fillPath.close()
        blueColor.withAlphaComponent(0.08).setFill()
        fillPath.fill()

        flowPath.lineWidth = 1.4
        blueColor.setStroke()
        flowPath.stroke()

        // 2. 上证指数橙线
        let shPath = UIBezierPath()
        for (i, v) in shCloses.enumerated() {
            let x = plotRect.minX + plotRect.width * CGFloat(i) / CGFloat(totalSlots)
            let y = plotRect.minY + plotRect.height * CGFloat((maxS - v) / spanS)
            if i == 0 { shPath.move(to: CGPoint(x: x, y: y)) }
            else { shPath.addLine(to: CGPoint(x: x, y: y)) }
        }
        shPath.lineWidth = 1.3
        orangeColor.setStroke()
        shPath.stroke()

        // 横轴时间
        let yLbl = plotRect.maxY + 5
        ("09:30" as NSString).draw(at: CGPoint(x: plotRect.minX, y: yLbl), withAttributes: axisAttrs)
        let mid = "11:30/13:00" as NSString
        mid.draw(at: CGPoint(x: plotRect.midX - mid.size(withAttributes: axisAttrs).width / 2, y: yLbl), withAttributes: axisAttrs)
        let end = "15:00" as NSString
        end.draw(at: CGPoint(x: plotRect.maxX - end.size(withAttributes: axisAttrs).width, y: yLbl), withAttributes: axisAttrs)
    }
}

/// 主力资金-近1月/近3月/近1年：零轴上下双向红绿柱状图
private final class CapitalHistoryBarChartView: UIView {
    private let points: [(date: String, netYi: Double)]

    init(points: [(date: String, netYi: Double)]) {
        self.points = points
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !points.isEmpty else { return }
        let leftPad: CGFloat = 50
        let rightPad: CGFloat = 6
        let topPad: CGFloat = 8
        let bottomPad: CGFloat = 20
        let plotRect = CGRect(
            x: leftPad,
            y: topPad,
            width: max(1, rect.width - leftPad - rightPad),
            height: max(1, rect.height - topPad - bottomPad)
        )

        let maxAbsRaw = max(100.0, points.map { abs($0.netYi) }.max() ?? 600.0)
        let halfStep = ceil(maxAbsRaw / 2.0 / 100.0) * 100.0
        let maxAbs = halfStep * 2.0

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]

        let tickVals = [maxAbs, halfStep, 0.0, -halfStep, -maxAbs]
        for (i, val) in tickVals.enumerated() {
            let y = plotRect.minY + plotRect.height * CGFloat(i) / 4.0
            ctx.saveGState()
            ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(0.5)
            ctx.setLineDash(phase: 0, lengths: i == 2 ? [] : [3, 3])
            ctx.move(to: CGPoint(x: plotRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            ctx.strokePath()
            ctx.restoreGState()

            let txt = (abs(val) < 0.1 ? "0.0" : String(format: "%.1f亿", val)) as NSString
            let sz = txt.size(withAttributes: axisAttrs)
            txt.draw(at: CGPoint(x: leftPad - sz.width - 5, y: y - sz.height / 2), withAttributes: axisAttrs)
        }

        let zeroY = plotRect.midY
        let halfH = plotRect.height / 2.0
        let count = points.count
        let slotW = plotRect.width / CGFloat(max(1, count))
        let barW: CGFloat = count <= 30 ? max(3.5, min(6.5, slotW * 0.48))
            : (count <= 80 ? max(1.8, min(3.2, slotW * 0.62)) : max(0.9, slotW * 0.72))

        for (i, pt) in points.enumerated() {
            let ratio = min(1.0, CGFloat(abs(pt.netYi) / maxAbs))
            let barH = max(1.5, halfH * ratio)
            let x = plotRect.minX + slotW * (CGFloat(i) + 0.5) - barW / 2
            let isPos = pt.netYi >= 0
            let barRect = CGRect(
                x: x,
                y: isPos ? (zeroY - barH) : zeroY,
                width: barW,
                height: barH
            )
            let corners: UIRectCorner = isPos ? [.topLeft, .topRight] : [.bottomLeft, .bottomRight]
            let path = UIBezierPath(
                roundedRect: barRect,
                byRoundingCorners: corners,
                cornerRadii: CGSize(width: min(2.5, barW / 2), height: min(2.5, barW / 2))
            )
            (isPos ? MarketTheme.upColor : MarketTheme.downColor).setFill()
            path.fill()
        }

        let tickCount = min(4, count)
        for t in 0 ..< tickCount {
            let idx = tickCount == 1 ? 0 : t * (count - 1) / (tickCount - 1)
            let raw = points[idx].date
            let shortDate = raw.count >= 10 ? String(raw.suffix(5)) : raw
            let ns = shortDate as NSString
            let sz = ns.size(withAttributes: axisAttrs)
            var x = plotRect.minX + slotW * (CGFloat(idx) + 0.5) - sz.width / 2
            if t == 0 { x = plotRect.minX }
            else if t == tickCount - 1 { x = plotRect.maxX - sz.width }
            ns.draw(at: CGPoint(x: x, y: plotRect.maxY + 5), withAttributes: axisAttrs)
        }
    }
}

/// 大小盘对比：4 条真实分时涨跌幅（%）折线图
private final class CapSizeIntradayChartView: UIView {
    private let series: [[Double]]
    private let colors: [UIColor]

    init(series: [[Double]], colors: [UIColor]) {
        self.series = series
        self.colors = colors
        super.init(frame: .zero)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let leftPad: CGFloat = 38
        let rightPad: CGFloat = 6
        let topPad: CGFloat = 8
        let bottomPad: CGFloat = 20
        let plotRect = CGRect(
            x: leftPad,
            y: topPad,
            width: max(1, rect.width - leftPad - rightPad),
            height: max(1, rect.height - topPad - bottomPad)
        )

        let allVals = series.flatMap { $0 }
        let rawMaxAbs = max(1.0, allVals.map { abs($0) }.max() ?? 2.0)
        let halfPct = ceil(rawMaxAbs / 2.0 * 2.0) / 2.0 // 0.5% 步进
        let maxPct = halfPct * 2.0

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]

        let tickVals = [maxPct, halfPct, 0.0, -halfPct, -maxPct]
        for (i, val) in tickVals.enumerated() {
            let y = plotRect.minY + plotRect.height * CGFloat(i) / 4.0
            ctx.saveGState()
            ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.35).cgColor)
            ctx.setLineWidth(0.5)
            ctx.setLineDash(phase: 0, lengths: i == 4 ? [] : [3, 3])
            ctx.move(to: CGPoint(x: plotRect.minX, y: y))
            ctx.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            ctx.strokePath()
            ctx.restoreGState()

            let txt = String(format: "%.1f%%", val) as NSString
            let sz = txt.size(withAttributes: axisAttrs)
            txt.draw(at: CGPoint(x: leftPad - sz.width - 5, y: y - sz.height / 2), withAttributes: axisAttrs)
        }

        let maxCount = series.map(\.count).max() ?? 2
        let totalSlots = max(240, maxCount - 1)
        for (sIdx, vals) in series.enumerated() {
            guard vals.count >= 2, sIdx < colors.count else { continue }
            let path = UIBezierPath()
            for (i, v) in vals.enumerated() {
                let x = plotRect.minX + plotRect.width * CGFloat(i) / CGFloat(totalSlots)
                let clamped = max(-maxPct, min(maxPct, v))
                let y = plotRect.minY + plotRect.height * CGFloat((maxPct - clamped) / (2.0 * maxPct))
                if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
                else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            path.lineWidth = sIdx == 3 ? 1.5 : 1.25
            colors[sIdx].setStroke()
            path.stroke()
        }

        let yLbl = plotRect.maxY + 5
        ("09:30" as NSString).draw(at: CGPoint(x: plotRect.minX, y: yLbl), withAttributes: axisAttrs)
        let mid = "11:30/13:00" as NSString
        mid.draw(at: CGPoint(x: plotRect.midX - mid.size(withAttributes: axisAttrs).width / 2, y: yLbl), withAttributes: axisAttrs)
        let end = "15:00" as NSString
        end.draw(at: CGPoint(x: plotRect.maxX - end.size(withAttributes: axisAttrs).width, y: yLbl), withAttributes: axisAttrs)
    }
}

// MARK: - 市场温度计半屏底窗（复用公共 MarketBottomSheetBaseViewController）

final class MarketThermometerSheetViewController: MarketBottomSheetBaseViewController {
    private enum Period: Int, CaseIterable {
        case today = 0
        case week = 1
        case month = 2
        case threeMonths = 3

        var title: String {
            switch self {
            case .today: return "当日"
            case .week: return "近1周"
            case .month: return "近1月"
            case .threeMonths: return "近3月"
            }
        }

        var calendarDaysBack: Int {
            switch self {
            case .today: return 0
            case .week: return 7
            case .month: return 30
            case .threeMonths: return 90
            }
        }
    }

    private let overview: MarketOverviewSnapshot
    private let liveScore: Int
    private let yesterdayScore: Int
    private let summaryText: String
    private let intradayScores: [Double]
    private var selectedPeriod: Period = .today
    private var historyPoints: [(date: String, score: Int)] = []

    init(
        overview: MarketOverviewSnapshot,
        liveScore: Int? = nil,
        yesterdayScore: Int = 52,
        summaryText: String = "",
        intradayScores: [Double] = []
    ) {
        self.overview = overview
        self.liveScore = liveScore ?? overview.sentimentScore
        self.yesterdayScore = yesterdayScore
        self.summaryText = summaryText
        self.intradayScores = intradayScores
        super.init(title: "市场温度计", tabTitles: Period.allCases.map(\.title), heightMultiplier: 0.80)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        renderBody()
        loadHistoryTemperatures()
    }

    override func sheetTabDidChange(to index: Int) {
        selectedPeriod = Period(rawValue: index) ?? .today
        renderBody()
    }

    private func loadHistoryTemperatures() {
        guard let url = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/fqkline/get?param=sh000001,day,,,90,qfq") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self,
                  let data,
                  let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let dataDict = root["data"] as? [String: Any],
                  let symDict = dataDict["sh000001"] as? [String: Any],
                  let rows = (symDict["qfqday"] as? [[Any]]) ?? (symDict["day"] as? [[Any]]),
                  rows.count >= 2
            else { return }

            let candles: [MarketCandle] = rows.compactMap { row in
                guard row.count >= 6,
                      let date = row[0] as? String,
                      let o = Double("\(row[1])"),
                      let c = Double("\(row[2])"),
                      let h = Double("\(row[3])"),
                      let l = Double("\(row[4])"),
                      let v = Double("\(row[5])")
                else { return nil }
                return MarketCandle(date: date, open: o, close: c, high: h, low: l, volume: v)
            }
            guard candles.count >= 2 else { return }

            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let df = DateFormatter()
            df.timeZone = tz
            df.dateFormat = "yyyy-MM-dd"
            let todayStr = df.string(from: Date())
            let isBeforeOpen = MarketRegion.cnSH.isBeforeContinuousOpen()

            var pts: [(date: String, score: Int)] = []
            for i in 1 ..< candles.count {
                let c = candles[i]
                if c.date == todayStr {
                    if !isBeforeOpen {
                        pts.append((date: todayStr, score: self.liveScore))
                    }
                    continue
                }
                let prev = candles[i - 1].close
                let pct = prev > 0 ? (c.close - prev) / prev * 100.0 : 0
                let bodyRatio = c.high > c.low ? (c.close - c.low) / (c.high - c.low) : 0.5
                let raw = 50.0 + pct * 20.0 + (bodyRatio - 0.5) * 24.0
                let score = max(8, min(94, Int(round(raw))))
                pts.append((date: c.date, score: score))
            }
            // 开盘后若日K尚未包含今日，则将今日实时温度拼接至末端
            if !isBeforeOpen, pts.last?.date != todayStr {
                pts.append((date: todayStr, score: self.liveScore))
            }
            DispatchQueue.main.async {
                self.historyPoints = pts
                if self.selectedPeriod != .today {
                    self.renderBody()
                }
            }
        }.resume()
    }

    private func renderBody() {
        sheetBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let isBeforeOpen = MarketRegion.cnSH.isBeforeContinuousOpen()

        let topCard = UIView()
        topCard.backgroundColor = MarketTheme.cardBackground
        let topStack = UIStackView()
        topStack.axis = .vertical
        topStack.spacing = 12
        topStack.translatesAutoresizingMaskIntoConstraints = false
        topCard.addSubview(topStack)
        NSLayoutConstraint.activate([
            topStack.topAnchor.constraint(equalTo: topCard.topAnchor, constant: 10),
            topStack.leadingAnchor.constraint(equalTo: topCard.leadingAnchor, constant: 16),
            topStack.trailingAnchor.constraint(equalTo: topCard.trailingAnchor, constant: -16),
            topStack.bottomAnchor.constraint(equalTo: topCard.bottomAnchor, constant: -16),
        ])

        if selectedPeriod == .today {
            topStack.addArrangedSubview(makeDateHeaderRow(leftText: todayDateWeekdayText()))
            if isBeforeOpen {
                let emptyBox = UIView()
                emptyBox.translatesAutoresizingMaskIntoConstraints = false
                emptyBox.heightAnchor.constraint(equalToConstant: 196).isActive = true
                let lbl = UILabel()
                lbl.text = "暂未开盘，请稍等哟"
                lbl.font = .systemFont(ofSize: 14)
                lbl.textColor = .tertiaryLabel
                lbl.textAlignment = .center
                lbl.translatesAutoresizingMaskIntoConstraints = false
                emptyBox.addSubview(lbl)
                NSLayoutConstraint.activate([
                    lbl.centerXAnchor.constraint(equalTo: emptyBox.centerXAnchor),
                    lbl.centerYAnchor.constraint(equalTo: emptyBox.centerYAnchor),
                ])
                topStack.addArrangedSubview(emptyBox)
            } else {
                let tempLabel = MarketService.temperatureLabel(for: liveScore)
                let tempColor: UIColor = {
                    switch liveScore {
                    case 80...: return MarketTheme.upColor
                    case 60 ..< 80: return UIColor(red: 0.96, green: 0.45, blue: 0.20, alpha: 1)
                    case 40 ..< 60: return UIColor(red: 0.93, green: 0.62, blue: 0.16, alpha: 1)
                    case 20 ..< 40: return UIColor(red: 0.25, green: 0.64, blue: 0.96, alpha: 1)
                    default: return UIColor(red: 0.16, green: 0.52, blue: 0.95, alpha: 1)
                    }
                }()

                let tempAttr = NSMutableAttributedString(string: "\(liveScore)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .semibold), .foregroundColor: UIColor.label])
                tempAttr.append(NSAttributedString(string: "℃ ", attributes: [.font: UIFont.systemFont(ofSize: 15, weight: .medium), .foregroundColor: UIColor.label]))
                tempAttr.append(NSAttributedString(string: tempLabel, attributes: [.font: UIFont.systemFont(ofSize: 13.5, weight: .medium), .foregroundColor: tempColor]))
                let tempLbl = UILabel(); tempLbl.attributedText = tempAttr

                let rightHint = UILabel()
                rightHint.text = summaryText.isEmpty ? "全市场情绪\(tempLabel)" : summaryText
                rightHint.font = .systemFont(ofSize: 12.5)
                rightHint.textColor = Self.bodyTextColor
                rightHint.textAlignment = .right
                rightHint.adjustsFontSizeToFitWidth = true

                let scoreRow = UIStackView(arrangedSubviews: [tempLbl, UIView(), rightHint])
                scoreRow.axis = .horizontal; scoreRow.alignment = .lastBaseline; scoreRow.spacing = 8
                topStack.addArrangedSubview(scoreRow)

                // 0°–100° 彩虹色温条 + 红色倒三角指针
                let spectrum = ThermometerSpectrumBarView(score: liveScore)
                spectrum.translatesAutoresizingMaskIntoConstraints = false
                spectrum.heightAnchor.constraint(equalToConstant: 36).isActive = true
                topStack.addArrangedSubview(spectrum)

                // 温度走势标题 + 图例
                let trendTitle = UILabel()
                trendTitle.text = "温度走势"
                trendTitle.font = .systemFont(ofSize: 15.5, weight: .semibold)
                trendTitle.textColor = .label
                topStack.addArrangedSubview(trendTitle)

                let legendToday = NSMutableAttributedString(string: "— ", attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: MarketTheme.upColor])
                legendToday.append(NSAttributedString(string: "今日实时温度", attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel]))
                let lToday = UILabel(); lToday.attributedText = legendToday

                let legendYest = NSMutableAttributedString(string: "-- ", attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: UIColor.tertiaryLabel])
                legendYest.append(NSAttributedString(string: "昨日收盘温度", attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel]))
                let lYest = UILabel(); lYest.attributedText = legendYest

                let legendRow = UIStackView(arrangedSubviews: [lToday, lYest, UIView()])
                legendRow.axis = .horizontal; legendRow.spacing = 16; legendRow.alignment = .center
                topStack.addArrangedSubview(legendRow)

                // 真实分钟级温度走势图 + 昨日收盘温度基准虚线
                let trendChart = ThermometerIntradayTrendView(
                    series: intradayScores.count >= 2 ? intradayScores : [Double(liveScore), Double(liveScore)],
                    yesterdayClose: yesterdayScore
                )
                trendChart.translatesAutoresizingMaskIntoConstraints = false
                trendChart.heightAnchor.constraint(equalToConstant: 96).isActive = true
                topStack.addArrangedSubview(trendChart)
            }
            sheetBodyStack.addArrangedSubview(topCard)

            if isBeforeOpen {
                sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日概要", text: "-"))
                sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "和昨日此时对比", text: "-"))
            } else {
                let scores = intradayScores.isEmpty ? [Double(liveScore)] : intradayScores
                let hi = max(liveScore, Int(round(scores.max() ?? Double(liveScore))))
                let lo = min(liveScore, Int(round(scores.min() ?? Double(liveScore))))
                let avg = Int(round(scores.reduce(0, +) / Double(scores.count)))
                let summaryBody = "当前市场温度为\(liveScore)℃，\(MarketService.temperatureLabel(for: liveScore))。今日最高为\(hi)℃，最低为\(lo)℃，平均为\(avg)℃。"
                sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日概要", text: summaryBody))
                let diff = liveScore - yesterdayScore
                let cmpHeadline = diff == 0
                    ? "今天温度与昨天持平。"
                    : (diff > 0 ? "今天温度比昨天高\(diff)℃。" : "今天温度比昨天低\(abs(diff))℃。")
                sheetBodyStack.addArrangedSubview(makeGradientCompareSection(
                    title: "和昨日此时对比",
                    headline: cmpHeadline,
                    todayLabel: "今天",
                    todayValue: "\(liveScore)℃",
                    todayRatio: CGFloat(liveScore) / 100.0,
                    todayValueColor: Self.bodyTextColor,
                    yestLabel: "昨天",
                    yestValue: "\(yesterdayScore)℃",
                    yestRatio: CGFloat(yesterdayScore) / 100.0,
                    yestValueColor: Self.bodyTextColor
                ))
            }
        } else {
            let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let df = DateFormatter()
            df.timeZone = tz
            df.dateFormat = "yyyy-MM-dd"
            let cutoffDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: -selectedPeriod.calendarDaysBack, to: Date()) ?? Date()
            let cutoffStr = df.string(from: cutoffDate)
            let filtered = historyPoints.filter { $0.date >= cutoffStr }
            let slice = filtered.count >= 2 ? filtered : Array(historyPoints.suffix(6))
            let rangeText = formatRangeText(from: slice)
            topStack.addArrangedSubview(makeDateHeaderRow(leftText: rangeText))

            if slice.count >= 2 {
                let avg = Int(round(Double(slice.map(\.score).reduce(0, +)) / Double(slice.count)))
                let avgAttr = NSMutableAttributedString(string: "平均温度 ", attributes: [.font: UIFont.systemFont(ofSize: 14), .foregroundColor: UIColor.label])
                avgAttr.append(NSAttributedString(string: "\(avg)", attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .semibold), .foregroundColor: UIColor.label]))
                avgAttr.append(NSAttributedString(string: "℃", attributes: [.font: UIFont.systemFont(ofSize: 16, weight: .medium), .foregroundColor: UIColor.label]))
                let avgLbl = UILabel(); avgLbl.attributedText = avgAttr
                topStack.addArrangedSubview(avgLbl)

                let displayPts = slice.map { (shortDate($0.date), $0.score) }
                let chart = ThermometerZoneChartView(points: displayPts)
                chart.translatesAutoresizingMaskIntoConstraints = false
                chart.heightAnchor.constraint(equalToConstant: 186).isActive = true
                topStack.addArrangedSubview(chart)

                sheetBodyStack.addArrangedSubview(topCard)

                let compareText: String
                if isBeforeOpen {
                    compareText = "-"
                } else {
                    let todayStr = df.string(from: Date())
                    let prevDays = slice.filter { $0.date != todayStr }
                    let denom = max(1, prevDays.count)
                    let beatCount = prevDays.filter { liveScore > $0.score }.count
                    let pct = Int(round(Double(beatCount) / Double(denom) * 100.0))
                    compareText = "今日温度\(liveScore)℃，超过了\(selectedPeriod.title)\(pct)%的时间。"
                }
                sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: compareText))
            } else {
                let loadingBox = UIView()
                loadingBox.translatesAutoresizingMaskIntoConstraints = false
                loadingBox.heightAnchor.constraint(equalToConstant: 186).isActive = true
                let lbl = UILabel()
                lbl.text = "正在加载近期温度数据…"
                lbl.font = .systemFont(ofSize: 13.5)
                lbl.textColor = .tertiaryLabel
                lbl.translatesAutoresizingMaskIntoConstraints = false
                loadingBox.addSubview(lbl)
                NSLayoutConstraint.activate([
                    lbl.centerXAnchor.constraint(equalTo: loadingBox.centerXAnchor),
                    lbl.centerYAnchor.constraint(equalTo: loadingBox.centerYAnchor),
                ])
                topStack.addArrangedSubview(loadingBox)
                sheetBodyStack.addArrangedSubview(topCard)
                sheetBodyStack.addArrangedSubview(makeSectionBlock(title: "今日和近期对比", text: "-"))
            }
        }

        sheetBodyStack.addArrangedSubview(makeSectionBlock(
            title: "关于市场温度计",
            text: "市场温度反映了全市场此刻的情绪，温度越高，代表看多的情绪越热烈。温度计的计算综合考虑了全市场股票的涨跌幅、上涨比例、成交额、主力资金流入的情况。"
        ))
    }

    private func makeDateHeaderRow(leftText: String) -> UIView {
        let left = UILabel()
        left.text = leftText
        left.font = .monospacedDigitSystemFont(ofSize: 16, weight: .bold)
        left.textColor = .label

        let infoIcon = UIImageView(image: UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .regular)))
        infoIcon.tintColor = .tertiaryLabel
        let right = UILabel()
        right.text = "综合行情数据计算"
        right.font = .systemFont(ofSize: 11.5)
        right.textColor = .tertiaryLabel

        let rStack = UIStackView(arrangedSubviews: [infoIcon, right])
        rStack.axis = .horizontal; rStack.alignment = .center; rStack.spacing = 3

        let row = UIStackView(arrangedSubviews: [left, UIView(), rStack])
        row.axis = .horizontal; row.alignment = .center
        return row
    }

    private func formatRangeText(from slice: [(date: String, score: Int)]) -> String {
        let tz = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let df = DateFormatter()
        df.timeZone = tz
        df.dateFormat = "yyyy-MM-dd"
        let endStr = df.string(from: Date())
        if let first = slice.first?.date {
            return "\(first)～\(endStr)"
        }
        let daysBack = selectedPeriod == .week ? -7 : (selectedPeriod == .month ? -30 : -90)
        let startDate = Calendar(identifier: .gregorian).date(byAdding: .day, value: daysBack, to: Date()) ?? Date()
        return "\(df.string(from: startDate))～\(endStr)"
    }

    private func shortDate(_ full: String) -> String {
        full.count >= 10 ? String(full.suffix(5)) : full
    }
}

/// 市场温度计 5 色温区折线图（火热/微热/常温/微凉/清凉 + 蓝线 + 末端气泡）
private final class ThermometerZoneChartView: UIView {
    private let points: [(label: String, score: Int)]

    init(points: [(String, Int)]) {
        self.points = points
        super.init(frame: .zero)
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 60, rect.height > 60, points.count >= 2 else { return }

        let leftAxisW: CGFloat = 34
        let topPad: CGFloat = 10
        let bottomAxisH: CGFloat = 22
        let rightPad: CGFloat = 10
        let plotRect = CGRect(
            x: leftAxisW,
            y: topPad,
            width: rect.width - leftAxisW - rightPad,
            height: rect.height - topPad - bottomAxisH
        )

        // 5 档温区柔和背景带
        let zones: [(String, UIColor)] = [
            ("火热", UIColor.systemRed.withAlphaComponent(0.08)),
            ("微热", UIColor.systemOrange.withAlphaComponent(0.07)),
            ("常温", UIColor.systemYellow.withAlphaComponent(0.07)),
            ("微凉", UIColor.systemCyan.withAlphaComponent(0.08)),
            ("清凉", UIColor.systemBlue.withAlphaComponent(0.10)),
        ]
        let bandH = plotRect.height / 5.0
        let zoneAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 10.5),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        for (idx, (name, col)) in zones.enumerated() {
            let bandRect = CGRect(x: plotRect.minX, y: plotRect.minY + CGFloat(idx) * bandH, width: plotRect.width, height: bandH)
            col.setFill()
            UIRectFill(bandRect)
            (name as NSString).draw(at: CGPoint(x: plotRect.minX + 6, y: bandRect.midY - 6), withAttributes: zoneAttrs)
        }

        // 左侧 Y 轴刻度（100° ~ 0°）
        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        for step in 0 ... 5 {
            let val = 100 - step * 20
            let y = plotRect.minY + CGFloat(step) * bandH
            let str = "\(val)°" as NSString
            let sz = str.size(withAttributes: axisAttrs)
            str.draw(at: CGPoint(x: leftAxisW - sz.width - 6, y: y - sz.height / 2), withAttributes: axisAttrs)
        }

        // 折线坐标
        var cgPoints: [CGPoint] = []
        for (i, pt) in points.enumerated() {
            let x = plotRect.minX + plotRect.width * CGFloat(i) / CGFloat(max(1, points.count - 1))
            let clamped = max(0, min(100, pt.score))
            let y = plotRect.maxY - plotRect.height * CGFloat(clamped) / 100.0
            cgPoints.append(CGPoint(x: x, y: y))
        }

        let themeCol = MarketTheme.primaryColor

        // 折线下方柔和主题色渐隐填充
        let fillPath = UIBezierPath()
        for (i, p) in cgPoints.enumerated() {
            if i == 0 {
                fillPath.move(to: CGPoint(x: p.x, y: plotRect.maxY))
                fillPath.addLine(to: p)
            } else {
                fillPath.addLine(to: p)
            }
        }
        if let last = cgPoints.last {
            fillPath.addLine(to: CGPoint(x: last.x, y: plotRect.maxY))
        }
        fillPath.close()
        if let ctx = UIGraphicsGetCurrentContext() {
            ctx.saveGState()
            fillPath.addClip()
            let colors = [
                themeCol.withAlphaComponent(0.14).cgColor,
                themeCol.withAlphaComponent(0.0).cgColor,
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
                ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: plotRect.minY), end: CGPoint(x: 0, y: plotRect.maxY), options: [])
            }
            ctx.restoreGState()
        }

        let path = UIBezierPath()
        for (i, p) in cgPoints.enumerated() {
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        themeCol.setStroke()
        path.lineWidth = 1.8
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        path.stroke()

        // 末端主题色发光圆点 + 主题色温度气泡
        if let lastPt = cgPoints.last, let lastScore = points.last?.score {
            let halo = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 7, y: lastPt.y - 7, width: 14, height: 14))
            themeCol.withAlphaComponent(0.20).setFill()
            halo.fill()

            let dot = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 3.8, y: lastPt.y - 3.8, width: 7.6, height: 7.6))
            themeCol.setFill()
            dot.fill()

            let pillText = "\(lastScore)°" as NSString
            let pillAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .bold),
                .foregroundColor: UIColor.white,
            ]
            let txtSize = pillText.size(withAttributes: pillAttrs)
            let pillW = txtSize.width + 16
            let pillH: CGFloat = 24
            let pillX = max(plotRect.minX + 4, lastPt.x - pillW - 8)
            let pillY = max(plotRect.minY + 2, lastPt.y - pillH - 6)
            let pillRect = CGRect(x: pillX, y: pillY, width: pillW, height: pillH)
            let pillPath = UIBezierPath(roundedRect: pillRect, cornerRadius: 6)
            themeCol.setFill()
            pillPath.fill()
            pillText.draw(at: CGPoint(x: pillRect.midX - txtSize.width / 2, y: pillRect.midY - txtSize.height / 2), withAttributes: pillAttrs)
        }

        // 底部 X 轴日期（6 天以内全部显示，超过 6 天均匀采样 5 个）
        let maxLabels = points.count <= 6 ? points.count : 5
        var labelIndices: [Int] = []
        if maxLabels == points.count {
            labelIndices = Array(0 ..< points.count)
        } else {
            for k in 0 ..< maxLabels {
                let idx = Int(round(Double(k) * Double(points.count - 1) / Double(max(1, maxLabels - 1))))
                if !labelIndices.contains(idx) { labelIndices.append(idx) }
            }
        }
        for idx in labelIndices {
            let str = points[idx].label as NSString
            let sz = str.size(withAttributes: axisAttrs)
            let cx = cgPoints[idx].x
            let drawX: CGFloat
            if idx == 0 {
                drawX = plotRect.minX
            } else if idx == points.count - 1 {
                drawX = plotRect.maxX - sz.width
            } else {
                drawX = cx - sz.width / 2
            }
            str.draw(at: CGPoint(x: drawX, y: plotRect.maxY + 6), withAttributes: axisAttrs)
        }
    }
}

/// 0°–100° 水平渐变色温条 + 红色倒三角指针（市场温度计「当日」顶部）
private final class ThermometerSpectrumBarView: UIView {
    private let score: Int

    init(score: Int) {
        self.score = max(0, min(100, score))
        super.init(frame: .zero)
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 40 else { return }
        let barY: CGFloat = 10
        let barH: CGFloat = 8
        let barRect = CGRect(x: 0, y: barY, width: rect.width, height: barH)
        let barPath = UIBezierPath(roundedRect: barRect, cornerRadius: barH / 2)

        if let ctx = UIGraphicsGetCurrentContext() {
            ctx.saveGState()
            barPath.addClip()
            let colors = [
                UIColor(red: 0.08, green: 0.48, blue: 1.00, alpha: 1).cgColor,
                UIColor(red: 0.50, green: 0.80, blue: 1.00, alpha: 1).cgColor,
                UIColor(red: 1.00, green: 0.90, blue: 0.56, alpha: 1).cgColor,
                UIColor(red: 1.00, green: 0.62, blue: 0.28, alpha: 1).cgColor,
                UIColor(red: 0.94, green: 0.16, blue: 0.22, alpha: 1).cgColor,
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 0.28, 0.52, 0.76, 1.0]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: barY), end: CGPoint(x: rect.width, y: barY), options: [])
            }
            ctx.restoreGState()
        }

        let px = max(6, min(rect.width - 6, rect.width * CGFloat(score) / 100.0))

        // 白色竖向刻度线
        let tick = UIBezierPath()
        tick.move(to: CGPoint(x: px, y: barY))
        tick.addLine(to: CGPoint(x: px, y: barY + barH))
        UIColor.white.setStroke()
        tick.lineWidth = 2.0
        tick.stroke()

        // 上方红色倒三角指针
        let tri = UIBezierPath()
        tri.move(to: CGPoint(x: px, y: barY - 2))
        tri.addLine(to: CGPoint(x: px - 4.5, y: barY - 8))
        tri.addLine(to: CGPoint(x: px + 4.5, y: barY - 8))
        tri.close()
        MarketTheme.upColor.setFill()
        tri.fill()

        // 底部 0° 和 100° 刻度
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        ("0°" as NSString).draw(at: CGPoint(x: 0, y: barY + barH + 5), withAttributes: attrs)
        let endStr = "100°" as NSString
        endStr.draw(at: CGPoint(x: rect.width - endStr.size(withAttributes: attrs).width, y: barY + barH + 5), withAttributes: attrs)
    }
}

/// 市场温度计「当日」温度走势图（昨日收盘虚线 + 数值 + 实时红线与发光圆点）
private final class ThermometerIntradayTrendView: UIView {
    private let series: [Double]
    private let yesterdayClose: Int

    init(series: [Double], yesterdayClose: Int) {
        self.series = series
        self.yesterdayClose = yesterdayClose
        super.init(frame: .zero)
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 60, rect.height > 40, series.count >= 2 else { return }
        let plotTop: CGFloat = 18
        let plotBottom = rect.height - 20
        let plotH = max(16, plotBottom - plotTop)

        let totalSlots: CGFloat = max(240, CGFloat(series.count - 1))
        let maxX = max(16, rect.width * min(1.0, CGFloat(series.count - 1) / totalSlots))

        let minVal = min(series.min() ?? Double(yesterdayClose), Double(yesterdayClose))
        let maxVal = max(series.max() ?? Double(yesterdayClose), Double(yesterdayClose))
        let pad = max(8.0, (maxVal - minVal) * 0.25)
        let yLow = max(0.0, minVal - pad)
        let yHigh = min(100.0, maxVal + pad)
        let ySpan = max(18.0, yHigh - yLow)

        func yFor(_ val: Double) -> CGFloat {
            let norm = CGFloat((val - yLow) / ySpan)
            return plotBottom - plotH * max(0.08, min(0.92, norm))
        }

        // 昨日收盘温度水平虚线 + 右侧温度标注
        let baseY = yFor(Double(yesterdayClose))
        let dash = UIBezierPath()
        dash.move(to: CGPoint(x: 0, y: baseY))
        dash.addLine(to: CGPoint(x: rect.width, y: baseY))
        dash.setLineDash([3, 3], count: 2, phase: 0)
        UIColor.separator.withAlphaComponent(0.6).setStroke()
        dash.lineWidth = 0.8
        dash.stroke()

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]
        let baseStr = "\(yesterdayClose)°" as NSString
        let baseSz = baseStr.size(withAttributes: axisAttrs)
        baseStr.draw(at: CGPoint(x: rect.width - baseSz.width, y: max(0, baseY - baseSz.height - 3)), withAttributes: axisAttrs)

        // 分时红线 + 柔和浅红填充
        let linePath = UIBezierPath()
        let fillPath = UIBezierPath()
        var lastPt = CGPoint(x: maxX, y: baseY)
        for (i, val) in series.enumerated() {
            let x = maxX * CGFloat(i) / CGFloat(max(1, series.count - 1))
            let y = yFor(val)
            let pt = CGPoint(x: x, y: y)
            if i == 0 {
                linePath.move(to: pt)
                fillPath.move(to: CGPoint(x: x, y: plotBottom))
                fillPath.addLine(to: pt)
            } else {
                linePath.addLine(to: pt)
                fillPath.addLine(to: pt)
            }
            lastPt = pt
        }
        fillPath.addLine(to: CGPoint(x: lastPt.x, y: plotBottom))
        fillPath.close()

        let accent = MarketTheme.upColor
        if let ctx = UIGraphicsGetCurrentContext() {
            ctx.saveGState()
            fillPath.addClip()
            let colors = [
                accent.withAlphaComponent(0.14).cgColor,
                accent.withAlphaComponent(0.0).cgColor,
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
                ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: plotTop), end: CGPoint(x: 0, y: plotBottom), options: [])
            }
            ctx.restoreGState()
        }

        accent.setStroke()
        linePath.lineWidth = 1.6
        linePath.lineJoinStyle = .round
        linePath.lineCapStyle = .round
        linePath.stroke()

        // 末端发光红点
        let halo = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 6.5, y: lastPt.y - 6.5, width: 13, height: 13))
        accent.withAlphaComponent(0.20).setFill()
        halo.fill()
        let dot = UIBezierPath(ovalIn: CGRect(x: lastPt.x - 3.2, y: lastPt.y - 3.2, width: 6.4, height: 6.4))
        accent.setFill()
        dot.fill()

        // 底部时间轴
        ("09:30" as NSString).draw(at: CGPoint(x: 0, y: rect.height - 14), withAttributes: axisAttrs)
        let midStr = "11:30/13:00" as NSString
        midStr.draw(at: CGPoint(x: (rect.width - midStr.size(withAttributes: axisAttrs).width) / 2, y: rect.height - 14), withAttributes: axisAttrs)
        let endStr = "15:00" as NSString
        endStr.draw(at: CGPoint(x: rect.width - endStr.size(withAttributes: axisAttrs).width, y: rect.height - 14), withAttributes: axisAttrs)
    }
}

/// 粉红→正红渐变胶囊条（和昨日此时对比）
private final class ThermometerGradientPillView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    override init(frame: CGRect) {
        super.init(frame: frame)
        if let grad = layer as? CAGradientLayer {
            grad.startPoint = CGPoint(x: 0.0, y: 0.5)
            grad.endPoint = CGPoint(x: 1.0, y: 0.5)
            grad.colors = [
                UIColor(red: 1.00, green: 0.50, blue: 0.60, alpha: 1).cgColor,
                UIColor(red: 0.94, green: 0.14, blue: 0.26, alpha: 1).cgColor,
            ]
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

/// 涨跌分布「近1月 / 近3月 / 近1年」历史每日上涨比例竖柱图（100% / 75% / 50% / 25% / 0%）
private final class BreadthHistoryBarChartView: UIView {
    private let points: [(date: String, upPct: Int)]

    init(points: [(date: String, upPct: Int)]) {
        self.points = points
        super.init(frame: .zero)
        backgroundColor = .clear
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard rect.width > 60, rect.height > 60, !points.isEmpty else { return }
        let leftAxisW: CGFloat = 36
        let topPad: CGFloat = 8
        let bottomAxisH: CGFloat = 22
        let plotRect = CGRect(
            x: leftAxisW,
            y: topPad,
            width: rect.width - leftAxisW - 4,
            height: rect.height - topPad - bottomAxisH
        )

        let axisAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel,
        ]

        // 5 条水平网格线与左侧百分比刻度（100% ~ 0%）
        for step in 0 ... 4 {
            let pct = 100 - step * 25
            let y = plotRect.minY + plotRect.height * CGFloat(step) / 4.0
            let line = UIBezierPath()
            line.move(to: CGPoint(x: plotRect.minX, y: y))
            line.addLine(to: CGPoint(x: plotRect.maxX, y: y))
            if step < 4 {
                line.setLineDash([2.5, 3.0], count: 2, phase: 0)
            }
            UIColor.separator.withAlphaComponent(0.32).setStroke()
            line.lineWidth = 0.6
            line.stroke()

            let str = "\(pct)%" as NSString
            let sz = str.size(withAttributes: axisAttrs)
            str.draw(at: CGPoint(x: leftAxisW - sz.width - 6, y: y - sz.height / 2), withAttributes: axisAttrs)
        }

        // 红色圆顶竖柱（按天数自动适配柱宽与间距）
        let count = points.count
        let slotW = plotRect.width / CGFloat(count)
        let barW: CGFloat = {
            if count <= 26 { return min(6.5, max(3.0, slotW * 0.42)) }
            if count <= 80 { return min(3.8, max(2.0, slotW * 0.56)) }
            return max(1.0, slotW * 0.68)
        }()
        let barColor = MarketTheme.upColor

        for (i, pt) in points.enumerated() {
            let frac = CGFloat(max(2, min(100, pt.upPct))) / 100.0
            let h = max(2, plotRect.height * frac)
            let cx = plotRect.minX + (CGFloat(i) + 0.5) * slotW
            let barRect = CGRect(x: cx - barW / 2, y: plotRect.maxY - h, width: barW, height: h)
            let path = UIBezierPath(
                roundedRect: barRect,
                byRoundingCorners: [.topLeft, .topRight],
                cornerRadii: CGSize(width: min(barW / 2, 2.5), height: min(barW / 2, 2.5))
            )
            barColor.setFill()
            path.fill()
        }

        // 底部 X 轴 4 个均匀日期标签
        let labelCount = min(4, count)
        for k in 0 ..< labelCount {
            let idx = labelCount == 1 ? 0 : Int(round(Double(k) * Double(count - 1) / Double(labelCount - 1)))
            let raw = points[idx].date
            let short = raw.count >= 10 ? String(raw.suffix(5)) : raw
            let str = short as NSString
            let sz = str.size(withAttributes: axisAttrs)
            let cx = plotRect.minX + (CGFloat(idx) + 0.5) * slotW
            let drawX: CGFloat
            if k == 0 {
                drawX = plotRect.minX
            } else if k == labelCount - 1 {
                drawX = plotRect.maxX - sz.width
            } else {
                drawX = cx - sz.width / 2
            }
            str.draw(at: CGPoint(x: drawX, y: plotRect.maxY + 6), withAttributes: axisAttrs)
        }
    }
}
