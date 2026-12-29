//
//  FundHolidayTradingRulesViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/29.
//

import UIKit

// MARK: - 法定节假日基金交易规则模型与动态日历引擎

struct FundHolidayRuleRow: Equatable {
    let rangeTitle: String
    let startTimeText: String
    let endTimeText: String
    let navPriceTitle: String
    let confirmDateTitle: String
}

struct FundHolidayRuleSchedule: Equatable {
    let id: String
    let holidayName: String
    let closureSummary: String
    let noticeBannerText: String
    let buyRows: [FundHolidayRuleRow]
    let sellRows: [FundHolidayRuleRow]
}

enum FundHolidayTradingCalendar {
    private static let dismissedKeyPrefix = "ZhiXing.FundHoldings.dismissedHoliday."

    private struct RawHolidaySpec {
        let id: String
        let name: String
        /// 休市起止（含连休周末，yyyy-MM-dd）
        let closeStart: String
        let closeEnd: String
        /// 节前最后 3 个交易日 [T-2, T-1, T0]（yyyy-MM-dd）
        let preTradingDays: (String, String, String)
        /// 节后前 2 个交易日 [R1, R2]（yyyy-MM-dd）
        let postTradingDays: (String, String)
    }

    /// 覆盖 2026–2027 全年法定节假日（元旦 / 春节 / 清明 / 劳动节 / 端午 / 中秋 / 国庆）
    /// 每个假期自动按实际休市与复市交易日生成不同的买入/卖出净值与确认时间表
    private static let specs: [RawHolidaySpec] = [
        // 2026 年节假日
        RawHolidaySpec(
            id: "2026-newyear",
            name: "元旦假期",
            closeStart: "2026-01-01", closeEnd: "2026-01-04",
            preTradingDays: ("2025-12-29", "2025-12-30", "2025-12-31"),
            postTradingDays: ("2026-01-05", "2026-01-06")
        ),
        RawHolidaySpec(
            id: "2026-spring",
            name: "春节假期",
            closeStart: "2026-02-15", closeEnd: "2026-02-23",
            preTradingDays: ("2026-02-11", "2026-02-12", "2026-02-13"),
            postTradingDays: ("2026-02-24", "2026-02-25")
        ),
        RawHolidaySpec(
            id: "2026-qingming",
            name: "清明假期",
            closeStart: "2026-04-04", closeEnd: "2026-04-06",
            preTradingDays: ("2026-04-01", "2026-04-02", "2026-04-03"),
            postTradingDays: ("2026-04-07", "2026-04-08")
        ),
        RawHolidaySpec(
            id: "2026-labor",
            name: "劳动节假期",
            closeStart: "2026-05-01", closeEnd: "2026-05-05",
            preTradingDays: ("2026-04-28", "2026-04-29", "2026-04-30"),
            postTradingDays: ("2026-05-06", "2026-05-07")
        ),
        RawHolidaySpec(
            id: "2026-dragonboat",
            name: "端午假期",
            closeStart: "2026-06-19", closeEnd: "2026-06-21",
            preTradingDays: ("2026-06-16", "2026-06-17", "2026-06-18"),
            postTradingDays: ("2026-06-22", "2026-06-23")
        ),
        RawHolidaySpec(
            id: "2026-midautumn",
            name: "中秋假期",
            closeStart: "2026-09-25", closeEnd: "2026-09-27",
            preTradingDays: ("2026-09-22", "2026-09-23", "2026-09-24"),
            postTradingDays: ("2026-09-28", "2026-09-29")
        ),
        RawHolidaySpec(
            id: "2026-national",
            name: "国庆假期",
            closeStart: "2026-10-01", closeEnd: "2026-10-07",
            preTradingDays: ("2026-09-28", "2026-09-29", "2026-09-30"),
            postTradingDays: ("2026-10-08", "2026-10-09")
        ),
        // 2027 年节假日
        RawHolidaySpec(
            id: "2027-newyear",
            name: "元旦假期",
            closeStart: "2027-01-01", closeEnd: "2027-01-03",
            preTradingDays: ("2026-12-29", "2026-12-30", "2026-12-31"),
            postTradingDays: ("2027-01-04", "2027-01-05")
        ),
        RawHolidaySpec(
            id: "2027-spring",
            name: "春节假期",
            closeStart: "2027-02-05", closeEnd: "2027-02-14",
            preTradingDays: ("2027-02-02", "2027-02-03", "2027-02-04"),
            postTradingDays: ("2027-02-15", "2027-02-16")
        ),
        RawHolidaySpec(
            id: "2027-qingming",
            name: "清明假期",
            closeStart: "2027-04-03", closeEnd: "2027-04-05",
            preTradingDays: ("2027-03-31", "2027-04-01", "2027-04-02"),
            postTradingDays: ("2027-04-06", "2027-04-07")
        ),
        RawHolidaySpec(
            id: "2027-labor",
            name: "劳动节假期",
            closeStart: "2027-05-01", closeEnd: "2027-05-05",
            preTradingDays: ("2027-04-28", "2027-04-29", "2027-04-30"),
            postTradingDays: ("2027-05-06", "2027-05-07")
        ),
        RawHolidaySpec(
            id: "2027-dragonboat",
            name: "端午假期",
            closeStart: "2027-06-09", closeEnd: "2027-06-11",
            preTradingDays: ("2027-06-06", "2027-06-07", "2027-06-08"),
            postTradingDays: ("2027-06-14", "2027-06-15")
        ),
        RawHolidaySpec(
            id: "2027-midautumn",
            name: "中秋假期",
            closeStart: "2027-09-15", closeEnd: "2027-09-17",
            preTradingDays: ("2027-09-12", "2027-09-13", "2027-09-14"),
            postTradingDays: ("2027-09-20", "2027-09-21")
        ),
        RawHolidaySpec(
            id: "2027-national",
            name: "国庆假期",
            closeStart: "2027-10-01", closeEnd: "2027-10-07",
            preTradingDays: ("2027-09-28", "2027-09-29", "2027-09-30"),
            postTradingDays: ("2027-10-08", "2027-10-09")
        ),
    ]

    private static let ymdFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let cnMDFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "M月d日"
        return f
    }()

    /// 返回当前日期处于临近假期窗口（休市前 6 天起至假期结束当日）内的假期交易规则；非假期窗口返回 nil
    static func activeHoliday(on date: Date = Date()) -> FundHolidayRuleSchedule? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let today = cal.startOfDay(for: date)

        for spec in specs {
            guard let start = ymdFormatter.date(from: spec.closeStart),
                  let end = ymdFormatter.date(from: spec.closeEnd),
                  let noticeStart = cal.date(byAdding: .day, value: -6, to: start)
            else { continue }

            if today >= noticeStart && today <= end {
                return buildSchedule(from: spec)
            }
        }
        return nil
    }

    static func isDismissed(holidayId: String) -> Bool {
        UserDefaults.standard.bool(forKey: dismissedKeyPrefix + holidayId)
    }

    static func markDismissed(holidayId: String) {
        UserDefaults.standard.set(true, forKey: dismissedKeyPrefix + holidayId)
    }

    private static func md(_ ymd: String) -> String {
        guard let d = ymdFormatter.date(from: ymd) else { return ymd }
        return cnMDFormatter.string(from: d)
    }

    private static func buildSchedule(from spec: RawHolidaySpec) -> FundHolidayRuleSchedule {
        let d0 = md(spec.preTradingDays.0)
        let d1 = md(spec.preTradingDays.1)
        let d2 = md(spec.preTradingDays.2)
        let r1 = md(spec.postTradingDays.0)
        let r2 = md(spec.postTradingDays.1)

        let rows: [FundHolidayRuleRow] = [
            FundHolidayRuleRow(
                rangeTitle: "\(d0) - \(d1)",
                startTimeText: "15:00",
                endTimeText: "15:00",
                navPriceTitle: "按\(d1)",
                confirmDateTitle: d2
            ),
            FundHolidayRuleRow(
                rangeTitle: "\(d1) - \(d2)",
                startTimeText: "15:00",
                endTimeText: "15:00",
                navPriceTitle: "按\(d2)",
                confirmDateTitle: r1
            ),
            FundHolidayRuleRow(
                rangeTitle: "\(d2) - \(r1)",
                startTimeText: "15:00",
                endTimeText: "15:00",
                navPriceTitle: "按\(r1)",
                confirmDateTitle: r2
            ),
        ]

        let closure = "休市安排：\(md(spec.closeStart)) — \(md(spec.closeEnd))（\(r1)恢复交易）"
        return FundHolidayRuleSchedule(
            id: spec.id,
            holidayName: spec.name,
            closureSummary: closure,
            noticeBannerText: "你关注的\(spec.name)基金交易规则介绍来啦，请查收",
            buyRows: rows,
            sellRows: rows
        )
    }
}

// MARK: - 假期基金交易须知详情页（对齐图 3 / 图 4，滚动时顶部导航栏固定常驻，适配浅色/深色/液态玻璃）

final class FundHolidayTradingRulesViewController: UIViewController, UIScrollViewDelegate {
    private let schedule: FundHolidayRuleSchedule

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    // 固定顶部导航栏（滚过头图后自动浮现磨砂底栏 + 标题，永不消失）
    private let pinnedNavContainer = UIView()
    private let pinnedNavBlurView = UIVisualEffectView(effect: nil)
    private let pinnedNavTintView = UIView()
    private let pinnedNavHairline = UIView()
    private let backButton = UIButton(type: .system)
    private let pinnedTitleLabel = UILabel()
    private var isNavScrolled = false

    private let heroBannerView = UIView()
    private let heroGradientLayer = CAGradientLayer()
    private var tableCardViews: [UIView] = []
    private var noteContainerViews: [UIView] = []
    private var tableHeaderRows: [UIView] = []

    init(schedule: FundHolidayRuleSchedule) {
        self.schedule = schedule
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        isNavScrolled ? .default : .lightContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view)

        setupScrollAndContent()
        setupPinnedNavigationBar()
        refreshAppearance()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if let top = navigationController?.topViewController,
           !(top is MarketFundHoldingsViewController),
           !(top is MarketFundDetailViewController)
        {
            navigationController?.setNavigationBarHidden(false, animated: animated)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        heroGradientLayer.frame = heroBannerView.bounds
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshAppearance()
        }
    }

    @objc private func handleAppearanceChanged() {
        view.backgroundColor = FundSurfaceTheme.pageBackground
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        refreshAppearance()
    }

    // MARK: - 固定顶部导航栏

    private func setupPinnedNavigationBar() {
        pinnedNavContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pinnedNavContainer)

        pinnedNavBlurView.translatesAutoresizingMaskIntoConstraints = false
        pinnedNavContainer.addSubview(pinnedNavBlurView)

        pinnedNavTintView.translatesAutoresizingMaskIntoConstraints = false
        pinnedNavContainer.addSubview(pinnedNavTintView)

        pinnedNavHairline.backgroundColor = FundSurfaceTheme.divider
        pinnedNavHairline.alpha = 0
        pinnedNavHairline.translatesAutoresizingMaskIntoConstraints = false
        pinnedNavContainer.addSubview(pinnedNavHairline)

        let navRow = UIView()
        navRow.translatesAutoresizingMaskIntoConstraints = false
        pinnedNavContainer.addSubview(navRow)

        backButton.setImage(
            UIImage(
                systemName: "chevron.backward",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
            ),
            for: .normal
        )
        backButton.layer.cornerRadius = 17
        backButton.layer.cornerCurve = .continuous
        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.addAction(UIAction { [weak self] _ in
            self?.navigationController?.popViewController(animated: true)
        }, for: .touchUpInside)

        pinnedTitleLabel.text = "\(schedule.holidayName) · 基金交易须知"
        pinnedTitleLabel.font = .systemFont(ofSize: 16, weight: .bold)
        pinnedTitleLabel.textAlignment = .center
        pinnedTitleLabel.alpha = 0
        pinnedTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        navRow.addSubview(backButton)
        navRow.addSubview(pinnedTitleLabel)

        NSLayoutConstraint.activate([
            pinnedNavContainer.topAnchor.constraint(equalTo: view.topAnchor),
            pinnedNavContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pinnedNavContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pinnedNavContainer.bottomAnchor.constraint(equalTo: navRow.bottomAnchor),

            pinnedNavBlurView.topAnchor.constraint(equalTo: pinnedNavContainer.topAnchor),
            pinnedNavBlurView.leadingAnchor.constraint(equalTo: pinnedNavContainer.leadingAnchor),
            pinnedNavBlurView.trailingAnchor.constraint(equalTo: pinnedNavContainer.trailingAnchor),
            pinnedNavBlurView.bottomAnchor.constraint(equalTo: pinnedNavContainer.bottomAnchor),

            pinnedNavTintView.topAnchor.constraint(equalTo: pinnedNavContainer.topAnchor),
            pinnedNavTintView.leadingAnchor.constraint(equalTo: pinnedNavContainer.leadingAnchor),
            pinnedNavTintView.trailingAnchor.constraint(equalTo: pinnedNavContainer.trailingAnchor),
            pinnedNavTintView.bottomAnchor.constraint(equalTo: pinnedNavContainer.bottomAnchor),

            navRow.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            navRow.leadingAnchor.constraint(equalTo: pinnedNavContainer.leadingAnchor),
            navRow.trailingAnchor.constraint(equalTo: pinnedNavContainer.trailingAnchor),
            navRow.heightAnchor.constraint(equalToConstant: 44),

            backButton.leadingAnchor.constraint(equalTo: navRow.leadingAnchor, constant: 14),
            backButton.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            backButton.widthAnchor.constraint(equalToConstant: 34),
            backButton.heightAnchor.constraint(equalToConstant: 34),

            pinnedTitleLabel.centerXAnchor.constraint(equalTo: navRow.centerXAnchor),
            pinnedTitleLabel.centerYAnchor.constraint(equalTo: navRow.centerYAnchor),
            pinnedTitleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: backButton.trailingAnchor, constant: 10),
            pinnedTitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: navRow.trailingAnchor, constant: -56),

            pinnedNavHairline.leadingAnchor.constraint(equalTo: pinnedNavContainer.leadingAnchor),
            pinnedNavHairline.trailingAnchor.constraint(equalTo: pinnedNavContainer.trailingAnchor),
            pinnedNavHairline.bottomAnchor.constraint(equalTo: pinnedNavContainer.bottomAnchor),
            pinnedNavHairline.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale),
        ])
    }

    // MARK: - 主体滚动内容

    private func setupScrollAndContent() {
        scrollView.delegate = self
        scrollView.backgroundColor = .clear
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = 0
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -36),
        ])

        // 1. 暖橙节日头图
        buildHeroBanner()
        contentStack.addArrangedSubview(heroBannerView)

        // 2. 正文区（买入表 + 说明 + 卖出表 + 说明）
        let bodyWrap = UIView()
        bodyWrap.backgroundColor = .clear
        let bodyStack = UIStackView()
        bodyStack.axis = .vertical
        bodyStack.spacing = 12
        bodyStack.translatesAutoresizingMaskIntoConstraints = false
        bodyWrap.addSubview(bodyStack)

        NSLayoutConstraint.activate([
            bodyStack.topAnchor.constraint(equalTo: bodyWrap.topAnchor, constant: 18),
            bodyStack.leadingAnchor.constraint(equalTo: bodyWrap.leadingAnchor, constant: 16),
            bodyStack.trailingAnchor.constraint(equalTo: bodyWrap.trailingAnchor, constant: -16),
            bodyStack.bottomAnchor.constraint(equalTo: bodyWrap.bottomAnchor),
        ])

        bodyStack.addArrangedSubview(makeSectionTitle("买入"))
        bodyStack.addArrangedSubview(makeRuleTableCard(
            headers: ("买入时间", "买入价格", "确认时间"),
            rows: schedule.buyRows
        ))
        let buyNote = makeNoteBox(
            prefix: "注：",
            bodyBeforeHighlight: "上述规则适用于普通基金；QDII、香港基金、FOF基金的买入确认时间请以页面提示为准；",
            highlighted: "周末及法定节假日期间基金单位净值不更新，故您的资产不会变，请您不用担心噢~"
        )
        bodyStack.addArrangedSubview(buyNote)
        bodyStack.setCustomSpacing(24, after: buyNote)

        bodyStack.addArrangedSubview(makeSectionTitle("卖出"))
        bodyStack.addArrangedSubview(makeRuleTableCard(
            headers: ("卖出时间", "卖出价格", "资金到账时间"),
            rows: schedule.sellRows
        ))
        bodyStack.addArrangedSubview(makeNoteBox(
            prefix: "注：",
            bodyBeforeHighlight: "上述规则适用于普通基金卖出；QDII、香港基金、FOF基金的卖出到账时间请以页面提示为准；",
            highlighted: "卖出到账时间无法人工加急，请您合理安排好操作时间噢~"
        ))

        contentStack.addArrangedSubview(bodyWrap)
    }

    private func buildHeroBanner() {
        heroBannerView.clipsToBounds = true
        heroGradientLayer.startPoint = CGPoint(x: 0, y: 0)
        heroGradientLayer.endPoint = CGPoint(x: 1, y: 1)
        heroBannerView.layer.insertSublayer(heroGradientLayer, at: 0)

        let titleLabel = UILabel()
        titleLabel.text = schedule.holidayName
        titleLabel.font = .systemFont(ofSize: 26, weight: .heavy)
        titleLabel.textColor = .white

        let subtitleLabel = UILabel()
        subtitleLabel.text = "基金交易须知"
        subtitleLabel.font = .systemFont(ofSize: 16.5, weight: .medium)
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.94)

        let chipLabel = UILabel()
        chipLabel.text = schedule.closureSummary
        chipLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        chipLabel.textColor = .white
        chipLabel.translatesAutoresizingMaskIntoConstraints = false

        let chipPill = UIView()
        chipPill.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        chipPill.layer.cornerRadius = 12
        chipPill.layer.cornerCurve = .continuous
        chipPill.addSubview(chipLabel)
        NSLayoutConstraint.activate([
            chipLabel.topAnchor.constraint(equalTo: chipPill.topAnchor, constant: 5),
            chipLabel.bottomAnchor.constraint(equalTo: chipPill.bottomAnchor, constant: -5),
            chipLabel.leadingAnchor.constraint(equalTo: chipPill.leadingAnchor, constant: 11),
            chipLabel.trailingAnchor.constraint(equalTo: chipPill.trailingAnchor, constant: -11),
        ])

        let chipRow = UIStackView(arrangedSubviews: [chipPill, UIView()])
        chipRow.axis = .horizontal

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, chipRow])
        stack.axis = .vertical
        stack.spacing = 6
        stack.setCustomSpacing(12, after: subtitleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        heroBannerView.addSubview(stack)

        let topPad: CGFloat = (UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.safeAreaInsets.top }
            .first ?? 48) + 52

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: heroBannerView.topAnchor, constant: topPad),
            stack.leadingAnchor.constraint(equalTo: heroBannerView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: heroBannerView.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: heroBannerView.bottomAnchor, constant: -24),
        ])
    }

    private func makeSectionTitle(_ title: String) -> UIView {
        let bar = UIView()
        bar.backgroundColor = UIColor(red: 0.976, green: 0.451, blue: 0.086, alpha: 1)
        bar.layer.cornerRadius = 1.75
        bar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            bar.widthAnchor.constraint(equalToConstant: 3.5),
            bar.heightAnchor.constraint(equalToConstant: 16),
        ])

        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 17, weight: .bold)
        label.textColor = .label

        let row = UIStackView(arrangedSubviews: [bar, label, UIView()])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8
        return row
    }

    private func makeRuleTableCard(
        headers: (String, String, String),
        rows: [FundHolidayRuleRow]
    ) -> UIView {
        let card = UIView()
        card.layer.cornerRadius = 14
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        card.zx_configureGlassSurface(
            cornerRadius: 14,
            level: .regular,
            solidBackground: FundSurfaceTheme.cardBackground,
            showsShadow: false
        )
        tableCardViews.append(card)

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: card.topAnchor),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])

        // 表头行
        let headRow = makeThreeColumnRow(
            left: makeHeaderCell(headers.0),
            mid: makeHeaderCell(headers.1),
            right: makeHeaderCell(headers.2),
            isHeader: true
        )
        tableHeaderRows.append(headRow)
        stack.addArrangedSubview(headRow)

        for row in rows {
            stack.addArrangedSubview(makeHairline())
            let leftCell = makeTimeRangeCell(range: row.rangeTitle, start: row.startTimeText, end: row.endTimeText)
            let midCell = makeTwoLineCell(main: row.navPriceTitle, sub: "基金净值计算", showQianBadge: false)
            let rightCell = makeTwoLineCell(main: row.confirmDateTitle, sub: "24:00", showQianBadge: true)
            stack.addArrangedSubview(makeThreeColumnRow(left: leftCell, mid: midCell, right: rightCell, isHeader: false))
        }

        return card
    }

    private func makeThreeColumnRow(left: UIView, mid: UIView, right: UIView, isHeader: Bool) -> UIView {
        let wrap = UIView()
        let v1 = makeVerticalHairline()
        let v2 = makeVerticalHairline()
        [left, v1, mid, v2, right].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            wrap.addSubview($0)
        }
        let vPad: CGFloat = isHeader ? 11 : 13
        NSLayoutConstraint.activate([
            left.topAnchor.constraint(equalTo: wrap.topAnchor, constant: vPad),
            left.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -vPad),
            left.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 4),
            left.widthAnchor.constraint(equalTo: wrap.widthAnchor, multiplier: 0.42),

            v1.leadingAnchor.constraint(equalTo: left.trailingAnchor),
            v1.topAnchor.constraint(equalTo: wrap.topAnchor),
            v1.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),

            mid.topAnchor.constraint(equalTo: wrap.topAnchor, constant: vPad),
            mid.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -vPad),
            mid.leadingAnchor.constraint(equalTo: v1.trailingAnchor, constant: 4),
            mid.widthAnchor.constraint(equalTo: wrap.widthAnchor, multiplier: 0.30),

            v2.leadingAnchor.constraint(equalTo: mid.trailingAnchor),
            v2.topAnchor.constraint(equalTo: wrap.topAnchor),
            v2.bottomAnchor.constraint(equalTo: wrap.bottomAnchor),

            right.topAnchor.constraint(equalTo: wrap.topAnchor, constant: vPad),
            right.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -vPad),
            right.leadingAnchor.constraint(equalTo: v2.trailingAnchor, constant: 4),
            right.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -4),
        ])
        return wrap
    }

    private func makeHeaderCell(_ text: String) -> UIView {
        let lbl = UILabel()
        lbl.text = text
        lbl.font = .systemFont(ofSize: 12.5, weight: .semibold)
        lbl.textColor = .secondaryLabel
        lbl.textAlignment = .center
        return lbl
    }

    private func makeTimeRangeCell(range: String, start: String, end: String) -> UIView {
        let topLbl = UILabel()
        topLbl.text = range
        topLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        topLbl.textColor = .label
        topLbl.textAlignment = .center
        topLbl.adjustsFontSizeToFitWidth = true
        topLbl.minimumScaleFactor = 0.82

        let startLbl = UILabel()
        startLbl.text = start
        startLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        startLbl.textColor = .secondaryLabel

        let endLbl = UILabel()
        endLbl.text = end
        endLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        endLbl.textColor = .secondaryLabel

        let subRow = UIStackView(arrangedSubviews: [startLbl, endLbl, makeQianBadge()])
        subRow.axis = .horizontal
        subRow.alignment = .center
        subRow.spacing = 4
        subRow.setCustomSpacing(12, after: startLbl)

        let col = UIStackView(arrangedSubviews: [topLbl, subRow])
        col.axis = .vertical
        col.alignment = .center
        col.spacing = 4
        return col
    }

    private func makeTwoLineCell(main: String, sub: String, showQianBadge: Bool) -> UIView {
        let topLbl = UILabel()
        topLbl.text = main
        topLbl.font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        topLbl.textColor = .label
        topLbl.textAlignment = .center
        topLbl.adjustsFontSizeToFitWidth = true
        topLbl.minimumScaleFactor = 0.85

        let subLbl = UILabel()
        subLbl.text = sub
        subLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .regular)
        subLbl.textColor = .secondaryLabel

        let bottomView: UIView
        if showQianBadge {
            let row = UIStackView(arrangedSubviews: [subLbl, makeQianBadge()])
            row.axis = .horizontal
            row.alignment = .center
            row.spacing = 3
            bottomView = row
        } else {
            bottomView = subLbl
        }

        let col = UIStackView(arrangedSubviews: [topLbl, bottomView])
        col.axis = .vertical
        col.alignment = .center
        col.spacing = 4
        return col
    }

    private func makeQianBadge() -> UIView {
        let badge = UILabel()
        badge.text = "前"
        badge.font = .systemFont(ofSize: 9.5, weight: .bold)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = UIColor(red: 0.976, green: 0.451, blue: 0.086, alpha: 1)
        badge.layer.cornerRadius = 7.5
        badge.clipsToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 15),
            badge.heightAnchor.constraint(equalToConstant: 15),
        ])
        return badge
    }

    private func makeNoteBox(prefix: String, bodyBeforeHighlight: String, highlighted: String) -> UIView {
        let box = UIView()
        box.layer.cornerRadius = 10
        box.layer.cornerCurve = .continuous
        noteContainerViews.append(box)

        let orange = UIColor { tc in
            tc.userInterfaceStyle == .dark
                ? UIColor(red: 0.984, green: 0.573, blue: 0.235, alpha: 1)
                : UIColor(red: 0.918, green: 0.345, blue: 0.047, alpha: 1)
        }
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 4.5
        let attr = NSMutableAttributedString(
            string: prefix,
            attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: orange, .paragraphStyle: para]
        )
        attr.append(NSAttributedString(
            string: bodyBeforeHighlight,
            attributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.secondaryLabel, .paragraphStyle: para]
        ))
        attr.append(NSAttributedString(
            string: highlighted,
            attributes: [.font: UIFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: orange, .paragraphStyle: para]
        ))

        let lbl = UILabel()
        lbl.attributedText = attr
        lbl.numberOfLines = 0
        lbl.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(lbl)
        NSLayoutConstraint.activate([
            lbl.topAnchor.constraint(equalTo: box.topAnchor, constant: 11),
            lbl.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 13),
            lbl.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -13),
            lbl.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -11),
        ])
        return box
    }

    private func makeHairline() -> UIView {
        let v = UIView()
        v.backgroundColor = FundSurfaceTheme.divider
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        return v
    }

    private func makeVerticalHairline() -> UIView {
        let v = UIView()
        v.backgroundColor = FundSurfaceTheme.divider
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 1.0 / UIScreen.main.scale).isActive = true
        return v
    }

    // MARK: - 滚动与外观刷新

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let shouldScrollStyle = scrollView.contentOffset.y > 42
        if shouldScrollStyle != isNavScrolled {
            isNavScrolled = shouldScrollStyle
            UIView.animate(withDuration: 0.20) {
                self.applyNavScrollState()
            }
            setNeedsStatusBarAppearanceUpdate()
        }
    }

    private func refreshAppearance() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glass = AppGlassTheme.isEnabled

        let c1 = UIColor(red: 0.976, green: 0.451, blue: 0.086, alpha: glass ? 0.88 : 1.0)
        let c2 = UIColor(red: 0.918, green: 0.345, blue: 0.047, alpha: glass ? 0.78 : 1.0)
        heroGradientLayer.colors = [c1.cgColor, c2.cgColor]

        let headBg: UIColor = isDark
            ? UIColor(red: 0.96, green: 0.62, blue: 0.04, alpha: glass ? 0.16 : 0.13)
            : UIColor(red: 1.00, green: 0.976, blue: 0.933, alpha: glass ? 0.74 : 1.0)
        tableHeaderRows.forEach { $0.backgroundColor = headBg }

        let noteBg = FundSurfaceTheme.subtleFill
        noteContainerViews.forEach { $0.backgroundColor = noteBg }
        tableCardViews.forEach { $0.zx_refreshGlassSurfaceIfNeeded() }

        applyNavScrollState()
    }

    private func applyNavScrollState() {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glass = AppGlassTheme.isEnabled
        if isNavScrolled {
            pinnedNavBlurView.effect = AppGlassTheme.blurEffect(level: .elevated)
            pinnedNavTintView.backgroundColor = glass
                ? (isDark ? UIColor(red: 0.06, green: 0.08, blue: 0.13, alpha: 0.68) : UIColor.white.withAlphaComponent(0.72))
                : FundSurfaceTheme.cardBackground.withAlphaComponent(0.96)
            pinnedNavHairline.alpha = 1
            pinnedTitleLabel.alpha = 1
            pinnedTitleLabel.textColor = .label
            backButton.tintColor = .label
            backButton.backgroundColor = glass
                ? (isDark ? UIColor.white.withAlphaComponent(0.10) : UIColor.white.withAlphaComponent(0.60))
                : FundSurfaceTheme.subtleFill
        } else {
            pinnedNavBlurView.effect = nil
            pinnedNavTintView.backgroundColor = .clear
            pinnedNavHairline.alpha = 0
            pinnedTitleLabel.alpha = 0
            backButton.tintColor = .white
            backButton.backgroundColor = UIColor.white.withAlphaComponent(0.20)
        }
    }
}
