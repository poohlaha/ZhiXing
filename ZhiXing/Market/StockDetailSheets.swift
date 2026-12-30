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
        cardView.zx_configureGlassSurface(
            cornerRadius: 18,
            level: .modal,
            solidBackground: MarketTheme.cardBackground,
            showsShadow: true
        )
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
    var onCardFrameChanged: ((CGRect) -> Void)?

    private let dimView = UIView()
    private let dimMaskLayer = CAShapeLayer()
    private let cardView = UIView()
    private let gridStack = UIStackView()

    func setMood(_: MarketSkyMood) {}

    override init(frame: CGRect) {
        super.init(frame: frame)
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.32)
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onDismiss?() })
        dimMaskLayer.fillRule = .evenOdd
        dimView.layer.mask = dimMaskLayer
        addSubview(dimView)

        // 完全透明，直接透出主页面唯一的真实天气背景，顶部与盘口零接缝浑然一体
        cardView.backgroundColor = .clear
        cardView.layer.cornerRadius = 18
        cardView.layer.cornerCurve = .continuous
        cardView.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardView.clipsToBounds = true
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
            gridStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -10),
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let maskPath = UIBezierPath(rect: dimView.bounds)
        let cardPath = UIBezierPath(
            roundedRect: cardView.frame,
            byRoundingCorners: [.bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: 18, height: 18)
        )
        maskPath.append(cardPath)
        dimMaskLayer.frame = dimView.bounds
        dimMaskLayer.path = maskPath.cgPath
        if !isHidden {
            onCardFrameChanged?(cardView.frame)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(pankou: StockPankouDetail, stockCode: String, isETF: Bool = false, isUSStock: Bool = false, priceDecimals: Int = 2) {
        gridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let title = UILabel()
        title.text = "盘口信息"
        title.font = .systemFont(ofSize: 14.5, weight: .bold)
        gridStack.addArrangedSubview(title)
        gridStack.setCustomSpacing(12, after: title)

        let openColor = MarketTheme.changeColor(for: pankou.open - pankou.prevClose)
        let highColor = MarketTheme.changeColor(for: pankou.high - pankou.prevClose)
        let lowColor = MarketTheme.changeColor(for: pankou.low - pankou.prevClose)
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

        var rows: [(FieldSpec, FieldSpec)]
        if isETF {
            rows = [
                (FieldSpec(title: "最  高", value: String(format: "%.3f", pankou.high), color: highColor, tip: nil),
                 FieldSpec(title: "今  开", value: String(format: "%.3f", pankou.open), color: openColor, tip: nil)),
                (FieldSpec(title: "最  低", value: String(format: "%.3f", pankou.low), color: lowColor, tip: nil),
                 FieldSpec(title: "昨  收", value: String(format: "%.3f", pankou.prevClose), color: .label, tip: nil)),
                (FieldSpec(title: "成交量", value: pankou.volumeText, color: .label, tip: nil),
                 FieldSpec(title: "振  幅", value: pankou.amplitudeText, color: .label, tip: nil)),
                (FieldSpec(title: "单位净值", value: pankou.etfUnitNavText ?? "--", color: .label, tip: nil),
                 FieldSpec(title: "基金份额", value: pankou.etfSharesText ?? "--", color: .label, tip: nil)),
                (FieldSpec(title: "累计净值", value: pankou.etfAccNavText ?? "--", color: .label, tip: nil),
                 FieldSpec(title: "实时参考净值(IOPV)", value: pankou.etfIOPVText ?? "--", color: .label, tip: nil)),
            ]
        } else if isUSStock {
            let dec = priceDecimals
            let w52HText = pankou.fiftyTwoWeekHigh.flatMap { $0 > 0 ? String(format: "%.2f", $0) : nil } ?? "--"
            let w52LText = pankou.fiftyTwoWeekLow.flatMap { $0 > 0 ? String(format: "%.2f", $0) : nil } ?? "--"
            rows = [
                (FieldSpec(title: "最  高", value: String(format: "%.\(dec)f", pankou.high), color: highColor, tip: nil),
                 FieldSpec(title: "今  开", value: String(format: "%.\(dec)f", pankou.open), color: openColor, tip: nil)),
                (FieldSpec(title: "最  低", value: String(format: "%.\(dec)f", pankou.low), color: lowColor, tip: nil),
                 FieldSpec(title: "昨  收", value: String(format: "%.\(dec)f", pankou.prevClose), color: .label, tip: nil)),
                (FieldSpec(title: "成交量", value: pankou.volumeText, color: .label, tip: nil),
                 FieldSpec(title: "振  幅", value: pankou.amplitudeText, color: .label, tip: nil)),
                (FieldSpec(title: "成交额", value: pankou.amountText, color: .label, tip: nil),
                 FieldSpec(title: "市盈(TTM)", value: pankou.peTTMText, color: .label, tip: peTTMTip)),
                (FieldSpec(title: "市  值", value: pankou.totalMarketCapText, color: .label, tip: nil),
                 FieldSpec(title: "每股收益", value: pankou.epsText, color: .label, tip: nil)),
                (FieldSpec(title: "52周最高", value: w52HText, color: .label, tip: nil),
                 FieldSpec(title: "52周最低", value: w52LText, color: .label, tip: nil)),
            ]
        } else {
            rows = [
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
        }

        if !isETF, !isUSStock, isRegBoard {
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
            if isETF {
                if i == 1 || i == 2 {
                    gridStack.setCustomSpacing(16, after: row)
                }
            } else if i % 2 == 1, i < rows.count - 1 {
                gridStack.setCustomSpacing(18, after: row)
            }
        }

        // 底部纯向上收起箭头（无文字）
        let closeBtn = UIButton(type: .system)
        let upImg = UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium))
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
    private let modalSubtitle: String?
    private let modalBadgeText: String?
    private let modalBody: String
    private let modalBadgeSections: [(badge: String, desc: String)]

    init(title: String, subtitle: String? = nil, badgeText: String? = nil, message: String) {
        modalTitle = title
        modalSubtitle = subtitle
        modalBadgeText = badgeText
        modalBody = message
        modalBadgeSections = []
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    init(title: String, badgeSections: [(badge: String, desc: String)]) {
        modalTitle = title
        modalSubtitle = nil
        modalBadgeText = nil
        modalBody = ""
        modalBadgeSections = badgeSections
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
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        card.layer.cornerRadius = 20
        card.clipsToBounds = true
        card.zx_configureGlassSurface(
            cornerRadius: 20,
            level: .modal,
            solidBackground: MarketTheme.cardBackground,
            showsShadow: false
        )
        card.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(card)

        var arranged: [UIView] = []
        if !modalTitle.isEmpty {
            let titleLbl = UILabel()
            titleLbl.text = modalTitle
            titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
            titleLbl.textAlignment = .center
            if let sub = modalSubtitle, !sub.isEmpty {
                let subLbl = UILabel()
                subLbl.text = sub
                subLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
                subLbl.textColor = .secondaryLabel
                subLbl.textAlignment = .center
                let headStack = UIStackView(arrangedSubviews: [titleLbl, subLbl])
                headStack.axis = .vertical
                headStack.spacing = 4
                arranged.append(headStack)
            } else {
                arranged.append(titleLbl)
            }
        }

        func makeBadgeRow(_ text: String) -> UIView {
            let badgeWrap = UIView()
            let badgeLbl = UILabel()
            badgeLbl.text = " \(text) "
            badgeLbl.font = .systemFont(ofSize: 12.5, weight: .medium)
            badgeLbl.textColor = MarketTheme.primaryColor
            badgeLbl.backgroundColor = MarketTheme.primarySoftBackground
            badgeLbl.layer.cornerRadius = 4
            badgeLbl.clipsToBounds = true
            badgeLbl.translatesAutoresizingMaskIntoConstraints = false
            badgeWrap.addSubview(badgeLbl)
            NSLayoutConstraint.activate([
                badgeLbl.topAnchor.constraint(equalTo: badgeWrap.topAnchor),
                badgeLbl.bottomAnchor.constraint(equalTo: badgeWrap.bottomAnchor),
                badgeLbl.leadingAnchor.constraint(equalTo: badgeWrap.leadingAnchor),
                badgeLbl.heightAnchor.constraint(equalToConstant: 24),
            ])
            return badgeWrap
        }

        func makeBodyLabel(_ text: String) -> UILabel {
            let lbl = UILabel()
            lbl.numberOfLines = 0
            let para = NSMutableParagraphStyle()
            para.lineSpacing = 5
            lbl.attributedText = NSAttributedString(string: text, attributes: [
                .font: UIFont.systemFont(ofSize: 14.5, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
                .paragraphStyle: para,
            ])
            return lbl
        }

        var lastContentView: UIView?
        if !modalBadgeSections.isEmpty {
            for sec in modalBadgeSections {
                let secStack = UIStackView(arrangedSubviews: [makeBadgeRow(sec.badge), makeBodyLabel(sec.desc)])
                secStack.axis = .vertical
                secStack.spacing = 8
                arranged.append(secStack)
                lastContentView = secStack
            }
        } else {
            if let badge = modalBadgeText, !badge.isEmpty {
                arranged.append(makeBadgeRow(badge))
            }
            let bodyLbl = makeBodyLabel(modalBody)
            arranged.append(bodyLbl)
            lastContentView = bodyLbl
        }

        let stack = UIStackView(arrangedSubviews: arranged)
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)

        // 通宽 1px 浅细线（与历史净值一致）+ 透明背景「我知道了」按钮
        let sep = UIView()
        sep.backgroundColor = UIColor.separator.withAlphaComponent(0.18)
        sep.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(sep)

        let okBtn = UIButton(type: .system)
        okBtn.setTitle("我知道了", for: .normal)
        okBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .medium)
        okBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        okBtn.backgroundColor = .clear
        okBtn.translatesAutoresizingMaskIntoConstraints = false
        okBtn.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        card.addSubview(okBtn)

        NSLayoutConstraint.activate([
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -20),

            sep.topAnchor.constraint(equalTo: stack.bottomAnchor, constant: 20),
            sep.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            sep.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),

            okBtn.topAnchor.constraint(equalTo: sep.bottomAnchor),
            okBtn.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            okBtn.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            okBtn.heightAnchor.constraint(equalToConstant: 48),
            okBtn.bottomAnchor.constraint(equalTo: card.bottomAnchor),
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
    var onCardFrameChanged: ((CGRect) -> Void)?

    private let dimView = UIView()
    private let dimMaskLayer = CAShapeLayer()
    private let cardView = UIView()
    private let topLeftLbl = UILabel()
    private let topRightLbl = UILabel()
    private let avgLegendLbl = UILabel()
    private let rangeBtn = UIButton(type: .system)
    private let chartView = StockAHRatioChartCanvas()
    private let spinner = SkeletonPresets.chartArea(height: 148)
    private let dateLeftLbl = UILabel()
    private let dateMidLbl = UILabel()
    private let dateRightLbl = UILabel()
    private var selectedYears = 1
    private var rangeMenuBackdrop: UIControl?
    private var rangeMenuPopover: UIView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        dimView.backgroundColor = UIColor.black.withAlphaComponent(0.32)
        dimView.translatesAutoresizingMaskIntoConstraints = false
        dimView.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onDismiss?() })
        dimMaskLayer.fillRule = .evenOdd
        dimView.layer.mask = dimMaskLayer
        addSubview(dimView)

        // 完全透明，直接透出主页面唯一的真实天气背景，顶部与 AH 走势零接缝浑然一体
        cardView.backgroundColor = .clear
        cardView.layer.cornerRadius = 18
        cardView.layer.cornerCurve = .continuous
        cardView.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
        cardView.clipsToBounds = true
        cardView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(cardView)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(stack)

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
        rangeBtn.addTarget(self, action: #selector(toggleRangeMenu), for: .touchUpInside)
        legRow.addArrangedSubview(l1)
        legRow.addArrangedSubview(avgLegendLbl)
        legRow.addArrangedSubview(UIView())
        legRow.addArrangedSubview(rangeBtn)
        stack.addArrangedSubview(legRow)

        chartView.heightAnchor.constraint(equalToConstant: 148).isActive = true
        spinner.isHidden = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        chartView.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.topAnchor.constraint(equalTo: chartView.topAnchor),
            spinner.leadingAnchor.constraint(equalTo: chartView.leadingAnchor),
            spinner.trailingAnchor.constraint(equalTo: chartView.trailingAnchor),
            spinner.bottomAnchor.constraint(equalTo: chartView.bottomAnchor),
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
        closeBtn.setImage(UIImage(systemName: "chevron.up", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10, weight: .medium)), for: .normal)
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

            stack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -12),
        ])
    }

    @objc private func toggleRangeMenu() {
        if rangeMenuPopover != nil {
            dismissRangeMenu()
            return
        }
        let backdrop = UIControl()
        backdrop.backgroundColor = .clear
        backdrop.translatesAutoresizingMaskIntoConstraints = false
        backdrop.addTarget(self, action: #selector(dismissRangeMenu), for: .touchUpInside)
        addSubview(backdrop)
        NSLayoutConstraint.activate([
            backdrop.topAnchor.constraint(equalTo: topAnchor),
            backdrop.leadingAnchor.constraint(equalTo: leadingAnchor),
            backdrop.trailingAnchor.constraint(equalTo: trailingAnchor),
            backdrop.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        rangeMenuBackdrop = backdrop

        let pop = UIView()
        pop.backgroundColor = .clear
        pop.layer.cornerRadius = 12
        pop.layer.cornerCurve = .continuous
        pop.layer.borderWidth = 0.5
        pop.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        pop.clipsToBounds = true
        pop.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pop)
        rangeMenuPopover = pop

        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
        blur.contentView.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.11, green: 0.14, blue: 0.21, alpha: 0.55)
                : UIColor.white.withAlphaComponent(0.68)
        }
        blur.translatesAutoresizingMaskIntoConstraints = false
        pop.addSubview(blur)
        NSLayoutConstraint.activate([
            blur.topAnchor.constraint(equalTo: pop.topAnchor),
            blur.leadingAnchor.constraint(equalTo: pop.leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: pop.trailingAnchor),
            blur.bottomAnchor.constraint(equalTo: pop.bottomAnchor),
        ])

        let rowsStack = UIStackView()
        rowsStack.axis = .vertical
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        blur.contentView.addSubview(rowsStack)

        let items: [(String, Int)] = [("1年", 1), ("3年", 3), ("5年", 5), ("10年", 10)]
        let hairlineColor = UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.08) : UIColor.black.withAlphaComponent(0.06)
        }
        for (i, item) in items.enumerated() {
            let isOn = item.1 == selectedYears
            let row = UIControl()
            row.translatesAutoresizingMaskIntoConstraints = false
            row.heightAnchor.constraint(equalToConstant: 40).isActive = true

            let lbl = UILabel()
            lbl.text = item.0
            lbl.font = .systemFont(ofSize: 13.5, weight: isOn ? .semibold : .regular)
            lbl.textColor = isOn ? MarketTheme.primaryColor : .label
            lbl.isUserInteractionEnabled = false
            lbl.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(lbl)

            let check = UIImageView(image: UIImage(
                systemName: "checkmark",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 11.5, weight: .semibold)
            ))
            check.tintColor = MarketTheme.primaryColor
            check.isHidden = !isOn
            check.isUserInteractionEnabled = false
            check.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(check)

            NSLayoutConstraint.activate([
                lbl.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
                lbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                check.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
                check.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            ])

            if i < items.count - 1 {
                let sep = UIView()
                sep.backgroundColor = hairlineColor
                sep.isUserInteractionEnabled = false
                sep.translatesAutoresizingMaskIntoConstraints = false
                row.addSubview(sep)
                NSLayoutConstraint.activate([
                    sep.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
                    sep.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
                    sep.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                    sep.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
                ])
            }

            row.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.selectedYears = item.1
                var updated = self.rangeBtn.configuration
                updated?.title = item.0
                self.rangeBtn.configuration = updated
                self.avgLegendLbl.text = "● \(item.0)平均值"
                self.dismissRangeMenu()
                self.setLoading(true)
                self.onChangeYears?(item.1)
            }, for: .touchUpInside)

            rowsStack.addArrangedSubview(row)
        }

        NSLayoutConstraint.activate([
            rowsStack.topAnchor.constraint(equalTo: blur.contentView.topAnchor, constant: 2),
            rowsStack.leadingAnchor.constraint(equalTo: blur.contentView.leadingAnchor),
            rowsStack.trailingAnchor.constraint(equalTo: blur.contentView.trailingAnchor),
            rowsStack.bottomAnchor.constraint(equalTo: blur.contentView.bottomAnchor, constant: -2),

            pop.topAnchor.constraint(equalTo: rangeBtn.bottomAnchor, constant: 6),
            pop.trailingAnchor.constraint(equalTo: rangeBtn.trailingAnchor),
            pop.widthAnchor.constraint(equalToConstant: 112),
        ])

        pop.alpha = 0
        pop.transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut]) {
            pop.alpha = 1
            pop.transform = .identity
        }
    }

    @objc private func dismissRangeMenu() {
        rangeMenuBackdrop?.removeFromSuperview()
        rangeMenuBackdrop = nil
        rangeMenuPopover?.removeFromSuperview()
        rangeMenuPopover = nil
    }

    func configureHeader(left: NSAttributedString, right: NSAttributedString) {
        topLeftLbl.attributedText = left
        topRightLbl.attributedText = right
    }

    func setLoading(_ loading: Bool) {
        if loading {
            chartView.points = []
            spinner.isHidden = false
            spinner.startShimmer()
        } else {
            spinner.stopShimmer()
            spinner.isHidden = true
        }
    }

    func updatePoints(_ pts: [(date: String, ratioPct: Double)]) {
        spinner.stopShimmer()
        spinner.isHidden = true
        chartView.points = pts
        if let first = pts.first, let last = pts.last {
            dateLeftLbl.text = first.date
            dateMidLbl.text = pts[pts.count / 2].date
            dateRightLbl.text = last.date
        }
    }

    @objc private func handleClose() {
        dismissRangeMenu()
        onDismiss?()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let maskPath = UIBezierPath(rect: dimView.bounds)
        let cardPath = UIBezierPath(
            roundedRect: cardView.frame,
            byRoundingCorners: [.bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: 18, height: 18)
        )
        maskPath.append(cardPath)
        dimMaskLayer.frame = dimView.bounds
        dimMaskLayer.path = maskPath.cgPath
        if !isHidden {
            onCardFrameChanged?(cardView.frame)
        }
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

// MARK: - 中国大 A 指数「更多 >」详情页（图6/7：全量盘口无下划线+灰底分段条；图8：分时成交支持下拉刷新）

final class CNIndexMoreDetailViewController: UIViewController, UIScrollViewDelegate {
    private let quote: MarketQuote
    private var pankou: StockPankouDetail?
    private var overview: MarketOverviewSnapshot?
    private var breadth: (up: Int, flat: Int, down: Int)?

    // 实时补全的扩展字段（沪/深/北成交额、量比、内外盘、市值、股本、估值、260日区间涨幅与52周高低）
    private var shAmtYi: Double = 0
    private var szAmtYi: Double = 0
    private var bjAmtYi: Double = 0
    private var outerVol: Double = 0
    private var innerVol: Double = 0
    private var avgPrice: Double = 0
    private var volRatio: Double = 0
    private var totalCapYi: Double = 0
    private var floatCapYi: Double = 0
    private var floatSharesRaw: Double = 0
    private var peTTM: Double?
    private var pbVal: Double?
    private var w52HighLive: Double?
    private var w52LowLive: Double?
    private var pct5Live: Double?
    private var pct10Live: Double?
    private var pct20Live: Double?
    private var pct60Live: Double?
    private var pct1YLive: Double?
    private var pctYtdLive: Double?
    private var dailyCandles: [MarketCandle] = []

    private let skyBackdropView = MarketSkyHeaderBackdropView()
    private let tabBar = UIStackView()
    private let pankouTabBtn = UIButton(type: .system)
    private let tickTabBtn = UIButton(type: .system)
    private let tabIndicator = UIView()
    private var indicatorCenterX: NSLayoutConstraint!
    private var selectedTab = 0

    private let pankouScroll = UIScrollView()
    private let pankouStack = UIStackView()
    private let pankouDotsHeader = MarketDotsRefreshHeaderView()
    private let pankouLoadingSpinner = UIActivityIndicatorView(style: .medium)
    private var isPankouRefreshing = false
    private var hasLoadedPankouOnce = false

    private let tickContainer = UIView()
    private let tickScroll = UIScrollView()
    private let tickStack = UIStackView()
    private let tickDotsHeader = MarketDotsRefreshHeaderView()
    private let tickLoadingSpinner = UIActivityIndicatorView(style: .medium)
    private var isTickRefreshing = false
    private var hasLoadedTicksOnce = false

    init(quote: MarketQuote, pankou: StockPankouDetail?, overview: MarketOverviewSnapshot?, breadth: (up: Int, flat: Int, down: Int)?) {
        self.quote = quote
        self.pankou = pankou
        self.overview = overview
        self.breadth = breadth
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = MarketTheme.pageBackground

        // 全屏沉浸式动态天气背景（与主详情页一致）
        skyBackdropView.isFullPageMode = true
        skyBackdropView.setMood(MarketSkyMood.mood(forChangePercent: quote.changePercent))
        skyBackdropView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(skyBackdropView)
        NSLayoutConstraint.activate([
            skyBackdropView.topAnchor.constraint(equalTo: view.topAnchor),
            skyBackdropView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            skyBackdropView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            skyBackdropView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithTransparentBackground()
        navigationItem.scrollEdgeAppearance = navAppearance
        navigationItem.standardAppearance = navAppearance

        let titleStack = UIStackView()
        titleStack.axis = .vertical
        titleStack.alignment = .center
        titleStack.spacing = 1
        let t1 = UILabel()
        t1.text = quote.name
        t1.font = .systemFont(ofSize: 16, weight: .semibold)
        let t2 = UILabel()
        t2.text = "\(quote.formattedPrice)  \(MarketTheme.formatPercent(quote.changePercent))"
        t2.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        t2.textColor = MarketTheme.changeColor(for: quote.changePercent)
        titleStack.addArrangedSubview(t1)
        titleStack.addArrangedSubview(t2)
        navigationItem.titleView = titleStack

        setupTabs()
        setupPankouView()
        setupTickView()
        pankouStack.isHidden = true
        pankouLoadingSpinner.startAnimating()
        tickLoadingSpinner.startAnimating()
        loadExtraPankouMetrics()
        loadTicks()
    }

    private func setupTabs() {
        let tabWrap = UIView()
        tabWrap.backgroundColor = .clear
        tabWrap.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabWrap)

        tabBar.axis = .horizontal
        tabBar.distribution = .fillEqually
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        tabWrap.addSubview(tabBar)

        pankouTabBtn.setTitle("盘口", for: .normal)
        pankouTabBtn.addAction(UIAction { [weak self] _ in self?.selectTab(0) }, for: .touchUpInside)
        tickTabBtn.setTitle("分时成交", for: .normal)
        tickTabBtn.addAction(UIAction { [weak self] _ in self?.selectTab(1) }, for: .touchUpInside)
        tabBar.addArrangedSubview(pankouTabBtn)
        tabBar.addArrangedSubview(tickTabBtn)

        tabIndicator.backgroundColor = MarketTheme.primaryColor
        tabIndicator.layer.cornerRadius = 1.5
        tabIndicator.translatesAutoresizingMaskIntoConstraints = false
        tabWrap.addSubview(tabIndicator)
        indicatorCenterX = tabIndicator.centerXAnchor.constraint(equalTo: pankouTabBtn.centerXAnchor)

        NSLayoutConstraint.activate([
            tabWrap.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tabWrap.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabWrap.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabWrap.heightAnchor.constraint(equalToConstant: 42),

            tabBar.topAnchor.constraint(equalTo: tabWrap.topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: tabWrap.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: tabWrap.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: tabWrap.bottomAnchor),

            indicatorCenterX,
            tabIndicator.bottomAnchor.constraint(equalTo: tabWrap.bottomAnchor, constant: -2),
            tabIndicator.widthAnchor.constraint(equalToConstant: 24),
            tabIndicator.heightAnchor.constraint(equalToConstant: 3),
        ])
        updateTabStyles()
    }

    private func setupPankouView() {
        pankouScroll.backgroundColor = .clear
        pankouScroll.alwaysBounceVertical = true
        pankouScroll.delegate = self
        pankouScroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pankouScroll)

        pankouDotsHeader.translatesAutoresizingMaskIntoConstraints = false
        pankouScroll.addSubview(pankouDotsHeader)

        pankouStack.axis = .vertical
        pankouStack.spacing = 8
        pankouStack.translatesAutoresizingMaskIntoConstraints = false
        pankouScroll.addSubview(pankouStack)

        pankouLoadingSpinner.color = MarketTheme.primaryColor
        pankouLoadingSpinner.hidesWhenStopped = true
        pankouLoadingSpinner.translatesAutoresizingMaskIntoConstraints = false
        pankouScroll.addSubview(pankouLoadingSpinner)

        NSLayoutConstraint.activate([
            pankouScroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 42),
            pankouScroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pankouScroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pankouScroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            pankouDotsHeader.leadingAnchor.constraint(equalTo: pankouScroll.frameLayoutGuide.leadingAnchor),
            pankouDotsHeader.trailingAnchor.constraint(equalTo: pankouScroll.frameLayoutGuide.trailingAnchor),
            pankouDotsHeader.bottomAnchor.constraint(equalTo: pankouScroll.contentLayoutGuide.topAnchor),
            pankouDotsHeader.heightAnchor.constraint(equalToConstant: 56),

            pankouStack.topAnchor.constraint(equalTo: pankouScroll.contentLayoutGuide.topAnchor, constant: 6),
            pankouStack.leadingAnchor.constraint(equalTo: pankouScroll.frameLayoutGuide.leadingAnchor, constant: 12),
            pankouStack.trailingAnchor.constraint(equalTo: pankouScroll.frameLayoutGuide.trailingAnchor, constant: -12),
            pankouStack.bottomAnchor.constraint(equalTo: pankouScroll.contentLayoutGuide.bottomAnchor, constant: -24),

            pankouLoadingSpinner.centerXAnchor.constraint(equalTo: pankouScroll.frameLayoutGuide.centerXAnchor),
            pankouLoadingSpinner.centerYAnchor.constraint(equalTo: pankouScroll.frameLayoutGuide.centerYAnchor),
        ])
    }

    private func setupTickView() {
        tickContainer.backgroundColor = .clear
        tickContainer.isHidden = true
        tickContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tickContainer)

        let header = UIStackView()
        header.axis = .horizontal
        header.distribution = .fillEqually
        header.translatesAutoresizingMaskIntoConstraints = false
        for (i, t) in ["时间", "成交价", "成交量"].enumerated() {
            let l = UILabel()
            l.text = t
            l.font = .systemFont(ofSize: 12.5)
            l.textColor = .secondaryLabel
            l.textAlignment = i == 0 ? .left : (i == 1 ? .center : .right)
            header.addArrangedSubview(l)
        }
        tickContainer.addSubview(header)

        tickScroll.backgroundColor = .clear
        tickScroll.alwaysBounceVertical = true
        tickScroll.delegate = self
        tickScroll.translatesAutoresizingMaskIntoConstraints = false
        tickContainer.addSubview(tickScroll)

        tickDotsHeader.translatesAutoresizingMaskIntoConstraints = false
        tickScroll.addSubview(tickDotsHeader)

        let tickCard = UIView()
        tickCard.backgroundColor = StockDetailUI.translucentCardBg
        tickCard.layer.cornerRadius = 14
        tickCard.layer.borderWidth = 0.5
        tickCard.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        tickCard.translatesAutoresizingMaskIntoConstraints = false
        tickScroll.addSubview(tickCard)

        tickStack.axis = .vertical
        tickStack.spacing = 11
        tickStack.translatesAutoresizingMaskIntoConstraints = false
        tickCard.addSubview(tickStack)

        tickLoadingSpinner.color = MarketTheme.primaryColor
        tickLoadingSpinner.hidesWhenStopped = true
        tickLoadingSpinner.translatesAutoresizingMaskIntoConstraints = false
        tickContainer.addSubview(tickLoadingSpinner)

        NSLayoutConstraint.activate([
            tickContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 42),
            tickContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tickContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tickContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            header.topAnchor.constraint(equalTo: tickContainer.topAnchor, constant: 10),
            header.leadingAnchor.constraint(equalTo: tickContainer.leadingAnchor, constant: 26),
            header.trailingAnchor.constraint(equalTo: tickContainer.trailingAnchor, constant: -26),

            tickScroll.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            tickScroll.leadingAnchor.constraint(equalTo: tickContainer.leadingAnchor),
            tickScroll.trailingAnchor.constraint(equalTo: tickContainer.trailingAnchor),
            tickScroll.bottomAnchor.constraint(equalTo: tickContainer.bottomAnchor),

            tickDotsHeader.leadingAnchor.constraint(equalTo: tickScroll.frameLayoutGuide.leadingAnchor),
            tickDotsHeader.trailingAnchor.constraint(equalTo: tickScroll.frameLayoutGuide.trailingAnchor),
            tickDotsHeader.bottomAnchor.constraint(equalTo: tickScroll.contentLayoutGuide.topAnchor),
            tickDotsHeader.heightAnchor.constraint(equalToConstant: 56),

            tickCard.topAnchor.constraint(equalTo: tickScroll.contentLayoutGuide.topAnchor),
            tickCard.leadingAnchor.constraint(equalTo: tickScroll.frameLayoutGuide.leadingAnchor, constant: 12),
            tickCard.trailingAnchor.constraint(equalTo: tickScroll.frameLayoutGuide.trailingAnchor, constant: -12),
            tickCard.bottomAnchor.constraint(equalTo: tickScroll.contentLayoutGuide.bottomAnchor, constant: -20),
            tickCard.heightAnchor.constraint(greaterThanOrEqualTo: tickScroll.frameLayoutGuide.heightAnchor, constant: -20),

            tickStack.topAnchor.constraint(equalTo: tickCard.topAnchor, constant: 10),
            tickStack.leadingAnchor.constraint(equalTo: tickCard.leadingAnchor, constant: 16),
            tickStack.trailingAnchor.constraint(equalTo: tickCard.trailingAnchor, constant: -16),
            tickStack.bottomAnchor.constraint(lessThanOrEqualTo: tickCard.bottomAnchor, constant: -24),

            tickLoadingSpinner.centerXAnchor.constraint(equalTo: tickScroll.centerXAnchor),
            tickLoadingSpinner.centerYAnchor.constraint(equalTo: tickScroll.centerYAnchor),
        ])
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let offsetY = -scrollView.contentOffset.y
        if scrollView === pankouScroll, !isPankouRefreshing {
            pankouDotsHeader.updatePullProgress(offsetY / 48.0)
        } else if scrollView === tickScroll, !isTickRefreshing {
            tickDotsHeader.updatePullProgress(offsetY / 48.0)
        }
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate _: Bool) {
        let offsetY = -scrollView.contentOffset.y
        guard offsetY >= 46 else { return }
        if scrollView === pankouScroll, !isPankouRefreshing {
            isPankouRefreshing = true
            pankouDotsHeader.state = .refreshing
            UIView.animate(withDuration: 0.2) { self.pankouScroll.contentInset.top = 56 }
            loadExtraPankouMetrics()
        } else if scrollView === tickScroll, !isTickRefreshing {
            isTickRefreshing = true
            tickDotsHeader.state = .refreshing
            UIView.animate(withDuration: 0.2) { self.tickScroll.contentInset.top = 56 }
            loadTicks()
        }
    }

    private func endPankouRefresh() {
        guard isPankouRefreshing else { return }
        isPankouRefreshing = false
        pankouDotsHeader.state = .idle
        UIView.animate(withDuration: 0.22) { self.pankouScroll.contentInset.top = 0 }
    }

    private func endTickRefresh() {
        guard isTickRefreshing else { return }
        isTickRefreshing = false
        tickDotsHeader.state = .idle
        UIView.animate(withDuration: 0.22) { self.tickScroll.contentInset.top = 0 }
    }

    private func selectTab(_ idx: Int) {
        let fromFrame = tabIndicator.frame
        selectedTab = idx
        pankouScroll.isHidden = (idx != 0)
        tickContainer.isHidden = (idx != 1)
        indicatorCenterX.isActive = false
        indicatorCenterX = tabIndicator.centerXAnchor.constraint(equalTo: idx == 0 ? pankouTabBtn.centerXAnchor : tickTabBtn.centerXAnchor)
        indicatorCenterX.isActive = true
        view.layoutIfNeeded()
        if fromFrame.width > 0 {
            TopNavMotion.animateElasticUnderline(tabIndicator, from: fromFrame, to: tabIndicator.frame)
        }
        updateTabStyles()
    }

    private func updateTabStyles() {
        pankouTabBtn.setTitleColor(selectedTab == 0 ? .label : .secondaryLabel, for: .normal)
        pankouTabBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: selectedTab == 0 ? .semibold : .regular)
        tickTabBtn.setTitleColor(selectedTab == 1 ? .label : .secondaryLabel, for: .normal)
        tickTabBtn.titleLabel?.font = .systemFont(ofSize: 15, weight: selectedTab == 1 ? .semibold : .regular)
    }

    private func makeSectionCard(_ rows: [UIView]) -> UIView {
        let card = UIView()
        card.backgroundColor = StockDetailUI.translucentCardBg
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 0.5
        card.layer.borderColor = StockDetailUI.translucentCardBorder.cgColor
        let s = UIStackView(arrangedSubviews: rows)
        s.axis = .vertical
        s.spacing = 12
        s.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(s)
        NSLayoutConstraint.activate([
            s.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            s.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            s.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            s.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])
        return card
    }

    private func makeKVRow(_ lk: String, _ lv: String, _ lc: UIColor, _ rk: String, _ rv: String, _ rc: UIColor) -> UIView {
        makeAttrKVRow(
            lk, NSAttributedString(string: lv, attributes: [.foregroundColor: lc, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)]),
            rk, NSAttributedString(string: rv, attributes: [.foregroundColor: rc, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)])
        )
    }

    private func makeAttrKVRow(_ lk: String, _ lv: NSAttributedString, _ rk: String, _ rv: NSAttributedString) -> UIView {
        func half(_ k: String, _ v: NSAttributedString) -> UIView {
            let r = UIStackView()
            r.axis = .horizontal
            r.spacing = 4
            let kl = UILabel()
            kl.text = k
            kl.font = .systemFont(ofSize: 13.5)
            kl.textColor = .secondaryLabel
            kl.setContentHuggingPriority(.required, for: .horizontal)
            kl.setContentCompressionResistancePriority(.required, for: .horizontal)
            let vl = UILabel()
            vl.attributedText = v
            vl.textAlignment = .right
            vl.adjustsFontSizeToFitWidth = true
            vl.minimumScaleFactor = 0.78
            r.addArrangedSubview(kl)
            r.addArrangedSubview(vl)
            return r
        }
        let row = UIStackView(arrangedSubviews: [half(lk, lv), half(rk, rv)])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 22
        return row
    }

    private func formatYiText(_ yi: Double) -> String {
        guard yi > 0 else { return "--" }
        return yi >= 10000 ? String(format: "%.2f万亿", yi / 10000) : String(format: "%.0f亿", yi)
    }

    private func formatVolHands(_ hands: Double) -> String {
        guard hands > 0 else { return "--" }
        if hands >= 1e8 { return String(format: "%.2f亿", hands / 1e8) }
        if hands >= 1e4 { return String(format: "%.1f万", hands / 1e4) }
        return String(format: "%.0f", hands)
    }

    private func periodChangePct(daysBack: Int) -> Double? {
        guard dailyCandles.count > daysBack else { return nil }
        let ref = dailyCandles[dailyCandles.count - 1 - daysBack].close
        guard ref > 0 else { return nil }
        return (quote.price - ref) / ref * 100.0
    }

    private func ytdChangePct() -> Double? {
        let curYear = String(Calendar(identifier: .gregorian).component(.year, from: Date()))
        guard let firstThisYear = dailyCandles.first(where: { $0.date.hasPrefix(curYear) }) else { return nil }
        let idx = dailyCandles.firstIndex(where: { $0.date == firstThisYear.date }) ?? 0
        let ref = idx > 0 ? dailyCandles[idx - 1].close : firstThisYear.open
        guard ref > 0 else { return nil }
        return (quote.price - ref) / ref * 100.0
    }

    private func renderPankou() {
        pankouStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let pk = pankou
        let prev = pk?.prevClose ?? quote.prevClose
        let open = pk?.open ?? quote.open
        let high = pk?.high ?? quote.high
        let low = pk?.low ?? quote.low
        let mainCol = MarketTheme.changeColor(for: quote.changePercent)

        // 第一段：基础盘口（对齐图1/2）
        var sec1: [UIView] = [
            makeKVRow("最新", quote.formattedPrice, mainCol, "均价", avgPrice > 0 ? String(format: "%.2f", avgPrice) : "--", avgPrice > 0 ? MarketTheme.changeColor(for: avgPrice - prev) : .label),
            makeKVRow("涨幅", MarketTheme.formatPercent(quote.changePercent), mainCol, "涨跌", MarketTheme.formatSigned(quote.change, decimals: 2), mainCol),
            makeKVRow("今开", String(format: "%.2f", open), MarketTheme.changeColor(for: open - prev), "昨收", String(format: "%.2f", prev), .label),
            makeKVRow("最高", String(format: "%.2f", high), MarketTheme.changeColor(for: high - prev), "最低", String(format: "%.2f", low), MarketTheme.changeColor(for: low - prev)),
            makeKVRow("总手", pk?.volumeText ?? quote.volumeText, .label, "金额", pk?.amountText ?? "--", .label),
            makeKVRow("换手", pk?.turnoverRateText ?? quote.turnoverRateText, .label, "量比", volRatio > 0 ? String(format: "%.2f", volRatio) : "--", .label),
            makeKVRow("振幅", pk?.amplitudeText ?? "--", .label, "外盘", formatVolHands(outerVol), outerVol > 0 ? MarketTheme.upColor : .label),
        ]
        if let ov = overview {
            let flowStr = String(format: "%@%.2f亿", ov.mainNetInflowYi >= 0 ? "+" : "", ov.mainNetInflowYi)
            sec1.append(makeKVRow("内盘", formatVolHands(innerVol), innerVol > 0 ? MarketTheme.downColor : .label, "主力净流入", flowStr, MarketTheme.changeColor(for: ov.mainNetInflowYi)))
        }
        pankouStack.addArrangedSubview(makeSectionCard(sec1))

        // 第二段：市场宽度与成交额（图1/2）
        if let ov = overview {
            let upCnt = breadth?.up ?? ov.upTotal
            let flCnt = breadth?.flat ?? ov.flatTotal
            let dnCnt = breadth?.down ?? ov.downTotal

            let limitAttr = NSMutableAttributedString(string: "\(ov.limitUpCount)", attributes: [.foregroundColor: MarketTheme.upColor, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)])
            limitAttr.append(NSAttributedString(string: "/", attributes: [.foregroundColor: UIColor.secondaryLabel, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)]))
            limitAttr.append(NSAttributedString(string: "\(ov.limitDownCount)", attributes: [.foregroundColor: MarketTheme.downColor, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)]))

            let breadthAttr = NSMutableAttributedString(string: "\(upCnt)", attributes: [.foregroundColor: MarketTheme.upColor, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)])
            breadthAttr.append(NSAttributedString(string: "/\(flCnt)/", attributes: [.foregroundColor: UIColor.secondaryLabel, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)]))
            breadthAttr.append(NSAttributedString(string: "\(dnCnt)", attributes: [.foregroundColor: MarketTheme.downColor, .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)]))

            let twoYi = (shAmtYi + szAmtYi) > 0 ? (shAmtYi + szAmtYi) : ov.totalVolumeYi
            let threeYi = (shAmtYi + szAmtYi + bjAmtYi) > 0 ? (shAmtYi + szAmtYi + bjAmtYi) : ov.totalVolumeYi
            let deltaPct = (ov.totalVolumeYi - ov.volumeDeltaYi) > 1 ? (ov.volumeDeltaYi / (ov.totalVolumeYi - ov.volumeDeltaYi) * 100.0) : 0
            let predText = ov.predictedVolumeYi.map { formatYiText($0) } ?? "--"

            let sec2: [UIView] = [
                makeAttrKVRow("涨跌停", limitAttr, "涨跌家数", breadthAttr),
                makeKVRow("沪市成交额", formatYiText(shAmtYi), .label, "深市成交额", formatYiText(szAmtYi), .label),
                makeKVRow("两市成交额", formatYiText(twoYi), .label, "较上一日增长", MarketTheme.formatPercent(deltaPct), MarketTheme.changeColor(for: deltaPct)),
                makeKVRow("三市成交额", formatYiText(threeYi), .label, "预计两市成交", predText, .label),
            ]
            pankouStack.addArrangedSubview(makeSectionCard(sec2))
        }

        // 第三段：区间涨幅、52周高低与历史高低（图1/2）
        func fmtPct(_ v: Double?) -> (String, UIColor) {
            guard let v else { return ("--", .secondaryLabel) }
            return (MarketTheme.formatPercent(v), MarketTheme.changeColor(for: v))
        }
        let p3 = fmtPct(periodChangePct(daysBack: 3))
        let p5 = fmtPct(pct5Live ?? periodChangePct(daysBack: 5))
        let p10 = fmtPct(pct10Live ?? periodChangePct(daysBack: 10))
        let p20 = fmtPct(pct20Live ?? periodChangePct(daysBack: 20))
        let p60 = fmtPct(pct60Live ?? periodChangePct(daysBack: 60))
        let p120 = fmtPct(periodChangePct(daysBack: 120))
        let p250 = fmtPct(pct1YLive ?? periodChangePct(daysBack: 245))
        let pYtd = fmtPct(pctYtdLive ?? ytdChangePct())
        let h52 = w52HighLive ?? dailyCandles.map(\.high).max() ?? pk?.fiftyTwoWeekHigh
        let l52 = w52LowLive ?? dailyCandles.map(\.low).filter { $0 > 0 }.min() ?? pk?.fiftyTwoWeekLow
        let histHL: (String, String) = {
            switch quote.id {
            case "sh000001": return ("6124.04", "95.79")
            case "sz399001": return ("19600.03", "396.52")
            case "sz399006": return ("4037.96", "585.44")
            case "sh000300": return ("5930.91", "807.78")
            default: return ("--", "--")
            }
        }()

        let sec3: [UIView] = [
            makeKVRow("3日涨幅", p3.0, p3.1, "5日涨幅", p5.0, p5.1),
            makeKVRow("10日涨幅", p10.0, p10.1, "20日涨幅", p20.0, p20.1),
            makeKVRow("60日涨幅", p60.0, p60.1, "近半年涨幅", p120.0, p120.1),
            makeKVRow("近1年涨幅", p250.0, p250.1, "今年涨幅", pYtd.0, pYtd.1),
            makeKVRow("52周最高", h52.map { String(format: "%.2f", $0) } ?? "--", MarketTheme.upColor, "52周最低", l52.map { String(format: "%.2f", $0) } ?? "--", MarketTheme.downColor),
            makeKVRow("历史最高", histHL.0, .label, "历史最低", histHL.1, .label),
        ]
        pankouStack.addArrangedSubview(makeSectionCard(sec3))

        // 第四段：估值、股本、市值与交易状态（图2）
        let floatSharesYi = floatSharesRaw > 0 ? (floatSharesRaw / 1e8) : 0
        let totalSharesYi = (floatSharesYi > 0 && floatCapYi > 0 && totalCapYi > 0) ? (floatSharesYi * totalCapYi / floatCapYi) : 0
        let shortStatus = quote.region.isTradingNow() ? "交易中" : "已收盘"
        let sec4: [UIView] = [
            makeKVRow("市盈率(TTM)", peTTM.map { String(format: "%.2f", $0) } ?? "--", .label, "市净率(最新)", pbVal.map { String(format: "%.2f", $0) } ?? "--", .label),
            makeKVRow("总股本", formatYiText(totalSharesYi), .label, "总值", formatYiText(totalCapYi), .label),
            makeKVRow("流通股", formatYiText(floatSharesYi), .label, "流通市值", formatYiText(floatCapYi), .label),
            makeKVRow("交易状态", shortStatus, .label, "", "", .clear),
        ]
        pankouStack.addArrangedSubview(makeSectionCard(sec4))
    }

    private func loadExtraPankouMetrics() {
        let group = DispatchGroup()

        if let url = URL(string: "https://qt.gtimg.cn/q=sh000001,sz399001,bj899050,\(quote.id)") {
            group.enter()
            URLSession.shared.zxDataTask(with: url) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self, let data else { return }
                let enc = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
                let raw = String(data: data, encoding: String.Encoding(rawValue: enc)) ?? ""
                for line in raw.components(separatedBy: ";") {
                    guard let eq = line.firstIndex(of: "="), let s = line.firstIndex(of: "\""), let e = line.lastIndex(of: "\""), s < e else { continue }
                    let key = line[..<eq].trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "v_", with: "")
                    let f = String(line[line.index(after: s) ..< e]).components(separatedBy: "~")
                    guard f.count > 37 else { continue }
                    let amtYi = (Double(f[37]) ?? 0) / 1e4
                    if key == "sh000001" { self.shAmtYi = amtYi }
                    if key == "sz399001" { self.szAmtYi = amtYi }
                    if key == "bj899050" { self.bjAmtYi = amtYi }
                    if key == self.quote.id {
                        self.outerVol = Double(f[7]) ?? 0
                        self.innerVol = Double(f[8]) ?? 0
                        if f.count > 39, let pe = Double(f[39]), pe > 0 { self.peTTM = pe }
                        if f.count > 44, let fc = Double(f[44]), fc > 0 { self.floatCapYi = fc }
                        if f.count > 45, let tc = Double(f[45]), tc > 0 { self.totalCapYi = tc }
                        if f.count > 46, let pb = Double(f[46]), pb > 0 { self.pbVal = pb }
                        if f.count > 49, let vr = Double(f[49]), vr > 0 { self.volRatio = vr }
                        if f.count > 51, let avg = Double(f[51]), avg > 0 { self.avgPrice = avg }
                        if f.count > 62, let ytd = Double(f[62]) { self.pctYtdLive = ytd }
                        if f.count > 63, let p5 = Double(f[63]) { self.pct5Live = p5 }
                        if f.count > 67, let h52 = Double(f[67]), h52 > 0 { self.w52HighLive = h52 }
                        if f.count > 68, let l52 = Double(f[68]), l52 > 0 { self.w52LowLive = l52 }
                        if f.count > 69, let p10 = Double(f[69]) { self.pct10Live = p10 }
                        if f.count > 70, let p20 = Double(f[70]) { self.pct20Live = p20 }
                        if f.count > 71, let p60 = Double(f[71]) { self.pct60Live = p60 }
                        if f.count > 72, let fs = Double(f[72]), fs > 0 { self.floatSharesRaw = fs }
                        if f.count > 75, let p1y = Double(f[75]) { self.pct1YLive = p1y }
                    }
                }
            }.resume()
        }

        // 直拉腾讯 260 日真实日K，准确计算 3/5/10/20/60日、近半年、近1年、今年涨幅及52周高低
        if let kUrl = URL(string: "https://web.ifzq.gtimg.cn/appstock/app/fqkline/get?param=\(quote.id),day,,,260,qfq") {
            group.enter()
            URLSession.shared.zxDataTask(with: kUrl) { [weak self] data, _, _ in
                defer { group.leave() }
                guard let self, let data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let d = root["data"] as? [String: Any],
                      let sym = d[self.quote.id] as? [String: Any],
                      let rows = (sym["qfqday"] as? [[Any]]) ?? (sym["day"] as? [[Any]])
                else { return }
                var list: [MarketCandle] = []
                for r in rows where r.count >= 6 {
                    guard let date = r[0] as? String,
                          let o = Double("\(r[1])"),
                          let c = Double("\(r[2])"),
                          let h = Double("\(r[3])"),
                          let l = Double("\(r[4])")
                    else { continue }
                    let v = Double("\(r[5])") ?? 0
                    list.append(MarketCandle(date: date, open: o, close: c, high: h, low: l, volume: v))
                }
                if !list.isEmpty { self.dailyCandles = list }
            }.resume()
        }

        group.enter()
        MarketService.shared.fetchLiveMarketOverview { [weak self] snap in
            self?.overview = snap
            group.leave()
        }

        group.enter()
        MarketService.shared.fetchCNIndexBreadth { [weak self] map in
            if let self, let b = map[self.quote.id] {
                self.breadth = b
            }
            group.leave()
        }

        group.notify(queue: .main) { [weak self] in
            guard let self else { return }
            self.hasLoadedPankouOnce = true
            self.pankouLoadingSpinner.stopAnimating()
            self.pankouStack.isHidden = false
            self.endPankouRefresh()
            self.renderPankou()
        }
    }

    private func loadTicks() {
        StockDetailService.shared.fetchRealTimeTicks(for: quote, limit: 120) { [weak self] ticks in
            guard let self else { return }
            self.hasLoadedTicksOnce = true
            self.tickLoadingSpinner.stopAnimating()
            self.endTickRefresh()
            self.tickStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
            let prev = self.pankou?.prevClose ?? self.quote.prevClose
            for t in ticks {
                let r = UIStackView()
                r.axis = .horizontal
                r.distribution = .fillEqually

                let tl = UILabel()
                tl.text = t.time
                tl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
                tl.textColor = .label

                let pl = UILabel()
                let arrow = t.direction == "B" ? "↑" : (t.direction == "S" ? "↓" : "")
                pl.text = String(format: "%.2f%@", t.price, arrow)
                pl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)
                pl.textColor = MarketTheme.changeColor(for: t.price - prev)
                pl.textAlignment = .center

                let vl = UILabel()
                vl.text = t.hands >= 10000 ? String(format: "%.1f万", Double(t.hands) / 10000.0) : "\(t.hands)"
                vl.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .medium)
                vl.textColor = t.direction == "B" ? MarketTheme.upColor : (t.direction == "S" ? MarketTheme.downColor : .secondaryLabel)
                vl.textAlignment = .right

                r.addArrangedSubview(tl)
                r.addArrangedSubview(pl)
                r.addArrangedSubview(vl)
                self.tickStack.addArrangedSubview(r)
            }
        }
    }
}
