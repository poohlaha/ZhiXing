//
//  MarketStockDetailViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 股票 / 指数 / 商品 K 线与分时图视图（支持触摸十字线）
final class MarketKLineChartView: UIView {
    var candles: [MarketCandle] = [] { didSet { selectedIndex = nil; setNeedsDisplay() } }
    var isMinuteMode = true { didSet { setNeedsDisplay() } }
    var onSelectCandle: ((MarketCandle?) -> Void)?

    private var selectedIndex: Int?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent?) {
        handleTouch(touches.first)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with _: UIEvent?) {
        handleTouch(touches.first)
    }

    override func touchesEnded(_: Set<UITouch>, with _: UIEvent?) {
        selectedIndex = nil
        onSelectCandle?(nil)
        setNeedsDisplay()
    }

    private func handleTouch(_ touch: UITouch?) {
        guard let touch, !candles.isEmpty else { return }
        let x = touch.location(in: self).x
        let ratio = max(0, min(1, x / max(1, bounds.width)))
        let idx = min(candles.count - 1, max(0, Int(round(ratio * CGFloat(candles.count - 1)))))
        selectedIndex = idx
        onSelectCandle?(candles[idx])
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), !candles.isEmpty else { return }
        let padTop: CGFloat = 12
        let padBot: CGFloat = 18
        let chartH = max(1, rect.height - padTop - padBot)

        let minP = candles.map(\.low).min() ?? 0
        let maxP = candles.map(\.high).max() ?? 1
        let span = max(0.0001, maxP - minP)

        func yFor(_ price: Double) -> CGFloat {
            padTop + chartH * (1 - CGFloat((price - minP) / span))
        }

        // 水平参考虚线
        ctx.setStrokeColor(UIColor.separator.cgColor)
        ctx.setLineWidth(0.6)
        ctx.setLineDash(phase: 0, lengths: [3, 3])
        for frac in [0.0, 0.5, 1.0] {
            let y = padTop + chartH * frac
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: rect.width, y: y))
        }
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        let stepX = rect.width / CGFloat(max(1, candles.count - 1))

        if isMinuteMode {
            let linePath = UIBezierPath()
            let fillPath = UIBezierPath()
            for (i, c) in candles.enumerated() {
                let x = CGFloat(i) * stepX
                let y = yFor(c.close)
                if i == 0 {
                    linePath.move(to: CGPoint(x: x, y: y))
                    fillPath.move(to: CGPoint(x: x, y: padTop + chartH))
                    fillPath.addLine(to: CGPoint(x: x, y: y))
                } else {
                    linePath.addLine(to: CGPoint(x: x, y: y))
                    fillPath.addLine(to: CGPoint(x: x, y: y))
                }
            }
            fillPath.addLine(to: CGPoint(x: rect.width, y: padTop + chartH))
            fillPath.close()

            let isUp = (candles.last?.close ?? 0) >= (candles.first?.open ?? 0)
            let strokeColor = isUp ? MarketTheme.upColor : MarketTheme.downColor
            strokeColor.withAlphaComponent(0.14).setFill()
            fillPath.fill()
            linePath.lineWidth = 2
            strokeColor.setStroke()
            linePath.stroke()
        } else {
            let slotW = rect.width / CGFloat(candles.count)
            let bodyW = max(3, slotW * 0.58)
            for (i, c) in candles.enumerated() {
                let cx = slotW * (CGFloat(i) + 0.5)
                let col = c.close >= c.open ? MarketTheme.upColor : MarketTheme.downColor
                ctx.setStrokeColor(col.cgColor)
                ctx.setLineWidth(1.2)
                ctx.move(to: CGPoint(x: cx, y: yFor(c.high)))
                ctx.addLine(to: CGPoint(x: cx, y: yFor(c.low)))
                ctx.strokePath()

                let topY = min(yFor(c.open), yFor(c.close))
                let botY = max(yFor(c.open), yFor(c.close))
                let bodyH = max(2.5, botY - topY)
                let bodyRect = CGRect(x: cx - bodyW / 2, y: topY, width: bodyW, height: bodyH)
                col.setFill()
                UIBezierPath(roundedRect: bodyRect, cornerRadius: 1.5).fill()
            }
        }

        // 十字线
        if let idx = selectedIndex, idx < candles.count {
            let c = candles[idx]
            let cx = isMinuteMode
                ? CGFloat(idx) * stepX
                : (rect.width / CGFloat(candles.count)) * (CGFloat(idx) + 0.5)
            let cy = yFor(c.close)

            ctx.setStrokeColor(MarketTheme.primaryColor.cgColor)
            ctx.setLineWidth(1)
            ctx.setLineDash(phase: 0, lengths: [3, 3])
            ctx.move(to: CGPoint(x: cx, y: padTop))
            ctx.addLine(to: CGPoint(x: cx, y: padTop + chartH))
            ctx.move(to: CGPoint(x: 0, y: cy))
            ctx.addLine(to: CGPoint(x: rect.width, y: cy))
            ctx.strokePath()
        }
    }
}

/// 股票 / 指数 / 商品详情页
final class MarketStockDetailViewController: UIViewController {
    private var quote: MarketQuote
    private var currentPeriod = "min"
    private var liveTimer: Timer?
    private var isRefreshingQuote = false

    private let priceLbl = UILabel()
    private let changeLbl = UILabel()
    private let statusLbl = UILabel()
    private let crosshairInfoLbl = UILabel()
    private let chartView = MarketKLineChartView()
    private let chartSeg = UISegmentedControl(items: ["分时", "日K", "周K", "月K"])
    private let holdingCard = UIView()
    private let holdingStack = UIStackView()

    init(quote: MarketQuote) {
        self.quote = quote
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground
        title = quote.name
        updateWatchButton()
        setupLayout()
        renderQuoteInfo()
        renderHoldingCard()
        loadCandles()
        refreshQuote()
    }

    deinit {
        liveTimer?.invalidate()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        liveTimer?.invalidate()
        let timer = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self, self.view.window != nil, self.quote.region.isTradingNow() else { return }
            self.refreshQuote()
        }
        RunLoop.main.add(timer, forMode: .common)
        liveTimer = timer
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        liveTimer?.invalidate()
        liveTimer = nil
    }

    private func updateWatchButton() {
        let watched = MarketStore.shared.isWatched(quote.id)
        let item = UIBarButtonItem(
            title: watched ? "★ 已自选" : "+ 自选",
            style: .plain,
            target: self,
            action: #selector(toggleWatch)
        )
        item.tintColor = MarketTheme.primaryColor
        navigationItem.rightBarButtonItem = item
    }

    @objc private func toggleWatch() {
        MarketStore.shared.toggleWatch(quote)
        updateWatchButton()
    }

    private func setupLayout() {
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

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        // 顶部价格行
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 32, weight: .heavy)
        changeLbl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold)
        statusLbl.font = .systemFont(ofSize: 12)
        statusLbl.textColor = .secondaryLabel
        statusLbl.textAlignment = .right

        let leftPrice = UIStackView(arrangedSubviews: [priceLbl, changeLbl])
        leftPrice.axis = .vertical
        leftPrice.spacing = 2
        let topRow = UIStackView(arrangedSubviews: [leftPrice, UIView(), statusLbl])
        topRow.axis = .horizontal
        topRow.alignment = .lastBaseline
        stack.addArrangedSubview(topRow)

        // 8项基础指标
        let metricsCard = UIView()
        metricsCard.backgroundColor = MarketTheme.cardBackground
        metricsCard.layer.cornerRadius = 15
        let mStack = UIStackView()
        mStack.axis = .vertical
        mStack.spacing = 10
        mStack.translatesAutoresizingMaskIntoConstraints = false
        metricsCard.addSubview(mStack)
        NSLayoutConstraint.activate([
            mStack.topAnchor.constraint(equalTo: metricsCard.topAnchor, constant: 12),
            mStack.leadingAnchor.constraint(equalTo: metricsCard.leadingAnchor, constant: 12),
            mStack.trailingAnchor.constraint(equalTo: metricsCard.trailingAnchor, constant: -12),
            mStack.bottomAnchor.constraint(equalTo: metricsCard.bottomAnchor, constant: -12),
        ])

        let row1 = UIStackView(arrangedSubviews: [
            makeMetric("今开", String(format: "%.2f", quote.open)),
            makeMetric("昨收", String(format: "%.2f", quote.prevClose)),
            makeMetric("最高", String(format: "%.2f", quote.high), MarketTheme.upColor),
            makeMetric("最低", String(format: "%.2f", quote.low), MarketTheme.downColor),
        ])
        row1.axis = .horizontal
        row1.distribution = .fillEqually

        let row2 = UIStackView(arrangedSubviews: [
            makeMetric("成交额", quote.volumeText),
            makeMetric("换手率", quote.turnoverRateText),
            makeMetric("市盈率", quote.peText),
            makeMetric("总市值", quote.marketCapText),
        ])
        row2.axis = .horizontal
        row2.distribution = .fillEqually

        mStack.addArrangedSubview(row1)
        mStack.addArrangedSubview(row2)
        stack.addArrangedSubview(metricsCard)

        // K线图卡片
        let chartCard = UIView()
        chartCard.backgroundColor = MarketTheme.cardBackground
        chartCard.layer.cornerRadius = 15

        chartSeg.selectedSegmentIndex = 0
        chartSeg.addTarget(self, action: #selector(periodChanged), for: .valueChanged)

        crosshairInfoLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        crosshairInfoLbl.textColor = .secondaryLabel
        crosshairInfoLbl.text = "按住图表可查看对应价格"

        chartView.translatesAutoresizingMaskIntoConstraints = false
        chartView.heightAnchor.constraint(equalToConstant: 196).isActive = true
        chartView.onSelectCandle = { [weak self] candle in
            guard let self else { return }
            if let c = candle {
                self.crosshairInfoLbl.text = String(format: "%@  开 %.2f  收 %.2f  高 %.2f  低 %.2f", c.date, c.open, c.close, c.high, c.low)
            } else {
                self.crosshairInfoLbl.text = "按住图表可查看对应价格"
            }
        }

        let cStack = UIStackView(arrangedSubviews: [chartSeg, crosshairInfoLbl, chartView])
        cStack.axis = .vertical
        cStack.spacing = 8
        cStack.translatesAutoresizingMaskIntoConstraints = false
        chartCard.addSubview(cStack)
        NSLayoutConstraint.activate([
            cStack.topAnchor.constraint(equalTo: chartCard.topAnchor, constant: 12),
            cStack.leadingAnchor.constraint(equalTo: chartCard.leadingAnchor, constant: 12),
            cStack.trailingAnchor.constraint(equalTo: chartCard.trailingAnchor, constant: -12),
            cStack.bottomAnchor.constraint(equalTo: chartCard.bottomAnchor, constant: -12),
        ])
        stack.addArrangedSubview(chartCard)

        // 我的持仓卡片（选填）
        holdingCard.backgroundColor = MarketTheme.cardBackground
        holdingCard.layer.cornerRadius = 15
        holdingStack.axis = .vertical
        holdingStack.spacing = 8
        holdingStack.translatesAutoresizingMaskIntoConstraints = false
        holdingCard.addSubview(holdingStack)
        NSLayoutConstraint.activate([
            holdingStack.topAnchor.constraint(equalTo: holdingCard.topAnchor, constant: 14),
            holdingStack.leadingAnchor.constraint(equalTo: holdingCard.leadingAnchor, constant: 14),
            holdingStack.trailingAnchor.constraint(equalTo: holdingCard.trailingAnchor, constant: -14),
            holdingStack.bottomAnchor.constraint(equalTo: holdingCard.bottomAnchor, constant: -14),
        ])
        stack.addArrangedSubview(holdingCard)
    }

    private func makeMetric(_ title: String, _ value: String, _ color: UIColor = .label) -> UIView {
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11)
        t.textColor = .secondaryLabel
        let v = UILabel()
        v.text = value
        v.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        v.textColor = color
        let s = UIStackView(arrangedSubviews: [t, v])
        s.axis = .vertical
        s.spacing = 3
        return s
    }

    private func renderQuoteInfo() {
        let color = MarketTheme.changeColor(for: quote.changePercent)
        priceLbl.text = quote.formattedPrice
        priceLbl.textColor = color
        changeLbl.text = "\(MarketTheme.formatSigned(quote.change, decimals: quote.priceDecimals))  \(MarketTheme.formatPercent(quote.changePercent))"
        changeLbl.textColor = color
        statusLbl.text = "\(quote.code) · \(quote.statusText)"
    }

    private func renderHoldingCard() {
        holdingStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        if let h = MarketStore.shared.holding(for: quote.id) {
            let head = UIStackView()
            head.axis = .horizontal
            let t = UILabel()
            t.text = "我的持仓"
            t.font = .systemFont(ofSize: 14.5, weight: .bold)
            let editBtn = UIButton(type: .system)
            editBtn.setTitle("编辑 / 清空", for: .normal)
            editBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
            editBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
            editBtn.addTarget(self, action: #selector(promptEditHolding), for: .touchUpInside)
            head.addArrangedSubview(t)
            head.addArrangedSubview(UIView())
            head.addArrangedSubview(editBtn)
            holdingStack.addArrangedSubview(head)

            let mv = h.shares * quote.price
            let pnl = (quote.price - h.costPrice) * h.shares
            let row = UIStackView(arrangedSubviews: [
                makeMetric("持仓股数", "\(Int(h.shares)) 股"),
                makeMetric("成本价", String(format: "%.2f", h.costPrice)),
                makeMetric("参考市值", String(format: "¥%.0f", mv)),
                makeMetric("累计盈亏", MarketTheme.formatSigned(pnl, decimals: 0), MarketTheme.changeColor(for: pnl)),
            ])
            row.axis = .horizontal
            row.distribution = .fillEqually
            holdingStack.addArrangedSubview(row)
        } else {
            let head = UIStackView()
            head.axis = .horizontal
            let t = UILabel()
            t.text = "我的持仓（选填）"
            t.font = .systemFont(ofSize: 14.5, weight: .bold)
            let addBtn = UIButton(type: .system)
            addBtn.setTitle("+ 记一笔持仓", for: .normal)
            addBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
            addBtn.setTitleColor(.white, for: .normal)
            addBtn.backgroundColor = MarketTheme.primaryColor
            addBtn.layer.cornerRadius = 14
            addBtn.contentEdgeInsets = UIEdgeInsets(top: 5, left: 12, bottom: 5, right: 12)
            addBtn.addTarget(self, action: #selector(promptEditHolding), for: .touchUpInside)
            head.addArrangedSubview(t)
            head.addArrangedSubview(UIView())
            head.addArrangedSubview(addBtn)

            let hint = UILabel()
            hint.text = "不填不影响自选；填写后在「我的自选」自动展示总市值与盈亏。"
            hint.font = .systemFont(ofSize: 12)
            hint.textColor = .secondaryLabel
            hint.numberOfLines = 0

            holdingStack.addArrangedSubview(head)
            holdingStack.addArrangedSubview(hint)
        }
    }

    @objc private func promptEditHolding() {
        let existing = MarketStore.shared.holding(for: quote.id)
        let alert = UIAlertController(title: existing == nil ? "记一笔持仓" : "编辑持仓", message: "输入持仓股数与成本价", preferredStyle: .alert)
        alert.addTextField { tf in
            tf.placeholder = "持仓股数（如 100）"
            tf.keyboardType = .decimalPad
            if let existing { tf.text = "\(Int(existing.shares))" }
        }
        alert.addTextField { tf in
            tf.placeholder = "成本单价（如 \(self.quote.formattedPrice)）"
            tf.keyboardType = .decimalPad
            if let existing { tf.text = String(format: "%.2f", existing.costPrice) }
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if existing != nil {
            alert.addAction(UIAlertAction(title: "清空持仓", style: .destructive) { [weak self] _ in
                guard let self else { return }
                MarketStore.shared.removeHolding(for: self.quote.id)
                self.renderHoldingCard()
            })
        }
        alert.addAction(UIAlertAction(title: "保存", style: .default) { [weak self] _ in
            guard let self,
                  let sharesText = alert.textFields?[0].text, let shares = Double(sharesText), shares > 0
            else { return }
            let cost = Double(alert.textFields?[1].text ?? "") ?? self.quote.price
            MarketStore.shared.saveHolding(MarketHolding(itemId: self.quote.id, shares: shares, costPrice: cost), autoAddQuote: self.quote)
            self.updateWatchButton()
            self.renderHoldingCard()
        })
        present(alert, animated: true)
    }

    @objc private func periodChanged() {
        let periods = ["min", "day", "week", "month"]
        currentPeriod = periods[min(chartSeg.selectedSegmentIndex, periods.count - 1)]
        chartView.isMinuteMode = currentPeriod == "min"
        loadCandles()
    }

    private func loadCandles() {
        MarketService.shared.fetchCandles(for: quote, period: currentPeriod) { [weak self] candles in
            self?.chartView.candles = candles
        }
    }

    private func refreshQuote() {
        guard !isRefreshingQuote else { return }
        isRefreshingQuote = true
        MarketService.shared.fetchLiveQuotes(for: [quote]) { [weak self] updated in
            guard let self else { return }
            self.isRefreshingQuote = false
            guard let latest = updated.first else { return }
            self.quote = latest
            self.renderQuoteInfo()
            self.renderHoldingCard()
        }
    }
}
