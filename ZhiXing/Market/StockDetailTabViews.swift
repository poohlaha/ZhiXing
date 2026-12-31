//
//  StockDetailTabViews.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import UIKit

// MARK: - 通用卡片与排版辅助

enum StockDetailUI {
    /// 详情页与股票/基金页面统一轻透半透明卡片底色（融入全屏背景，浅/深/玻璃全兼容）
    static var translucentCardBg: UIColor {
        if AppGlassTheme.isEnabled {
            return AppGlassTheme.cardTintColor(level: .regular)
        }
        return UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.055)
                : UIColor.white.withAlphaComponent(0.24)
        }
    }

    static var translucentCardBorder: UIColor {
        if AppGlassTheme.isEnabled {
            return AppGlassTheme.cardBorderColor(level: .regular)
        }
        return UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.11)
                : UIColor.white.withAlphaComponent(0.45)
        }
    }

    static func makeCard(padding: CGFloat = 14) -> (UIView, UIStackView) {
        let card = UIView()
        card.backgroundColor = translucentCardBg
        card.layer.cornerRadius = 15
        card.layer.borderWidth = 0.5
        card.layer.borderColor = translucentCardBorder.cgColor
        card.clipsToBounds = true
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: padding),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: padding),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -padding),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -padding),
        ])
        return (card, stack)
    }

    static func makeKicker(_ text: String, rightText: String? = nil) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 12, weight: .medium)
        l.textColor = .secondaryLabel
        row.addArrangedSubview(l)
        row.addArrangedSubview(UIView())
        if let rightText {
            let r = UILabel()
            r.text = rightText
            r.font = .systemFont(ofSize: 11.5)
            r.textColor = .secondaryLabel
            row.addArrangedSubview(r)
        }
        return row
    }

    static func makeHeadline(_ text: String, size: CGFloat = 15.5) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: size, weight: .bold)
        l.textColor = .label
        l.numberOfLines = 0
        return l
    }

    static func makePill(title: String, active: Bool, tag: Int, target: Any?, action: Selector) -> UIButton {
        let b = UIButton(type: .custom)
        b.tag = tag
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 12, weight: active ? .semibold : .regular)
        b.titleLabel?.numberOfLines = 1
        b.titleLabel?.lineBreakMode = .byClipping
        b.setContentCompressionResistancePriority(.required, for: .horizontal)
        b.setContentHuggingPriority(.required, for: .horizontal)
        b.layer.cornerRadius = 12
        b.applyContentInsets(UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9))
        stylePill(b, active: active)
        b.addTarget(target, action: action, for: .touchUpInside)
        return b
    }

    static func stylePill(_ b: UIButton, active: Bool) {
        let font = UIFont.systemFont(ofSize: 12, weight: active ? .semibold : .regular)
        let fg: UIColor = active ? .white : .secondaryLabel
        b.backgroundColor = active
            ? UIColor { trait in
                trait.userInterfaceStyle == .dark ? MarketTheme.primaryColor : UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
            }
            : MarketTheme.softFill
        b.setTitleColor(fg, for: .normal)
        b.titleLabel?.font = font
        if var cfg = b.configuration {
            cfg.baseForegroundColor = fg
            cfg.titleLineBreakMode = .byClipping
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = font
                out.foregroundColor = fg
                return out
            }
            b.configuration = cfg
        }
    }

    static func makeGridRow(texts: [String], colors: [UIColor]? = nil, boldIndices: Set<Int> = [], isHeader: Bool = false) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center
        for (i, txt) in texts.enumerated() {
            let l = UILabel()
            l.text = txt
            l.numberOfLines = i == 0 ? 2 : 1
            l.textAlignment = i == 0 ? .left : .right
            if isHeader {
                l.font = .systemFont(ofSize: 11, weight: .regular)
                l.textColor = .secondaryLabel
            } else {
                l.font = .monospacedDigitSystemFont(ofSize: 12, weight: boldIndices.contains(i) ? .semibold : .regular)
                l.textColor = (colors != nil && i < colors!.count) ? colors![i] : .label
            }
            if i > 0 {
                l.widthAnchor.constraint(equalToConstant: texts.count >= 4 ? 58 : 70).isActive = true
            }
            row.addArrangedSubview(l)
        }
        return row
    }

    static func makeDivider() -> UIView {
        let v = UIView()
        v.backgroundColor = .separator
        v.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        return v
    }
}

// MARK: - 1. 资金 Tab 视图

final class StockCapitalTabView: UIStackView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 12
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(snapshot: StockCapitalFlowSnapshot) {
        arrangedSubviews.forEach { $0.removeFromSuperview() }

        // 卡片 1：主力散户博弈（4色环形图 + 超大/大/中/小单）
        let (c1, s1) = StockDetailUI.makeCard()
        s1.addArrangedSubview(StockDetailUI.makeKicker("◔ 主力散户博弈"))
        let netDesc = snapshot.mainNetYi >= 0 ? "主力资金净流入，买盘力量占优" : "主力资金净流出，短期博弈分歧"
        s1.addArrangedSubview(StockDetailUI.makeHeadline(netDesc))
        let ratioLbl = UILabel()
        ratioLbl.text = String(format: "主力成交占比 %.2f%%", snapshot.mainRatioPct)
        ratioLbl.font = .systemFont(ofSize: 12)
        ratioLbl.textColor = .secondaryLabel
        s1.addArrangedSubview(ratioLbl)

        let donutRow = UIStackView()
        donutRow.axis = .horizontal
        donutRow.alignment = .center
        donutRow.spacing = 8

        let leftCol = makeFlowLegendColumn([
            (String(format: "%.2f亿", snapshot.mainOutflowYi), "主力流出", MarketTheme.downColor),
            (String(format: "%.2f亿", snapshot.retailOutflowYi), "散户流出", MarketTheme.downColor.withAlphaComponent(0.55)),
        ], alignRight: false)

        let donut = StockDonutChartView()
        donut.translatesAutoresizingMaskIntoConstraints = false
        donut.widthAnchor.constraint(equalToConstant: 106).isActive = true
        donut.heightAnchor.constraint(equalToConstant: 106).isActive = true
        donut.segments = [
            .init(value: snapshot.mainInflowYi, color: MarketTheme.upColor),
            .init(value: snapshot.retailInflowYi, color: MarketTheme.upColor.withAlphaComponent(0.45)),
            .init(value: snapshot.retailOutflowYi, color: MarketTheme.downColor.withAlphaComponent(0.42)),
            .init(value: snapshot.mainOutflowYi, color: MarketTheme.downColor),
        ]

        let rightCol = makeFlowLegendColumn([
            (String(format: "%.2f亿", snapshot.mainInflowYi), "主力流入", MarketTheme.upColor),
            (String(format: "%.2f亿", snapshot.retailInflowYi), "散户流入", MarketTheme.upColor.withAlphaComponent(0.6)),
        ], alignRight: true)

        donutRow.addArrangedSubview(leftCol)
        donutRow.addArrangedSubview(donut)
        donutRow.addArrangedSubview(rightCol)
        leftCol.widthAnchor.constraint(equalTo: rightCol.widthAnchor).isActive = true
        s1.addArrangedSubview(donutRow)

        let orderBg = UIView()
        orderBg.backgroundColor = MarketTheme.softFill
        orderBg.layer.cornerRadius = 10
        let orderRow = UIStackView(arrangedSubviews: [
            makeOrderCell("超大单", snapshot.superLargeYi),
            makeOrderCell("大单", snapshot.largeYi),
            makeOrderCell("中单", snapshot.mediumYi),
            makeOrderCell("小单", snapshot.smallYi),
        ])
        orderRow.axis = .horizontal
        orderRow.distribution = .fillEqually
        orderRow.translatesAutoresizingMaskIntoConstraints = false
        orderBg.addSubview(orderRow)
        NSLayoutConstraint.activate([
            orderRow.topAnchor.constraint(equalTo: orderBg.topAnchor, constant: 8),
            orderRow.leadingAnchor.constraint(equalTo: orderBg.leadingAnchor, constant: 4),
            orderRow.trailingAnchor.constraint(equalTo: orderBg.trailingAnchor, constant: -4),
            orderRow.bottomAnchor.constraint(equalTo: orderBg.bottomAnchor, constant: -8),
        ])
        s1.addArrangedSubview(orderBg)
        addArrangedSubview(c1)

        // 卡片 2：分时主力资金双曲线
        let (c2, s2) = StockDetailUI.makeCard()
        s2.addArrangedSubview(StockDetailUI.makeKicker("📈 主力资金"))
        let netText = String(format: "%@%.2f亿", snapshot.mainNetYi >= 0 ? "+" : "", snapshot.mainNetYi)
        s2.addArrangedSubview(StockDetailUI.makeHeadline("今日主力净流入 \(netText)"))
        let dualChart = StockDualLineChartView()
        dualChart.heightAnchor.constraint(equalToConstant: 112).isActive = true
        let flowSeries = snapshot.intradayPoints.isEmpty ? [-0.2, -0.4, -0.1, 0.25, 0.6, 0.85, snapshot.mainNetYi] : snapshot.intradayPoints.map(\.mainNetYi)
        dualChart.primaryValues = flowSeries
        dualChart.secondaryValues = flowSeries.enumerated().map { Double($0.offset) * 0.05 + $0.element * 0.45 }
        s2.addArrangedSubview(dualChart)
        addArrangedSubview(c2)

        // 卡片 3：近 20 日趋势柱状图
        let (c3, s3) = StockDetailUI.makeCard()
        s3.addArrangedSubview(StockDetailUI.makeKicker("📊 近期趋势"))
        let bars = snapshot.recent20Days.isEmpty
            ? [-1.2, 0.8, 1.5, -0.6, 2.1, 0.9, -1.4, -0.7, 1.1, 2.4, -0.9, 0.6, -1.8, -0.5, 1.3, 0.7, -0.4, 0.9, 1.2, snapshot.mainNetYi]
            : snapshot.recent20Days.map(\.mainNetYi)
        let sum20 = bars.reduce(0, +)
        let inDays = bars.filter { $0 >= 0 }.count
        s3.addArrangedSubview(StockDetailUI.makeHeadline(sum20 >= 0 ? "近20日主力资金整体净流入" : "主力资金博弈明显"))
        let sub20 = UILabel()
        sub20.text = String(format: "近%d日中%d日净流入，累计 %@%.2f亿", bars.count, inDays, sum20 >= 0 ? "+" : "", sum20)
        sub20.font = .systemFont(ofSize: 12)
        sub20.textColor = .secondaryLabel
        s3.addArrangedSubview(sub20)

        let barChart = StockSignedBarChartView()
        barChart.heightAnchor.constraint(equalToConstant: 96).isActive = true
        barChart.values = bars
        s3.addArrangedSubview(barChart)
        addArrangedSubview(c3)
    }

    private func makeFlowLegendColumn(_ items: [(String, String, UIColor)], alignRight: Bool) -> UIView {
        let col = UIStackView()
        col.axis = .vertical
        col.spacing = 14
        for (amt, title, color) in items {
            let v = UIStackView()
            v.axis = .vertical
            v.spacing = 2
            let a = UILabel()
            a.text = "● \(amt)"
            a.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
            a.textColor = color
            a.textAlignment = alignRight ? .right : .left
            let t = UILabel()
            t.text = title
            t.font = .systemFont(ofSize: 11)
            t.textColor = .secondaryLabel
            t.textAlignment = alignRight ? .right : .left
            v.addArrangedSubview(a)
            v.addArrangedSubview(t)
            col.addArrangedSubview(v)
        }
        return col
    }

    private func makeOrderCell(_ title: String, _ value: Double) -> UIView {
        let s = UIStackView()
        s.axis = .vertical
        s.alignment = .center
        s.spacing = 3
        let l = UILabel()
        l.text = title
        l.font = .systemFont(ofSize: 10.5)
        l.textColor = .secondaryLabel
        let v = UILabel()
        v.text = String(format: "%@%.2f亿", value >= 0 ? "+" : "", value)
        v.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        v.textColor = MarketTheme.changeColor(for: value)
        s.addArrangedSubview(l)
        s.addArrangedSubview(v)
        return s
    }
}

// MARK: - 2. 动态 Tab 视图（新闻 / 公告 / 研报[4子Tab含横滑精选观点]）

final class StockDynamicTabView: UIStackView {
    var onOpenURL: ((String, String) -> Void)?

    var isETFMode = false {
        didSet {
            if isETFMode != oldValue {
                render()
            }
        }
    }

    private var subIndex = 2 // 0新闻 1公告 2研报
    private var reportSubIndex = 0 // 0精选观点 1综合观点 2目标价格 3评级统计
    private var selectedAnnCategory = "全部"
    private let etfAnnCategoriesRow1 = ["全部", "产品发行", "风险提示", "基金合同"]
    private let etfAnnCategoriesRow2 = ["定期报告", "重大公告", "其他"]
    private var currentPrice: Double = 100
    private var newsList: [StockDynamicArticle] = []
    private var annList: [StockDynamicArticle] = []
    private var reportList: [StockDynamicArticle] = []
    private var reportStats: StockReportStats?

    private let reportSubBody = UIStackView()
    private var reportPills: [UIButton] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 10
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(
        price: Double,
        news: [StockDynamicArticle],
        announcements: [StockDynamicArticle],
        reports: [StockDynamicArticle],
        stats: StockReportStats
    ) {
        currentPrice = price
        newsList = news
        annList = announcements
        reportList = reports
        reportStats = stats
        render()
    }

    func selectSubTab(_ idx: Int) {
        subIndex = idx
        render()
    }

    private func render() {
        arrangedSubviews.forEach { $0.removeFromSuperview() }

        if subIndex == 2, let stats = reportStats {
            let (card, stack) = StockDetailUI.makeCard()
            stack.addArrangedSubview(StockDetailUI.makeKicker("📄 研报统计", rightText: "近3个月\(stats.totalCount)家机构提供观点"))

            let pillsRow = UIStackView()
            pillsRow.axis = .horizontal
            pillsRow.spacing = 6
            reportPills.removeAll()
            for (i, title) in ["精选观点", "综合观点", "目标价格", "评级统计"].enumerated() {
                let b = StockDetailUI.makePill(title: title, active: i == reportSubIndex, tag: i, target: self, action: #selector(handleReportSubTap(_:)))
                reportPills.append(b)
                pillsRow.addArrangedSubview(b)
            }
            pillsRow.addArrangedSubview(UIView())
            stack.addArrangedSubview(pillsRow)

            reportSubBody.axis = .vertical
            reportSubBody.spacing = 8
            stack.addArrangedSubview(reportSubBody)
            renderReportSubBody(stats: stats)
            addArrangedSubview(card)
        }

        // ETF 公告分类筛选按钮（两行胶囊：全部/产品发行/风险提示/基金合同 + 定期报告/重大公告/其他）
        if isETFMode, subIndex == 1 {
            addArrangedSubview(buildETFAnnouncementFilterView())
        }

        let baseArticles: [StockDynamicArticle] = subIndex == 0 ? newsList : (subIndex == 1 ? annList : reportList)
        let articles: [StockDynamicArticle] = {
            if isETFMode, subIndex == 1, selectedAnnCategory != "全部" {
                return baseArticles.filter { $0.tag == selectedAnnCategory }
            }
            return baseArticles
        }()

        if articles.isEmpty {
            let (emptyCard, es) = StockDetailUI.makeCard()
            let l = UILabel()
            l.text = (isETFMode && subIndex == 1 && selectedAnnCategory != "全部") ? "暂无「\(selectedAnnCategory)」相关公告" : "暂无最新动态数据"
            l.font = .systemFont(ofSize: 13)
            l.textColor = .secondaryLabel
            l.textAlignment = .center
            es.addArrangedSubview(l)
            addArrangedSubview(emptyCard)
            return
        }

        for art in articles {
            let (c, s) = StockDetailUI.makeCard(padding: 13)
            let t = UILabel()
            t.text = art.title
            t.font = .systemFont(ofSize: 14, weight: .medium)
            t.textColor = .label
            t.numberOfLines = 2
            s.addArrangedSubview(t)

            let meta = UIStackView()
            meta.axis = .horizontal
            let src = UILabel()
            src.text = "\(art.source)   \(art.dateText)"
            src.font = .systemFont(ofSize: 11.5)
            src.textColor = .secondaryLabel
            let tag = UILabel()
            tag.text = " \(art.tag) "
            tag.font = .systemFont(ofSize: 10.5, weight: .medium)
            tag.textColor = MarketTheme.primaryColor
            tag.backgroundColor = MarketTheme.primarySoftBackground
            tag.layer.cornerRadius = 4
            tag.clipsToBounds = true
            meta.addArrangedSubview(src)
            meta.addArrangedSubview(UIView())
            meta.addArrangedSubview(tag)
            s.addArrangedSubview(meta)

            if let urlStr = art.urlString {
                c.isUserInteractionEnabled = true
                let tap = ClosureTapGesture { [weak self] in
                    self?.onOpenURL?(art.title, urlStr)
                }
                c.addGestureRecognizer(tap)
            }
            addArrangedSubview(c)
        }
    }

    private func buildETFAnnouncementFilterView() -> UIView {
        let wrap = UIStackView()
        wrap.axis = .vertical
        wrap.spacing = 8

        for rowTitles in [etfAnnCategoriesRow1, etfAnnCategoriesRow2] {
            let row = UIStackView()
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .center
            for title in rowTitles {
                let isSelected = title == selectedAnnCategory
                let btn = UIButton(type: .custom)
                btn.setTitle(title, for: .normal)
                btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: isSelected ? .semibold : .regular)
                btn.setTitleColor(isSelected ? .label : .secondaryLabel, for: .normal)
                btn.backgroundColor = MarketTheme.cardBackground
                btn.layer.cornerRadius = 15
                btn.layer.borderWidth = isSelected ? 1.2 : 0.8
                btn.layer.borderColor = (isSelected ? UIColor.label : UIColor.separator).cgColor
                btn.applyContentInsets(UIEdgeInsets(top: 6, left: 13, bottom: 6, right: 13))
                btn.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    self.selectedAnnCategory = title
                    self.render()
                }, for: .touchUpInside)
                row.addArrangedSubview(btn)
            }
            row.addArrangedSubview(UIView())
            wrap.addArrangedSubview(row)
        }
        return wrap
    }

    @objc private func handleReportSubTap(_ sender: UIButton) {
        reportSubIndex = sender.tag
        for b in reportPills {
            StockDetailUI.stylePill(b, active: b.tag == reportSubIndex)
        }
        if let stats = reportStats {
            renderReportSubBody(stats: stats)
        }
    }

    private func renderReportSubBody(stats: StockReportStats) {
        reportSubBody.arrangedSubviews.forEach { $0.removeFromSuperview() }

        switch reportSubIndex {
        case 0: // 精选观点（左右横滑卡片）
            let scroll = UIScrollView()
            scroll.showsHorizontalScrollIndicator = false
            scroll.heightAnchor.constraint(equalToConstant: 122).isActive = true
            let hStack = UIStackView()
            hStack.axis = .horizontal
            hStack.spacing = 10
            hStack.translatesAutoresizingMaskIntoConstraints = false
            scroll.addSubview(hStack)
            NSLayoutConstraint.activate([
                hStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
                hStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
                hStack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
                hStack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
                hStack.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            ])

            let cards = stats.featuredCards.isEmpty
                ? [StockDynamicArticle(title: "机构持续看好核心主业景气度与盈利能力提升", source: "券商研报", dateText: "近期", tag: "买入", summary: "多篇研报维持买入/增持评级。", urlString: nil, ratingText: "买入", targetPrice: stats.targetAvg)]
                : stats.featuredCards

            for item in cards {
                let box = UIView()
                box.backgroundColor = MarketTheme.primarySoftBackground.withAlphaComponent(0.08)
                box.layer.cornerRadius = 12
                box.layer.borderWidth = 0.6
                box.layer.borderColor = MarketTheme.primaryColor.withAlphaComponent(0.22).cgColor
                box.widthAnchor.constraint(equalToConstant: 248).isActive = true

                let vs = UIStackView()
                vs.axis = .vertical
                vs.spacing = 6
                vs.translatesAutoresizingMaskIntoConstraints = false
                box.addSubview(vs)
                NSLayoutConstraint.activate([
                    vs.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
                    vs.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
                    vs.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
                    vs.bottomAnchor.constraint(lessThanOrEqualTo: box.bottomAnchor, constant: -10),
                ])

                let k = UILabel()
                k.text = "精选研报 · \(item.source) · \(item.tag)"
                k.font = .systemFont(ofSize: 11, weight: .semibold)
                k.textColor = MarketTheme.primaryColor
                let title = UILabel()
                title.text = item.title
                title.font = .systemFont(ofSize: 13, weight: .bold)
                title.numberOfLines = 2
                let sub = UILabel()
                if let tp = item.targetPrice, tp > 0 {
                    sub.text = String(format: "一致目标价参考 ¥%.2f  ·  %@", tp, item.dateText)
                } else {
                    sub.text = "发布日期 \(item.dateText)"
                }
                sub.font = .systemFont(ofSize: 11)
                sub.textColor = .secondaryLabel
                vs.addArrangedSubview(k)
                vs.addArrangedSubview(title)
                vs.addArrangedSubview(sub)

                if let urlStr = item.urlString {
                    box.addGestureRecognizer(ClosureTapGesture { [weak self] in
                        self?.onOpenURL?(item.title, urlStr)
                    })
                }
                hStack.addArrangedSubview(box)
            }
            reportSubBody.addArrangedSubview(scroll)

        case 1: // 综合观点
            let bull = stats.buyCount + stats.overweightCount
            let bear = stats.underweightCount + stats.sellCount
            let bar = UIStackView()
            bar.axis = .horizontal
            bar.layer.cornerRadius = 8
            bar.clipsToBounds = true
            let bLbl = UILabel()
            bLbl.text = "  👍 偏多评级 \(bull) 篇"
            bLbl.font = .systemFont(ofSize: 12, weight: .bold)
            bLbl.textColor = MarketTheme.upColor
            bLbl.backgroundColor = MarketTheme.upSoftBackground
            bLbl.heightAnchor.constraint(equalToConstant: 32).isActive = true
            let rLbl = UILabel()
            rLbl.text = "偏空 \(bear) 篇  "
            rLbl.textAlignment = .right
            rLbl.font = .systemFont(ofSize: 12, weight: .bold)
            rLbl.textColor = MarketTheme.downColor
            rLbl.backgroundColor = MarketTheme.downSoftBackground
            rLbl.widthAnchor.constraint(equalToConstant: 92).isActive = true
            bar.addArrangedSubview(bLbl)
            bar.addArrangedSubview(rLbl)
            reportSubBody.addArrangedSubview(bar)

            let desc = UILabel()
            desc.text = "综合近3个月机构研报，共 \(bull) 家机构给出买入/增持评级，重点聚焦核心主业放量、盈利中枢抬升与行业竞争优势。"
            desc.font = .systemFont(ofSize: 12.5)
            desc.textColor = .secondaryLabel
            desc.numberOfLines = 0
            reportSubBody.addArrangedSubview(desc)

        case 2: // 目标价格
            let row = UIStackView(arrangedSubviews: [
                makePriceCol("当前现价", String(format: "%.2f", currentPrice)),
                makePriceCol("预测最低", String(format: "%.2f", stats.targetLow)),
                makePriceCol("预测均价", String(format: "%.2f", stats.targetAvg), color: MarketTheme.upColor),
                makePriceCol("预测最高", String(format: "%.2f", stats.targetHigh), color: MarketTheme.upColor),
            ])
            row.axis = .horizontal
            row.distribution = .fillEqually
            reportSubBody.addArrangedSubview(row)

            let barBg = UIView()
            barBg.heightAnchor.constraint(equalToConstant: 8).isActive = true
            barBg.layer.cornerRadius = 4
            barBg.backgroundColor = MarketTheme.primaryColor.withAlphaComponent(0.22)
            let fill = UIView()
            fill.backgroundColor = MarketTheme.upColor
            fill.layer.cornerRadius = 4
            fill.translatesAutoresizingMaskIntoConstraints = false
            barBg.addSubview(fill)
            NSLayoutConstraint.activate([
                fill.leadingAnchor.constraint(equalTo: barBg.leadingAnchor, constant: 48),
                fill.trailingAnchor.constraint(equalTo: barBg.trailingAnchor),
                fill.topAnchor.constraint(equalTo: barBg.topAnchor),
                fill.bottomAnchor.constraint(equalTo: barBg.bottomAnchor),
            ])
            reportSubBody.addArrangedSubview(barBg)

        default: // 评级统计（5柱图）
            let counts = [
                ("买入", stats.buyCount),
                ("增持", stats.overweightCount),
                ("中立", stats.neutralCount),
                ("减持", stats.underweightCount),
                ("卖出", stats.sellCount),
            ]
            let maxC = max(1, counts.map(\.1).max() ?? 1)
            let cols = UIStackView()
            cols.axis = .horizontal
            cols.distribution = .fillEqually
            cols.spacing = 10
            for (lbl, cnt) in counts {
                let col = UIStackView()
                col.axis = .vertical
                col.alignment = .center
                col.spacing = 4
                let track = UIView()
                track.backgroundColor = MarketTheme.softFill
                track.layer.cornerRadius = 6
                track.translatesAutoresizingMaskIntoConstraints = false
                track.widthAnchor.constraint(equalToConstant: 32).isActive = true
                track.heightAnchor.constraint(equalToConstant: 72).isActive = true
                if cnt > 0 {
                    let bar = UIView()
                    bar.backgroundColor = MarketTheme.upColor
                    bar.layer.cornerRadius = 6
                    bar.translatesAutoresizingMaskIntoConstraints = false
                    track.addSubview(bar)
                    let bh = max(18, CGFloat(cnt) / CGFloat(maxC) * 72)
                    let num = UILabel()
                    num.text = "\(cnt)"
                    num.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold)
                    num.textColor = .white
                    num.translatesAutoresizingMaskIntoConstraints = false
                    bar.addSubview(num)
                    NSLayoutConstraint.activate([
                        bar.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                        bar.trailingAnchor.constraint(equalTo: track.trailingAnchor),
                        bar.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                        bar.heightAnchor.constraint(equalToConstant: bh),
                        num.centerXAnchor.constraint(equalTo: bar.centerXAnchor),
                        num.topAnchor.constraint(equalTo: bar.topAnchor, constant: 2),
                    ])
                }
                let name = UILabel()
                name.text = lbl
                name.font = .systemFont(ofSize: 11)
                name.textColor = .secondaryLabel
                col.addArrangedSubview(track)
                col.addArrangedSubview(name)
                cols.addArrangedSubview(col)
            }
            reportSubBody.addArrangedSubview(cols)
        }
    }

    private func makePriceCol(_ title: String, _ val: String, color: UIColor = .label) -> UIView {
        let s = UIStackView()
        s.axis = .vertical
        s.alignment = .center
        s.spacing = 3
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 10.5)
        t.textColor = .secondaryLabel
        let v = UILabel()
        v.text = val
        v.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold)
        v.textColor = color
        s.addArrangedSubview(t)
        s.addArrangedSubview(v)
        return s
    }
}

// MARK: - 3. 1图看懂 Tab 视图

final class StockOneChartTabView: UIStackView {
    var onOpenFinanceSheet: (() -> Void)?
    var onOpenIndustrySheet: (() -> Void)?
    var onOpenAnalysisInfo: (() -> Void)?
    var onOpenDynamicTab: ((Int) -> Void)?
    var onScrollToMarketDriver: ((UIView) -> Void)?

    private let compassView = StockOneChartCompassView()
    private let bulletsLabel = UILabel()
    private var quadButtons: [UIButton] = []
    private var marketDriverSectionView: UIView?
    private var snapshot: StockOneChartSnapshot?

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 12
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(
        quote: MarketQuote,
        oneChart: StockOneChartSnapshot,
        profile: StockProfileSnapshot?,
        reportStats: StockReportStats?
    ) {
        snapshot = oneChart
        arrangedSubviews.forEach { $0.removeFromSuperview() }
        quadButtons.removeAll()

        // 顶部四象限罗盘卡片
        let (topCard, ts) = StockDetailUI.makeCard()
        let codeLbl = UILabel()
        codeLbl.text = "\(quote.name) \(quote.code)"
        codeLbl.font = .systemFont(ofSize: 12.5, weight: .semibold)
        codeLbl.textColor = .secondaryLabel
        let tagLbl = UILabel()
        tagLbl.text = oneChart.tagline
        tagLbl.font = .systemFont(ofSize: 13)
        tagLbl.numberOfLines = 2
        ts.addArrangedSubview(codeLbl)
        ts.addArrangedSubview(tagLbl)

        let trendLbl = UILabel()
        trendLbl.text = oneChart.fiveDayChangePct >= 0
            ? "📈 近5日股价整体走强（\(MarketTheme.formatPercent(oneChart.fiveDayChangePct))）"
            : "📉 近5日股价震荡回调（\(MarketTheme.formatPercent(oneChart.fiveDayChangePct))）"
        trendLbl.font = .systemFont(ofSize: 15, weight: .bold)
        trendLbl.textAlignment = .center
        ts.addArrangedSubview(trendLbl)

        let quadRow = UIStackView()
        quadRow.axis = .horizontal
        quadRow.distribution = .fillEqually
        quadRow.spacing = 6
        let qTitles = ["公司经营", "行业动向", "题材热点", "行情推动"]
        for (i, title) in qTitles.enumerated() {
            let b = StockDetailUI.makePill(title: title, active: i == 0, tag: i, target: self, action: #selector(handleQuadTap(_:)))
            quadButtons.append(b)
            quadRow.addArrangedSubview(b)
        }
        ts.addArrangedSubview(quadRow)

        compassView.strengths = oneChart.quadrantStrengths
        compassView.selectedQuadrant = 0
        compassView.heightAnchor.constraint(equalToConstant: 196).isActive = true
        ts.addArrangedSubview(compassView)

        bulletsLabel.font = .systemFont(ofSize: 12)
        bulletsLabel.textColor = .secondaryLabel
        bulletsLabel.textAlignment = .center
        bulletsLabel.text = oneChart.quadrantBullets.first?.map { "• \($0)" }.joined(separator: "    ")
        ts.addArrangedSubview(bulletsLabel)

        let infoBtn = UIButton(type: .system)
        infoBtn.setTitle("近期股价影响分析 ⓘ", for: .normal)
        infoBtn.titleLabel?.font = .systemFont(ofSize: 11.5)
        infoBtn.setTitleColor(.secondaryLabel, for: .normal)
        infoBtn.addTarget(self, action: #selector(handleInfoTap), for: .touchUpInside)
        ts.addArrangedSubview(infoBtn)
        addArrangedSubview(topCard)

        // 1. 公司经营
        addArrangedSubview(makeSectionHeader("公司经营", color: MarketTheme.upColor))
        let row1 = UIStackView()
        row1.axis = .horizontal
        row1.distribution = .fillEqually
        row1.spacing = 10
        row1.addArrangedSubview(makeMiniActionCard(
            kicker: "¥ 财务情况 ›",
            title: "行业排名\(oneChart.financeRankLabel)",
            sub: "点击查看五维财务雷达",
            onTap: { [weak self] in self?.onOpenFinanceSheet?() }
        ))
        row1.addArrangedSubview(makeMiniActionCard(
            kicker: "📋 经营动态 ›",
            title: "公告与经营跟踪",
            sub: "点击查看最新公司公告",
            onTap: { [weak self] in self?.onOpenDynamicTab?(1) }
        ))
        addArrangedSubview(row1)

        // 2. 行业动向
        addArrangedSubview(makeSectionHeader("行业动向", color: UIColor.systemPink))
        let indName = profile?.industryName ?? "所属行业"
        let indPct = profile?.industryChangePct ?? 0
        let row2 = UIStackView()
        row2.axis = .horizontal
        row2.distribution = .fillEqually
        row2.spacing = 10
        row2.addArrangedSubview(makeMiniActionCard(
            kicker: "🏭 所属行业 ›",
            title: "\(indName) \(MarketTheme.formatPercent(indPct))",
            sub: profile?.industryRankText ?? "点击查看同行业对比",
            onTap: { [weak self] in self?.onOpenIndustrySheet?() }
        ))
        row2.addArrangedSubview(makeMiniActionCard(
            kicker: "🔥 行业动态 ›",
            title: "核心新闻追踪",
            sub: "点击查看最新行业资讯",
            onTap: { [weak self] in self?.onOpenDynamicTab?(0) }
        ))
        addArrangedSubview(row2)

        // 3. 题材热点
        addArrangedSubview(makeSectionHeader("题材热点", color: MarketTheme.primaryColor))
        let row3 = UIStackView()
        row3.axis = .horizontal
        row3.distribution = .fillEqually
        row3.spacing = 10
        row3.addArrangedSubview(makeMiniActionCard(
            kicker: "🔥 个股热度",
            title: "人气排名 #\(oneChart.popularityRank)",
            sub: String(format: "人气指数 %.0f", oneChart.popularityScore),
            onTap: nil
        ))
        row3.addArrangedSubview(makeMiniActionCard(
            kicker: "💼 相关概念",
            title: profile?.concepts.first?.name ?? "核心概念板块",
            sub: "共关联 \(max(1, profile?.concepts.count ?? 1)) 个题材概念",
            onTap: nil
        ))
        addArrangedSubview(row3)

        // 4. 行情推动
        let driverHead = makeSectionHeader("行情推动", color: UIColor.systemTeal)
        marketDriverSectionView = driverHead
        addArrangedSubview(driverHead)

        let bull = (reportStats?.buyCount ?? 8) + (reportStats?.overweightCount ?? 3)
        let bear = (reportStats?.underweightCount ?? 0) + (reportStats?.sellCount ?? 0)
        let targetAvg = reportStats?.targetAvg ?? quote.price * 1.25
        let upside = quote.price > 0 ? ((targetAvg - quote.price) / quote.price) * 100.0 : 0
        let row4 = UIStackView()
        row4.axis = .horizontal
        row4.distribution = .fillEqually
        row4.spacing = 10
        row4.addArrangedSubview(makeMiniActionCard(
            kicker: "💎 机构观点 ›",
            title: "多方 \(bull) / 空方 \(bear)",
            sub: "近3月研报评级统计",
            onTap: { [weak self] in self?.onOpenDynamicTab?(2) }
        ))
        row4.addArrangedSubview(makeMiniActionCard(
            kicker: "🎯 机构目标价 ›",
            title: String(format: "¥%.0f (%@)", targetAvg, MarketTheme.formatPercent(upside)),
            sub: "机构最新一致预测",
            onTap: { [weak self] in self?.onOpenDynamicTab?(2) }
        ))
        addArrangedSubview(row4)
    }

    @objc private func handleQuadTap(_ sender: UIButton) {
        let idx = sender.tag
        compassView.selectedQuadrant = idx
        for b in quadButtons {
            StockDetailUI.stylePill(b, active: b.tag == idx)
        }
        if let bullets = snapshot?.quadrantBullets, idx < bullets.count {
            bulletsLabel.text = bullets[idx].map { "• \($0)" }.joined(separator: "    ")
        }
        if idx == 3, let target = marketDriverSectionView {
            onScrollToMarketDriver?(target)
        }
    }

    @objc private func handleInfoTap() {
        onOpenAnalysisInfo?()
    }

    private func makeSectionHeader(_ title: String, color: UIColor) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 6
        row.alignment = .center
        let bar = UIView()
        bar.backgroundColor = color
        bar.layer.cornerRadius = 1.5
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.widthAnchor.constraint(equalToConstant: 3).isActive = true
        bar.heightAnchor.constraint(equalToConstant: 14).isActive = true
        let l = UILabel()
        l.text = title
        l.font = .systemFont(ofSize: 15.5, weight: .bold)
        row.addArrangedSubview(bar)
        row.addArrangedSubview(l)
        return row
    }

    private func makeMiniActionCard(kicker: String, title: String, sub: String, onTap: (() -> Void)?) -> UIView {
        let (card, s) = StockDetailUI.makeCard(padding: 12)
        s.spacing = 5
        let k = UILabel()
        k.text = kicker
        k.font = .systemFont(ofSize: 11.5)
        k.textColor = .secondaryLabel
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 14, weight: .bold)
        t.numberOfLines = 2
        let sb = UILabel()
        sb.text = sub
        sb.font = .systemFont(ofSize: 11)
        sb.textColor = .secondaryLabel
        sb.numberOfLines = 2
        s.addArrangedSubview(k)
        s.addArrangedSubview(t)
        s.addArrangedSubview(sb)
        if let onTap {
            card.addGestureRecognizer(ClosureTapGesture(action: onTap))
        }
        return card
    }
}

// MARK: - 4. 简况 Tab 视图（基本信息 / 财务分析 / 股本股东 / 题材概念）

final class StockProfileTabView: UIStackView {
    var onOpenMainBizInfo: (() -> Void)?
    var onOpenPeerCompareSheet: (() -> Void)?
    var onOpenFinanceSheet: (() -> Void)?
    var onOpenURL: ((String, String) -> Void)?

    private var subIndex = 0
    private var snapshot: StockProfileSnapshot?
    private var introExpanded = false
    private var mainBizMode = 0 // 0分产品 1分行业 2分地区
    private var selectedFinPeriodIndex = 0
    private var showFinancingTab = false
    private var showAllShareholders = false
    private var instFilter = "all"

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 12
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(snapshot: StockProfileSnapshot) {
        self.snapshot = snapshot
        render()
    }

    func selectSubTab(_ idx: Int) {
        subIndex = idx
        render()
    }

    private func render() {
        arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let snap = snapshot else { return }

        switch subIndex {
        case 0: renderBasicInfo(snap)
        case 1: renderFinance(snap)
        case 2: renderShareholder(snap)
        default: renderConcepts(snap)
        }
    }

    // MARK: 简况 -> 基本信息

    private func renderBasicInfo(_ s: StockProfileSnapshot) {
        // 公司简介（3行折叠 + 更多 ⌄ / 收起 ⌃）
        let (c1, st1) = StockDetailUI.makeCard()
        st1.addArrangedSubview(StockDetailUI.makeKicker("🏢 公司简介"))
        for (k, v) in [("公司名称", s.fullName), ("上市地点", s.exchangeName), ("公司地址", s.address)] {
            let r = UIStackView()
            r.axis = .horizontal
            r.spacing = 8
            let kl = UILabel()
            kl.text = k
            kl.font = .systemFont(ofSize: 12)
            kl.textColor = .secondaryLabel
            kl.widthAnchor.constraint(equalToConstant: 58).isActive = true
            let vl = UILabel()
            vl.text = v
            vl.font = .systemFont(ofSize: 12.5)
            vl.numberOfLines = 2
            r.addArrangedSubview(kl)
            r.addArrangedSubview(vl)
            st1.addArrangedSubview(r)
        }
        let introLbl = UILabel()
        introLbl.text = s.introText
        introLbl.font = .systemFont(ofSize: 12.5)
        introLbl.textColor = .secondaryLabel
        introLbl.numberOfLines = introExpanded ? 0 : 3
        st1.addArrangedSubview(introLbl)

        let toggleBtn = UIButton(type: .system)
        var tCfg = UIButton.Configuration.plain()
        tCfg.attributedTitle = AttributedString(
            introExpanded ? "收起" : "更多",
            attributes: AttributeContainer([
                .font: UIFont.systemFont(ofSize: 12, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
            ])
        )
        tCfg.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold)
        )
        tCfg.imagePlacement = .trailing
        tCfg.imagePadding = 4
        tCfg.baseForegroundColor = .secondaryLabel
        tCfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 6, bottom: 4, trailing: 6)
        toggleBtn.configuration = tCfg
        toggleBtn.imageView?.transform = introExpanded ? CGAffineTransform(rotationAngle: .pi) : .identity
        toggleBtn.addTarget(self, action: #selector(toggleIntro), for: .touchUpInside)
        st1.addArrangedSubview(toggleBtn)
        addArrangedSubview(c1)

        // 发行信息
        let (c2, st2) = StockDetailUI.makeCard()
        st2.addArrangedSubview(StockDetailUI.makeKicker("¥ 发行信息"))
        let ipoRow = UIStackView(arrangedSubviews: [
            makeKV(s.listDate, "上市日期"),
            makeKV(s.issuePriceText, "发行价"),
            makeKV(s.sinceIpoChangeText, "上市以来涨跌幅", valueColor: MarketTheme.upColor),
        ])
        ipoRow.axis = .horizontal
        ipoRow.distribution = .fillEqually
        st2.addArrangedSubview(ipoRow)
        addArrangedSubview(c2)

        // 所属行业（市值排名在下方，无右侧“今年以来”）
        let (c3, st3) = StockDetailUI.makeCard()
        st3.addArrangedSubview(StockDetailUI.makeKicker("📈 所属行业"))
        let indHead = UILabel()
        indHead.text = "\(s.industryName)  \(MarketTheme.formatPercent(s.industryChangePct))"
        indHead.font = .systemFont(ofSize: 15.5, weight: .bold)
        indHead.textColor = MarketTheme.changeColor(for: s.industryChangePct)
        let indRank = UILabel()
        indRank.text = "市值\(s.industryRankText)"
        indRank.font = .systemFont(ofSize: 12)
        indRank.textColor = .secondaryLabel
        st3.addArrangedSubview(indHead)
        st3.addArrangedSubview(indRank)
        addArrangedSubview(c3)

        // 主营构成（ⓘ 说明 + 分产品/分行业/分地区 + 环形图）
        let (c4, st4) = StockDetailUI.makeCard()
        let bizTop = UIStackView()
        bizTop.axis = .horizontal
        let bizInfoBtn = UIButton(type: .system)
        bizInfoBtn.setTitle("◔ 主营构成 ⓘ", for: .normal)
        bizInfoBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        bizInfoBtn.setTitleColor(.secondaryLabel, for: .normal)
        bizInfoBtn.addTarget(self, action: #selector(openBizInfo), for: .touchUpInside)
        let periodLbl = UILabel()
        periodLbl.text = s.mainBizPeriods.first ?? "最新中报"
        periodLbl.font = .systemFont(ofSize: 11.5)
        periodLbl.textColor = .secondaryLabel
        bizTop.addArrangedSubview(bizInfoBtn)
        bizTop.addArrangedSubview(UIView())
        bizTop.addArrangedSubview(periodLbl)
        st4.addArrangedSubview(bizTop)

        let bizPills = UIStackView()
        bizPills.axis = .horizontal
        bizPills.spacing = 6
        for (i, t) in ["分产品", "分行业", "分地区"].enumerated() {
            bizPills.addArrangedSubview(StockDetailUI.makePill(title: t, active: i == mainBizMode, tag: i, target: self, action: #selector(switchBizMode(_:))))
        }
        bizPills.addArrangedSubview(UIView())
        st4.addArrangedSubview(bizPills)

        let slices: [StockMainBizSlice] = {
            if mainBizMode == 1 { return s.mainBizByIndustry }
            if mainBizMode == 2 { return s.mainBizByRegion }
            let key = s.mainBizPeriods.first ?? ""
            return s.mainBizByProduct[key] ?? []
        }()
        let palette: [UIColor] = [MarketTheme.upColor, MarketTheme.primaryColor, UIColor.systemOrange, UIColor.systemTeal, UIColor.systemGray]
        let bizRow = UIStackView()
        bizRow.axis = .horizontal
        bizRow.alignment = .center
        bizRow.spacing = 12
        let donut = StockDonutChartView()
        donut.centerText = "营业收入"
        donut.ringWidth = 13
        donut.translatesAutoresizingMaskIntoConstraints = false
        donut.widthAnchor.constraint(equalToConstant: 86).isActive = true
        donut.heightAnchor.constraint(equalToConstant: 86).isActive = true
        donut.segments = slices.enumerated().map { .init(value: $0.element.ratioPct, color: palette[$0.offset % palette.count]) }
        let legStack = UIStackView()
        legStack.axis = .vertical
        legStack.spacing = 6
        for (i, sl) in slices.prefix(4).enumerated() {
            let r = UIStackView()
            r.axis = .horizontal
            let l = UILabel()
            l.text = "● \(sl.name)"
            l.font = .systemFont(ofSize: 12)
            l.textColor = palette[i % palette.count]
            let v = UILabel()
            v.text = String(format: "%.2f%%", sl.ratioPct)
            v.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
            r.addArrangedSubview(l)
            r.addArrangedSubview(UIView())
            r.addArrangedSubview(v)
            legStack.addArrangedSubview(r)
        }
        bizRow.addArrangedSubview(donut)
        bizRow.addArrangedSubview(legStack)
        st4.addArrangedSubview(bizRow)
        addArrangedSubview(c4)

        // 行业对比（点击更多弹出完整同行排行）
        let (c5, st5) = StockDetailUI.makeCard()
        let peerHead = UIStackView()
        peerHead.axis = .horizontal
        let pTitle = UILabel()
        pTitle.text = "📊 行业对比"
        pTitle.font = .systemFont(ofSize: 12, weight: .medium)
        pTitle.textColor = .secondaryLabel
        let morePeer = UIButton(type: .system)
        morePeer.setTitle("更多 ›", for: .normal)
        morePeer.titleLabel?.font = .systemFont(ofSize: 12)
        morePeer.setTitleColor(.secondaryLabel, for: .normal)
        morePeer.addTarget(self, action: #selector(openPeerCompare), for: .touchUpInside)
        peerHead.addArrangedSubview(pTitle)
        peerHead.addArrangedSubview(UIView())
        peerHead.addArrangedSubview(morePeer)
        st5.addArrangedSubview(peerHead)
        st5.addArrangedSubview(StockDetailUI.makeHeadline("所属行业：\(s.industryName)（\(s.industryRankText)）", size: 14.5))
        c5.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onOpenPeerCompareSheet?() })
        addArrangedSubview(c5)

        // 公司高管
        if !s.executives.isEmpty {
            let (c6, st6) = StockDetailUI.makeCard()
            st6.addArrangedSubview(StockDetailUI.makeKicker("💼 公司高管"))
            st6.addArrangedSubview(StockDetailUI.makeGridRow(texts: ["姓名", "职位", "持股数"], isHeader: true))
            st6.addArrangedSubview(StockDetailUI.makeDivider())
            for ex in s.executives.prefix(5) {
                st6.addArrangedSubview(StockDetailUI.makeGridRow(texts: [ex.name, ex.title, ex.sharesText], boldIndices: [0, 2]))
            }
            addArrangedSubview(c6)
        }
    }

    // MARK: 简况 -> 财务分析

    private func renderFinance(_ s: StockProfileSnapshot) {
        // 1. 财报数据（位于关键指标上方，支持多期切换 + 一图看懂入口）
        let (c0, st0) = StockDetailUI.makeCard()
        let currentPeriod = s.financialPeriods[min(selectedFinPeriodIndex, max(0, s.financialPeriods.count - 1))]
        let topRow = UIStackView()
        topRow.axis = .horizontal
        let kLbl = UILabel()
        kLbl.text = "📋 财报数据"
        kLbl.font = .systemFont(ofSize: 12, weight: .medium)
        kLbl.textColor = .secondaryLabel
        let pBtn = UIButton(type: .system)
        var pCfg = UIButton.Configuration.plain()
        pCfg.attributedTitle = AttributedString(
            currentPeriod.period,
            attributes: AttributeContainer([
                .font: UIFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: UIColor.label,
            ])
        )
        pCfg.image = UIImage(
            systemName: "chevron.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold)
        )
        pCfg.imagePlacement = .trailing
        pCfg.imagePadding = 4
        pCfg.baseForegroundColor = .secondaryLabel
        pCfg.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 8, bottom: 3, trailing: 8)
        pBtn.configuration = pCfg
        pBtn.backgroundColor = MarketTheme.softFill
        pBtn.layer.cornerRadius = 8
        pBtn.addTarget(self, action: #selector(cycleFinPeriod), for: .touchUpInside)
        topRow.addArrangedSubview(kLbl)
        topRow.addArrangedSubview(UIView())
        topRow.addArrangedSubview(pBtn)
        st0.addArrangedSubview(topRow)

        let mRow = UIStackView(arrangedSubviews: [
            makeFinCol("营业收入", currentPeriod.revenueText, currentPeriod.revenueYoY),
            makeFinCol("净利润", currentPeriod.netProfitText, currentPeriod.netProfitYoY),
            makeFinCol("每股收益", currentPeriod.epsText, currentPeriod.epsYoY),
        ])
        mRow.axis = .horizontal
        mRow.distribution = .fillEqually
        st0.addArrangedSubview(mRow)

        let banner = UIView()
        banner.backgroundColor = MarketTheme.primarySoftBackground
        banner.layer.cornerRadius = 10
        let bRow = UIStackView()
        bRow.axis = .horizontal
        bRow.translatesAutoresizingMaskIntoConstraints = false
        let bText = UILabel()
        bText.text = "📊 一图看懂 \(currentPeriod.period) 核心财务指标"
        bText.font = .systemFont(ofSize: 12.5, weight: .semibold)
        let bGo = UILabel()
        bGo.text = "查看 ›"
        bGo.font = .systemFont(ofSize: 12, weight: .semibold)
        bGo.textColor = MarketTheme.primaryColor
        bRow.addArrangedSubview(bText)
        bRow.addArrangedSubview(UIView())
        bRow.addArrangedSubview(bGo)
        banner.addSubview(bRow)
        NSLayoutConstraint.activate([
            bRow.topAnchor.constraint(equalTo: banner.topAnchor, constant: 9),
            bRow.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 12),
            bRow.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -12),
            bRow.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -9),
        ])
        banner.addGestureRecognizer(ClosureTapGesture { [weak self] in self?.onOpenFinanceSheet?() })
        st0.addArrangedSubview(banner)
        addArrangedSubview(c0)

        // 2. 关键指标多期图
        let (c1, st1) = StockDetailUI.makeCard()
        st1.addArrangedSubview(StockDetailUI.makeKicker("📈 关键指标", rightText: "营收与同比趋势"))
        let bar = StockSignedBarChartView()
        bar.positiveOnly = true
        bar.heightAnchor.constraint(equalToConstant: 108).isActive = true
        let finBars = s.financialPeriods.reversed().map { max(1, abs($0.netMargin) + 12) }
        bar.values = finBars.isEmpty ? [22, 34, 28, 42, 56] : finBars
        bar.overlayLine = s.financialPeriods.reversed().map(\.revenueYoY)
        st1.addArrangedSubview(bar)
        addArrangedSubview(c1)

        // 3. 估值分析（三色带）
        let (c2, st2) = StockDetailUI.makeCard()
        st2.addArrangedSubview(StockDetailUI.makeKicker("📊 估值分析", rightText: "高估 / 正常 / 低估带"))
        let band = StockValuationBandChartView()
        band.heightAnchor.constraint(equalToConstant: 86).isActive = true
        band.values = s.peHistory
        st2.addArrangedSubview(band)
        addArrangedSubview(c2)

        // 4. 分红融资
        let (c3, st3) = StockDetailUI.makeCard()
        st3.addArrangedSubview(StockDetailUI.makeKicker("¥ 分红融资"))
        let dfPills = UIStackView(arrangedSubviews: [
            StockDetailUI.makePill(title: "分红", active: !showFinancingTab, tag: 0, target: self, action: #selector(switchDivFin(_:))),
            StockDetailUI.makePill(title: "融资", active: showFinancingTab, tag: 1, target: self, action: #selector(switchDivFin(_:))),
            UIView(),
        ])
        dfPills.axis = .horizontal
        dfPills.spacing = 8
        st3.addArrangedSubview(dfPills)
        if !showFinancingTab {
            if s.dividends.isEmpty {
                let l = UILabel()
                l.text = "暂无近期分红送转记录"
                l.font = .systemFont(ofSize: 12)
                l.textColor = .secondaryLabel
                st3.addArrangedSubview(l)
            } else {
                for d in s.dividends.prefix(4) {
                    st3.addArrangedSubview(StockDetailUI.makeGridRow(texts: [d.planText, d.exDateText], boldIndices: [0]))
                }
            }
        } else {
            st3.addArrangedSubview(StockDetailUI.makeGridRow(texts: ["A股累计派现", s.financing.totalDividendText], boldIndices: [1]))
            st3.addArrangedSubview(StockDetailUI.makeGridRow(texts: ["A股累计融资", s.financing.totalFinancingText], boldIndices: [1]))
        }
        addArrangedSubview(c3)

        // 5. 财报列表（年度 × 4 期 PDF 矩阵）
        let (c4, st4) = StockDetailUI.makeCard()
        st4.addArrangedSubview(StockDetailUI.makeKicker("📄 财报列表"))
        st4.addArrangedSubview(StockDetailUI.makeGridRow(texts: ["年份", "一季报", "中报", "三季报", "年报"], isHeader: true))
        st4.addArrangedSubview(StockDetailUI.makeDivider())
        for row in s.reportPdfRows {
            let line = UIStackView()
            line.axis = .horizontal
            line.distribution = .fillEqually
            line.alignment = .center
            let yLbl = UILabel()
            yLbl.text = row.year
            yLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
            line.addArrangedSubview(yLbl)
            for idx in 0 ..< 4 {
                let badge = UILabel()
                let isFuture = row.year == "2026" && idx == 3
                badge.text = isFuture ? "--" : "PDF"
                badge.textAlignment = .center
                badge.font = .systemFont(ofSize: 10, weight: .bold)
                badge.textColor = isFuture ? .tertiaryLabel : MarketTheme.upColor
                line.addArrangedSubview(badge)
            }
            st4.addArrangedSubview(line)
        }
        addArrangedSubview(c4)
    }

    // MARK: 简况 -> 股本股东

    private func renderShareholder(_ s: StockProfileSnapshot) {
        // 1. 股本结构（位于股东情况上方）
        let (c0, st0) = StockDetailUI.makeCard()
        st0.addArrangedSubview(StockDetailUI.makeKicker("◔ 股本结构"))
        let eqRow = UIStackView(arrangedSubviews: [
            makeKV(s.totalSharesText, "总股本"),
            makeKV(s.floatSharesText, String(format: "流通股 %.2f%%", s.floatRatioPct)),
            makeKV(s.restrictedSharesText, String(format: "限售股 %.2f%%", s.restrictedRatioPct)),
        ])
        eqRow.axis = .horizontal
        eqRow.distribution = .fillEqually
        st0.addArrangedSubview(eqRow)

        let bar = UIView()
        bar.backgroundColor = MarketTheme.softFill
        bar.layer.cornerRadius = 3.5
        bar.heightAnchor.constraint(equalToConstant: 7).isActive = true
        let fill = UIView()
        fill.backgroundColor = MarketTheme.upColor
        fill.layer.cornerRadius = 3.5
        fill.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(fill)
        NSLayoutConstraint.activate([
            fill.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            fill.topAnchor.constraint(equalTo: bar.topAnchor),
            fill.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
            fill.widthAnchor.constraint(equalTo: bar.widthAnchor, multiplier: max(0.05, min(1.0, CGFloat(s.floatRatioPct / 100.0)))),
        ])
        st0.addArrangedSubview(bar)
        addArrangedSubview(c0)

        // 2. 股东情况（股东人数柱线图）
        let (c1, st1) = StockDetailUI.makeCard()
        st1.addArrangedSubview(StockDetailUI.makeKicker("👥 股东情况", rightText: "股东总户数变化"))
        let barChart = StockSignedBarChartView()
        barChart.positiveOnly = true
        barChart.heightAnchor.constraint(equalToConstant: 96).isActive = true
        barChart.values = s.shareholderCounts.isEmpty ? [12, 14, 16, 15, 18, 20, 23] : s.shareholderCounts.map(\.countWan)
        barChart.overlayLine = s.shareholderCounts.map(\.price)
        st1.addArrangedSubview(barChart)
        if let latest = s.shareholderCounts.last {
            st1.addArrangedSubview(StockDetailUI.makeGridRow(
                texts: ["最新统计期 \(latest.date)", String(format: "%.2f万户", latest.countWan), MarketTheme.formatPercent(latest.changePct)],
                colors: [.secondaryLabel, .label, MarketTheme.changeColor(for: latest.changePct)],
                boldIndices: [1, 2]
            ))
        }
        addArrangedSubview(c1)

        // 3. 控股关系（含直接持股比例）
        let (c2, st2) = StockDetailUI.makeCard()
        st2.addArrangedSubview(StockDetailUI.makeKicker("💼 控股关系"))
        st2.addArrangedSubview(StockDetailUI.makeGridRow(texts: ["控股股东", s.controllingShareholder, s.controllingRatioText], boldIndices: [1, 2]))
        st2.addArrangedSubview(StockDetailUI.makeDivider())
        st2.addArrangedSubview(StockDetailUI.makeGridRow(texts: ["实际控制人", s.actualController, s.actualControllerRatioText], boldIndices: [1, 2]))
        addArrangedSubview(c2)

        // 4. 十大流通股东 / 十大股东（含环比变动 + 退出名单）
        let (c3, st3) = StockDetailUI.makeCard()
        let topPills = UIStackView(arrangedSubviews: [
            StockDetailUI.makePill(title: "十大流通股东", active: !showAllShareholders, tag: 0, target: self, action: #selector(switchHolderMode(_:))),
            StockDetailUI.makePill(title: "十大股东", active: showAllShareholders, tag: 1, target: self, action: #selector(switchHolderMode(_:))),
            UIView(),
        ])
        topPills.axis = .horizontal
        topPills.spacing = 6
        st3.addArrangedSubview(topPills)

        let sumLbl = UILabel()
        sumLbl.text = showAllShareholders ? s.topAllSummary : s.topFloatSummary
        sumLbl.font = .systemFont(ofSize: 11.5)
        sumLbl.textColor = .secondaryLabel
        st3.addArrangedSubview(sumLbl)

        st3.addArrangedSubview(StockDetailUI.makeGridRow(texts: ["股东", "持股数", "占比", "环比变动"], isHeader: true))
        st3.addArrangedSubview(StockDetailUI.makeDivider())
        let rows = showAllShareholders ? s.topAllHolders : s.topFloatHolders
        for h in rows.prefix(6) {
            let dirColor: UIColor = h.changeDirection > 0 ? MarketTheme.upColor : (h.changeDirection < 0 ? MarketTheme.downColor : .secondaryLabel)
            st3.addArrangedSubview(StockDetailUI.makeGridRow(
                texts: [h.name, h.sharesText, h.ratioText, h.changeText],
                colors: [.label, .label, .label, dirColor],
                boldIndices: [1, 2, 3]
            ))
        }
        addArrangedSubview(c3)

        // 5. 机构持仓明细
        let (c4, st4) = StockDetailUI.makeCard()
        st4.addArrangedSubview(StockDetailUI.makeKicker("🏛️ 机构持仓明细", rightText: s.topFloatDate))
        let instPills = UIStackView()
        instPills.axis = .horizontal
        instPills.spacing = 6
        let instCats = [("all", "全部"), ("fund", "基金"), ("social", "社保养老"), ("foreign", "外资")]
        for (i, pair) in instCats.enumerated() {
            instPills.addArrangedSubview(StockDetailUI.makePill(title: pair.1, active: instFilter == pair.0, tag: i, target: self, action: #selector(switchInstCat(_:))))
        }
        instPills.addArrangedSubview(UIView())
        st4.addArrangedSubview(instPills)
        let instSum = UILabel()
        instSum.text = s.instHoldSummary
        instSum.font = .systemFont(ofSize: 11.5)
        instSum.textColor = .secondaryLabel
        st4.addArrangedSubview(instSum)
        addArrangedSubview(c4)
    }

    // MARK: 简况 -> 题材概念

    private func renderConcepts(_ s: StockProfileSnapshot) {
        if s.concepts.isEmpty {
            let (c, st) = StockDetailUI.makeCard()
            let l = UILabel()
            l.text = "暂无题材概念数据"
            l.font = .systemFont(ofSize: 13)
            l.textColor = .secondaryLabel
            st.addArrangedSubview(l)
            addArrangedSubview(c)
            return
        }
        for item in s.concepts {
            let (c, st) = StockDetailUI.makeCard()
            let head = UILabel()
            head.text = "\(item.name)  \(MarketTheme.formatPercent(item.changePct))"
            head.font = .systemFont(ofSize: 15, weight: .bold)
            head.textColor = MarketTheme.changeColor(for: item.changePct)
            let desc = UILabel()
            desc.text = item.logicText
            desc.font = .systemFont(ofSize: 12.5)
            desc.textColor = .secondaryLabel
            desc.numberOfLines = 3
            st.addArrangedSubview(head)
            st.addArrangedSubview(desc)
            addArrangedSubview(c)
        }
    }

    // MARK: Actions & Helpers

    @objc private func toggleIntro() {
        introExpanded.toggle()
        render()
    }

    @objc private func openBizInfo() {
        onOpenMainBizInfo?()
    }

    @objc private func openPeerCompare() {
        onOpenPeerCompareSheet?()
    }

    @objc private func switchBizMode(_ sender: UIButton) {
        mainBizMode = sender.tag
        render()
    }

    @objc private func cycleFinPeriod() {
        guard let count = snapshot?.financialPeriods.count, count > 1 else { return }
        selectedFinPeriodIndex = (selectedFinPeriodIndex + 1) % count
        render()
    }

    @objc private func switchDivFin(_ sender: UIButton) {
        showFinancingTab = sender.tag == 1
        render()
    }

    @objc private func switchHolderMode(_ sender: UIButton) {
        showAllShareholders = sender.tag == 1
        render()
    }

    @objc private func switchInstCat(_ sender: UIButton) {
        let keys = ["all", "fund", "social", "foreign"]
        instFilter = keys[min(sender.tag, keys.count - 1)]
        render()
    }

    private func makeKV(_ value: String, _ title: String, valueColor: UIColor = .label) -> UIView {
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 3
        let v = UILabel()
        v.text = value
        v.font = .monospacedDigitSystemFont(ofSize: 14.5, weight: .bold)
        v.textColor = valueColor
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11)
        t.textColor = .secondaryLabel
        s.addArrangedSubview(v)
        s.addArrangedSubview(t)
        return s
    }

    private func makeFinCol(_ title: String, _ val: String, _ yoy: Double) -> UIView {
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 3
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 11)
        t.textColor = .secondaryLabel
        let v = UILabel()
        v.text = val
        v.font = .monospacedDigitSystemFont(ofSize: 15, weight: .bold)
        let y = UILabel()
        y.text = "同比 \(MarketTheme.formatPercent(yoy))"
        y.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        y.textColor = MarketTheme.changeColor(for: yoy)
        s.addArrangedSubview(t)
        s.addArrangedSubview(v)
        s.addArrangedSubview(y)
        return s
    }
}

// MARK: - ETF 持仓 Tab 视图（前10大重仓个股）

final class StockETFHoldingsTabView: UIStackView {
    var onSelectHolding: ((MarketQuote) -> Void)?

    private var snapshot: StockETFHoldingsSnapshot?
    private var isLoading = true

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 10
        render()
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setLoading() {
        isLoading = true
        render()
    }

    func configure(snapshot: StockETFHoldingsSnapshot?) {
        isLoading = false
        self.snapshot = snapshot
        render()
    }

    func refreshWatchBadges() {
        guard !isLoading, snapshot != nil else { return }
        render()
    }

    private func isHoldingWatched(_ item: StockETFHoldingItem) -> Bool {
        if let linked = item.linkedQuote, MarketStore.shared.isWatched(linked.id) {
            return true
        }
        let targetCode = item.code.uppercased()
        return MarketStore.shared.watchlist.contains { $0.code.uppercased() == targetCode }
    }

    private func render() {
        arrangedSubviews.forEach { $0.removeFromSuperview() }

        let (card, stack) = StockDetailUI.makeCard(padding: 14)

        if isLoading {
            let spinner = UIActivityIndicatorView(style: .medium)
            spinner.startAnimating()
            let label = UILabel()
            label.text = "正在加载重仓个股数据..."
            label.font = .systemFont(ofSize: 13)
            label.textColor = .secondaryLabel
            let row = UIStackView(arrangedSubviews: [spinner, label])
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .center
            let wrap = UIView()
            row.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview(row)
            NSLayoutConstraint.activate([
                row.centerXAnchor.constraint(equalTo: wrap.centerXAnchor),
                row.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 24),
                row.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -24),
            ])
            stack.addArrangedSubview(wrap)
            addArrangedSubview(card)
            return
        }

        guard let snapshot, !snapshot.holdings.isEmpty else {
            let emptyLbl = UILabel()
            emptyLbl.text = "暂未披露前10大重仓个股数据"
            emptyLbl.font = .systemFont(ofSize: 13)
            emptyLbl.textColor = .secondaryLabel
            emptyLbl.textAlignment = .center
            emptyLbl.heightAnchor.constraint(equalToConstant: 72).isActive = true
            stack.addArrangedSubview(emptyLbl)
            addArrangedSubview(card)
            return
        }

        // 1. 顶部栏：(%) 重仓个股  +  更新至YYYY-MM-DD收盘后
        let badgeIcon = UILabel()
        badgeIcon.text = "%"
        badgeIcon.font = .systemFont(ofSize: 9.5, weight: .semibold)
        badgeIcon.textColor = .secondaryLabel
        badgeIcon.textAlignment = .center
        badgeIcon.layer.cornerRadius = 8
        badgeIcon.layer.borderWidth = 1
        badgeIcon.layer.borderColor = UIColor.secondaryLabel.withAlphaComponent(0.55).cgColor
        badgeIcon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            badgeIcon.widthAnchor.constraint(equalToConstant: 16),
            badgeIcon.heightAnchor.constraint(equalToConstant: 16),
        ])

        let kickerTitle = UILabel()
        kickerTitle.text = "重仓个股"
        kickerTitle.font = .systemFont(ofSize: 13, weight: .regular)
        kickerTitle.textColor = .secondaryLabel

        let dateLbl = UILabel()
        dateLbl.text = snapshot.reportDate == "--" ? "" : "更新至\(snapshot.reportDate)收盘后"
        dateLbl.font = .systemFont(ofSize: 12, weight: .regular)
        dateLbl.textColor = .secondaryLabel
        dateLbl.textAlignment = .right

        let topRow = UIStackView(arrangedSubviews: [badgeIcon, kickerTitle, UIView(), dateLbl])
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 6
        stack.addArrangedSubview(topRow)

        // 2. 大标题：前10大重仓股占比XX.XX%，集中度较高
        let headline = UILabel()
        let count = min(10, snapshot.holdings.count)
        headline.text = String(format: "前%d大重仓股占比%.2f%%，%@", count, snapshot.top10WeightSum, snapshot.concentrationLabel)
        headline.font = .systemFont(ofSize: 17.5, weight: .bold)
        headline.textColor = .label
        headline.numberOfLines = 0
        stack.addArrangedSubview(headline)
        stack.setCustomSpacing(16, after: headline)

        // 3. 四列表头：股票简称 | 持仓占比 | 涨跌幅 | 占比变化
        let headerRow = makeTableRow(
            col1: makeColLabel("股票简称", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .left),
            col2: makeColLabel("持仓占比", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right),
            col3: makeColLabel("涨跌幅", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right),
            col4: makeColLabel("占比变化", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right)
        )
        stack.addArrangedSubview(headerRow)
        stack.setCustomSpacing(10, after: headerRow)

        // 4. 前10大重仓股明细行
        for (idx, item) in snapshot.holdings.prefix(10).enumerated() {
            let nameLbl = makeColLabel(item.name, font: .systemFont(ofSize: 15, weight: .medium), color: .label, align: .left)
            nameLbl.numberOfLines = 2
            nameLbl.lineBreakMode = .byTruncatingTail

            let col1View: UIView
            if isHoldingWatched(item) {
                let badgeWrap = UIView()
                badgeWrap.backgroundColor = .clear
                badgeWrap.layer.cornerRadius = 3
                badgeWrap.layer.borderWidth = 0.75
                badgeWrap.layer.borderColor = MarketTheme.primaryColor.withAlphaComponent(0.65).cgColor
                badgeWrap.translatesAutoresizingMaskIntoConstraints = false

                let badge = UILabel()
                badge.text = "已自选"
                badge.font = .systemFont(ofSize: 10, weight: .regular)
                badge.textColor = MarketTheme.primaryColor
                badge.translatesAutoresizingMaskIntoConstraints = false
                badgeWrap.addSubview(badge)
                NSLayoutConstraint.activate([
                    badge.topAnchor.constraint(equalTo: badgeWrap.topAnchor, constant: 2.5),
                    badge.bottomAnchor.constraint(equalTo: badgeWrap.bottomAnchor, constant: -2.5),
                    badge.leadingAnchor.constraint(equalTo: badgeWrap.leadingAnchor, constant: 6),
                    badge.trailingAnchor.constraint(equalTo: badgeWrap.trailingAnchor, constant: -6),
                ])

                let badgeRow = UIStackView(arrangedSubviews: [badgeWrap, UIView()])
                badgeRow.axis = .horizontal
                badgeRow.alignment = .leading

                let nameStack = UIStackView(arrangedSubviews: [nameLbl, badgeRow])
                nameStack.axis = .vertical
                nameStack.spacing = 5
                nameStack.alignment = .fill
                col1View = nameStack
            } else {
                col1View = nameLbl
            }

            let weightLbl = makeColLabel(
                String(format: "%.2f%%", item.weightPct),
                font: .monospacedDigitSystemFont(ofSize: 13, weight: .semibold),
                color: .label,
                align: .right
            )

            let chgText: String
            let chgColor: UIColor
            if let chg = item.changePct {
                chgText = MarketTheme.formatPercent(chg)
                chgColor = MarketTheme.changeColor(for: chg)
            } else {
                chgText = "--"
                chgColor = .secondaryLabel
            }
            let chgLbl = makeColLabel(
                chgText,
                font: .monospacedDigitSystemFont(ofSize: 13, weight: .semibold),
                color: chgColor,
                align: .right
            )

            let deltaLbl = makeWeightChangeLabel(type: item.weightChangeType, delta: item.weightChangePct)

            let rowView = makeTableRow(col1: col1View, col2: weightLbl, col3: chgLbl, col4: deltaLbl)
            rowView.heightAnchor.constraint(greaterThanOrEqualToConstant: isHoldingWatched(item) ? 54 : 44).isActive = true

            if let targetQuote = item.linkedQuote {
                rowView.isUserInteractionEnabled = true
                rowView.addGestureRecognizer(ClosureTapGesture { [weak self] in
                    self?.onSelectHolding?(targetQuote)
                })
            }

            stack.addArrangedSubview(rowView)
            if idx < min(10, snapshot.holdings.count) - 1 {
                stack.setCustomSpacing(6, after: rowView)
            }
        }

        addArrangedSubview(card)
    }

    private func makeColLabel(_ text: String, font: UIFont, color: UIColor, align: NSTextAlignment) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = font
        l.textColor = color
        l.textAlignment = align
        l.adjustsFontSizeToFitWidth = true
        l.minimumScaleFactor = 0.82
        return l
    }

    private func makeWeightChangeLabel(type: String, delta: Double?) -> UILabel {
        let l = UILabel()
        l.textAlignment = .right
        l.adjustsFontSizeToFitWidth = true
        l.minimumScaleFactor = 0.82
        let font = UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)

        let trimmedType = type.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedType.contains("新") || (delta == nil && (trimmedType.isEmpty || trimmedType == "--")) {
            l.text = "新增"
            l.font = font
            l.textColor = .label
            return l
        }

        if let d = delta, abs(d) >= 0.005 {
            let attr = NSMutableAttributedString()
            let isUp = d > 0
            let arrowImg = makeGradientArrowImage(isUp: isUp, color: isUp ? MarketTheme.upColor : MarketTheme.downColor)
            let att = NSTextAttachment()
            att.image = arrowImg
            att.bounds = CGRect(x: 0, y: -1.5, width: 8.5, height: 10.5)
            attr.append(NSAttributedString(attachment: att))
            attr.append(NSAttributedString(string: " ", attributes: [.font: UIFont.systemFont(ofSize: 4)]))
            let text = isUp ? String(format: "+%.2f%%", d) : String(format: "%.2f%%", d)
            attr.append(NSAttributedString(string: text, attributes: [
                .font: font,
                .foregroundColor: UIColor.label,
            ]))
            l.attributedText = attr
            return l
        }

        l.text = "持平"
        l.font = font
        l.textColor = .secondaryLabel
        return l
    }

    /// 绘制红涨/绿跌渐变实心箭头（箭头尖端实色、箭尾柔和渐变透明）
    private func makeGradientArrowImage(isUp: Bool, color: UIColor) -> UIImage {
        let size = CGSize(width: 10, height: 12)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            let path = CGMutablePath()
            if isUp {
                // 向上实心箭头：三角形头部 + 粗箭杆
                path.move(to: CGPoint(x: 5, y: 1.0))
                path.addLine(to: CGPoint(x: 9.2, y: 5.8))
                path.addLine(to: CGPoint(x: 6.7, y: 5.8))
                path.addLine(to: CGPoint(x: 6.7, y: 11.2))
                path.addLine(to: CGPoint(x: 3.3, y: 11.2))
                path.addLine(to: CGPoint(x: 3.3, y: 5.8))
                path.addLine(to: CGPoint(x: 0.8, y: 5.8))
                path.closeSubpath()
            } else {
                // 向下实心箭头：粗箭杆 + 底部三角形头部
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

    private func makeTableRow(col1: UIView, col2: UIView, col3: UIView, col4: UIView) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        for v in [col1, col2, col3, col4] {
            v.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(v)
        }
        NSLayoutConstraint.activate([
            col1.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            col1.topAnchor.constraint(greaterThanOrEqualTo: row.topAnchor, constant: 4),
            col1.bottomAnchor.constraint(lessThanOrEqualTo: row.bottomAnchor, constant: -4),
            col1.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            col1.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.36),

            col2.leadingAnchor.constraint(equalTo: col1.trailingAnchor, constant: 4),
            col2.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            col2.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.20),

            col3.leadingAnchor.constraint(equalTo: col2.trailingAnchor, constant: 4),
            col3.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            col3.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.20),

            col4.leadingAnchor.constraint(equalTo: col3.trailingAnchor, constant: 4),
            col4.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            col4.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }
}

// MARK: - 轻量点击手势封装

final class ClosureTapGesture: UITapGestureRecognizer {
    private let closure: () -> Void

    init(action: @escaping () -> Void) {
        closure = action
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(invoke))
    }

    @objc private func invoke() {
        closure()
    }
}
