//
//  MarketFundSubPagesViewControllers.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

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

final class FundHoldingStockRowView: UIControl {
    var onTap: (() -> Void)?

    init(item: FundHoldingStock) {
        super.init(frame: .zero)
        backgroundColor = MarketTheme.changeSoftBackground(for: item.quote.changePercent)
        layer.cornerRadius = 8

        let nLbl = UILabel()
        nLbl.text = item.quote.name
        nLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        nLbl.lineBreakMode = .byTruncatingTail

        let pLbl = UILabel()
        pLbl.text = MarketTheme.formatPercent(item.quote.changePercent)
        pLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)
        pLbl.textColor = MarketTheme.changeColor(for: item.quote.changePercent)
        pLbl.textAlignment = .right

        let wLbl = UILabel()
        wLbl.text = String(format: "%.2f%%", item.weightPct)
        wLbl.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
        wLbl.textAlignment = .right

        let dLbl = UILabel()
        dLbl.text = item.quarterDeltaText
        dLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        dLbl.textAlignment = .right
        if item.quarterDeltaText.hasPrefix("↑") { dLbl.textColor = MarketTheme.upColor }
        else if item.quarterDeltaText.hasPrefix("↓") { dLbl.textColor = MarketTheme.downColor }
        else { dLbl.textColor = .secondaryLabel }

        let row = UIStackView(arrangedSubviews: [nLbl, pLbl, wLbl, dLbl])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 4
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            nLbl.widthAnchor.constraint(equalTo: pLbl.widthAnchor, multiplier: 1.45),
            pLbl.widthAnchor.constraint(equalTo: wLbl.widthAnchor),
            wLbl.widthAnchor.constraint(equalTo: dLbl.widthAnchor, multiplier: 0.92),
        ])

        addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .touchUpInside)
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
    static func populate(into stack: UIStackView, bundle: FundDetailBundle, tabIndex: Int, isFullPage: Bool) {
        switch tabIndex {
        case 0: // 历史业绩
            stack.addArrangedSubview(makeRow(["时间区间", "涨跌幅", "跟踪指数 ⌄", "同指数排名"], colors: nil, isHeader: true))
            let rows = isFullPage ? bundle.perfRows : Array(bundle.perfRows.prefix(5))
            for r in rows {
                stack.addArrangedSubview(makeRow(
                    [r.period, MarketTheme.formatPercent(r.changePct), r.indexText, r.rankText],
                    colors: [.label, MarketTheme.changeColor(for: r.changePct), .secondaryLabel, .secondaryLabel],
                    isHeader: false
                ))
            }

        case 1: // 历史净值
            stack.addArrangedSubview(makeRow(["时间区间", "单位净值", "累计净值", "日涨跌幅"], colors: nil, isHeader: true))
            let rows = isFullPage ? bundle.navRows : Array(bundle.navRows.prefix(5))
            for r in rows {
                stack.addArrangedSubview(makeRow(
                    [r.date, String(format: "%.4f", r.unitNav), String(format: "%.4f", r.accNav), MarketTheme.formatPercent(r.dayChangePct)],
                    colors: [.label, .label, .label, MarketTheme.changeColor(for: r.dayChangePct)],
                    isHeader: false
                ))
            }

        case 2: // 定投收益（严格按需求：仅保留「普通定投」，不含「智能定投」）
            stack.addArrangedSubview(makeRow(["时间区间", "普通定投"], colors: nil, isHeader: true))
            for r in bundle.aipRows {
                stack.addArrangedSubview(makeRow(
                    [r.period, MarketTheme.formatPercent(r.normalReturnPct)],
                    colors: [.label, MarketTheme.changeColor(for: r.normalReturnPct)],
                    isHeader: false
                ))
            }

        default: // 历史分红
            let sumLbl = UILabel()
            sumLbl.text = bundle.recentOneYearDividendSummary
            sumLbl.font = .systemFont(ofSize: 14, weight: .bold)
            let subLbl = UILabel()
            subLbl.text = "近1年派息比例 ⓘ"
            subLbl.font = .systemFont(ofSize: 11.5)
            subLbl.textColor = .secondaryLabel
            stack.addArrangedSubview(sumLbl)
            stack.addArrangedSubview(subLbl)

            let divLine = UIView()
            divLine.backgroundColor = .separator
            divLine.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
            stack.addArrangedSubview(divLine)

            let cols = isFullPage ? ["派息日", "分红方式", "投10万估算", "公告日"] : ["派息日", "分红方式", "投10万估算"]
            stack.addArrangedSubview(makeRow(cols, colors: nil, isHeader: true))
            let rows = isFullPage ? bundle.dividendRows : Array(bundle.dividendRows.prefix(3))
            for r in rows {
                let vals = isFullPage ? [r.payDate, r.planText, r.estimate10wText, r.announceDate] : [r.payDate, r.planText, r.estimate10wText]
                stack.addArrangedSubview(makeRow(vals, colors: nil, isHeader: false))
            }
        }
    }

    private static func makeRow(_ texts: [String], colors: [UIColor]?, isHeader: Bool) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 4
        for (i, text) in texts.enumerated() {
            let l = UILabel()
            l.text = text
            l.font = isHeader ? .systemFont(ofSize: 11.5) : .monospacedDigitSystemFont(ofSize: 12.5, weight: i == 1 ? .bold : .medium)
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

        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 10
        for rowStart in stride(from: 0, to: periods.count, by: 3) {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
            for p in periods[rowStart ..< min(rowStart + 3, periods.count)] {
                let on = p == selected
                let b = UIButton(type: .system)
                b.setTitle(p, for: .normal)
                b.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
                b.titleLabel?.adjustsFontSizeToFitWidth = true
                b.setTitleColor(on ? MarketTheme.primaryColor : .label, for: .normal)
                b.backgroundColor = on ? MarketTheme.primarySoftBackground : .clear
                b.layer.cornerRadius = 17
                b.layer.borderWidth = on ? 0 : 1
                b.layer.borderColor = UIColor.separator.cgColor
                b.heightAnchor.constraint(equalToConstant: 36).isActive = true
                b.addAction(UIAction { [weak self] _ in
                    self?.onSelect(p)
                    self?.dismiss(animated: true)
                }, for: .touchUpInside)
                row.addArrangedSubview(b)
            }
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

final class FundHistoryFullViewController: UIViewController {
    private let bundle: FundDetailBundle
    private let seg = UISegmentedControl(items: ["历史业绩", "历史净值", "定投收益", "历史分红"])
    private let bodyStack = UIStackView()

    init(bundle: FundDetailBundle, initialTab: Int) {
        self.bundle = bundle
        super.init(nibName: nil, bundle: nil)
        seg.selectedSegmentIndex = max(0, min(3, initialTab))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "历史业绩"
        view.backgroundColor = MarketTheme.pageBackground

        seg.addTarget(self, action: #selector(renderTab), for: .valueChanged)
        seg.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(seg)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let card = UIView()
        card.backgroundColor = MarketTheme.cardBackground
        card.layer.cornerRadius = 15
        card.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(card)

        bodyStack.axis = .vertical
        bodyStack.spacing = 12
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(bodyStack)

        NSLayoutConstraint.activate([
            seg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            seg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            seg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            card.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            card.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            card.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            card.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),

            bodyStack.topAnchor.constraint(equalTo: card.topAnchor, constant: 14),
            bodyStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            bodyStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            bodyStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),
        ])

        renderTab()
    }

    @objc private func renderTab() {
        bodyStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        FundHistoryTableBuilder.populate(into: bodyStack, bundle: bundle, tabIndex: seg.selectedSegmentIndex, isFullPage: true)
    }
}

// MARK: - 二级页 2：完整基金持仓（季度切换 + 资产分布环形饼图 + 行业分布 + 重仓股票 + 重仓债券）

final class FundHoldingsFullViewController: UIViewController {
    private let bundle: FundDetailBundle
    private var selectedQuarterIdx = 0
    private var industryExpanded = false

    private let quarterSeg = UISegmentedControl()
    private let contentStack = UIStackView()

    init(bundle: FundDetailBundle) {
        self.bundle = bundle
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金持仓"
        view.backgroundColor = MarketTheme.pageBackground

        for (i, q) in bundle.quarters.enumerated() {
            quarterSeg.insertSegment(withTitle: q.quarterDate, at: i, animated: false)
        }
        quarterSeg.selectedSegmentIndex = 0
        quarterSeg.addTarget(self, action: #selector(quarterChanged), for: .valueChanged)
        quarterSeg.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(quarterSeg)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(contentStack)

        NSLayoutConstraint.activate([
            quarterSeg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            quarterSeg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            quarterSeg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: quarterSeg.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 14),
            contentStack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -14),
            contentStack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        renderQuarter()
    }

    @objc private func quarterChanged() {
        selectedQuarterIdx = quarterSeg.selectedSegmentIndex
        industryExpanded = false
        renderQuarter()
    }

    private func renderQuarter() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let q = bundle.quarters[min(selectedQuarterIdx, bundle.quarters.count - 1)]

        // 1. 资产分布卡片 + 环形饼图
        let assetCard = makeCard()
        let aTitle = UILabel(); aTitle.text = "资产分布"; aTitle.font = .systemFont(ofSize: 15, weight: .bold)

        let legendRow = UIStackView()
        legendRow.axis = .horizontal
        legendRow.distribution = .fillEqually
        for slice in q.assets {
            let dot = UIView()
            dot.backgroundColor = slice.color
            dot.layer.cornerRadius = 1.5
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.widthAnchor.constraint(equalToConstant: 3).isActive = true
            dot.heightAnchor.constraint(equalToConstant: 11).isActive = true

            let n = UILabel(); n.text = slice.name; n.font = .systemFont(ofSize: 11.5); n.textColor = .secondaryLabel
            let top = UIStackView(arrangedSubviews: [dot, n, UIView()])
            top.axis = .horizontal; top.alignment = .center; top.spacing = 4

            let v = UILabel(); v.text = String(format: "%.2f%%", slice.percent); v.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
            let col = UIStackView(arrangedSubviews: [top, v])
            col.axis = .vertical; col.spacing = 3
            legendRow.addArrangedSubview(col)
        }

        let donut = DonutPieChartView()
        donut.slices = q.assets.map { ($0.percent, $0.color) }
        donut.translatesAutoresizingMaskIntoConstraints = false
        donut.widthAnchor.constraint(equalToConstant: 142).isActive = true
        donut.heightAnchor.constraint(equalToConstant: 142).isActive = true
        let donutWrap = UIStackView(arrangedSubviews: [UIView(), donut, UIView()])
        donutWrap.axis = .horizontal
        donutWrap.alignment = .center

        let foot = UILabel()
        foot.text = "为什么有时候资产占比总和会超过100% ⓘ"
        foot.font = .systemFont(ofSize: 11)
        foot.textColor = .tertiaryLabel
        foot.textAlignment = .center

        let aStack = UIStackView(arrangedSubviews: [aTitle, legendRow, donutWrap, foot])
        aStack.axis = .vertical
        aStack.spacing = 12
        aStack.translatesAutoresizingMaskIntoConstraints = false
        assetCard.addSubview(aStack)
        pin(aStack, in: assetCard, inset: 14)
        contentStack.addArrangedSubview(assetCard)

        // 2. 行业分布（证监会分类）
        let indCard = makeCard()
        let iHead = UIStackView()
        iHead.axis = .horizontal; iHead.alignment = .center; iHead.spacing = 8
        let iTitle = UILabel(); iTitle.text = "行业分布"; iTitle.font = .systemFont(ofSize: 15, weight: .bold)
        let iTag = UILabel(); iTag.text = " 证监会分类 "; iTag.font = .systemFont(ofSize: 11); iTag.textColor = .secondaryLabel
        iTag.backgroundColor = MarketTheme.softFill; iTag.layer.cornerRadius = 8; iTag.clipsToBounds = true
        iHead.addArrangedSubview(iTitle); iHead.addArrangedSubview(iTag); iHead.addArrangedSubview(UIView())

        let indStack = UIStackView()
        indStack.axis = .vertical
        indStack.spacing = 10
        let list = industryExpanded ? q.industries : Array(q.industries.prefix(7))
        let maxPct = max(1, q.industries.map(\.percent).max() ?? 1)
        for (idx, ind) in list.enumerated() {
            let num = UILabel()
            num.text = "\(idx + 1)"
            num.font = .monospacedDigitSystemFont(ofSize: 10, weight: .bold)
            num.textAlignment = .center
            num.textColor = idx == 0 ? .white : .secondaryLabel
            num.backgroundColor = idx == 0 ? MarketTheme.primaryColor : MarketTheme.softFill
            num.layer.cornerRadius = 4; num.clipsToBounds = true
            num.widthAnchor.constraint(equalToConstant: 16).isActive = true
            num.heightAnchor.constraint(equalToConstant: 16).isActive = true

            let name = UILabel()
            name.text = ind.name
            name.font = .systemFont(ofSize: 12)
            name.widthAnchor.constraint(equalToConstant: 92).isActive = true

            let barWrap = UIView()
            let bar = UIView()
            bar.backgroundColor = ind.color
            bar.layer.cornerRadius = 3
            bar.translatesAutoresizingMaskIntoConstraints = false
            barWrap.addSubview(bar)
            let pctLbl = UILabel()
            pctLbl.text = String(format: "%.2f%%", ind.percent)
            pctLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .bold)
            pctLbl.translatesAutoresizingMaskIntoConstraints = false
            barWrap.addSubview(pctLbl)

            let ratio = max(0.12, CGFloat(ind.percent / maxPct) * 0.68)
            NSLayoutConstraint.activate([
                bar.leadingAnchor.constraint(equalTo: barWrap.leadingAnchor),
                bar.centerYAnchor.constraint(equalTo: barWrap.centerYAnchor),
                bar.heightAnchor.constraint(equalToConstant: 12),
                bar.widthAnchor.constraint(equalTo: barWrap.widthAnchor, multiplier: ratio),

                pctLbl.leadingAnchor.constraint(equalTo: bar.trailingAnchor, constant: 6),
                pctLbl.centerYAnchor.constraint(equalTo: barWrap.centerYAnchor),
                barWrap.heightAnchor.constraint(equalToConstant: 18),
            ])

            let r = UIStackView(arrangedSubviews: [num, name, barWrap])
            r.axis = .horizontal; r.alignment = .center; r.spacing = 6
            indStack.addArrangedSubview(r)
        }

        let iWrap = UIStackView(arrangedSubviews: [iHead, indStack])
        iWrap.axis = .vertical; iWrap.spacing = 12
        if q.industries.count > 7 {
            let moreBtn = UIButton(type: .system)
            moreBtn.setTitle(industryExpanded ? "收起行业分布 ⌃" : "查看更多 ⌄", for: .normal)
            moreBtn.titleLabel?.font = .systemFont(ofSize: 12.5)
            moreBtn.setTitleColor(.secondaryLabel, for: .normal)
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

        // 3. 重仓股票（前10大）
        let stockCard = makeCard()
        let sTitle = UILabel(); sTitle.text = "重仓股票"; sTitle.font = .systemFont(ofSize: 15, weight: .bold)
        let sStack = UIStackView(arrangedSubviews: [sTitle])
        sStack.axis = .vertical; sStack.spacing = 6
        for item in q.stocks {
            let row = FundHoldingStockRowView(item: item)
            row.onTap = { [weak self] in
                self?.navigationController?.pushViewController(MarketStockDetailViewController(quote: item.quote), animated: true)
            }
            sStack.addArrangedSubview(row)
        }
        sStack.translatesAutoresizingMaskIntoConstraints = false
        stockCard.addSubview(sStack)
        pin(sStack, in: stockCard, inset: 12)
        contentStack.addArrangedSubview(stockCard)

        // 4. 重仓债券
        let bondCard = makeCard()
        let bTitle = UILabel(); bTitle.text = "重仓债券"; bTitle.font = .systemFont(ofSize: 15, weight: .bold)
        let bStack = UIStackView(arrangedSubviews: [bTitle])
        bStack.axis = .vertical; bStack.spacing = 10
        for bond in q.bonds {
            let name = UILabel(); name.text = bond.name; name.font = .systemFont(ofSize: 13.5, weight: .semibold)
            let tagsRow = UIStackView()
            tagsRow.axis = .horizontal; tagsRow.spacing = 5
            for t in bond.tags {
                let tl = UILabel()
                tl.text = " \(t) "
                tl.font = .systemFont(ofSize: 10)
                tl.textColor = .secondaryLabel
                tl.backgroundColor = MarketTheme.softFill
                tl.layer.cornerRadius = 4; tl.clipsToBounds = true
                tagsRow.addArrangedSubview(tl)
            }
            tagsRow.addArrangedSubview(UIView())
            let leftCol = UIStackView(arrangedSubviews: [name, tagsRow])
            leftCol.axis = .vertical; leftCol.spacing = 4

            let wLbl = UILabel(); wLbl.text = String(format: "%.2f%%", bond.weightPct); wLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold); wLbl.textAlignment = .right
            let dLbl = UILabel(); dLbl.text = bond.quarterDeltaText; dLbl.font = .systemFont(ofSize: 12, weight: .medium); dLbl.textAlignment = .right
            dLbl.textColor = bond.quarterDeltaText.hasPrefix("↓") ? MarketTheme.downColor : .secondaryLabel

            let row = UIStackView(arrangedSubviews: [leftCol, wLbl, dLbl])
            row.axis = .horizontal; row.alignment = .center; row.spacing = 8
            wLbl.widthAnchor.constraint(equalToConstant: 62).isActive = true
            dLbl.widthAnchor.constraint(equalToConstant: 72).isActive = true
            bStack.addArrangedSubview(row)
        }
        bStack.translatesAutoresizingMaskIntoConstraints = false
        bondCard.addSubview(bStack)
        pin(bStack, in: bondCard, inset: 14)
        contentStack.addArrangedSubview(bondCard)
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
    private let seg = UISegmentedControl(items: ["概况", "公告", "规模结构", "分红送配"])
    private let contentStack = UIStackView()
    private var noticeFilter: FundNoticeItem.Category = .all
    private var bioExpanded = false

    init(bundle: FundDetailBundle, initialTab: Int) {
        self.bundle = bundle
        super.init(nibName: nil, bundle: nil)
        seg.selectedSegmentIndex = max(0, min(3, initialTab))
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金档案"
        view.backgroundColor = MarketTheme.pageBackground

        seg.addTarget(self, action: #selector(renderTab), for: .valueChanged)
        seg.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(seg)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        contentStack.axis = .vertical
        contentStack.spacing = 12
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(contentStack)

        NSLayoutConstraint.activate([
            seg.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            seg.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            seg.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            scroll.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 10),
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

    @objc private func renderTab() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        switch seg.selectedSegmentIndex {
        case 0: renderOverview()
        case 1: renderNotices()
        case 2: renderScaleStructure()
        default: renderDividends()
        }
    }

    private func renderOverview() {
        // 基金信息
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
        s1.axis = .vertical; s1.spacing = 11
        for (k, v) in rows {
            let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 13); kl.textColor = .secondaryLabel; kl.setContentHuggingPriority(.required, for: .horizontal)
            let vl = UILabel(); vl.text = v; vl.font = .systemFont(ofSize: 13, weight: .medium); vl.textAlignment = .right; vl.numberOfLines = 2
            let r = UIStackView(arrangedSubviews: [kl, vl])
            r.axis = .horizontal; r.spacing = 12
            s1.addArrangedSubview(r)
        }
        s1.translatesAutoresizingMaskIntoConstraints = false
        infoCard.addSubview(s1)
        pin(s1, in: infoCard, inset: 14)
        contentStack.addArrangedSubview(infoCard)

        // 基金经理
        if let mgr = bundle.currentManagers.first {
            let mCard = makeCard()
            let moreBtn = UIButton(type: .system)
            moreBtn.setTitle("查看更多", for: .normal)
            moreBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
            moreBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
            moreBtn.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.navigationController?.pushViewController(FundManagerHistoryViewController(bundle: self.bundle), animated: true)
            }, for: .touchUpInside)

            let head = UIStackView(arrangedSubviews: [makeTitle("基金经理"), UIView(), moreBtn])
            head.axis = .horizontal; head.alignment = .center

            let bio = UILabel()
            bio.text = bioExpanded ? mgr.fullBio : mgr.shortBio
            bio.font = .systemFont(ofSize: 13)
            bio.textColor = .secondaryLabel
            bio.numberOfLines = 0

            let toggle = UIButton(type: .system)
            toggle.setTitle(bioExpanded ? "收起 ⌃" : "展开 ⌄", for: .normal)
            toggle.titleLabel?.font = .systemFont(ofSize: 12.5)
            toggle.setTitleColor(.secondaryLabel, for: .normal)
            toggle.addAction(UIAction { [weak self] _ in
                self?.bioExpanded.toggle()
                self?.renderTab()
            }, for: .touchUpInside)

            let ms = UIStackView(arrangedSubviews: [head, bio, toggle])
            ms.axis = .vertical; ms.spacing = 8; ms.translatesAutoresizingMaskIntoConstraints = false
            mCard.addSubview(ms)
            pin(ms, in: mCard, inset: 14)
            contentStack.addArrangedSubview(mCard)
        }

        // 投资理念
        let pCard = makeCard()
        let phil = UILabel(); phil.text = bundle.investmentPhilosophy; phil.font = .systemFont(ofSize: 13); phil.textColor = .secondaryLabel; phil.numberOfLines = 0
        let ps = UIStackView(arrangedSubviews: [makeTitle("投资理念"), phil])
        ps.axis = .vertical; ps.spacing = 8; ps.translatesAutoresizingMaskIntoConstraints = false
        pCard.addSubview(ps)
        pin(ps, in: pCard, inset: 14)
        contentStack.addArrangedSubview(pCard)
    }

    private func renderNotices() {
        let catSeg = UISegmentedControl(items: FundNoticeItem.Category.allCases.map(\.rawValue))
        catSeg.selectedSegmentIndex = FundNoticeItem.Category.allCases.firstIndex(of: noticeFilter) ?? 0
        catSeg.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.noticeFilter = FundNoticeItem.Category.allCases[catSeg.selectedSegmentIndex]
            self.renderTab()
        }, for: .valueChanged)
        contentStack.addArrangedSubview(catSeg)

        let card = makeCard()
        let filtered = noticeFilter == .all ? bundle.notices : bundle.notices.filter { $0.category == noticeFilter }
        let s = UIStackView()
        s.axis = .vertical; s.spacing = 12; s.translatesAutoresizingMaskIntoConstraints = false
        for (i, n) in filtered.enumerated() {
            let d = UILabel(); d.text = n.date; d.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular); d.textColor = .secondaryLabel
            let t = UILabel(); t.text = n.title; t.font = .systemFont(ofSize: 13.5, weight: .medium); t.numberOfLines = 0
            let block = UIStackView(arrangedSubviews: [d, t])
            block.axis = .vertical; block.spacing = 4
            s.addArrangedSubview(block)
            if i < filtered.count - 1 {
                let div = UIView(); div.backgroundColor = .separator; div.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                s.addArrangedSubview(div)
            }
        }
        card.addSubview(s)
        pin(s, in: card, inset: 14)
        contentStack.addArrangedSubview(card)
    }

    private func renderScaleStructure() {
        // 1. 基金规模近4季度柱状图
        let scaleCard = makeCard()
        let head = makeHeadRow("基金规模", "更新于\(bundle.scaleHistory.last?.quarterDate ?? "")")
        let hi = makeHighlightPill(String(format: "最新规模%.2f亿，较上季度增长%.2f亿", bundle.scaleYi, bundle.scaleDeltaYi))
        let sub = UILabel(); sub.text = "近4季度基金规模稳步增长"; sub.font = .systemFont(ofSize: 12); sub.textColor = .secondaryLabel

        let barsRow = UIStackView()
        barsRow.axis = .horizontal; barsRow.distribution = .fillEqually; barsRow.alignment = .bottom; barsRow.spacing = 10
        barsRow.heightAnchor.constraint(equalToConstant: 120).isActive = true
        let maxV = max(1, bundle.scaleHistory.map(\.scaleYi).max() ?? 1)
        for pt in bundle.scaleHistory {
            let vl = UILabel(); vl.text = String(format: "%.1f亿", pt.scaleYi); vl.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
            let bar = UIView(); bar.backgroundColor = MarketTheme.primaryColor; bar.layer.cornerRadius = 4
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.widthAnchor.constraint(equalToConstant: 30).isActive = true
            bar.heightAnchor.constraint(equalToConstant: max(18, CGFloat(pt.scaleYi / maxV) * 76)).isActive = true
            let dl = UILabel(); dl.text = pt.quarterDate; dl.font = .systemFont(ofSize: 9.5); dl.textColor = .secondaryLabel
            let col = UIStackView(arrangedSubviews: [vl, bar, dl])
            col.axis = .vertical; col.alignment = .center; col.spacing = 4
            barsRow.addArrangedSubview(col)
        }
        let s1 = UIStackView(arrangedSubviews: [head, hi, sub, barsRow])
        s1.axis = .vertical; s1.spacing = 10; s1.translatesAutoresizingMaskIntoConstraints = false
        scaleCard.addSubview(s1)
        pin(s1, in: scaleCard, inset: 14)
        contentStack.addArrangedSubview(scaleCard)

        // 2. 持有人结构 + 环形饼图
        let holdCard = makeCard()
        let hHead = makeHeadRow("持有人结构", "更新于\(bundle.holderUpdateDate)")
        let hHi = makeHighlightPill(String(format: "主要是个人投资者投资，占比%.2f%%", bundle.individualHolderPct))
        let hSub = UILabel()
        hSub.text = String(format: "总份额%.2f亿，个人投资者持有份额%.2f亿", bundle.totalSharesYi, bundle.individualSharesYi)
        hSub.font = .systemFont(ofSize: 12); hSub.textColor = .secondaryLabel

        let donut = DonutPieChartView()
        donut.slices = [(bundle.individualHolderPct, MarketTheme.primaryColor), (bundle.institutionHolderPct, .systemTeal)]
        donut.translatesAutoresizingMaskIntoConstraints = false
        donut.widthAnchor.constraint(equalToConstant: 140).isActive = true
        donut.heightAnchor.constraint(equalToConstant: 140).isActive = true
        let donutWrap = UIStackView(arrangedSubviews: [UIView(), donut, UIView()])
        donutWrap.axis = .horizontal

        let s2 = UIStackView(arrangedSubviews: [hHead, hHi, hSub, donutWrap])
        s2.axis = .vertical; s2.spacing = 10; s2.translatesAutoresizingMaskIntoConstraints = false
        holdCard.addSubview(s2)
        pin(s2, in: holdCard, inset: 14)
        contentStack.addArrangedSubview(holdCard)
    }

    private func renderDividends() {
        for d in bundle.dividendRows {
            let card = makeCard()
            let c1 = makeDivCol("分红日", d.regDate, .label, .left)
            let c2 = makeDivCol("派息日", d.payDate, .label, .center)
            let c3 = makeDivCol("分红方式", d.planText, .systemOrange, .right)
            let row = UIStackView(arrangedSubviews: [c1, c2, c3])
            row.axis = .horizontal; row.distribution = .fillEqually; row.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(row)
            pin(row, in: card, inset: 14)
            contentStack.addArrangedSubview(card)
        }
    }

    private func makeDivCol(_ k: String, _ v: String, _ col: UIColor, _ align: NSTextAlignment) -> UIView {
        let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 11.5); kl.textColor = .secondaryLabel; kl.textAlignment = align
        let vl = UILabel(); vl.text = v; vl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .bold); vl.textColor = col; vl.textAlignment = align
        let s = UIStackView(arrangedSubviews: [kl, vl]); s.axis = .vertical; s.spacing = 4
        return s
    }

    private func makeHighlightPill(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = "  \(text)  "
        l.font = .systemFont(ofSize: 13.5, weight: .bold)
        l.textColor = MarketTheme.primaryColor
        l.backgroundColor = MarketTheme.primarySoftBackground
        l.layer.cornerRadius = 6
        l.clipsToBounds = true
        l.heightAnchor.constraint(equalToConstant: 28).isActive = true
        return l
    }

    private func makeHeadRow(_ l: String, _ r: String) -> UIView {
        let ll = makeTitle(l)
        let rl = UILabel(); rl.text = r; rl.font = .systemFont(ofSize: 11.5); rl.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [ll, UIView(), rl]); s.axis = .horizontal; s.alignment = .center
        return s
    }

    private func makeTitle(_ t: String) -> UILabel {
        let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 15, weight: .bold); return l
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
    private var bioExpanded = false
    private let bioLabel = UILabel()
    private let bioToggleBtn = UIButton(type: .system)
    private let fundsStack = UIStackView()

    init(manager: FundManagerProfile) {
        self.manager = manager
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "基金经理"
        view.backgroundColor = MarketTheme.pageBackground

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(container)

        skinBackdrop.apply(skin: MineHeaderSkinManager.shared.currentSkin())
        skinBackdrop.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(skinBackdrop)

        let stack = UIStackView()
        stack.axis = .vertical; stack.spacing = 12; stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            container.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            container.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),

            skinBackdrop.topAnchor.constraint(equalTo: container.topAnchor),
            skinBackdrop.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            skinBackdrop.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            skinBackdrop.heightAnchor.constraint(equalToConstant: 88),

            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -24),
        ])

        // 1. 个人信息卡
        let profileCard = makeCard()
        let avatar = MarketManagerAvatarView(text: manager.avatarText, hex: manager.avatarColorHex, imageURL: manager.avatarURL, size: 60, cornerRadius: 30)
        avatar.layer.borderWidth = 3
        avatar.layer.borderColor = MarketTheme.cardBackground.cgColor

        let nameLbl = UILabel(); nameLbl.text = manager.name; nameLbl.font = .systemFont(ofSize: 20, weight: .heavy)
        let headRow = UIStackView(arrangedSubviews: [avatar, nameLbl, UIView()])
        headRow.axis = .horizontal; headRow.alignment = .center; headRow.spacing = 12

        bioLabel.text = manager.shortBio
        bioLabel.font = .systemFont(ofSize: 13)
        bioLabel.textColor = .secondaryLabel
        bioLabel.numberOfLines = 0

        bioToggleBtn.setTitle("展开更多 ⌄", for: .normal)
        bioToggleBtn.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        bioToggleBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        bioToggleBtn.contentHorizontalAlignment = .leading
        bioToggleBtn.addTarget(self, action: #selector(toggleBio), for: .touchUpInside)

        let focusLbl = UILabel(); focusLbl.text = "主要管理：\(manager.focusType)"; focusLbl.font = .systemFont(ofSize: 13, weight: .semibold)

        let statsBox = UIView(); statsBox.backgroundColor = MarketTheme.softFill; statsBox.layer.cornerRadius = 12
        let statsRow = UIStackView(arrangedSubviews: [
            makeStatCol("基金管理年限", manager.experienceShort, .label),
            makeStatCol("管理规模", manager.totalScaleText, .label),
            makeStatCol("任职年化回报", manager.avgAnnualReturnText, manager.avgAnnualReturnValue.map { MarketTheme.changeColor(for: $0) } ?? .label),
        ])
        statsRow.axis = .horizontal; statsRow.distribution = .fillEqually; statsRow.translatesAutoresizingMaskIntoConstraints = false
        statsBox.addSubview(statsRow)
        pin(statsRow, in: statsBox, inset: 12)

        let pStack = UIStackView(arrangedSubviews: [headRow, bioLabel, bioToggleBtn, focusLbl, statsBox])
        pStack.axis = .vertical; pStack.spacing = 10; pStack.translatesAutoresizingMaskIntoConstraints = false
        profileCard.addSubview(pStack)
        pin(pStack, in: profileCard, inset: 14)
        stack.addArrangedSubview(profileCard)

        // 2. 投资分布
        let distCard = makeCard()
        let dHead = UIStackView(arrangedSubviews: [makeTitle("投资分布"), UIView(), makeSub("2026-09-30")])
        dHead.axis = .horizontal; dHead.alignment = .center
        let dRow = UIStackView()
        dRow.axis = .horizontal; dRow.distribution = .fillEqually
        for item in manager.investmentDist {
            let v = UILabel(); v.text = item.1; v.font = .monospacedDigitSystemFont(ofSize: 14, weight: .bold); v.textColor = item.2 ? MarketTheme.upColor : .label
            let k = UILabel(); k.text = item.0; k.font = .systemFont(ofSize: 11.5); k.textColor = .secondaryLabel
            let col = UIStackView(arrangedSubviews: [v, k]); col.axis = .vertical; col.spacing = 3
            dRow.addArrangedSubview(col)
        }
        let dStack = UIStackView(arrangedSubviews: [dHead, dRow]); dStack.axis = .vertical; dStack.spacing = 10; dStack.translatesAutoresizingMaskIntoConstraints = false
        distCard.addSubview(dStack)
        pin(dStack, in: distCard, inset: 14)
        stack.addArrangedSubview(distCard)

        // 3. 在管基金（去除了「买入」，改为主题色「+ 自选 / ✓ 已自选」，点击行进基金详情）
        let fundsCard = makeCard()
        fundsStack.axis = .vertical; fundsStack.spacing = 14; fundsStack.translatesAutoresizingMaskIntoConstraints = false
        fundsCard.addSubview(fundsStack)
        pin(fundsStack, in: fundsCard, inset: 14)
        stack.addArrangedSubview(fundsCard)

        renderManagedFunds()
    }

    @objc private func toggleBio() {
        bioExpanded.toggle()
        bioLabel.text = bioExpanded ? manager.fullBio : manager.shortBio
        bioToggleBtn.setTitle(bioExpanded ? "收起 ⌃" : "展开更多 ⌄", for: .normal)
    }

    private func renderManagedFunds() {
        fundsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        fundsStack.addArrangedSubview(makeTitle("在管基金"))
        for (idx, item) in manager.managedFunds.enumerated() {
            if idx > 0 {
                let d = UIView(); d.backgroundColor = .separator; d.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                fundsStack.addArrangedSubview(d)
            }
            let titleCtrl = UIControl()
            let name = UILabel(); name.text = item.quote.name; name.font = .systemFont(ofSize: 15, weight: .bold); name.numberOfLines = 2
            let chev = UIImageView(image: UIImage(systemName: "chevron.right")); chev.tintColor = .tertiaryLabel
            let tRow = UIStackView(arrangedSubviews: [name, UIView(), chev]); tRow.axis = .horizontal; tRow.alignment = .center; tRow.isUserInteractionEnabled = false; tRow.translatesAutoresizingMaskIntoConstraints = false
            titleCtrl.addSubview(tRow); pin(tRow, in: titleCtrl, inset: 0)
            titleCtrl.addAction(UIAction { [weak self] _ in
                MarketStore.shared.recordRecentFund(id: item.quote.id)
                self?.navigationController?.pushViewController(MarketFundDetailViewController(quote: item.quote), animated: true)
            }, for: .touchUpInside)

            let tagsRow = UIStackView(); tagsRow.axis = .horizontal; tagsRow.spacing = 6
            for tag in item.tags {
                let l = UILabel(); l.text = " \(tag) "; l.font = .systemFont(ofSize: 10.5, weight: .semibold)
                l.textColor = MarketTheme.primaryColor; l.backgroundColor = MarketTheme.primarySoftBackground
                l.layer.cornerRadius = 5; l.clipsToBounds = true
                tagsRow.addArrangedSubview(l)
            }
            tagsRow.addArrangedSubview(UIView())

            let watched = MarketStore.shared.isWatched(item.quote.id)
            let watchBtn = UIButton(type: .system)
            watchBtn.setTitle(watched ? "✓ 已自选" : "+ 自选", for: .normal)
            watchBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
            watchBtn.setTitleColor(watched ? .secondaryLabel : .white, for: .normal)
            watchBtn.backgroundColor = watched ? MarketTheme.softFill : MarketTheme.primaryColor
            watchBtn.layer.cornerRadius = 16
            watchBtn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 14, bottom: 7, right: 14)
            watchBtn.addAction(UIAction { [weak self] _ in
                MarketStore.shared.toggleWatch(item.quote)
                self?.renderManagedFunds()
            }, for: .touchUpInside)

            let botRow = UIStackView(arrangedSubviews: [
                makeStatCol("近三年涨跌幅", MarketTheme.formatPercent(item.threeYearPct), MarketTheme.changeColor(for: item.threeYearPct)),
                makeStatCol("任期回报", MarketTheme.formatPercent(item.tenureReturnPct), MarketTheme.changeColor(for: item.tenureReturnPct)),
                UIView(),
                watchBtn,
            ])
            botRow.axis = .horizontal; botRow.alignment = .center; botRow.spacing = 12

            let block = UIStackView(arrangedSubviews: [titleCtrl, tagsRow, botRow])
            block.axis = .vertical; block.spacing = 8
            fundsStack.addArrangedSubview(block)
        }
    }

    private func makeStatCol(_ k: String, _ v: String, _ col: UIColor) -> UIView {
        let vl = UILabel(); vl.text = v; vl.font = .monospacedDigitSystemFont(ofSize: 16, weight: .heavy); vl.textColor = col
        let kl = UILabel(); kl.text = k; kl.font = .systemFont(ofSize: 11); kl.textColor = .secondaryLabel
        let s = UIStackView(arrangedSubviews: [vl, kl]); s.axis = .vertical; s.spacing = 3
        return s
    }

    private func makeTitle(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 15, weight: .bold); return l }
    private func makeSub(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.font = .systemFont(ofSize: 11.5); l.textColor = .secondaryLabel; return l }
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
        startButton.contentEdgeInsets = UIEdgeInsets(top: 10, left: 28, bottom: 10, right: 28)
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
            chip.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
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
