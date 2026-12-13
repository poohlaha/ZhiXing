//
//  MarketFundDetailViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

// MARK: - 业绩走势 / 回撤修复交互图（支持点击/拖动十字线 + 坐标胶囊 + 联动顶部3项数值）

final class FundPerformanceChartView: UIView {
    var points: [FundPerfPoint] = [] { didSet { crosshairIndex = nil; setNeedsDisplay() } }
    var periodScale: Double = 1.0 { didSet { crosshairIndex = nil; setNeedsDisplay() } }
    var benchmarkShift: Double = 0.0 { didSet { setNeedsDisplay() } }
    var isDrawdownMode = false { didSet { crosshairIndex = nil; setNeedsDisplay() } }
    var maxDrawdownPct: Double = 9.64

    /// 十字线选中回调（nil 表示未选中/恢复最新汇总）
    var onCrosshairChanged: ((FundPerfPoint?) -> Void)?

    private var crosshairIndex: Int?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func clearCrosshair() {
        crosshairIndex = nil
        onCrosshairChanged?(nil)
        setNeedsDisplay()
    }

    private func scaledPoints() -> [FundPerfPoint] {
        points.enumerated().map { idx, pt in
            FundPerfPoint(
                date: pt.date,
                fundReturn: pt.fundReturn * periodScale,
                peerReturn: pt.peerReturn * periodScale,
                benchmarkReturn: (pt.benchmarkReturn + (idx > 0 ? benchmarkShift : 0)) * periodScale
            )
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent?) {
        handleTouch(touches.first)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent?) {
        handleTouch(touches.first)
    }

    private func handleTouch(_ touch: UITouch?) {
        guard !isDrawdownMode, let touch else { return }
        let pts = scaledPoints()
        guard pts.count >= 2 else { return }
        let leftInset: CGFloat = 44
        let rightInset: CGFloat = 8
        let usableW = max(1, bounds.width - leftInset - rightInset)
        let x = touch.location(in: self).x
        let ratio = max(0, min(1, (x - leftInset) / usableW))
        let idx = min(pts.count - 1, max(0, Int(round(ratio * CGFloat(pts.count - 1)))))
        crosshairIndex = idx
        onCrosshairChanged?(pts[idx])
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let pts = scaledPoints()
        guard pts.count >= 2 else { return }

        let x0: CGFloat = 44
        let x1: CGFloat = rect.width - 8
        let y0: CGFloat = 12
        let y1: CGFloat = rect.height - 26
        let usableW = max(1, x1 - x0)
        let usableH = max(1, y1 - y0)

        let allVals = pts.flatMap { [$0.fundReturn, $0.peerReturn, $0.benchmarkReturn] }
        let maxV = max(12.0, ceil((allVals.max() ?? 12) / 4.0) * 4.0)
        let minV = min(-12.0, floor((allVals.min() ?? -12) / 4.0) * 4.0)
        let span = max(1.0, maxV - minV)

        func toX(_ i: Int) -> CGFloat { x0 + usableW * CGFloat(i) / CGFloat(pts.count - 1) }
        func toY(_ v: Double) -> CGFloat { y1 - usableH * CGFloat((v - minV) / span) }

        // 网格线 + 左侧 Y 轴标签
        let ticks = [maxV, (maxV + minV) / 2, 0, minV]
        let labelAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]
        ctx.setStrokeColor(UIColor.separator.cgColor)
        ctx.setLineWidth(0.5)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        for v in ticks {
            let y = toY(v)
            ctx.move(to: CGPoint(x: x0, y: y))
            ctx.addLine(to: CGPoint(x: x1, y: y))
            let str = String(format: "%.1f%%", v) as NSString
            let sz = str.size(withAttributes: labelAttrs)
            str.draw(at: CGPoint(x: x0 - sz.width - 4, y: y - sz.height / 2), withAttributes: labelAttrs)
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        // 底部 X 轴起中终日期
        let firstD = pts.first?.date ?? ""
        let midD = pts[pts.count / 2].date
        let lastD = pts.last?.date ?? ""
        (firstD as NSString).draw(at: CGPoint(x: x0, y: y1 + 6), withAttributes: labelAttrs)
        let midSz = (midD as NSString).size(withAttributes: labelAttrs)
        (midD as NSString).draw(at: CGPoint(x: (x0 + x1 - midSz.width) / 2, y: y1 + 6), withAttributes: labelAttrs)
        let lastSz = (lastD as NSString).size(withAttributes: labelAttrs)
        (lastD as NSString).draw(at: CGPoint(x: x1 - lastSz.width, y: y1 + 6), withAttributes: labelAttrs)

        if isDrawdownMode {
            // 回撤修复模式：主线 + 回撤绿段 + 修复红段阴影
            let peakIdx = max(1, pts.count - 5)
            let troughIdx = max(peakIdx + 1, pts.count - 3)

            let shadeRect = CGRect(x: toX(troughIdx), y: y0, width: x1 - toX(troughIdx), height: usableH)
            MarketTheme.upColor.withAlphaComponent(0.09).setFill()
            ctx.fill(shadeRect)

            func strokeRange(_ range: ClosedRange<Int>, color: UIColor, width: CGFloat) {
                let p = UIBezierPath()
                for i in range {
                    let pt = CGPoint(x: toX(i), y: toY(pts[i].fundReturn))
                    if i == range.lowerBound { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                p.lineWidth = width
                color.setStroke()
                p.stroke()
            }
            strokeRange(0 ... peakIdx, color: .systemGray2, width: 1.6)
            strokeRange(peakIdx ... troughIdx, color: MarketTheme.downColor, width: 2.4)
            strokeRange(troughIdx ... (pts.count - 1), color: MarketTheme.upColor, width: 2.4)

            // 标注气泡
            drawBadge("最大回撤\(String(format: "%.2f%%", maxDrawdownPct))", at: CGPoint(x: toX(troughIdx) - 44, y: min(y1 - 20, toY(pts[troughIdx].fundReturn) + 8)), bg: MarketTheme.downColor)
            drawBadge("正在修复中", at: CGPoint(x: x1 - 74, y: y0 + 18), bg: MarketTheme.upColor)
            return
        }

        // 业绩走势 3 线：基准灰线、同类青线、本基金主题色主线
        func drawCurve(_ extractor: (FundPerfPoint) -> Double, color: UIColor, width: CGFloat) {
            let p = UIBezierPath()
            for (i, pt) in pts.enumerated() {
                let cg = CGPoint(x: toX(i), y: toY(extractor(pt)))
                if i == 0 { p.move(to: cg) } else { p.addLine(to: cg) }
            }
            p.lineWidth = width
            color.setStroke()
            p.stroke()
        }
        drawCurve(\.benchmarkReturn, color: .systemGray3, width: 1.1)
        drawCurve(\.peerReturn, color: .systemTeal, width: 1.4)
        drawCurve(\.fundReturn, color: MarketTheme.primaryColor, width: 2.2)

        // 十字线 + 左侧数值胶囊 + 底部日期胶囊
        if let idx = crosshairIndex, idx < pts.count {
            let pt = pts[idx]
            let cx = toX(idx)
            let cy = toY(pt.fundReturn)

            ctx.setStrokeColor(MarketTheme.primaryColor.cgColor)
            ctx.setLineWidth(1)
            ctx.setLineDash(phase: 0, lengths: [3, 3])
            ctx.move(to: CGPoint(x: cx, y: y0))
            ctx.addLine(to: CGPoint(x: cx, y: y1))
            ctx.move(to: CGPoint(x: x0, y: cy))
            ctx.addLine(to: CGPoint(x: x1, y: cy))
            ctx.strokePath()
            ctx.setLineDash(phase: 0, lengths: [])

            // 交叉圆点
            ctx.setFillColor(MarketTheme.primaryColor.cgColor)
            ctx.setStrokeColor(MarketTheme.cardBackground.cgColor)
            ctx.setLineWidth(2)
            ctx.addArc(center: CGPoint(x: cx, y: cy), radius: 5, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            ctx.drawPath(using: .fillStroke)

            // 左侧 Y 轴胶囊
            drawSoftPill(String(format: "%.2f%%", pt.fundReturn), center: CGPoint(x: 21, y: cy), width: 42)
            // 底部 X 轴日期胶囊
            let pillCenterX = max(x0 + 34, min(x1 - 34, cx))
            drawSoftPill(pt.date, center: CGPoint(x: pillCenterX, y: y1 + 13), width: 68)
        }
    }

    private func drawBadge(_ text: String, at origin: CGPoint, bg: UIColor) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 9.5, weight: .bold),
            .foregroundColor: UIColor.white,
        ]
        let sz = (text as NSString).size(withAttributes: attrs)
        let r = CGRect(x: origin.x, y: origin.y, width: sz.width + 12, height: sz.height + 6)
        bg.setFill()
        UIBezierPath(roundedRect: r, cornerRadius: 4).fill()
        (text as NSString).draw(at: CGPoint(x: r.minX + 6, y: r.minY + 3), withAttributes: attrs)
    }

    private func drawSoftPill(_ text: String, center: CGPoint, width: CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 9, weight: .bold),
            .foregroundColor: MarketTheme.primaryColor,
        ]
        let sz = (text as NSString).size(withAttributes: attrs)
        let r = CGRect(x: center.x - width / 2, y: center.y - 9, width: width, height: 18)
        MarketTheme.cardBackground.setFill()
        UIBezierPath(roundedRect: r, cornerRadius: 4).fill()
        MarketTheme.primarySoftBackground.setFill()
        UIBezierPath(roundedRect: r, cornerRadius: 4).fill()
        (text as NSString).draw(at: CGPoint(x: r.midX - sz.width / 2, y: r.midY - sz.height / 2), withAttributes: attrs)
    }
}

// MARK: - 基金详情主页面（支付宝同款连续滚动 + 选中皮肤头部 + 滚动吸顶锚点栏 + 主题色底部固定栏）

final class MarketFundDetailViewController: UIViewController {
    private var bundle: FundDetailBundle
    private let allPeriods = ["近1月", "近3月", "近6月", "近1年", "近3年", "近5年", "近10年", "成立来(8年99天)", "今年来(346天)"]
    private let quickPeriods = ["近1月", "近3月", "近6月", "近1年", "近3年"]
    private let benchmarks = ["沪深300", "中证500", "创业板指"]

    private var selectedPeriod = "近1年"
    private var benchmarkIndex = 0
    private var inlinePerfTabIndex = 0 // 0=历史业绩, 1=历史净值, 2=定投收益, 3=历史分红
    private var holdingsExpanded = false

    // 顶部皮肤固定栏 + 吸顶锚点栏
    private let topSkinContainer = UIView()
    private let topSkinBackdrop = MineHeaderSkinBackdropView()
    private let stickyTitleStack = UIStackView()
    private let anchorBar = UIStackView()
    private var anchorBarHeightConstraint: NSLayoutConstraint?
    private var anchorButtons: [UIButton] = []

    // 滚动主体
    private let scrollView = UIScrollView()
    private let heroSkinBackdrop = MineHeaderSkinBackdropView()
    private let mainStack = UIStackView()

    // 4个锚点分区容器
    private let perfSection = UIStackView()
    private let holdSection = UIStackView()
    private let profileSection = UIStackView()
    private let rulesSection = UIStackView()

    /// 额度提醒按钮
    private let quotaRemindButton = UIButton(type: .system)

    // 业绩走势/回撤图控件
    private let chartModeSeg = UISegmentedControl(items: ["业绩走势", "回撤修复"])
    private let perfLegendBox = UIControl()
    private let perfCrossDateLbl = UILabel()
    private let perfMainValLbl = UILabel()
    private let perfPeerValLbl = UILabel()
    private let perfBenchNameLbl = UILabel()
    private let perfBenchValLbl = UILabel()
    private let drawdownHeaderStack = UIStackView()
    private let perfChartView = FundPerformanceChartView()
    private var quickPeriodButtons: [UIButton] = []

    // 内联 4-Tab 业绩卡片
    private var inlinePerfButtons: [UIButton] = []
    private let inlinePerfBodyStack = UIStackView()

    /// 重仓股票容器
    private let inlineHoldingsListStack = UIStackView()

    // 底部固定栏
    private let bottomWatchBtn = UIButton(type: .system)
    private let bottomHoldBtn = UIButton(type: .system)

    init(quote: MarketQuote) {
        bundle = MarketService.shared.fundDetailBundle(for: quote)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground

        setupTopSkinBar()
        setupBottomBar()
        setupScrollContent()
        applyCurrentSkin()
        updateWatchAndHoldingButtons()
        updateQuotaRemindButton()
        updatePerfChart()
        renderInlinePerfTab()
        renderInlineHoldings()
        fetchLiveFundBundle()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyCurrentSkin),
            name: MineHeaderSkinManager.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleStoreChanged),
            name: MarketStore.didChangeNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
        updateWatchAndHoldingButtons()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    private func fetchLiveFundBundle() {
        MarketService.shared.fetchLiveFundDetailBundle(for: bundle.quote) { [weak self] updated in
            guard let self else { return }
            self.bundle = updated
            self.perfChartView.points = updated.perfSeries
            self.updatePerfChart()
            self.renderInlinePerfTab()

            // 刷新「基金档案」与「基金经理」（展示实时拉取的基金经理与真实头像）
            self.profileSection.arrangedSubviews.forEach { $0.removeFromSuperview() }
            self.profileSection.addArrangedSubview(self.buildProfileSummaryCard())
            self.profileSection.addArrangedSubview(self.buildManagersInlineCard())
        }
    }

    @objc private func applyCurrentSkin() {
        let skin = MineHeaderSkinManager.shared.currentSkin()
        topSkinBackdrop.apply(skin: skin)
        heroSkinBackdrop.apply(skin: skin)
    }

    @objc private func handleStoreChanged() {
        updateWatchAndHoldingButtons()
        updateQuotaRemindButton()
    }

    // MARK: - 顶部皮肤固定栏 + 滚动吸顶锚点栏

    private func setupTopSkinBar() {
        topSkinContainer.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.clipsToBounds = true
        view.addSubview(topSkinContainer)

        topSkinBackdrop.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.addSubview(topSkinBackdrop)

        let navRow = UIView()
        navRow.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.addSubview(navRow)

        let backBtn = UIButton(type: .system)
        backBtn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)), for: .normal)
        backBtn.tintColor = .white
        backBtn.translatesAutoresizingMaskIntoConstraints = false
        backBtn.addTarget(self, action: #selector(goBack), for: .touchUpInside)

        let searchBtn = UIButton(type: .system)
        searchBtn.setImage(UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium)), for: .normal)
        searchBtn.tintColor = .white
        searchBtn.translatesAutoresizingMaskIntoConstraints = false
        searchBtn.addTarget(self, action: #selector(openSearch), for: .touchUpInside)

        let stickyName = UILabel()
        stickyName.text = bundle.quote.name
        stickyName.font = .systemFont(ofSize: 14.5, weight: .bold)
        stickyName.textColor = .white
        stickyName.textAlignment = .center

        let stickyCode = UILabel()
        stickyCode.text = bundle.quote.code
        stickyCode.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        stickyCode.textColor = UIColor.white.withAlphaComponent(0.85)
        stickyCode.textAlignment = .center

        stickyTitleStack.axis = .vertical
        stickyTitleStack.alignment = .center
        stickyTitleStack.alpha = 0
        stickyTitleStack.addArrangedSubview(stickyName)
        stickyTitleStack.addArrangedSubview(stickyCode)
        stickyTitleStack.translatesAutoresizingMaskIntoConstraints = false

        navRow.addSubview(backBtn)
        navRow.addSubview(stickyTitleStack)
        navRow.addSubview(searchBtn)

        // 向下滚动才出现的 业绩 / 持仓 / 档案 / 规则 锚点栏
        anchorBar.axis = .horizontal
        anchorBar.distribution = .fillEqually
        anchorBar.alpha = 0
        anchorBar.clipsToBounds = true
        anchorBar.translatesAutoresizingMaskIntoConstraints = false
        topSkinContainer.addSubview(anchorBar)

        for (idx, title) in ["业绩", "持仓", "档案", "规则"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: idx == 0 ? .bold : .medium)
            b.setTitleColor(idx == 0 ? .white : UIColor.white.withAlphaComponent(0.72), for: .normal)
            b.tag = idx
            b.addTarget(self, action: #selector(anchorTapped(_:)), for: .touchUpInside)
            anchorButtons.append(b)
            anchorBar.addArrangedSubview(b)
        }

        let anchorH = anchorBar.heightAnchor.constraint(equalToConstant: 0)
        anchorBarHeightConstraint = anchorH

        NSLayoutConstraint.activate([
            topSkinContainer.topAnchor.constraint(equalTo: view.topAnchor),
            topSkinContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topSkinContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            topSkinBackdrop.topAnchor.constraint(equalTo: topSkinContainer.topAnchor),
            topSkinBackdrop.leadingAnchor.constraint(equalTo: topSkinContainer.leadingAnchor),
            topSkinBackdrop.trailingAnchor.constraint(equalTo: topSkinContainer.trailingAnchor),
            topSkinBackdrop.bottomAnchor.constraint(equalTo: topSkinContainer.bottomAnchor),

            navRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            navRow.leadingAnchor.constraint(equalTo: topSkinContainer.leadingAnchor),
            navRow.trailingAnchor.constraint(equalTo: topSkinContainer.trailingAnchor),
            navRow.heightAnchor.constraint(equalToConstant: 44),

            backBtn.leadingAnchor.constraint(equalTo: navRow.leadingAnchor, constant: 12),
            backBtn.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            backBtn.widthAnchor.constraint(equalToConstant: 36),
            backBtn.heightAnchor.constraint(equalToConstant: 36),

            searchBtn.trailingAnchor.constraint(equalTo: navRow.trailingAnchor, constant: -12),
            searchBtn.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            searchBtn.widthAnchor.constraint(equalToConstant: 36),
            searchBtn.heightAnchor.constraint(equalToConstant: 36),

            stickyTitleStack.leadingAnchor.constraint(equalTo: backBtn.trailingAnchor, constant: 8),
            stickyTitleStack.trailingAnchor.constraint(equalTo: searchBtn.leadingAnchor, constant: -8),
            stickyTitleStack.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),

            anchorBar.topAnchor.constraint(equalTo: navRow.bottomAnchor),
            anchorBar.leadingAnchor.constraint(equalTo: topSkinContainer.leadingAnchor),
            anchorBar.trailingAnchor.constraint(equalTo: topSkinContainer.trailingAnchor),
            anchorBar.bottomAnchor.constraint(equalTo: topSkinContainer.bottomAnchor),
            anchorH,
        ])
    }

    // MARK: - 底部固定栏（PK 对比 + 加自选/取消自选 + 主题色「记持仓」）

    private let bottomBar = UIView()

    private func setupBottomBar() {
        bottomBar.backgroundColor = MarketTheme.cardBackground
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBar)

        let topLine = UIView()
        topLine.backgroundColor = .separator
        topLine.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(topLine)

        let pkBtn = makeBottomIconButton(icon: "arrow.left.arrow.right.square", title: "对比", action: #selector(openCompare))
        bottomWatchBtn.addTarget(self, action: #selector(toggleWatch), for: .touchUpInside)
        bottomWatchBtn.titleLabel?.font = .systemFont(ofSize: 11, weight: .medium)
        bottomWatchBtn.titleLabel?.numberOfLines = 2
        bottomWatchBtn.titleLabel?.textAlignment = .center
        bottomWatchBtn.setTitleColor(.label, for: .normal)
        bottomWatchBtn.widthAnchor.constraint(equalToConstant: 58).isActive = true

        bottomHoldBtn.backgroundColor = MarketTheme.primaryColor
        bottomHoldBtn.setTitleColor(.white, for: .normal)
        bottomHoldBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        bottomHoldBtn.layer.cornerRadius = 21
        bottomHoldBtn.heightAnchor.constraint(equalToConstant: 42).isActive = true
        bottomHoldBtn.addTarget(self, action: #selector(promptRecordHolding), for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [pkBtn, bottomWatchBtn, bottomHoldBtn])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.addSubview(row)

        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            topLine.topAnchor.constraint(equalTo: bottomBar.topAnchor),
            topLine.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor),
            topLine.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor),
            topLine.heightAnchor.constraint(equalToConstant: 0.5),

            row.topAnchor.constraint(equalTo: bottomBar.topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: bottomBar.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: bottomBar.trailingAnchor, constant: -14),
            row.bottomAnchor.constraint(equalTo: bottomBar.safeAreaLayoutGuide.bottomAnchor, constant: -8),
        ])
    }

    private func makeBottomIconButton(icon: String, title: String, action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: icon)
        config.title = title
        config.imagePlacement = .top
        config.imagePadding = 2
        config.baseForegroundColor = .label
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 10.5, weight: .medium)
            return out
        }
        btn.configuration = config
        btn.widthAnchor.constraint(equalToConstant: 52).isActive = true
        btn.addTarget(self, action: action, for: .touchUpInside)
        return btn
    }

    // MARK: - 单页连续滚动内容

    private func setupScrollContent() {
        scrollView.delegate = self
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(container)

        // 顶部皮肤大头部（随滚动滚走）
        let heroHeader = UIView()
        heroHeader.clipsToBounds = true
        heroHeader.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(heroHeader)

        heroSkinBackdrop.translatesAutoresizingMaskIntoConstraints = false
        heroHeader.addSubview(heroSkinBackdrop)

        let subLbl = UILabel()
        subLbl.text = "\(bundle.quote.code) ｜ \(bundle.fundTypeText) ｜ \(bundle.riskLevelText)"
        subLbl.font = .systemFont(ofSize: 12)
        subLbl.textColor = UIColor.white.withAlphaComponent(0.88)
        subLbl.setContentHuggingPriority(.required, for: .vertical)

        let nameLbl = UILabel()
        nameLbl.text = bundle.quote.name
        nameLbl.font = .systemFont(ofSize: 20, weight: .bold)
        nameLbl.textColor = .white
        nameLbl.numberOfLines = 2
        nameLbl.setContentHuggingPriority(.required, for: .vertical)

        let heroTextStack = UIStackView(arrangedSubviews: [subLbl, nameLbl])
        heroTextStack.axis = .vertical
        heroTextStack.spacing = 6
        heroTextStack.translatesAutoresizingMaskIntoConstraints = false
        heroHeader.addSubview(heroTextStack)

        mainStack.axis = .vertical
        mainStack.spacing = 12
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(mainStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topSkinContainer.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            container.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            container.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),

            heroHeader.topAnchor.constraint(equalTo: container.topAnchor),
            heroHeader.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            heroHeader.trailingAnchor.constraint(equalTo: container.trailingAnchor),

            heroSkinBackdrop.topAnchor.constraint(equalTo: heroHeader.topAnchor),
            heroSkinBackdrop.leadingAnchor.constraint(equalTo: heroHeader.leadingAnchor),
            heroSkinBackdrop.trailingAnchor.constraint(equalTo: heroHeader.trailingAnchor),
            heroSkinBackdrop.bottomAnchor.constraint(equalTo: heroHeader.bottomAnchor),

            heroTextStack.topAnchor.constraint(equalTo: heroHeader.topAnchor, constant: 6),
            heroTextStack.leadingAnchor.constraint(equalTo: heroHeader.leadingAnchor, constant: 16),
            heroTextStack.trailingAnchor.constraint(equalTo: heroHeader.trailingAnchor, constant: -16),
            heroTextStack.bottomAnchor.constraint(equalTo: heroHeader.bottomAnchor, constant: -28),

            mainStack.topAnchor.constraint(equalTo: heroHeader.bottomAnchor, constant: -16),
            mainStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            mainStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
            mainStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24),
        ])

        // 4列核心收益指标卡（近1年/近3年 → 历史业绩；日涨跌幅/净值 → 历史净值）
        mainStack.addArrangedSubview(buildHeroMetricsCard())

        // 1. 业绩区
        perfSection.axis = .vertical
        perfSection.spacing = 12
        if bundle.dailyQuotaYuan != nil {
            perfSection.addArrangedSubview(buildQuotaTrackingCard())
        }
        perfSection.addArrangedSubview(buildPerformanceChartCard())
        perfSection.addArrangedSubview(buildInlinePerf4TabCard())
        mainStack.addArrangedSubview(perfSection)

        // 2. 持仓区（单卡片对齐截图）
        holdSection.axis = .vertical
        holdSection.spacing = 12
        holdSection.addArrangedSubview(buildHoldingsCard())
        mainStack.addArrangedSubview(holdSection)

        // 3. 档案 & 基金经理区
        profileSection.axis = .vertical
        profileSection.spacing = 12
        profileSection.addArrangedSubview(buildProfileSummaryCard())
        profileSection.addArrangedSubview(buildManagersInlineCard())
        mainStack.addArrangedSubview(profileSection)

        // 4. 交易规则区
        rulesSection.axis = .vertical
        rulesSection.spacing = 12
        rulesSection.addArrangedSubview(buildRulesSummaryCard())
        mainStack.addArrangedSubview(rulesSection)
    }

    private func buildHeroMetricsCard() -> UIView {
        let card = makeCard()
        let row = UIStackView(arrangedSubviews: [
            makeClickableMetric(val: MarketTheme.formatPercent(bundle.oneYearPct), lbl: "近1年涨跌", color: MarketTheme.changeColor(for: bundle.oneYearPct)) { [weak self] in
                self?.openFundHistory(initialTab: 0)
            },
            makeClickableMetric(val: MarketTheme.formatPercent(bundle.threeYearPct), lbl: "近3年涨跌", color: MarketTheme.changeColor(for: bundle.threeYearPct)) { [weak self] in
                self?.openFundHistory(initialTab: 0)
            },
            makeClickableMetric(val: MarketTheme.formatPercent(bundle.quote.changePercent), lbl: "日涨跌幅", color: MarketTheme.changeColor(for: bundle.quote.changePercent)) { [weak self] in
                self?.openFundHistory(initialTab: 1)
            },
            makeClickableMetric(val: bundle.quote.formattedPrice, lbl: "净值 \(bundle.navDateText)", color: .label) { [weak self] in
                self?.openFundHistory(initialTab: 1)
            },
        ])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)
        pin(row, in: card, inset: 12)
        return card
    }

    private func makeClickableMetric(val: String, lbl: String, color: UIColor, action: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let v = UILabel()
        v.text = val
        v.font = .monospacedDigitSystemFont(ofSize: 15.5, weight: .bold)
        v.textColor = color
        v.adjustsFontSizeToFitWidth = true
        let l = UILabel()
        l.text = lbl
        l.font = .systemFont(ofSize: 11)
        l.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [v, l])
        s.axis = .vertical
        s.spacing = 4
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        pin(s, in: ctrl, inset: 2)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    // MARK: - 额度追踪卡片 + 变动提醒底窗

    private func buildQuotaTrackingCard() -> UIView {
        let card = makeCard()
        let titleLbl = UILabel()
        titleLbl.text = "额度追踪"
        titleLbl.font = .systemFont(ofSize: 15, weight: .bold)

        quotaRemindButton.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
        quotaRemindButton.layer.cornerRadius = 12
        quotaRemindButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 10, bottom: 4, right: 10)
        quotaRemindButton.addTarget(self, action: #selector(quotaRemindTapped), for: .touchUpInside)

        let head = UIStackView(arrangedSubviews: [titleLbl, quotaRemindButton, UIView()])
        head.axis = .horizontal
        head.alignment = .center
        head.spacing = 8

        let quota = bundle.dailyQuotaYuan ?? 100
        let desc = NSMutableAttributedString(
            string: "单日限额 ",
            attributes: [.font: UIFont.systemFont(ofSize: 13), .foregroundColor: UIColor.secondaryLabel]
        )
        desc.append(NSAttributedString(
            string: "\(quota) 元",
            attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 15.5, weight: .bold), .foregroundColor: MarketTheme.upColor]
        ))
        let descLbl = UILabel()
        descLbl.attributedText = desc

        let s = UIStackView(arrangedSubviews: [head, descLbl])
        s.axis = .vertical
        s.spacing = 8
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func updateQuotaRemindButton() {
        let enabled = MarketStore.shared.isQuotaRemindEnabled(for: bundle.quote.id)
        quotaRemindButton.setTitle(enabled ? "✓ 已开提醒" : "🔔 变动提醒", for: .normal)
        quotaRemindButton.backgroundColor = enabled ? MarketTheme.primarySoftBackground : MarketTheme.softFill
        quotaRemindButton.setTitleColor(enabled ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
    }

    @objc private func quotaRemindTapped() {
        if MarketStore.shared.isQuotaRemindEnabled(for: bundle.quote.id) {
            MarketStore.shared.setQuotaRemindEnabled(false, fund: bundle.quote, quotaYuan: bundle.dailyQuotaYuan)
            return
        }
        let sheet = FundQuotaRemindSheetViewController(fund: bundle.quote, quotaYuan: bundle.dailyQuotaYuan)
        sheet.modalPresentationStyle = .overFullScreen
        sheet.modalTransitionStyle = .crossDissolve
        present(sheet, animated: true)
    }

    // MARK: - 业绩走势 / 回撤修复图卡片

    private func buildPerformanceChartCard() -> UIView {
        let card = makeCard()

        chartModeSeg.selectedSegmentIndex = 0
        chartModeSeg.addTarget(self, action: #selector(chartModeChanged), for: .valueChanged)

        // 顶部图例（点击清除十字线）
        perfLegendBox.layer.cornerRadius = 10
        perfLegendBox.addTarget(self, action: #selector(clearPerfCrosshair), for: .touchUpInside)

        perfCrossDateLbl.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .medium)
        perfCrossDateLbl.textColor = .secondaryLabel
        perfCrossDateLbl.isHidden = true

        let col1 = makeLegendCol(title: "— 本基金", titleColor: MarketTheme.primaryColor, valLabel: perfMainValLbl)
        let col2 = makeLegendCol(title: "— 同类平均", titleColor: .systemTeal, valLabel: perfPeerValLbl)

        let col3Ctrl = UIControl()
        perfBenchNameLbl.text = "— 沪深300 ⌄"
        perfBenchNameLbl.font = .systemFont(ofSize: 11, weight: .bold)
        perfBenchNameLbl.textColor = .secondaryLabel
        perfBenchValLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        let col3Stack = UIStackView(arrangedSubviews: [perfBenchNameLbl, perfBenchValLbl])
        col3Stack.axis = .vertical
        col3Stack.spacing = 2
        col3Stack.isUserInteractionEnabled = false
        col3Stack.translatesAutoresizingMaskIntoConstraints = false
        col3Ctrl.addSubview(col3Stack)
        pin(col3Stack, in: col3Ctrl, inset: 0)
        col3Ctrl.addTarget(self, action: #selector(cycleBenchmark), for: .touchUpInside)

        let legendRow = UIStackView(arrangedSubviews: [col1, col2, col3Ctrl])
        legendRow.axis = .horizontal
        legendRow.distribution = .fillEqually
        legendRow.spacing = 6

        let legendWrap = UIStackView(arrangedSubviews: [perfCrossDateLbl, legendRow])
        legendWrap.axis = .vertical
        legendWrap.spacing = 4
        legendWrap.translatesAutoresizingMaskIntoConstraints = false
        perfLegendBox.addSubview(legendWrap)
        pin(legendWrap, in: perfLegendBox, inset: 8)

        // 回撤修复顶部指标
        drawdownHeaderStack.axis = .horizontal
        drawdownHeaderStack.distribution = .fillEqually
        drawdownHeaderStack.isHidden = true
        drawdownHeaderStack.addArrangedSubview(makeSimpleKV("— 最大回撤", String(format: "%.2f%%", bundle.maxDrawdownPct)))
        drawdownHeaderStack.addArrangedSubview(makeSimpleKV("■ 最大回撤修复天数", bundle.drawdownRecoveryText))

        perfChartView.points = bundle.perfSeries
        perfChartView.maxDrawdownPct = bundle.maxDrawdownPct
        perfChartView.translatesAutoresizingMaskIntoConstraints = false
        perfChartView.heightAnchor.constraint(equalToConstant: 168).isActive = true
        perfChartView.onCrosshairChanged = { [weak self] pt in
            self?.updatePerfLegend(for: pt)
        }

        // 周期快捷栏 + 右侧 ⌄ 展开完整周期弹窗
        let periodRow = UIStackView()
        periodRow.axis = .horizontal
        periodRow.spacing = 4
        periodRow.alignment = .center

        let quickStack = UIStackView()
        quickStack.axis = .horizontal
        quickStack.distribution = .fillEqually
        quickStack.spacing = 4
        for p in quickPeriods {
            let b = UIButton(type: .system)
            b.setTitle(p, for: .normal)
            b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            b.layer.cornerRadius = 12
            b.heightAnchor.constraint(equalToConstant: 28).isActive = true
            b.addAction(UIAction { [weak self] _ in
                self?.applyPeriod(p)
            }, for: .touchUpInside)
            quickPeriodButtons.append(b)
            quickStack.addArrangedSubview(b)
        }

        let morePeriodBtn = UIButton(type: .system)
        morePeriodBtn.setImage(UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold)), for: .normal)
        morePeriodBtn.tintColor = .secondaryLabel
        morePeriodBtn.backgroundColor = MarketTheme.softFill
        morePeriodBtn.layer.cornerRadius = 14
        morePeriodBtn.widthAnchor.constraint(equalToConstant: 28).isActive = true
        morePeriodBtn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        morePeriodBtn.addTarget(self, action: #selector(openPeriodSheet), for: .touchUpInside)

        periodRow.addArrangedSubview(quickStack)
        periodRow.addArrangedSubview(morePeriodBtn)

        let s = UIStackView(arrangedSubviews: [chartModeSeg, perfLegendBox, drawdownHeaderStack, perfChartView, periodRow])
        s.axis = .vertical
        s.spacing = 10
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func makeLegendCol(title: String, titleColor: UIColor, valLabel: UILabel) -> UIView {
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11, weight: .bold)
        t.textColor = titleColor
        valLabel.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        let s = UIStackView(arrangedSubviews: [t, valLabel])
        s.axis = .vertical
        s.spacing = 2
        return s
    }

    private func makeSimpleKV(_ k: String, _ v: String) -> UIView {
        let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 11); kl.textColor = .secondaryLabel
        let vl = UILabel(); vl.text = v; vl.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        let s = UIStackView(arrangedSubviews: [kl, vl])
        s.axis = .vertical
        s.spacing = 3
        return s
    }

    @objc private func chartModeChanged() {
        let isDD = chartModeSeg.selectedSegmentIndex == 1
        perfLegendBox.isHidden = isDD
        drawdownHeaderStack.isHidden = !isDD
        perfChartView.isDrawdownMode = isDD
    }

    @objc private func clearPerfCrosshair() {
        perfChartView.clearCrosshair()
    }

    @objc private func cycleBenchmark() {
        benchmarkIndex = (benchmarkIndex + 1) % benchmarks.count
        perfBenchNameLbl.text = "— \(benchmarks[benchmarkIndex]) ⌄"
        perfChartView.benchmarkShift = Double(benchmarkIndex) * 1.4
        updatePerfLegend(for: nil)
    }

    private func applyPeriod(_ p: String) {
        selectedPeriod = p
        updatePerfChart()
    }

    private func updatePerfChart() {
        let scaleMap: [String: Double] = ["近1月": 0.35, "近3月": 0.55, "近6月": 0.75, "近1年": 1.0, "近3年": 2.1, "近5年": 3.2, "近10年": 5.0]
        perfChartView.periodScale = scaleMap[selectedPeriod] ?? 1.0
        for (i, b) in quickPeriodButtons.enumerated() {
            let on = quickPeriods[i] == selectedPeriod
            b.backgroundColor = on ? MarketTheme.primarySoftBackground : .clear
            b.setTitleColor(on ? MarketTheme.primaryColor : .secondaryLabel, for: .normal)
        }
        updatePerfLegend(for: nil)
    }

    private func updatePerfLegend(for point: FundPerfPoint?) {
        let active: FundPerfPoint
        if let point {
            active = point
            perfLegendBox.backgroundColor = MarketTheme.primarySoftBackground
            perfCrossDateLbl.isHidden = false
            perfCrossDateLbl.text = point.date
        } else {
            let last = bundle.perfSeries.last ?? FundPerfPoint(date: "", fundReturn: 0, peerReturn: 0, benchmarkReturn: 0)
            let s = perfChartView.periodScale
            active = FundPerfPoint(
                date: last.date,
                fundReturn: last.fundReturn * s,
                peerReturn: last.peerReturn * s,
                benchmarkReturn: (last.benchmarkReturn + Double(benchmarkIndex) * 1.4) * s
            )
            perfLegendBox.backgroundColor = .clear
            perfCrossDateLbl.isHidden = true
        }
        perfMainValLbl.text = MarketTheme.formatPercent(active.fundReturn)
        perfMainValLbl.textColor = MarketTheme.changeColor(for: active.fundReturn)
        perfPeerValLbl.text = MarketTheme.formatPercent(active.peerReturn)
        perfPeerValLbl.textColor = MarketTheme.changeColor(for: active.peerReturn)
        perfBenchValLbl.text = MarketTheme.formatPercent(active.benchmarkReturn)
        perfBenchValLbl.textColor = MarketTheme.changeColor(for: active.benchmarkReturn)
    }

    @objc private func openPeriodSheet() {
        let sheet = FundPeriodPickerSheetViewController(periods: allPeriods, selected: selectedPeriod) { [weak self] picked in
            self?.applyPeriod(picked)
        }
        sheet.modalPresentationStyle = .overFullScreen
        sheet.modalTransitionStyle = .crossDissolve
        present(sheet, animated: true)
    }

    // MARK: - 内联 4-Tab 业绩卡（历史业绩 / 历史净值 / 定投收益[仅普通定投] / 历史分红 + ›）

    private func buildInlinePerf4TabCard() -> UIView {
        let card = makeCard()
        let tabRow = UIStackView()
        tabRow.axis = .horizontal
        tabRow.alignment = .center
        tabRow.spacing = 10

        for (idx, title) in ["历史业绩", "历史净值", "定投收益", "历史分红"].enumerated() {
            let b = UIButton(type: .system)
            b.setTitle(title, for: .normal)
            b.tag = idx
            b.addTarget(self, action: #selector(inlinePerfTabTapped(_:)), for: .touchUpInside)
            inlinePerfButtons.append(b)
            tabRow.addArrangedSubview(b)
        }
        tabRow.addArrangedSubview(UIView())

        let moreBtn = UIButton(type: .system)
        moreBtn.setImage(UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)), for: .normal)
        moreBtn.tintColor = .secondaryLabel
        moreBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.openFundHistory(initialTab: self.inlinePerfTabIndex)
        }, for: .touchUpInside)
        tabRow.addArrangedSubview(moreBtn)

        let divider = UIView()
        divider.backgroundColor = .separator
        divider.heightAnchor.constraint(equalToConstant: 0.5).isActive = true

        inlinePerfBodyStack.axis = .vertical
        inlinePerfBodyStack.spacing = 10

        let s = UIStackView(arrangedSubviews: [tabRow, divider, inlinePerfBodyStack])
        s.axis = .vertical
        s.spacing = 10
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    @objc private func inlinePerfTabTapped(_ sender: UIButton) {
        inlinePerfTabIndex = sender.tag
        renderInlinePerfTab()
    }

    private func renderInlinePerfTab() {
        for (i, b) in inlinePerfButtons.enumerated() {
            let on = i == inlinePerfTabIndex
            b.titleLabel?.font = .systemFont(ofSize: 13, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .label : .secondaryLabel, for: .normal)
        }
        inlinePerfBodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        FundHistoryTableBuilder.populate(into: inlinePerfBodyStack, bundle: bundle, tabIndex: inlinePerfTabIndex, isFullPage: false)
    }

    // MARK: - 基金持仓单卡片（对齐截图：基金持仓 > + 资产分布 + 重仓股票 + 展开前10大重仓股票 ⌄）

    private func buildHoldingsCard() -> UIView {
        let card = makeCard()

        let headerCtrl = makeSectionHeader(title: "基金持仓", trailing: "›") { [weak self] in
            self?.openHoldingsFull()
        }
        let assetSub = makeSubLinkHeader(left: "资产分布 ›", right: "更新于\(bundle.quarters.first?.quarterDate ?? "2026-09-30")") { [weak self] in
            self?.openHoldingsFull()
        }

        let assetBox = UIControl()
        assetBox.backgroundColor = MarketTheme.softFill
        assetBox.layer.cornerRadius = 10
        let assetRow = UIStackView()
        assetRow.axis = .horizontal
        assetRow.distribution = .fillEqually
        assetRow.isUserInteractionEnabled = false
        assetRow.translatesAutoresizingMaskIntoConstraints = false
        let slices = bundle.quarters.first?.assets ?? []
        for (idx, sl) in slices.enumerated() {
            let n = UILabel()
            n.text = sl.name
            n.font = .systemFont(ofSize: 12, weight: idx == 0 ? .bold : .regular)
            n.textColor = idx == 0 ? MarketTheme.primaryColor : .secondaryLabel
            let p = UILabel()
            p.text = String(format: "%.2f%%", sl.percent)
            p.font = .monospacedDigitSystemFont(ofSize: 13, weight: idx == 0 ? .heavy : .semibold)
            p.textColor = idx == 0 ? MarketTheme.primaryColor : .secondaryLabel
            let col = UIStackView(arrangedSubviews: [n, p])
            col.axis = .vertical
            col.spacing = 3
            assetRow.addArrangedSubview(col)
        }
        assetBox.addSubview(assetRow)
        pin(assetRow, in: assetBox, inset: 10)
        assetBox.addAction(UIAction { [weak self] _ in self?.openHoldingsFull() }, for: .touchUpInside)

        let stockSub = makeSubLinkHeader(left: "重仓股票 ›", right: "更新于\(bundle.quarters.first?.quarterDate ?? "2026-09-30")") { [weak self] in
            self?.openHoldingsFull()
        }

        let tableHead = make4ColRow("股票简称", "涨跌幅", "持仓占比", "较上季度变化", isHeader: true)
        inlineHoldingsListStack.axis = .vertical
        inlineHoldingsListStack.spacing = 5

        let s = UIStackView(arrangedSubviews: [headerCtrl, assetSub, assetBox, stockSub, tableHead, inlineHoldingsListStack])
        s.axis = .vertical
        s.spacing = 10
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func renderInlineHoldings() {
        inlineHoldingsListStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let all = bundle.quarters.first?.stocks ?? []
        let display = holdingsExpanded ? all : Array(all.prefix(4))
        for item in display {
            let row = FundHoldingStockRowView(item: item)
            row.onTap = { [weak self] in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: item.quote), animated: true)
            }
            inlineHoldingsListStack.addArrangedSubview(row)
        }

        let toggleBtn = UIButton(type: .system)
        toggleBtn.setTitle(holdingsExpanded ? "收起重仓股票 ⌃" : "展开前10大重仓股票 ⌄", for: .normal)
        toggleBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        toggleBtn.setTitleColor(.secondaryLabel, for: .normal)
        toggleBtn.contentEdgeInsets = UIEdgeInsets(top: 8, left: 0, bottom: 2, right: 0)
        toggleBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.holdingsExpanded.toggle()
            self.renderInlineHoldings()
        }, for: .touchUpInside)
        inlineHoldingsListStack.addArrangedSubview(toggleBtn)
    }

    // MARK: - 基金档案双卡（基金规模 4 柱图 + 个人/机构持有）

    private func buildProfileSummaryCard() -> UIView {
        let card = makeCard()
        let header = makeSectionHeader(title: "基金档案", trailing: "概况、公告、规模、分红 ›") { [weak self] in
            self?.openProfileFull(initialTab: 0)
        }

        let estDate = UILabel()
        estDate.text = "基金成立于\(bundle.establishedDate)"
        estDate.font = .systemFont(ofSize: 12)
        estDate.textColor = .secondaryLabel

        let estAge = UILabel()
        estAge.text = bundle.establishedAgeText
        estAge.font = .systemFont(ofSize: 15, weight: .bold)

        // 左卡：基金规模 + 4柱图 + 当前规模
        let leftBox = UIControl()
        leftBox.backgroundColor = MarketTheme.softFill
        leftBox.layer.cornerRadius = 12
        leftBox.addAction(UIAction { [weak self] _ in self?.openProfileFull(initialTab: 2) }, for: .touchUpInside)

        let scaleTitle = UILabel()
        scaleTitle.text = String(format: "基金规模 %.2f亿", bundle.scaleYi)
        scaleTitle.font = .systemFont(ofSize: 13.5, weight: .bold)
        let scaleSub = UILabel()
        scaleSub.text = String(format: "较上季度增长%.2f亿", bundle.scaleDeltaYi)
        scaleSub.font = .systemFont(ofSize: 11)
        scaleSub.textColor = .secondaryLabel

        let barsStack = UIStackView()
        barsStack.axis = .horizontal
        barsStack.distribution = .fillEqually
        barsStack.alignment = .bottom
        barsStack.spacing = 8
        barsStack.heightAnchor.constraint(equalToConstant: 66).isActive = true
        let maxS = max(1, bundle.scaleHistory.map(\.scaleYi).max() ?? 1)
        for (idx, pt) in bundle.scaleHistory.enumerated() {
            let isLast = idx == bundle.scaleHistory.count - 1
            let col = UIStackView()
            col.axis = .vertical
            col.alignment = .center
            col.spacing = 3
            if isLast {
                let tag = UILabel()
                tag.text = "当前规模"
                tag.font = .systemFont(ofSize: 8.5, weight: .semibold)
                tag.textColor = MarketTheme.primaryColor
                col.addArrangedSubview(tag)
            }
            let bar = UIView()
            bar.backgroundColor = isLast ? MarketTheme.primaryColor : UIColor.systemGray4
            bar.layer.cornerRadius = 4
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.widthAnchor.constraint(equalToConstant: 24).isActive = true
            bar.heightAnchor.constraint(equalToConstant: max(12, CGFloat(pt.scaleYi / maxS) * 48)).isActive = true
            col.addArrangedSubview(bar)
            barsStack.addArrangedSubview(col)
        }

        let leftInner = UIStackView(arrangedSubviews: [scaleTitle, scaleSub, UIView(), barsStack])
        leftInner.axis = .vertical
        leftInner.spacing = 3
        leftInner.isUserInteractionEnabled = false
        leftInner.translatesAutoresizingMaskIntoConstraints = false
        leftBox.addSubview(leftInner)
        NSLayoutConstraint.activate([
            leftInner.topAnchor.constraint(equalTo: leftBox.topAnchor, constant: 11),
            leftInner.leadingAnchor.constraint(equalTo: leftBox.leadingAnchor, constant: 10),
            leftInner.trailingAnchor.constraint(equalTo: leftBox.trailingAnchor, constant: -10),
            leftInner.bottomAnchor.constraint(equalTo: leftBox.bottomAnchor),
            leftBox.heightAnchor.constraint(equalToConstant: 132),
        ])

        // 右卡：个人持有 / 机构持有
        let rightBox = UIControl()
        rightBox.backgroundColor = MarketTheme.softFill
        rightBox.layer.cornerRadius = 12
        rightBox.addAction(UIAction { [weak self] _ in self?.openProfileFull(initialTab: 2) }, for: .touchUpInside)

        let indCol = makeSimpleKV("个人持有", String(format: "%.2f%%", bundle.individualHolderPct))
        let instTitle = UILabel(); instTitle.text = "机构持有"; instTitle.font = .systemFont(ofSize: 11); instTitle.textColor = .secondaryLabel; instTitle.textAlignment = .right
        let instVal = UILabel(); instVal.text = String(format: "%.2f%%", bundle.institutionHolderPct); instVal.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold); instVal.textAlignment = .right
        let instCol = UIStackView(arrangedSubviews: [instTitle, instVal])
        instCol.axis = .vertical
        instCol.spacing = 2

        let rightInner = UIStackView(arrangedSubviews: [indCol, UIView(), instCol])
        rightInner.axis = .vertical
        rightInner.isUserInteractionEnabled = false
        rightInner.translatesAutoresizingMaskIntoConstraints = false
        rightBox.addSubview(rightInner)
        pin(rightInner, in: rightBox, inset: 11)
        rightBox.heightAnchor.constraint(equalToConstant: 132).isActive = true

        let grid = UIStackView(arrangedSubviews: [leftBox, rightBox])
        grid.axis = .horizontal
        grid.spacing = 8
        leftBox.widthAnchor.constraint(equalTo: rightBox.widthAnchor, multiplier: 1.42).isActive = true

        let footRow = UIStackView()
        footRow.axis = .horizontal
        let f1 = UILabel(); f1.text = "更新于\(bundle.scaleHistory.last?.quarterDate ?? "")"; f1.font = .systemFont(ofSize: 10.5); f1.textColor = .tertiaryLabel
        let f2 = UILabel(); f2.text = "更新于\(bundle.holderUpdateDate)"; f2.font = .systemFont(ofSize: 10.5); f2.textColor = .tertiaryLabel; f2.textAlignment = .right
        footRow.addArrangedSubview(f1)
        footRow.addArrangedSubview(f2)

        let s = UIStackView(arrangedSubviews: [header, estDate, estAge, grid, footRow])
        s.axis = .vertical
        s.spacing = 6
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    // MARK: - 基金经理卡片（支持多位现任经理，点头像进经理个人详情，右上进历任基金经理）

    private func buildManagersInlineCard() -> UIView {
        let card = makeCard()
        let header = makeSectionHeader(title: "基金经理", trailing: "历任基金经理 ›") { [weak self] in
            guard let self else { return }
            self.navigationController?.pushViewController(FundManagerHistoryViewController(bundle: self.bundle), animated: true)
        }

        let body = UIStackView()
        body.axis = .vertical
        body.spacing = 12
        for (idx, mgr) in bundle.currentManagers.enumerated() {
            if idx > 0 {
                let div = UIView()
                div.backgroundColor = .separator
                div.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                body.addArrangedSubview(div)
            }
            body.addArrangedSubview(makeManagerInlineBlock(mgr))
        }

        let s = UIStackView(arrangedSubviews: [header, body])
        s.axis = .vertical
        s.spacing = 12
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func makeManagerInlineBlock(_ mgr: FundManagerProfile) -> UIView {
        let wrap = UIStackView()
        wrap.axis = .vertical
        wrap.spacing = 8

        let topCtrl = UIControl()
        let avatar = MarketManagerAvatarView(text: mgr.avatarText, hex: mgr.avatarColorHex, imageURL: mgr.avatarURL, size: 42, cornerRadius: 10)
        let nameLbl = UILabel()
        nameLbl.text = mgr.name
        nameLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .scaleAspectFit

        let topRow = UIStackView(arrangedSubviews: [avatar, nameLbl, UIView(), chevron])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 10
        topRow.isUserInteractionEnabled = false
        topRow.translatesAutoresizingMaskIntoConstraints = false
        topCtrl.addSubview(topRow)
        pin(topRow, in: topCtrl, inset: 0)
        topCtrl.addAction(UIAction { [weak self] _ in
            self?.navigationController?.pushViewController(FundManagerDetailViewController(manager: mgr), animated: true)
        }, for: .touchUpInside)

        let bio = UILabel()
        bio.text = mgr.shortBio
        bio.font = .systemFont(ofSize: 12.5)
        bio.textColor = .secondaryLabel
        bio.numberOfLines = 2

        let box1 = makeManagerMetricTile(sub: "从业\(mgr.experienceText)", label: "年均回报 ", value: mgr.avgAnnualReturnText, valColor: mgr.avgAnnualReturnValue.map { MarketTheme.changeColor(for: $0) } ?? .label)
        let box2 = makeManagerMetricTile(sub: "本基金任期\(mgr.currentFundTenureText)", label: "任期回报 ", value: MarketTheme.formatPercent(mgr.currentFundReturnPct), valColor: MarketTheme.changeColor(for: mgr.currentFundReturnPct))
        let boxes = UIStackView(arrangedSubviews: [box1, box2])
        boxes.axis = .horizontal
        boxes.distribution = .fillEqually
        boxes.spacing = 8

        wrap.addArrangedSubview(topCtrl)
        wrap.addArrangedSubview(bio)
        wrap.addArrangedSubview(boxes)
        return wrap
    }

    private func makeManagerMetricTile(sub: String, label: String, value: String, valColor: UIColor) -> UIView {
        let box = UIView()
        box.backgroundColor = MarketTheme.softFill
        box.layer.cornerRadius = 10

        let sLbl = UILabel()
        sLbl.text = sub
        sLbl.font = .systemFont(ofSize: 11)
        sLbl.textColor = .secondaryLabel

        let attr = NSMutableAttributedString(string: label, attributes: [.font: UIFont.systemFont(ofSize: 12.5, weight: .semibold), .foregroundColor: UIColor.label])
        attr.append(NSAttributedString(string: value, attributes: [.font: UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .bold), .foregroundColor: valColor]))
        let vLbl = UILabel()
        vLbl.attributedText = attr

        let st = UIStackView(arrangedSubviews: [sLbl, vLbl])
        st.axis = .vertical
        st.spacing = 4
        st.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(st)
        pin(st, in: box, inset: 10)
        return box
    }

    // MARK: - 交易规则摘要卡片

    private func buildRulesSummaryCard() -> UIView {
        let card = makeCard()
        let header = makeSectionHeader(title: "交易规则", trailing: "买入、卖出规则 ›") { [weak self] in
            guard let self else { return }
            self.navigationController?.pushViewController(FundRulesFullViewController(bundle: self.bundle), animated: true)
        }

        let timeline = FundRuleTimelineView(nodes: [
            ("买入", "今日"),
            ("确认份额", bundle.buyConfirmDate),
            ("查看盈亏", bundle.buyProfitDate),
        ])

        let box1 = makeSimpleRuleBox("无锁定期", "随时买卖")
        let box2 = makeSimpleRuleBox("买入费率", bundle.buyFeeDiscountText)
        let boxes = UIStackView(arrangedSubviews: [box1, box2])
        boxes.axis = .horizontal
        boxes.distribution = .fillEqually
        boxes.spacing = 8

        let s = UIStackView(arrangedSubviews: [header, timeline, boxes])
        s.axis = .vertical
        s.spacing = 12
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        pin(s, in: card, inset: 12)
        return card
    }

    private func makeSimpleRuleBox(_ t: String, _ sub: String) -> UIView {
        let v = UIView()
        v.backgroundColor = MarketTheme.softFill
        v.layer.cornerRadius = 10
        let l1 = UILabel(); l1.text = t; l1.font = .systemFont(ofSize: 13.5, weight: .bold)
        let l2 = UILabel(); l2.text = sub; l2.font = .systemFont(ofSize: 11.5); l2.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [l1, l2])
        s.axis = .vertical
        s.spacing = 4
        s.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(s)
        pin(s, in: v, inset: 11)
        return v
    }

    // MARK: - 底部按钮状态与跳转

    private func updateWatchAndHoldingButtons() {
        let watched = MarketStore.shared.isWatched(bundle.quote.id)
        bottomWatchBtn.setTitle(watched ? "－\n取消自选" : "＋\n加自选", for: .normal)
        let hasHold = MarketStore.shared.holding(for: bundle.quote.id) != nil
        bottomHoldBtn.setTitle(hasHold ? "编辑持仓" : "记持仓", for: .normal)
    }

    @objc private func goBack() {
        navigationController?.popViewController(animated: true)
    }

    @objc private func openSearch() {
        navigationController?.pushViewController(MarketSearchViewController(), animated: true)
    }

    @objc private func toggleWatch() {
        MarketStore.shared.toggleWatch(bundle.quote)
        updateWatchAndHoldingButtons()
    }

    @objc private func openCompare() {
        navigationController?.pushViewController(FundCompareSelectViewController(preselectedFund: bundle.quote), animated: true)
    }

    @objc private func promptRecordHolding() {
        let existing = MarketStore.shared.holding(for: bundle.quote.id)
        let alert = UIAlertController(title: existing == nil ? "记一笔基金持仓" : "编辑基金持仓", message: "填写后在「我的自选」自动展示总市值与盈亏", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "持有份额（如 10000）"
            tf.keyboardType = .decimalPad
            if let existing { tf.text = "\(Int(existing.shares))" }
        }
        alert.addTextField { tf in
            tf.placeholder = "持仓成本净值（如 \(self.bundle.quote.formattedPrice)）"
            tf.keyboardType = .decimalPad
            if let existing { tf.text = String(format: "%.4f", existing.costPrice) }
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if existing != nil {
            alert.addAction(UIAlertAction(title: "清空持仓", style: .destructive) { [weak self] _ in
                guard let self else { return }
                MarketStore.shared.removeHolding(for: self.bundle.quote.id)
                self.updateWatchAndHoldingButtons()
            })
        }
        alert.addAction(UIAlertAction(title: "保存", style: .default) { [weak self] _ in
            guard let self,
                  let sText = alert.textFields?[0].text, let shares = Double(sText), shares > 0
            else { return }
            let cost = Double(alert.textFields?[1].text ?? "") ?? self.bundle.quote.price
            MarketStore.shared.saveHolding(MarketHolding(itemId: self.bundle.quote.id, shares: shares, costPrice: cost), autoAddQuote: self.bundle.quote)
            self.updateWatchAndHoldingButtons()
        })
        present(alert, animated: true)
    }

    @objc private func anchorTapped(_ sender: UIButton) {
        let sections = [perfSection, holdSection, profileSection, rulesSection]
        let target = sections[min(sender.tag, sections.count - 1)]
        let frameInScroll = target.convert(target.bounds, to: scrollView)
        scrollView.setContentOffset(CGPoint(x: 0, y: max(0, frameInScroll.minY - 12)), animated: true)
        setActiveAnchor(sender.tag)
    }

    private func setActiveAnchor(_ index: Int) {
        for (i, b) in anchorButtons.enumerated() {
            let on = i == index
            b.titleLabel?.font = .systemFont(ofSize: 13.5, weight: on ? .bold : .medium)
            b.setTitleColor(on ? .white : UIColor.white.withAlphaComponent(0.72), for: .normal)
        }
    }

    private func openFundHistory(initialTab: Int) {
        navigationController?.pushViewController(FundHistoryFullViewController(bundle: bundle, initialTab: initialTab), animated: true)
    }

    private func openHoldingsFull() {
        navigationController?.pushViewController(FundHoldingsFullViewController(bundle: bundle), animated: true)
    }

    private func openProfileFull(initialTab: Int) {
        navigationController?.pushViewController(FundProfileFullViewController(bundle: bundle, initialTab: initialTab), animated: true)
    }

    // MARK: - 小工具

    private func makeCard() -> UIView {
        let v = UIView()
        v.backgroundColor = MarketTheme.cardBackground
        v.layer.cornerRadius = 15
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

    private func makeSectionHeader(title: String, trailing: String, action: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let l = UILabel(); l.text = title; l.font = .systemFont(ofSize: 15.5, weight: .bold)
        let r = UILabel(); r.text = trailing; r.font = .systemFont(ofSize: 12); r.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [l, UIView(), r])
        s.axis = .horizontal
        s.alignment = .center
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        pin(s, in: ctrl, inset: 0)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func makeSubLinkHeader(left: String, right: String, action: @escaping () -> Void) -> UIView {
        let ctrl = UIControl()
        let l = UILabel(); l.text = left; l.font = .systemFont(ofSize: 12.5); l.textColor = .secondaryLabel
        let r = UILabel(); r.text = right; r.font = .systemFont(ofSize: 11); r.textColor = .tertiaryLabel
        let s = UIStackView(arrangedSubviews: [l, UIView(), r])
        s.axis = .horizontal
        s.isUserInteractionEnabled = false
        s.translatesAutoresizingMaskIntoConstraints = false
        ctrl.addSubview(s)
        pin(s, in: ctrl, inset: 0)
        ctrl.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return ctrl
    }

    private func make4ColRow(_ a: String, _ b: String, _ c: String, _ d: String, isHeader: Bool) -> UIView {
        let la = UILabel(); la.text = a
        let lb = UILabel(); lb.text = b; lb.textAlignment = .right
        let lc = UILabel(); lc.text = c; lc.textAlignment = .right
        let ld = UILabel(); ld.text = d; ld.textAlignment = .right
        let f: UIFont = isHeader ? .systemFont(ofSize: 11) : .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        [la, lb, lc, ld].forEach { $0.font = f; $0.textColor = .secondaryLabel }
        let s = UIStackView(arrangedSubviews: [la, lb, lc, ld])
        s.axis = .horizontal
        s.spacing = 4
        la.widthAnchor.constraint(equalTo: lb.widthAnchor, multiplier: 1.45).isActive = true
        lb.widthAnchor.constraint(equalTo: lc.widthAnchor).isActive = true
        lc.widthAnchor.constraint(equalTo: ld.widthAnchor, multiplier: 0.92).isActive = true
        return s
    }

    private func makeAvatarView(text: String, hex: String, size: CGFloat, cornerRadius: CGFloat) -> UIView {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: size * 0.42, weight: .bold)
        lbl.textColor = .white
        lbl.textAlignment = .center
        lbl.backgroundColor = MineHeaderSkinManager.color(fromHex: hex)
        lbl.layer.cornerRadius = cornerRadius
        lbl.clipsToBounds = true
        lbl.translatesAutoresizingMaskIntoConstraints = false
        lbl.widthAnchor.constraint(equalToConstant: size).isActive = true
        lbl.heightAnchor.constraint(equalToConstant: size).isActive = true
        return lbl
    }
}

extension MarketFundDetailViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let y = scrollView.contentOffset.y
        let showSticky = y > 56
        let targetH: CGFloat = showSticky ? 36 : 0
        if anchorBarHeightConstraint?.constant != targetH {
            anchorBarHeightConstraint?.constant = targetH
            UIView.animate(withDuration: 0.2) {
                self.stickyTitleStack.alpha = showSticky ? 1 : 0
                self.anchorBar.alpha = showSticky ? 1 : 0
                self.view.layoutIfNeeded()
            }
        }

        let sections = [perfSection, holdSection, profileSection, rulesSection]
        var active = 0
        for (i, sec) in sections.enumerated() {
            let minY = sec.convert(sec.bounds, to: scrollView).minY
            if y + 50 >= minY { active = i }
        }
        setActiveAnchor(active)
    }
}
