//
//  StockETFProfileTabView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/22.
//

import UIKit

/// ETF 简况 Tab 视图：业绩回顾（历史业绩/历史净值 + 更多）、基金信息、基金经理、持仓分布（按资产环图 + 按行业条形图）
final class StockETFProfileTabView: UIStackView {
    var onOpenPerformanceMore: ((Int, StockETFProfileSnapshot) -> Void)?
    var onSelectManager: ((FundManagerProfile) -> Void)?
    var onShowRankInfo: ((String) -> Void)?

    private var snapshot: StockETFProfileSnapshot?
    private var isLoading = true
    private var perfSubIndex = 0 // 0 历史业绩, 1 历史净值

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 0
        backgroundColor = MarketTheme.cardBackground
        render()
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setLoading() {
        isLoading = true
        render()
    }

    func configure(snapshot: StockETFProfileSnapshot) {
        isLoading = false
        self.snapshot = snapshot
        render()
    }

    private func render() {
        arrangedSubviews.forEach { $0.removeFromSuperview() }

        if isLoading {
            let (card, stack) = StockDetailUI.makeCard(padding: 16)
            let spinner = UIActivityIndicatorView(style: .medium)
            spinner.startAnimating()
            let label = UILabel()
            label.text = "正在加载基金简况数据..."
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

        guard let snapshot else { return }

        var sections: [UIView] = [
            buildPerformanceCard(snapshot: snapshot),
            buildBasicInfoCard(snapshot: snapshot),
        ]
        if !snapshot.managers.isEmpty {
            sections.append(buildManagersCard(snapshot: snapshot))
        }
        if !snapshot.assetSlices.isEmpty || !snapshot.industries.isEmpty {
            sections.append(buildDistributionCard(snapshot: snapshot))
        }

        for (i, sec) in sections.enumerated() {
            addArrangedSubview(sec)
            if i < sections.count - 1 {
                addArrangedSubview(makeSectionDivider())
            }
        }
    }

    private func makeSectionContainer() -> (UIView, UIStackView) {
        let box = UIView()
        box.backgroundColor = MarketTheme.cardBackground
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 10
        s.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(s)
        NSLayoutConstraint.activate([
            s.topAnchor.constraint(equalTo: box.topAnchor, constant: 16),
            s.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 16),
            s.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -16),
            s.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -16),
        ])
        return (box, s)
    }

    private func makeSectionDivider() -> UIView {
        let wrap = UIView()
        wrap.backgroundColor = MarketTheme.cardBackground
        let line = UIView()
        line.backgroundColor = UIColor.separator.withAlphaComponent(0.22)
        line.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(line)
        let px = 1.0 / UIScreen.main.scale
        NSLayoutConstraint.activate([
            line.topAnchor.constraint(equalTo: wrap.topAnchor),
            line.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),
            line.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),
            line.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -16),
            line.heightAnchor.constraint(equalToConstant: px),
        ])
        return wrap
    }

    // MARK: - 1. 业绩回顾卡片

    private func buildPerformanceCard(snapshot: StockETFProfileSnapshot) -> UIView {
        let (card, stack) = makeSectionContainer()

        let titleLbl = UILabel()
        titleLbl.text = "业绩回顾"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label

        let moreBtn = UIButton(type: .system)
        moreBtn.setTitle("更多", for: .normal)
        moreBtn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .medium)
        moreBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        moreBtn.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.onOpenPerformanceMore?(self.perfSubIndex, snapshot)
        }, for: .touchUpInside)

        let header = UIStackView(arrangedSubviews: [titleLbl, UIView(), moreBtn])
        header.axis = .horizontal
        header.alignment = .center
        stack.addArrangedSubview(header)

        // 双胶囊切换：历史业绩 / 历史净值（紧凑高度 30pt）
        let segStack = UIStackView()
        segStack.axis = .horizontal
        segStack.distribution = .fillEqually
        segStack.spacing = 18
        segStack.layoutMargins = UIEdgeInsets(top: 2, left: 10, bottom: 2, right: 10)
        segStack.isLayoutMarginsRelativeArrangement = true
        for (idx, title) in ["历史业绩", "历史净值"].enumerated() {
            let active = idx == perfSubIndex
            let btn = UIButton(type: .custom)
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13, weight: active ? .medium : .regular)
            btn.setTitleColor(active ? .white : .label, for: .normal)
            btn.backgroundColor = active ? MarketTheme.primaryColor : MarketTheme.softFill
            btn.layer.cornerRadius = 15
            btn.heightAnchor.constraint(equalToConstant: 30).isActive = true
            btn.addAction(UIAction { [weak self] _ in
                guard let self, self.perfSubIndex != idx else { return }
                self.perfSubIndex = idx
                self.render()
            }, for: .touchUpInside)
            segStack.addArrangedSubview(btn)
        }
        stack.addArrangedSubview(segStack)
        stack.setCustomSpacing(12, after: segStack)

        if perfSubIndex == 0 {
            // 历史业绩表头
            let rankHead = UIStackView()
            rankHead.axis = .horizontal
            rankHead.alignment = .center
            rankHead.spacing = 3
            let rLbl = makeLabel("同类排名", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right)
            let infoBtn = UIButton(type: .system)
            infoBtn.setImage(UIImage(systemName: "info.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .regular)), for: .normal)
            infoBtn.tintColor = .secondaryLabel
            infoBtn.widthAnchor.constraint(equalToConstant: 16).isActive = true
            infoBtn.heightAnchor.constraint(equalToConstant: 16).isActive = true
            infoBtn.addAction(UIAction { [weak self] _ in self?.onShowRankInfo?(snapshot.investType) }, for: .touchUpInside)
            rankHead.addArrangedSubview(UIView())
            rankHead.addArrangedSubview(rLbl)
            rankHead.addArrangedSubview(infoBtn)

            let headRow = make4ColRow(
                makeLabel("时间区间", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .left),
                makeLabel("阶段涨跌幅", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right),
                makeLabel("同类均值", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right),
                rankHead,
                widths: (0.22, 0.24, 0.22)
            )
            stack.addArrangedSubview(headRow)
            stack.setCustomSpacing(10, after: headRow)

            let displayRows = Array(snapshot.periodReturns.prefix(5))
            if displayRows.isEmpty {
                stack.addArrangedSubview(makeEmptyLabel("暂无历史业绩数据"))
            } else {
                for (i, item) in displayRows.enumerated() {
                    let row = Self.makePeriodReturnRow(item: item, useFullLabel: false)
                    row.isUserInteractionEnabled = true
                    row.addGestureRecognizer(ClosureTapGesture { [weak self] in
                        self?.onOpenPerformanceMore?(0, snapshot)
                    })
                    stack.addArrangedSubview(row)
                    if i < displayRows.count - 1 {
                        stack.setCustomSpacing(12, after: row)
                    }
                }
            }
        } else {
            // 历史净值表头
            let headRow = make4ColRow(
                makeLabel("日期", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .left),
                makeLabel("单位净值", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right),
                makeLabel("累计净值", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right),
                makeLabel("日涨幅", font: .systemFont(ofSize: 12.5), color: .secondaryLabel, align: .right),
                widths: (0.30, 0.24, 0.24)
            )
            stack.addArrangedSubview(headRow)
            stack.setCustomSpacing(10, after: headRow)

            let displayRows = Array(snapshot.navHistory.prefix(5))
            if displayRows.isEmpty {
                stack.addArrangedSubview(makeEmptyLabel("暂无历史净值数据"))
            } else {
                for (i, item) in displayRows.enumerated() {
                    let row = Self.makeNavHistoryRow(item: item)
                    row.isUserInteractionEnabled = true
                    row.addGestureRecognizer(ClosureTapGesture { [weak self] in
                        self?.onOpenPerformanceMore?(1, snapshot)
                    })
                    stack.addArrangedSubview(row)
                    if i < displayRows.count - 1 {
                        stack.setCustomSpacing(12, after: row)
                    }
                }
            }
        }

        return card
    }

    // MARK: - 2. 基金信息卡片

    private func buildBasicInfoCard(snapshot: StockETFProfileSnapshot) -> UIView {
        let (card, stack) = makeSectionContainer()

        let titleLbl = UILabel()
        titleLbl.text = "基金信息"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        stack.addArrangedSubview(titleLbl)
        stack.setCustomSpacing(12, after: titleLbl)

        // 全称单行（贴近图2清爽细字重排版）
        let nameKey = makeLabel("基金名称", font: .systemFont(ofSize: 13, weight: .regular), color: .secondaryLabel, align: .left)
        nameKey.widthAnchor.constraint(equalToConstant: 66).isActive = true
        let nameVal = makeLabel(snapshot.fullName, font: .systemFont(ofSize: 13, weight: .regular), color: .label, align: .left)
        nameVal.numberOfLines = 2
        let nameRow = UIStackView(arrangedSubviews: [nameKey, nameVal])
        nameRow.axis = .horizontal
        nameRow.alignment = .top
        nameRow.spacing = 8
        stack.addArrangedSubview(nameRow)
        stack.setCustomSpacing(10, after: nameRow)

        let pairs: [(String, String, String, String)] = [
            ("成立日期", snapshot.establishDate, "投资类型", snapshot.investType),
            ("最新份额", snapshot.latestSharesText, "最新规模", snapshot.latestScaleText),
            ("基金公司", snapshot.fundCompany, "托管银行", snapshot.custodianBank),
        ]
        for (i, p) in pairs.enumerated() {
            let row = UIStackView(arrangedSubviews: [
                makeInfoCell(key: p.0, value: p.1),
                makeInfoCell(key: p.2, value: p.3),
            ])
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 14
            stack.addArrangedSubview(row)
            if i < pairs.count - 1 {
                stack.setCustomSpacing(10, after: row)
            }
        }

        return card
    }

    private func makeInfoCell(key: String, value: String) -> UIView {
        let k = makeLabel(key, font: .systemFont(ofSize: 13, weight: .regular), color: .secondaryLabel, align: .left)
        k.setContentHuggingPriority(.required, for: .horizontal)
        k.setContentCompressionResistancePriority(.required, for: .horizontal)
        let v = makeLabel(value, font: .monospacedDigitSystemFont(ofSize: 13, weight: .regular), color: .label, align: .right)
        v.lineBreakMode = .byTruncatingTail
        let row = UIStackView(arrangedSubviews: [k, v])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 6
        return row
    }

    // MARK: - 3. 基金经理卡片

    private func buildManagersCard(snapshot: StockETFProfileSnapshot) -> UIView {
        let (card, stack) = makeSectionContainer()

        let titleLbl = UILabel()
        titleLbl.text = "基金经理"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        stack.addArrangedSubview(titleLbl)
        stack.setCustomSpacing(12, after: titleLbl)

        for (idx, mgr) in snapshot.managers.enumerated() {
            if idx > 0 {
                let sep = UIView()
                sep.backgroundColor = .separator
                sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                stack.addArrangedSubview(sep)
            }

            let itemBox = UIStackView()
            itemBox.axis = .vertical
            itemBox.spacing = 10
            itemBox.isUserInteractionEnabled = true
            itemBox.addGestureRecognizer(ClosureTapGesture { [weak self] in
                self?.onSelectManager?(mgr)
            })

            // 头部：姓名 + 从业信息 + 右侧头像
            let nameLbl = UILabel()
            nameLbl.text = mgr.name
            nameLbl.font = .systemFont(ofSize: 16, weight: .semibold)
            nameLbl.textColor = .label

            let subLbl = UILabel()
            subLbl.text = "从业\(mgr.experienceText)，从业年均回报率\(mgr.avgAnnualReturnText)"
            subLbl.font = .systemFont(ofSize: 12.5, weight: .regular)
            subLbl.textColor = .secondaryLabel
            subLbl.numberOfLines = 2

            let leftInfo = UIStackView(arrangedSubviews: [nameLbl, subLbl])
            leftInfo.axis = .vertical
            leftInfo.spacing = 5

            // 右侧经理头像：不裁圆、直接展示清晰人像，尺寸略放大
            let avatar = MarketManagerAvatarView(
                text: mgr.avatarText,
                hex: mgr.avatarColorHex,
                imageURL: mgr.avatarURL,
                size: 72,
                cornerRadius: 0
            )
            avatar.backgroundColor = .clear

            let topRow = UIStackView(arrangedSubviews: [leftInfo, UIView(), avatar])
            topRow.axis = .horizontal
            topRow.alignment = .center
            topRow.spacing = 10
            itemBox.addArrangedSubview(topRow)

            // 任职时间 & 任职回报率
            let tenureK = makeLabel("本基金任职时间", font: .systemFont(ofSize: 12.5, weight: .regular), color: .secondaryLabel, align: .left)
            let tenureV = makeLabel(mgr.currentFundTenureRange, font: .monospacedDigitSystemFont(ofSize: 14, weight: .regular), color: .label, align: .left)
            let leftCol = UIStackView(arrangedSubviews: [tenureK, tenureV])
            leftCol.axis = .vertical
            leftCol.spacing = 4

            let retK = makeLabel("任职回报率", font: .systemFont(ofSize: 12.5, weight: .regular), color: .secondaryLabel, align: .left)
            let retV = makeLabel(
                MarketTheme.formatPercent(mgr.currentFundReturnPct),
                font: .monospacedDigitSystemFont(ofSize: 14, weight: .semibold),
                color: MarketTheme.changeColor(for: mgr.currentFundReturnPct),
                align: .left
            )
            let rightCol = UIStackView(arrangedSubviews: [retK, retV])
            rightCol.axis = .vertical
            rightCol.spacing = 4

            let midRow = UIStackView(arrangedSubviews: [leftCol, rightCol])
            midRow.axis = .horizontal
            midRow.distribution = .fillEqually
            midRow.spacing = 12
            itemBox.addArrangedSubview(midRow)

            // 简介（浅暖荧光底高亮行样式，对齐图6）
            let bioLbl = UILabel()
            bioLbl.numberOfLines = 2
            let highlightColor = UIColor { trait in
                trait.userInterfaceStyle == .dark
                    ? MarketTheme.primaryColor.withAlphaComponent(0.18)
                    : UIColor(red: 0.996, green: 0.953, blue: 0.914, alpha: 1) // 极浅暖杏色荧光底
            }
            let para = NSMutableParagraphStyle()
            para.lineSpacing = 5
            bioLbl.attributedText = NSAttributedString(string: mgr.shortBio, attributes: [
                .font: UIFont.systemFont(ofSize: 13, weight: .regular),
                .foregroundColor: UIColor.label,
                .backgroundColor: highlightColor,
                .paragraphStyle: para,
            ])
            itemBox.addArrangedSubview(bioLbl)

            stack.addArrangedSubview(itemBox)
        }

        return card
    }

    // MARK: - 4. 持仓分布卡片（按资产环图 + 按行业条形图）

    private func buildDistributionCard(snapshot: StockETFProfileSnapshot) -> UIView {
        let (card, stack) = makeSectionContainer()

        let titleLbl = UILabel()
        titleLbl.text = "持仓分布"
        titleLbl.font = .systemFont(ofSize: 17, weight: .bold)
        titleLbl.textColor = .label
        stack.addArrangedSubview(titleLbl)
        stack.setCustomSpacing(12, after: titleLbl)

        // 按资产
        if !snapshot.assetSlices.isEmpty {
            let subHead = UIStackView(arrangedSubviews: [
                makeLabel("按资产", font: .systemFont(ofSize: 14.5, weight: .medium), color: .label, align: .left),
                UIView(),
                makeLabel(snapshot.assetDate, font: .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular), color: .secondaryLabel, align: .right),
            ])
            subHead.axis = .horizontal
            subHead.alignment = .center
            stack.addArrangedSubview(subHead)

            let donut = DonutPieChartView()
            donut.slices = snapshot.assetSlices.map { ($0.percent, $0.color) }
            donut.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                donut.widthAnchor.constraint(equalToConstant: 92),
                donut.heightAnchor.constraint(equalToConstant: 92),
            ])

            let legendStack = UIStackView()
            legendStack.axis = .vertical
            legendStack.spacing = 12
            for sl in snapshot.assetSlices {
                let dot = UIView()
                dot.backgroundColor = sl.color
                dot.layer.cornerRadius = 3.5
                dot.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    dot.widthAnchor.constraint(equalToConstant: 7),
                    dot.heightAnchor.constraint(equalToConstant: 7),
                ])

                let pct = makeLabel(String(format: "%.2f%%", sl.percent), font: .monospacedDigitSystemFont(ofSize: 14, weight: .semibold), color: sl.color, align: .left)
                pct.widthAnchor.constraint(equalToConstant: 64).isActive = true
                let name = makeLabel(sl.name, font: .systemFont(ofSize: 14), color: .label, align: .left)
                let lRow = UIStackView(arrangedSubviews: [dot, pct, name, UIView()])
                lRow.axis = .horizontal
                lRow.alignment = .center
                lRow.spacing = 8
                legendStack.addArrangedSubview(lRow)
            }

            let assetBody = UIStackView(arrangedSubviews: [donut, legendStack])
            assetBody.axis = .horizontal
            assetBody.alignment = .center
            assetBody.spacing = 20
            assetBody.layoutMargins = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 4)
            assetBody.isLayoutMarginsRelativeArrangement = true
            stack.addArrangedSubview(assetBody)
            stack.setCustomSpacing(16, after: assetBody)
        }

        // 按行业（含横向占比条形图）
        if !snapshot.industries.isEmpty {
            let subHead = UIStackView(arrangedSubviews: [
                makeLabel("按行业", font: .systemFont(ofSize: 14.5, weight: .medium), color: .label, align: .left),
                UIView(),
                makeLabel(snapshot.industryDate, font: .monospacedDigitSystemFont(ofSize: 12.5, weight: .regular), color: .secondaryLabel, align: .right),
            ])
            subHead.axis = .horizontal
            subHead.alignment = .center
            stack.addArrangedSubview(subHead)
            stack.setCustomSpacing(10, after: subHead)

            let maxPct = max(snapshot.industries.map(\.percent).max() ?? 1, 1)
            for (i, item) in snapshot.industries.enumerated() {
                let dot = UIView()
                dot.backgroundColor = item.color
                dot.layer.cornerRadius = 3.5
                dot.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    dot.widthAnchor.constraint(equalToConstant: 7),
                    dot.heightAnchor.constraint(equalToConstant: 7),
                ])

                let pctLbl = makeLabel(String(format: "%.2f%%", item.percent), font: .monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold), color: item.color, align: .left)
                pctLbl.widthAnchor.constraint(equalToConstant: 56).isActive = true

                let nameLbl = makeLabel(item.name, font: .systemFont(ofSize: 13.5), color: .label, align: .left)
                nameLbl.widthAnchor.constraint(equalToConstant: 86).isActive = true
                nameLbl.lineBreakMode = .byTruncatingTail

                // 横向柱状条
                let track = UIView()
                track.backgroundColor = MarketTheme.softFill
                track.layer.cornerRadius = 4
                track.clipsToBounds = true
                track.translatesAutoresizingMaskIntoConstraints = false
                track.heightAnchor.constraint(equalToConstant: 8).isActive = true

                let fill = UIView()
                fill.backgroundColor = item.color
                fill.layer.cornerRadius = 4
                fill.translatesAutoresizingMaskIntoConstraints = false
                track.addSubview(fill)
                let ratio = CGFloat(min(1.0, max(0.06, item.percent / maxPct)))
                NSLayoutConstraint.activate([
                    fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
                    fill.topAnchor.constraint(equalTo: track.topAnchor),
                    fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
                    fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: ratio),
                ])

                let row = UIStackView(arrangedSubviews: [dot, pctLbl, nameLbl, track])
                row.axis = .horizontal
                row.alignment = .center
                row.spacing = 8
                stack.addArrangedSubview(row)
                if i < snapshot.industries.count - 1 {
                    stack.setCustomSpacing(10, after: row)
                }
            }
        }

        return card
    }

    // MARK: - 通用表格行构造（同时供全屏历史业绩页复用）

    static func makePeriodReturnRow(item: StockETFPeriodReturnItem, useFullLabel: Bool) -> UIView {
        let lbl1 = UILabel()
        lbl1.text = useFullLabel ? item.fullLabel : item.shortLabel
        lbl1.font = .systemFont(ofSize: 14, weight: .regular)
        lbl1.textColor = .label

        let lbl2 = UILabel()
        lbl2.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        lbl2.textAlignment = .right
        if let ret = item.returnPct {
            lbl2.text = MarketTheme.formatPercent(ret)
            lbl2.textColor = MarketTheme.changeColor(for: ret)
        } else {
            lbl2.text = "--"
            lbl2.textColor = .secondaryLabel
        }

        let lbl3 = UILabel()
        lbl3.font = .monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        lbl3.textAlignment = .right
        if let avg = item.peerAvgPct {
            lbl3.text = MarketTheme.formatPercent(avg)
            lbl3.textColor = MarketTheme.changeColor(for: avg)
        } else {
            lbl3.text = "--"
            lbl3.textColor = .secondaryLabel
        }

        // 第 4 列：排名/总数 + 评级胶囊（优秀/良好/一般/较差）
        let rankBox = UIStackView()
        rankBox.axis = .horizontal
        rankBox.alignment = .center
        rankBox.spacing = 4
        rankBox.addArrangedSubview(UIView())

        let rankLbl = UILabel()
        let rankAttr = NSMutableAttributedString()
        if let r = item.rank, let t = item.peerTotal {
            rankAttr.append(NSAttributedString(string: "\(r)", attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 13.5, weight: .semibold),
                .foregroundColor: UIColor.label,
            ]))
            rankAttr.append(NSAttributedString(string: "/\(t)", attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: UIColor.secondaryLabel,
            ]))
        } else {
            rankAttr.append(NSAttributedString(string: "--/--", attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .regular),
                .foregroundColor: UIColor.tertiaryLabel,
            ]))
        }
        rankLbl.attributedText = rankAttr
        rankBox.addArrangedSubview(rankLbl)

        if let rating = item.ratingText {
            let badge = UILabel()
            badge.text = " \(rating) "
            badge.font = .systemFont(ofSize: 10.5, weight: .medium)
            badge.layer.cornerRadius = 3
            badge.clipsToBounds = true
            switch rating {
            case "优秀":
                badge.textColor = UIColor(red: 0.80, green: 0.38, blue: 0.20, alpha: 1)
                badge.backgroundColor = UIColor(red: 0.99, green: 0.93, blue: 0.90, alpha: 1)
            case "良好":
                badge.textColor = UIColor(red: 0.76, green: 0.49, blue: 0.16, alpha: 1)
                badge.backgroundColor = UIColor(red: 0.99, green: 0.95, blue: 0.88, alpha: 1)
            default:
                badge.textColor = UIColor(red: 0.65, green: 0.50, blue: 0.25, alpha: 1)
                badge.backgroundColor = UIColor(red: 0.97, green: 0.94, blue: 0.88, alpha: 1)
            }
            rankBox.addArrangedSubview(badge)
        }

        return layout4Cols(lbl1, lbl2, lbl3, rankBox, widths: (0.22, 0.24, 0.22))
    }

    static func makeNavHistoryRow(item: StockETFNavHistoryItem) -> UIView {
        let lbl1 = UILabel()
        lbl1.text = item.date
        lbl1.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        lbl1.textColor = .label

        let lbl2 = UILabel()
        lbl2.text = String(format: "%.4f", item.unitNav)
        lbl2.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        lbl2.textColor = .label
        lbl2.textAlignment = .right

        let lbl3 = UILabel()
        lbl3.text = String(format: "%.4f", item.accNav)
        lbl3.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        lbl3.textColor = .label
        lbl3.textAlignment = .right

        let lbl4 = UILabel()
        lbl4.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .regular)
        lbl4.textAlignment = .right
        if let chg = item.dailyChangePct {
            lbl4.text = MarketTheme.formatPercent(chg)
            lbl4.textColor = MarketTheme.changeColor(for: chg)
        } else {
            lbl4.text = "--"
            lbl4.textColor = .secondaryLabel
        }

        return layout4Cols(lbl1, lbl2, lbl3, lbl4, widths: (0.30, 0.24, 0.24))
    }

    private func make4ColRow(_ c1: UIView, _ c2: UIView, _ c3: UIView, _ c4: UIView, widths: (CGFloat, CGFloat, CGFloat)) -> UIView {
        Self.layout4Cols(c1, c2, c3, c4, widths: widths)
    }

    static func layout4Cols(_ c1: UIView, _ c2: UIView, _ c3: UIView, _ c4: UIView, widths: (CGFloat, CGFloat, CGFloat)) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false
        for v in [c1, c2, c3, c4] {
            v.translatesAutoresizingMaskIntoConstraints = false
            row.addSubview(v)
        }
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 20),

            c1.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            c1.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            c1.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: widths.0),

            c2.leadingAnchor.constraint(equalTo: c1.trailingAnchor, constant: 4),
            c2.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            c2.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: widths.1),

            c3.leadingAnchor.constraint(equalTo: c2.trailingAnchor, constant: 4),
            c3.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            c3.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: widths.2),

            c4.leadingAnchor.constraint(equalTo: c3.trailingAnchor, constant: 4),
            c4.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            c4.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }

    private func makeLabel(_ text: String, font: UIFont, color: UIColor, align: NSTextAlignment) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = font
        l.textColor = color
        l.textAlignment = align
        return l
    }

    private func makeEmptyLabel(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 13)
        l.textColor = .secondaryLabel
        l.textAlignment = .center
        l.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return l
    }
}

// MARK: - 历史业绩 / 历史净值 全屏详情页（点击业绩回顾「更多」进入）

final class StockETFPerformanceFullViewController: UIViewController {
    private let initialTab: Int
    private let snapshot: StockETFProfileSnapshot

    init(initialTab: Int, snapshot: StockETFProfileSnapshot) {
        self.initialTab = initialTab
        self.snapshot = snapshot
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = initialTab == 0 ? "历史业绩" : "历史净值"
        view.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? MarketTheme.pageBackground
                : UIColor(red: 0.961, green: 0.965, blue: 0.973, alpha: 1) // #F5F6F8
        }

        let scroll = UIScrollView()
        scroll.backgroundColor = .clear
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        if initialTab == 0 {
            let head = wrapRow(StockETFProfileTabView.layout4Cols(
                makeHead("时间区间", .left),
                makeHead("涨跌幅", .right),
                makeHead("同类均值", .right),
                makeHead("同类排名", .right),
                widths: (0.22, 0.24, 0.22)
            ), verticalPad: 7)
            stack.addArrangedSubview(head)
            stack.addArrangedSubview(makeSep())

            for item in snapshot.periodReturns {
                let row = wrapRow(StockETFProfileTabView.makePeriodReturnRow(item: item, useFullLabel: true), verticalPad: 11)
                stack.addArrangedSubview(row)
                stack.addArrangedSubview(makeSep())
            }
        } else {
            let head = wrapRow(StockETFProfileTabView.layout4Cols(
                makeHead("日期", .left),
                makeHead("单位净值", .right),
                makeHead("累计净值", .right),
                makeHead("日涨幅", .right),
                widths: (0.30, 0.24, 0.24)
            ), verticalPad: 7)
            stack.addArrangedSubview(head)
            stack.addArrangedSubview(makeSep())

            for item in snapshot.navHistory {
                let row = wrapRow(StockETFProfileTabView.makeNavHistoryRow(item: item), verticalPad: 11)
                stack.addArrangedSubview(row)
                stack.addArrangedSubview(makeSep())
            }
        }
    }

    private func makeHead(_ text: String, _ align: NSTextAlignment) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 12)
        l.textColor = .secondaryLabel
        l.textAlignment = align
        return l
    }

    private func wrapRow(_ content: UIView, verticalPad: CGFloat) -> UIView {
        let box = UIView()
        box.backgroundColor = MarketTheme.cardBackground
        content.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: box.topAnchor, constant: verticalPad),
            content.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -16),
            content.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -verticalPad),
        ])
        return box
    }

    private func makeSep() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor.separator.withAlphaComponent(0.16)
        v.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        return v
    }
}
