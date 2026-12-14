//
//  StockDetailSheets.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import UIKit

// MARK: - 1. 底部「通信设备 ⌃」快捷大盘弹层（行业板块 + 五大指数全可点）

final class StockQuickMarketPopupView: UIView {
    var onSelectItem: ((QuickMarketPopupItem) -> Void)?
    var onDismiss: (() -> Void)?

    private var items: [QuickMarketPopupItem] = []
    private var activeIndex = 0

    private let dimView = UIView()
    private let cardView = UIView()
    private let miniChart = StockDetailMainChartView()
    private let miniVol = StockDetailSubChartView()
    private let nameLbl = UILabel()
    private let priceLbl = UILabel()
    private let changeLbl = UILabel()
    private let pillStack = UIStackView()
    private var pillButtons: [UIButton] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.24)
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onDismiss?() })
        addSubview(dimView)

        cardView.backgroundColor = MarketTheme.cardBackground
        cardView.layer.cornerRadius = 18
        cardView.layer.shadowColor = UIColor.black.cgColor
        cardView.layer.shadowOpacity = 0.16
        cardView.layer.shadowRadius = 16
        cardView.layer.shadowOffset = CGSize(width: 0, height: 6)
        cardView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardView)

        miniChart.isUserInteractionEnabled = false
        miniChart.period = .min
        miniChart.layer.cornerRadius = 8
        miniChart.layer.borderWidth = 0.5
        miniChart.layer.borderColor = UIColor.separator.cgColor
        miniChart.clipsToBounds = true
        miniChart.translatesAutoresizingMaskIntoConstraints = false

        miniVol.indicator = .volume
        miniVol.translatesAutoresizingMaskIntoConstraints = false

        let leftStack = UIStackView(arrangedSubviews: [miniChart, miniVol])
        leftStack.axis = .vertical
        leftStack.spacing = 6
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        nameLbl.font = .systemFont(ofSize: 15.5, weight: .bold)
        priceLbl.font = .monospacedDigitSystemFont(ofSize: 21, weight: .bold)
        changeLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)

        let listScroll = UIScrollView()
        listScroll.showsVerticalScrollIndicator = false
        listScroll.translatesAutoresizingMaskIntoConstraints = false

        pillStack.axis = .vertical
        pillStack.spacing = 6
        pillStack.translatesAutoresizingMaskIntoConstraints = false
        listScroll.addSubview(pillStack)

        let rightStack = UIStackView(arrangedSubviews: [nameLbl, priceLbl, changeLbl, listScroll])
        rightStack.axis = .vertical
        rightStack.spacing = 3
        rightStack.setCustomSpacing(8, after: changeLbl)
        rightStack.translatesAutoresizingMaskIntoConstraints = false

        cardView.addSubview(leftStack)
        cardView.addSubview(rightStack)

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: topAnchor),
            dimView.leadingAnchor.constraint(equalTo: leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: bottomAnchor),

            cardView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            cardView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            cardView.heightAnchor.constraint(equalToConstant: 232),

            leftStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),
            leftStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 12),
            leftStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),
            leftStack.widthAnchor.constraint(equalTo: cardView.widthAnchor, multiplier: 0.56),

            miniVol.heightAnchor.constraint(equalToConstant: 44),

            rightStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),
            rightStack.leadingAnchor.constraint(equalTo: leftStack.trailingAnchor, constant: 10),
            rightStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -12),
            rightStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),

            pillStack.topAnchor.constraint(equalTo: listScroll.contentLayoutGuide.topAnchor),
            pillStack.bottomAnchor.constraint(equalTo: listScroll.contentLayoutGuide.bottomAnchor),
            pillStack.leadingAnchor.constraint(equalTo: listScroll.contentLayoutGuide.leadingAnchor),
            pillStack.trailingAnchor.constraint(equalTo: listScroll.contentLayoutGuide.trailingAnchor),
            pillStack.widthAnchor.constraint(equalTo: listScroll.frameLayoutGuide.widthAnchor),
        ])
    }

    func configure(items: [QuickMarketPopupItem]) {
        self.items = items
        pillStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        pillButtons.removeAll()
        for (i, item) in items.enumerated() {
            let b = UIButton(type: .custom)
            b.tag = i
            b.setTitle(item.tabTitle, for: .normal)
            b.layer.cornerRadius = 15
            b.heightAnchor.constraint(equalToConstant: 30).isActive = true
            StockDetailUI.stylePill(b, active: i == activeIndex)
            b.addTarget(self, action: #selector(handlePillTap(_:)), for: .touchUpInside)
            pillButtons.append(b)
            pillStack.addArrangedSubview(b)
        }
        renderActive()
    }

    func updateItem(at index: Int, price: Double, change: Double, pct: Double, prevClose: Double, points: [MarketCandle]) {
        guard index < items.count else { return }
        items[index].price = price
        items[index].change = change
        items[index].changePct = pct
        items[index].prevClose = prevClose
        items[index].points = points
        if index == activeIndex {
            renderActive()
        }
    }

    @objc private func handlePillTap(_ sender: UIButton) {
        activeIndex = sender.tag
        for b in pillButtons {
            StockDetailUI.stylePill(b, active: b.tag == activeIndex)
        }
        renderActive()
        if activeIndex < items.count {
            onSelectItem?(items[activeIndex])
        }
    }

    private func renderActive() {
        guard activeIndex < items.count else { return }
        let d = items[activeIndex]
        let color = MarketTheme.changeColor(for: d.changePct)
        nameLbl.text = d.name
        priceLbl.text = d.price > 0 ? String(format: "%.2f", d.price) : "--"
        priceLbl.textColor = color
        changeLbl.text = "\(MarketTheme.formatSigned(d.change))  \(MarketTheme.formatPercent(d.changePct))"
        changeLbl.textColor = color
        miniChart.prevClose = d.prevClose
        miniChart.candles = d.points
        miniVol.candles = d.points
    }
}

// MARK: - 2. 盘口信息下拉遮罩（2行一组分组间距 + ⓘ 说明弹窗 + 纯向上收起箭头）

final class StockPankouDropdownView: UIView {
    var onDismiss: (() -> Void)?
    var onShowInfo: ((String, String) -> Void)?

    private let dimView = UIView()
    private let cardView = UIView()
    private let gridStack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onDismiss?() })
        addSubview(dimView)

        cardView.backgroundColor = MarketTheme.cardBackground
        cardView.layer.cornerRadius = 18
        cardView.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardView)

        gridStack.axis = .vertical
        gridStack.spacing = 9
        gridStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(gridStack)

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: topAnchor),
            dimView.leadingAnchor.constraint(equalTo: leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: bottomAnchor),

            cardView.topAnchor.constraint(equalTo: topAnchor),
            cardView.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor),

            gridStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 10),
            gridStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            gridStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            gridStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -8),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(pankou: StockPankouDetail, stockCode: String) {
        gridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let title = UILabel()
        title.text = "盘口信息"
        title.font = .systemFont(ofSize: 14.5, weight: .bold)
        gridStack.addArrangedSubview(title)
        gridStack.setCustomSpacing(12, after: title)

        let openColor = MarketTheme.changeColor(for: pankou.open - pankou.prevClose)
        let isRegBoard = stockCode.hasPrefix("688") || stockCode.hasPrefix("300") || stockCode.hasPrefix("301")

        let peStaticTip = ("市盈（静）", "市盈率(静)=总市值/最近一期年报的净利润\n含义：是股价除以最新年报披露的每股收益后的比值。静态市盈率使用最近一期年度报告财务数据计算，忽略了短时间的企业经营状况变化，具有明显滞后性。")
        let peTTMTip = ("市盈（TTM）", "市盈率TTM=总市值/最近12个月净利润\n含义：采用最近4个季度的数据，避免了季节性差异的影响，也弥补市盈率(静)滞后性缺点（但对业绩变化剧烈的企业仍有一定滞后性）。")
        let capTip = ("总市值", "总市值=总股本×最新价\n含义：指一家上市公司的所有股份按照市场价格计算出来的股票总价值，一般用来表示股票的规模大小。总股本包含在不同市场上上市的股份，也包含流通股和非流通股。")
        let pbTip = ("市净率", "市净率=最新价/每股归属于普通股股东的净资产\n含义：指市价比上每股归属于普通股股东的净资产，此处不选择广义的净资产进行计算，以反映普通股对应权益。其中每股净资产为最新报告资产负债表中普通股股东权益比上总股本数。")
        let sameRightTip = ("同股同权", "同股同权，是指同一类型的股份应当享有一样的权利；同股不同权是指流通股与非流通股的股东权利事实上的不平等，既表现在两类股东在公司的决策权与分配权上的不平等，又表现在两类股票在证券市场上的流通性不同。")
        let vieTip = ("vie架构", "VIE 即可变利益实体（Variable Interest Entities），也称为「协议控制」，即不通过股权控制实际运营公司而通过签订各种协议的方式实现对实际运营公司的控制及财务的合并。")

        struct FieldSpec {
            let title: String
            let value: String
            let color: UIColor
            let tip: (String, String)?
        }

        var rows: [(FieldSpec, FieldSpec)] = [
            (FieldSpec(title: "最  高", value: String(format: "%.2f", pankou.high), color: MarketTheme.upColor, tip: nil),
             FieldSpec(title: "今  开", value: String(format: "%.2f", pankou.open), color: openColor, tip: nil)),
            (FieldSpec(title: "最  低", value: String(format: "%.2f", pankou.low), color: MarketTheme.downColor, tip: nil),
             FieldSpec(title: "昨  收", value: String(format: "%.2f", pankou.prevClose), color: .label, tip: nil)),
            (FieldSpec(title: "成交量", value: pankou.volumeText, color: .label, tip: nil),
             FieldSpec(title: "换手率", value: pankou.turnoverRateText, color: .label, tip: nil)),
            (FieldSpec(title: "成交额", value: pankou.amountText, color: .label, tip: nil),
             FieldSpec(title: "振  幅", value: pankou.amplitudeText, color: .label, tip: nil)),
            (FieldSpec(title: "市盈(静)", value: pankou.peStaticText, color: .label, tip: peStaticTip),
             FieldSpec(title: "每股收益", value: pankou.epsText, color: .label, tip: nil)),
            (FieldSpec(title: "市盈(TTM)", value: pankou.peTTMText, color: .label, tip: peTTMTip),
             FieldSpec(title: "每股净资产", value: pankou.bvpsText, color: .label, tip: nil)),
            (FieldSpec(title: "流通股本", value: pankou.floatSharesText, color: .label, tip: nil),
             FieldSpec(title: "总市值", value: pankou.totalMarketCapText, color: .label, tip: capTip)),
            (FieldSpec(title: "流通市值", value: pankou.floatMarketCapText, color: .label, tip: nil),
             FieldSpec(title: "市净率", value: pankou.pbText, color: .label, tip: pbTip)),
        ]

        if isRegBoard {
            rows.append((
                FieldSpec(title: "注册制", value: "是", color: .label, tip: nil),
                FieldSpec(title: "是否盈利", value: "是", color: .label, tip: nil)
            ))
            rows.append((
                FieldSpec(title: "同股同权", value: "是", color: .label, tip: sameRightTip),
                FieldSpec(title: "vie架构", value: "--", color: .label, tip: vieTip)
            ))
        }

        for (i, pair) in rows.enumerated() {
            let row = UIStackView(arrangedSubviews: [
                makePair(pair.0.title, pair.0.value, pair.0.color, tip: pair.0.tip),
                makePair(pair.1.title, pair.1.value, pair.1.color, tip: pair.1.tip),
            ])
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 20
            gridStack.addArrangedSubview(row)
            // 每两行一组，组间空距加大（参考图2 & 图9）
            if i % 2 == 1, i < rows.count - 1 {
                gridStack.setCustomSpacing(18, after: row)
            }
        }

        // 底部纯向上收起箭头（无文字）
        let closeBtn = UIButton(type: .system)
        let upImg = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .medium))
        closeBtn.setImage(upImg, for: .normal)
        closeBtn.tintColor = .tertiaryLabel
        closeBtn.heightAnchor.constraint(equalToConstant: 24).isActive = true
        closeBtn.addTarget(self, action: #selector(handleClose), for: .touchUpInside)
        gridStack.addArrangedSubview(closeBtn)
    }

    @objc private func handleClose() {
        onDismiss?()
    }

    private func makePair(_ k: String, _ v: String, _ color: UIColor, tip: (String, String)?) -> UIView {
        let r = UIStackView()
        r.axis = .horizontal
        r.alignment = .center
        r.spacing = 3

        let kl = UILabel()
        kl.text = k
        kl.font = .systemFont(ofSize: 12.5)
        kl.textColor = .secondaryLabel
        r.addArrangedSubview(kl)

        if let tip {
            let infoIcon = UIImageView(image: UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .regular)))
            infoIcon.tintColor = .tertiaryLabel
            infoIcon.isUserInteractionEnabled = true
            r.addArrangedSubview(infoIcon)
            r.isUserInteractionEnabled = true
            r.addGestureRecognizer(ClosureTapGesture { [weak self] in
                self?.onShowInfo?(tip.0, tip.1)
            })
        }

        let vl = UILabel()
        vl.text = v
        vl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        vl.textColor = color
        vl.textAlignment = .right
        r.addArrangedSubview(UIView())
        r.addArrangedSubview(vl)
        return r
    }
}

// MARK: - 2.5 精美圆角指标说明弹窗（主题色「我知道了」大圆角按钮，参考图3~8）

final class StockInfoModalViewController: UIViewController {
    private let modalTitle: String
    private let modalBody: String

    init(title: String, message: String) {
        modalTitle = title
        modalBody = message
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        view.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.dismiss(animated: true) })

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 20
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        let titleLbl = UILabel()
        titleLbl.text = modalTitle
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textAlignment = .center

        let bodyLbl = UILabel()
        bodyLbl.text = modalBody
        bodyLbl.font = .systemFont(ofSize: 14)
        bodyLbl.textColor = .secondaryLabel
        bodyLbl.numberOfLines = 0
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 5
        bodyLbl.attributedText = NSAttributedString(string: modalBody, attributes: [
            .font: UIFont.systemFont(ofSize: 14),
            .foregroundColor: UIColor.secondaryLabel,
            .paragraphStyle: para,
        ])

        let okBtn = UIButton(type: .system)
        okBtn.setTitle("我知道了", for: .normal)
        okBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        okBtn.setTitleColor(.white, for: .normal)
        okBtn.backgroundColor = MarketTheme.primaryColor
        okBtn.layer.cornerRadius = 23
        okBtn.heightAnchor.constraint(equalToConstant: 46).isActive = true
        okBtn.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [titleLbl, bodyLbl, okBtn])
        stack.axis = .vertical
        stack.spacing = 16
        stack.setCustomSpacing(22, after: bodyLbl)
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -20),
        ])
    }
}

// MARK: - 3. 图表设置底窗（均线 / 蜡烛类型 / 复权类型）

final class StockChartSettingsSheetViewController: UIViewController {
    var settings: StockChartSettings
    var onSave: ((StockChartSettings) -> Void)?

    init(settings: StockChartSettings) {
        self.settings = settings
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.cardBackground
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
        ])

        let head = UILabel()
        head.text = "图表设置"
        head.font = .systemFont(ofSize: 16, weight: .bold)
        head.textAlignment = .center
        stack.addArrangedSubview(head)

        let ma5Sw = makeSwitchRow("显示 5 日均线 (MA5)", isOn: settings.showMA5) { [weak self] on in
            self?.settings.showMA5 = on
            self?.notify()
        }
        let ma10Sw = makeSwitchRow("显示 10 日均线 (MA10)", isOn: settings.showMA10) { [weak self] on in
            self?.settings.showMA10 = on
            self?.notify()
        }
        let ma20Sw = makeSwitchRow("显示 20 日均线 (MA20)", isOn: settings.showMA20) { [weak self] on in
            self?.settings.showMA20 = on
            self?.notify()
        }
        let hollowSw = makeSwitchRow("空心阳线蜡烛", isOn: settings.candleStyle == .hollow) { [weak self] on in
            self?.settings.candleStyle = on ? .hollow : .solid
            self?.notify()
        }
        let qfqSw = makeSwitchRow("K 线前复权", isOn: settings.adjustType == .qfq) { [weak self] on in
            self?.settings.adjustType = on ? .qfq : .none
            self?.notify()
        }
        [ma5Sw, ma10Sw, ma20Sw, hollowSw, qfqSw].forEach { stack.addArrangedSubview($0) }
    }

    private func notify() {
        onSave?(settings)
    }

    private func makeSwitchRow(_ title: String, isOn: Bool, onChange: @escaping (Bool) -> Void) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        let l = UILabel()
        l.text = title
        l.font = .systemFont(ofSize: 14)
        let sw = UISwitch()
        sw.isOn = isOn
        sw.onTintColor = MarketTheme.primaryColor
        sw.addAction(UIAction { _ in onChange(sw.isOn) }, for: .valueChanged)
        row.addArrangedSubview(l)
        row.addArrangedSubview(UIView())
        row.addArrangedSubview(sw)
        return row
    }
}

// MARK: - 3.5 AH 价格相对走势下拉遮罩（图3）

final class StockAHRatioChartCanvas: UIView {
    var points: [(date: String, ratioPct: Double)] = [] { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), points.count >= 2 else { return }
        let leftPad: CGFloat = 42
        let topPad: CGFloat = 10
        let botPad: CGFloat = 10
        let chartW = max(1, rect.width - leftPad - 6)
        let chartH = max(1, rect.height - topPad - botPad)

        let vals = points.map(\.ratioPct)
        let rawMin = vals.min() ?? 100
        let rawMax = vals.max() ?? 200
        let margin = max(5.0, (rawMax - rawMin) * 0.14)
        let minV = max(0, floor((rawMin - margin) / 10.0) * 10.0)
        let maxV = ceil((rawMax + margin) / 10.0) * 10.0
        let span = max(1.0, maxV - minV)

        func yFor(_ v: Double) -> CGFloat {
            topPad + chartH * (1 - CGFloat((v - minV) / span))
        }

        // 4 条横向浅灰网格线 + 左侧 % 刻度
        let tickAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: UIColor.secondaryLabel,
        ]
        ctx.setStrokeColor(UIColor.separator.withAlphaComponent(0.55).cgColor)
        ctx.setLineWidth(0.5)
        for i in 0 ... 4 {
            let frac = CGFloat(i) / 4.0
            let y = topPad + chartH * frac
            ctx.move(to: CGPoint(x: leftPad, y: y))
            ctx.addLine(to: CGPoint(x: rect.width - 4, y: y))
            let val = maxV - Double(frac) * span
            let txt = String(format: "%.0f%%", val) as NSString
            let sz = txt.size(withAttributes: tickAttrs)
            txt.draw(at: CGPoint(x: leftPad - sz.width - 6, y: y - sz.height / 2), withAttributes: tickAttrs)
        }
        ctx.strokePath()

        // 平均值虚线
        let avg = vals.reduce(0, +) / Double(vals.count)
        let avgY = yFor(avg)
        ctx.setStrokeColor(UIColor.secondaryLabel.withAlphaComponent(0.75).cgColor)
        ctx.setLineWidth(1.0)
        ctx.setLineDash(phase: 0, lengths: [4, 3])
        ctx.move(to: CGPoint(x: leftPad, y: avgY))
        ctx.addLine(to: CGPoint(x: rect.width - 4, y: avgY))
        ctx.strokePath()
        ctx.setLineDash(phase: 0, lengths: [])

        // AH 比价曲线（主题色 #6E6194）
        let stepX = chartW / CGFloat(max(1, points.count - 1))
        let path = UIBezierPath()
        for (i, pt) in points.enumerated() {
            let p = CGPoint(x: leftPad + CGFloat(i) * stepX, y: yFor(pt.ratioPct))
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.lineWidth = 1.65
        MarketTheme.primaryColor.setStroke()
        path.stroke()
    }
}

final class StockAHPremiumDropdownView: UIView {
    var onDismiss: (() -> Void)?
    var onJumpToPair: (() -> Void)?
    var onChangeYears: ((Int) -> Void)?
    var onShowInfo: (() -> Void)?

    private let dimView = UIView()
    private let cardView = UIView()
    private let topLeftLbl = UILabel()
    private let topRightLbl = UILabel()
    private let avgLegendLbl = UILabel()
    private let rangeBtn = UIButton(type: .system)
    private let chartView = StockAHRatioChartCanvas()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let dateLeftLbl = UILabel()
    private let dateMidLbl = UILabel()
    private let dateRightLbl = UILabel()
    private var selectedYears = 1

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.42)
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onDismiss?() })
        addSubview(dimView)

        cardView.backgroundColor = MarketTheme.cardBackground
        cardView.layer.cornerRadius = 18
        cardView.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardView)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(stack)

        // 顶部 AH 行（点击左侧可跳转对应港股/A股）
        topLeftLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        topLeftLbl.isUserInteractionEnabled = true
        topLeftLbl.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onJumpToPair?() })
        topRightLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        let upChev = UIImageView(image: UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium)))
        upChev.tintColor = .secondaryLabel
        let topRow = UIStackView(arrangedSubviews: [topLeftLbl, UIView(), topRightLbl, upChev])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 6
        stack.addArrangedSubview(topRow)

        let titleLbl = UILabel()
        titleLbl.text = "AH 价格相对走势"
        titleLbl.font = .systemFont(ofSize: 14.5, weight: .bold)
        let infoIcon = UIImageView(image: UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .regular)))
        infoIcon.tintColor = .secondaryLabel
        let titleRow = UIStackView(arrangedSubviews: [titleLbl, infoIcon, UIView()])
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 5
        titleRow.isUserInteractionEnabled = true
        titleRow.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onShowInfo?() })
        stack.addArrangedSubview(titleRow)

        let legRow = UIStackView()
        legRow.axis = .horizontal
        legRow.alignment = .center
        legRow.spacing = 14
        let l1 = UILabel()
        l1.text = "● AH比价"
        l1.font = .systemFont(ofSize: 11.5)
        l1.textColor = MarketTheme.primaryColor
        avgLegendLbl.text = "● 1年平均值"
        avgLegendLbl.font = .systemFont(ofSize: 11.5)
        avgLegendLbl.textColor = .secondaryLabel
        var rCfg = UIButton.Configuration.plain()
        rCfg.title = "1年"
        rCfg.image = UIImage(systemName: "chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .medium))
        rCfg.imagePlacement = .trailing
        rCfg.imagePadding = 4
        rCfg.contentInsets = .zero
        rCfg.baseForegroundColor = .secondaryLabel
        rCfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: 12, weight: .regular)
            return out
        }
        rangeBtn.configuration = rCfg
        rangeBtn.showsMenuAsPrimaryAction = true
        rangeBtn.menu = makeRangeMenu()
        legRow.addArrangedSubview(l1)
        legRow.addArrangedSubview(avgLegendLbl)
        legRow.addArrangedSubview(UIView())
        legRow.addArrangedSubview(rangeBtn)
        stack.addArrangedSubview(legRow)

        chartView.heightAnchor.constraint(equalToConstant: 148).isActive = true
        spinner.color = MarketTheme.primaryColor
        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        chartView.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: chartView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: chartView.centerYAnchor),
        ])
        stack.addArrangedSubview(chartView)

        let dateRow = UIStackView(arrangedSubviews: [dateLeftLbl, dateMidLbl, dateRightLbl])
        dateRow.axis = .horizontal
        dateRow.distribution = .equalSpacing
        for l in [dateLeftLbl, dateMidLbl, dateRightLbl] {
            l.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
            l.textColor = .secondaryLabel
        }
        stack.addArrangedSubview(dateRow)

        let closeBtn = UIButton(type: .system)
        closeBtn.setImage(UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)), for: .normal)
        closeBtn.tintColor = .tertiaryLabel
        closeBtn.addTarget(self, action: #selector(handleClose), for: .touchUpInside)
        stack.addArrangedSubview(closeBtn)

        NSLayoutConstraint.activate([
            dimView.topAnchor.constraint(equalTo: topAnchor),
            dimView.leadingAnchor.constraint(equalTo: leadingAnchor),
            dimView.trailingAnchor.constraint(equalTo: trailingAnchor),
            dimView.bottomAnchor.constraint(equalTo: bottomAnchor),

            cardView.topAnchor.constraint(equalTo: topAnchor),
            cardView.leadingAnchor.constraint(equalTo: leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor),

            stack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -10),
        ])
    }

    private func makeRangeMenu() -> UIMenu {
        let items: [(String, Int)] = [("1年", 1), ("3年", 3), ("5年", 5), ("10年", 10)]
        return UIMenu(title: "时间区间", children: items.map { title, years in
            UIAction(title: title, state: selectedYears == years ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.selectedYears = years
                var updated = self.rangeBtn.configuration
                updated?.title = title
                self.rangeBtn.configuration = updated
                self.avgLegendLbl.text = "● \(title)平均值"
                self.rangeBtn.menu = self.makeRangeMenu()
                self.setLoading(true)
                self.onChangeYears?(years)
            }
        })
    }

    func configureHeader(left: NSAttributedString, right: NSAttributedString) {
        topLeftLbl.attributedText = left
        topRightLbl.attributedText = right
    }

    func setLoading(_ loading: Bool) {
        if loading {
            chartView.points = []
            spinner.startAnimating()
        } else {
            spinner.stopAnimating()
        }
    }

    func updatePoints(_ pts: [(date: String, ratioPct: Double)]) {
        spinner.stopAnimating()
        chartView.points = pts
        if let first = pts.first, let last = pts.last {
            dateLeftLbl.text = first.date
            dateMidLbl.text = pts[pts.count / 2].date
            dateRightLbl.text = last.date
        }
    }

    @objc private func handleClose() {
        onDismiss?()
    }
}

// MARK: - 4. 财务情况五维雷达底窗

final class StockFinanceRadarSheetViewController: UIViewController {
    private let stockName: String
    private let rankLabel: String
    private let dims: [StockFinanceRadarDim]
    private var selectedDim = 0

    private let detailStack = UIStackView()
    private var dimButtons: [UIButton] = []

    init(stockName: String, rankLabel: String, dims: [StockFinanceRadarDim]) {
        self.stockName = stockName
        self.rankLabel = rankLabel
        self.dims = dims
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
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

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        let header = UILabel()
        header.text = "¥ 财务情况 · \(stockName)"
        header.font = .systemFont(ofSize: 16.5, weight: .bold)
        header.textAlignment = .center
        stack.addArrangedSubview(header)

        let (radarCard, rs) = StockDetailUI.makeCard()
        let rankLbl = UILabel()
        rankLbl.text = "同行业综合财务排名：\(rankLabel)"
        rankLbl.font = .systemFont(ofSize: 14, weight: .bold)
        rs.addArrangedSubview(rankLbl)

        let radar = StockRadarPentagonView()
        radar.heightAnchor.constraint(equalToConstant: 146).isActive = true
        radar.scores = dims.map { d in
            let avg = d.bars.map(\.percent).reduce(0, +) / Double(max(1, d.bars.count))
            return max(0.3, min(1.0, avg / 100.0))
        }
        rs.addArrangedSubview(radar)

        let btnRow = UIStackView()
        btnRow.axis = .horizontal
        btnRow.distribution = .fillEqually
        btnRow.spacing = 6
        for (i, d) in dims.enumerated() {
            let b = StockDetailUI.makePill(title: "\(d.name) \(d.grade)", active: i == 0, tag: i, target: self, action: #selector(pickDim(_:)))
            dimButtons.append(b)
            btnRow.addArrangedSubview(b)
        }
        rs.addArrangedSubview(btnRow)
        stack.addArrangedSubview(radarCard)

        let (detailCard, ds) = StockDetailUI.makeCard()
        detailStack.axis = .vertical
        detailStack.spacing = 10
        ds.addArrangedSubview(detailStack)
        stack.addArrangedSubview(detailCard)

        renderDim()
    }

    @objc private func pickDim(_ sender: UIButton) {
        selectedDim = sender.tag
        for b in dimButtons {
            StockDetailUI.stylePill(b, active: b.tag == selectedDim)
        }
        renderDim()
    }

    private func renderDim() {
        detailStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard selectedDim < dims.count else { return }
        let d = dims[selectedDim]
        let t = UILabel()
        t.text = "\(d.name)能力情况 · \(d.grade)级"
        t.font = .systemFont(ofSize: 16, weight: .bold)
        let desc = UILabel()
        desc.text = d.summary
        desc.font = .systemFont(ofSize: 13)
        desc.textColor = .secondaryLabel
        desc.numberOfLines = 0
        detailStack.addArrangedSubview(t)
        detailStack.addArrangedSubview(desc)

        for b in d.bars {
            let row = UIStackView()
            row.axis = .horizontal
            let l = UILabel()
            l.text = b.beatText
            l.font = .systemFont(ofSize: 12)
            l.textColor = .secondaryLabel
            let r = UILabel()
            r.text = b.metricText
            r.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            r.textColor = MarketTheme.upColor
            row.addArrangedSubview(l)
            row.addArrangedSubview(UIView())
            row.addArrangedSubview(r)
            detailStack.addArrangedSubview(row)

            let track = UIView()
            track.backgroundColor = MarketTheme.softFill
            track.layer.cornerRadius = 4
            track.heightAnchor.constraint(equalToConstant: 8).isActive = true
            let fill = UIView()
            fill.backgroundColor = MarketTheme.upColor
            fill.layer.cornerRadius = 4
            fill.translatesAutoresizingMaskIntoConstraints = false
            track.addSubview(fill)
            NSLayoutConstraint.activate([
                fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                fill.topAnchor.constraint(equalTo: track.topAnchor),
                fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(0.05, min(1.0, CGFloat(b.percent / 100.0)))),
            ])
            detailStack.addArrangedSubview(track)
        }
    }
}
