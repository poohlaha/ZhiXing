//
//  MyTodosViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 我的待办页面
/// 支持按日历周/月视图筛选、状态筛选、新建、修改、删除以及将历史未完成待办一键移到今天
/// 全面适配浅色与深色模式
final class MyTodosViewController: UIViewController {
    // MARK: - 外部可配置初始状态

    var initialFilter: HomeTodoFilter = .all
    var initialSelectedDate: Date?

    // MARK: - 数据与状态

    private var currentFilter: HomeTodoFilter = .all
    private var selectedDate: Date?
    private var displayAnchorDate: Date = .init()
    private var isCalendarExpanded = false
    private var dayGroups: [HomeTodoDayGroup] = []
    private var dayStatusMap: [Date: HomeTodoDayStatus] = [:]
    private var calendarDates: [Date?] = []

    // MARK: - 导航栏右侧按钮引用

    private var moreNavButton: UIButton?

    // MARK: - 主列表与头部容器

    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let headerContainer = UIView()
    private let headerStackView = UIStackView()

    // MARK: - 统计卡片

    private let statsCardView = UIView()
    private let pendingStatValueLabel = UILabel()
    private let todayStatValueLabel = UILabel()
    private let overdueStatValueLabel = UILabel()

    // MARK: - 日历卡片

    private let calendarCardView = UIView()
    private let prevPeriodButton = UIButton(type: .system)
    private let monthTitleButton = UIButton(type: .system)
    private let nextPeriodButton = UIButton(type: .system)
    private let clearDateButton = UIButton(type: .system)
    private let expandToggleButton = UIButton(type: .system)
    private let calendarGridStackView = UIStackView()

    // MARK: - 分段筛选

    private let filterBarContainer = UIView()
    private let filterIndicatorView = UIView()
    private var filterButtons: [UIButton] = []
    private var filterIndicatorLeading: NSLayoutConstraint?
    private let filterTitles = ["全部", "未完成", "已完成"]

    // MARK: - 空状态

    private let emptyStateView = UIView()
    private let emptyMessageLabel = UILabel()
    private let emptyAddButton = UIButton(type: .system)

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        currentFilter = initialFilter
        selectedDate = initialSelectedDate
        if let initialSelectedDate {
            displayAnchorDate = initialSelectedDate
        }

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupTableView()
        setupHeaderViews()
        setupEmptyStateView()
        setupObservers()

        updateFilterTabSelection(index: currentFilter.rawValue, animated: false)
        reloadAllData()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        reloadAllData()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateTableHeaderLayout()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            rebuildCalendarGrid()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 17, weight: .regular)

        let addButton = UIButton(type: .system)
        addButton.setImage(UIImage(systemName: "plus", withConfiguration: symbolConfig), for: .normal)
        addButton.tintColor = .label
        addButton.accessibilityLabel = "新建待办"
        addButton.addTarget(self, action: #selector(addTodoTapped), for: .touchUpInside)
        addButton.translatesAutoresizingMaskIntoConstraints = false

        let moreButton = UIButton(type: .system)
        moreButton.setImage(UIImage(systemName: "ellipsis", withConfiguration: symbolConfig), for: .normal)
        moreButton.tintColor = .label
        moreButton.contentHorizontalAlignment = .trailing
        moreButton.accessibilityLabel = "更多操作"
        moreButton.addTarget(self, action: #selector(moreMenuTapped), for: .touchUpInside)
        moreButton.translatesAutoresizingMaskIntoConstraints = false
        moreNavButton = moreButton

        let rightStack = UIStackView(arrangedSubviews: [addButton, moreButton])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 4
        rightStack.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            addButton.widthAnchor.constraint(equalToConstant: 32),
            addButton.heightAnchor.constraint(equalToConstant: 36),
            moreButton.widthAnchor.constraint(equalToConstant: 32),
            moreButton.heightAnchor.constraint(equalToConstant: 36),
        ])

        setupCustomNavigationBar(
            title: "我的待办",
            rightCustomView: rightStack
        )
    }

    // MARK: - 列表初始化

    private func setupTableView() {
        tableView.backgroundColor = SettingsStyle.pageBackgroundColor
        tableView.separatorColor = SettingsStyle.separatorColor
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 48, bottom: 0, right: 16)
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(MyTodoTableViewCell.self, forCellReuseIdentifier: MyTodoTableViewCell.reuseIdentifier)
        tableView.keyboardDismissMode = .onDrag
        tableView.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 15.0, *) {
            tableView.sectionHeaderTopPadding = 8
        }

        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    // MARK: - 头部区域（统计 + 可折叠日历 + 分段筛选）

    private func setupHeaderViews() {
        headerStackView.axis = .vertical
        headerStackView.spacing = 12
        headerStackView.translatesAutoresizingMaskIntoConstraints = false
        headerContainer.addSubview(headerStackView)

        NSLayoutConstraint.activate([
            headerStackView.topAnchor.constraint(equalTo: headerContainer.topAnchor, constant: 12),
            headerStackView.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor, constant: 16),
            headerStackView.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor, constant: -16),
            headerStackView.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor, constant: -8),
        ])

        setupStatsCard()
        setupCalendarCard()
        setupFilterSegment()

        tableView.tableHeaderView = headerContainer
    }

    private func setupStatsCard() {
        statsCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        statsCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        statsCardView.translatesAutoresizingMaskIntoConstraints = false

        let rowStack = UIStackView()
        rowStack.axis = .horizontal
        rowStack.distribution = .fillEqually
        rowStack.translatesAutoresizingMaskIntoConstraints = false

        let pendingBox = makeStatItem(
            valueLabel: pendingStatValueLabel,
            valueColor: AppTheme.primaryColor,
            caption: "全部未完成",
            action: #selector(pendingStatTapped)
        )
        let todayBox = makeStatItem(
            valueLabel: todayStatValueLabel,
            valueColor: .label,
            caption: "今日进度",
            action: #selector(todayStatTapped)
        )
        let overdueBox = makeStatItem(
            valueLabel: overdueStatValueLabel,
            valueColor: .systemOrange,
            caption: "历史遗留",
            action: #selector(overdueStatTapped)
        )

        rowStack.addArrangedSubview(pendingBox)
        rowStack.addArrangedSubview(todayBox)
        rowStack.addArrangedSubview(overdueBox)

        let divider1 = makeVerticalDivider()
        let divider2 = makeVerticalDivider()

        statsCardView.addSubview(rowStack)
        statsCardView.addSubview(divider1)
        statsCardView.addSubview(divider2)

        NSLayoutConstraint.activate([
            rowStack.topAnchor.constraint(equalTo: statsCardView.topAnchor, constant: 12),
            rowStack.leadingAnchor.constraint(equalTo: statsCardView.leadingAnchor, constant: 4),
            rowStack.trailingAnchor.constraint(equalTo: statsCardView.trailingAnchor, constant: -4),
            rowStack.bottomAnchor.constraint(equalTo: statsCardView.bottomAnchor, constant: -12),

            divider1.centerYAnchor.constraint(equalTo: statsCardView.centerYAnchor),
            divider1.heightAnchor.constraint(equalToConstant: 28),
            divider1.widthAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),
            divider1.trailingAnchor.constraint(equalTo: pendingBox.trailingAnchor),

            divider2.centerYAnchor.constraint(equalTo: statsCardView.centerYAnchor),
            divider2.heightAnchor.constraint(equalToConstant: 28),
            divider2.widthAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),
            divider2.trailingAnchor.constraint(equalTo: todayBox.trailingAnchor),
        ])

        headerStackView.addArrangedSubview(statsCardView)
    }

    private func makeStatItem(
        valueLabel: UILabel,
        valueColor: UIColor,
        caption: String,
        action: Selector
    ) -> UIControl {
        let control = UIControl()
        control.addTarget(self, action: action, for: .touchUpInside)
        control.translatesAutoresizingMaskIntoConstraints = false

        valueLabel.text = "0"
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .bold)
        valueLabel.textColor = valueColor
        valueLabel.textAlignment = .center
        valueLabel.isUserInteractionEnabled = false
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        let captionLabel = UILabel()
        captionLabel.text = caption
        captionLabel.font = .systemFont(ofSize: 11)
        captionLabel.textColor = .secondaryLabel
        captionLabel.textAlignment = .center
        captionLabel.isUserInteractionEnabled = false
        captionLabel.translatesAutoresizingMaskIntoConstraints = false

        control.addSubview(valueLabel)
        control.addSubview(captionLabel)

        NSLayoutConstraint.activate([
            valueLabel.topAnchor.constraint(equalTo: control.topAnchor),
            valueLabel.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: 4),
            valueLabel.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: -4),

            captionLabel.topAnchor.constraint(equalTo: valueLabel.bottomAnchor, constant: 3),
            captionLabel.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: 4),
            captionLabel.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: -4),
            captionLabel.bottomAnchor.constraint(equalTo: control.bottomAnchor),
        ])

        return control
    }

    private func makeVerticalDivider() -> UIView {
        let view = UIView()
        view.backgroundColor = SettingsStyle.separatorColor
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }

    private func setupCalendarCard() {
        calendarCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        calendarCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        calendarCardView.translatesAutoresizingMaskIntoConstraints = false

        // 顶部栏：< 2026年12月 >   [查看全部 ×] [展开月历 ▾]
        let navConfig = UIImage.SymbolConfiguration(pointSize: 12, weight: .semibold)
        prevPeriodButton.setImage(UIImage(systemName: "chevron.left", withConfiguration: navConfig), for: .normal)
        prevPeriodButton.tintColor = .secondaryLabel
        prevPeriodButton.addTarget(self, action: #selector(prevPeriodTapped), for: .touchUpInside)
        prevPeriodButton.translatesAutoresizingMaskIntoConstraints = false

        monthTitleButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        monthTitleButton.setTitleColor(.label, for: .normal)
        monthTitleButton.addTarget(self, action: #selector(monthTitleTapped), for: .touchUpInside)
        monthTitleButton.translatesAutoresizingMaskIntoConstraints = false

        nextPeriodButton.setImage(UIImage(systemName: "chevron.right", withConfiguration: navConfig), for: .normal)
        nextPeriodButton.tintColor = .secondaryLabel
        nextPeriodButton.addTarget(self, action: #selector(nextPeriodTapped), for: .touchUpInside)
        nextPeriodButton.translatesAutoresizingMaskIntoConstraints = false

        clearDateButton.setTitle("全部日期 ×", for: .normal)
        clearDateButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        clearDateButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .medium)
        clearDateButton.backgroundColor = TodoSemanticColors.primarySoftBackground
        clearDateButton.layer.cornerRadius = 10
        clearDateButton.applyContentInsets(UIEdgeInsets(top: 3, left: 8, bottom: 3, right: 8))
        clearDateButton.isHidden = true
        clearDateButton.addTarget(self, action: #selector(clearDateFilterTapped), for: .touchUpInside)
        clearDateButton.translatesAutoresizingMaskIntoConstraints = false

        expandToggleButton.setTitle("展开月历 ▾", for: .normal)
        expandToggleButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        expandToggleButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        expandToggleButton.addTarget(self, action: #selector(toggleCalendarExpanded), for: .touchUpInside)
        expandToggleButton.translatesAutoresizingMaskIntoConstraints = false

        // 星期行
        let weekdayStack = UIStackView()
        weekdayStack.axis = .horizontal
        weekdayStack.distribution = .fillEqually
        weekdayStack.translatesAutoresizingMaskIntoConstraints = false
        for symbol in ["日", "一", "二", "三", "四", "五", "六"] {
            let label = UILabel()
            label.text = symbol
            label.font = .systemFont(ofSize: 11, weight: .medium)
            label.textColor = .tertiaryLabel
            label.textAlignment = .center
            weekdayStack.addArrangedSubview(label)
        }

        // 日期网格容器
        calendarGridStackView.axis = .vertical
        calendarGridStackView.spacing = 4
        calendarGridStackView.translatesAutoresizingMaskIntoConstraints = false

        // 底部图例
        let legendDivider = UIView()
        legendDivider.backgroundColor = SettingsStyle.separatorColor
        legendDivider.translatesAutoresizingMaskIntoConstraints = false

        let legendBar = makeCalendarLegendBar()

        calendarCardView.addSubview(prevPeriodButton)
        calendarCardView.addSubview(monthTitleButton)
        calendarCardView.addSubview(nextPeriodButton)
        calendarCardView.addSubview(clearDateButton)
        calendarCardView.addSubview(expandToggleButton)
        calendarCardView.addSubview(weekdayStack)
        calendarCardView.addSubview(calendarGridStackView)
        calendarCardView.addSubview(legendDivider)
        calendarCardView.addSubview(legendBar)

        NSLayoutConstraint.activate([
            prevPeriodButton.topAnchor.constraint(equalTo: calendarCardView.topAnchor, constant: 12),
            prevPeriodButton.leadingAnchor.constraint(equalTo: calendarCardView.leadingAnchor, constant: 10),
            prevPeriodButton.widthAnchor.constraint(equalToConstant: 26),
            prevPeriodButton.heightAnchor.constraint(equalToConstant: 26),

            monthTitleButton.leadingAnchor.constraint(equalTo: prevPeriodButton.trailingAnchor, constant: 2),
            monthTitleButton.centerYAnchor.constraint(equalTo: prevPeriodButton.centerYAnchor),

            nextPeriodButton.leadingAnchor.constraint(equalTo: monthTitleButton.trailingAnchor, constant: 2),
            nextPeriodButton.centerYAnchor.constraint(equalTo: prevPeriodButton.centerYAnchor),
            nextPeriodButton.widthAnchor.constraint(equalToConstant: 26),
            nextPeriodButton.heightAnchor.constraint(equalToConstant: 26),

            expandToggleButton.trailingAnchor.constraint(equalTo: calendarCardView.trailingAnchor, constant: -14),
            expandToggleButton.centerYAnchor.constraint(equalTo: prevPeriodButton.centerYAnchor),

            clearDateButton.trailingAnchor.constraint(equalTo: expandToggleButton.leadingAnchor, constant: -8),
            clearDateButton.centerYAnchor.constraint(equalTo: prevPeriodButton.centerYAnchor),

            weekdayStack.topAnchor.constraint(equalTo: prevPeriodButton.bottomAnchor, constant: 8),
            weekdayStack.leadingAnchor.constraint(equalTo: calendarCardView.leadingAnchor, constant: 10),
            weekdayStack.trailingAnchor.constraint(equalTo: calendarCardView.trailingAnchor, constant: -10),
            weekdayStack.heightAnchor.constraint(equalToConstant: 18),

            calendarGridStackView.topAnchor.constraint(equalTo: weekdayStack.bottomAnchor, constant: 6),
            calendarGridStackView.leadingAnchor.constraint(equalTo: calendarCardView.leadingAnchor, constant: 10),
            calendarGridStackView.trailingAnchor.constraint(equalTo: calendarCardView.trailingAnchor, constant: -10),

            legendDivider.topAnchor.constraint(equalTo: calendarGridStackView.bottomAnchor, constant: 8),
            legendDivider.leadingAnchor.constraint(equalTo: calendarCardView.leadingAnchor, constant: 14),
            legendDivider.trailingAnchor.constraint(equalTo: calendarCardView.trailingAnchor, constant: -14),
            legendDivider.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight),

            legendBar.topAnchor.constraint(equalTo: legendDivider.bottomAnchor, constant: 8),
            legendBar.leadingAnchor.constraint(equalTo: calendarCardView.leadingAnchor, constant: 14),
            legendBar.trailingAnchor.constraint(equalTo: calendarCardView.trailingAnchor, constant: -14),
            legendBar.bottomAnchor.constraint(equalTo: calendarCardView.bottomAnchor, constant: -10),
        ])

        headerStackView.addArrangedSubview(calendarCardView)
    }

    private func makeCalendarLegendBar() -> UIView {
        let bar = UIView()
        bar.translatesAutoresizingMaskIntoConstraints = false

        let pendingDot = makeLegendItem(color: AppTheme.primaryColor, text: "有待办")
        let doneDot = makeLegendItem(color: .systemGreen, text: "已清空")

        let hintLabel = UILabel()
        hintLabel.text = "点击日期按天筛选"
        hintLabel.font = .systemFont(ofSize: 11)
        hintLabel.textColor = .tertiaryLabel
        hintLabel.translatesAutoresizingMaskIntoConstraints = false

        bar.addSubview(pendingDot)
        bar.addSubview(doneDot)
        bar.addSubview(hintLabel)

        NSLayoutConstraint.activate([
            bar.heightAnchor.constraint(equalToConstant: 16),

            pendingDot.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            pendingDot.centerYAnchor.constraint(equalTo: bar.centerYAnchor),

            doneDot.leadingAnchor.constraint(equalTo: pendingDot.trailingAnchor, constant: 12),
            doneDot.centerYAnchor.constraint(equalTo: bar.centerYAnchor),

            hintLabel.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            hintLabel.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
        ])

        return bar
    }

    private func makeLegendItem(color: UIColor, text: String) -> UIView {
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let dot = UIView()
        dot.backgroundColor = color
        dot.layer.cornerRadius = 3
        dot.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 11)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(dot)
        container.addSubview(label)

        NSLayoutConstraint.activate([
            dot.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            dot.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            dot.widthAnchor.constraint(equalToConstant: 6),
            dot.heightAnchor.constraint(equalToConstant: 6),

            label.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            label.topAnchor.constraint(equalTo: container.topAnchor),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])

        return container
    }

    private func setupFilterSegment() {
        filterBarContainer.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.08)
        filterBarContainer.layer.cornerRadius = 12
        filterBarContainer.translatesAutoresizingMaskIntoConstraints = false
        filterBarContainer.heightAnchor.constraint(equalToConstant: 40).isActive = true

        filterIndicatorView.backgroundColor = .white
        filterIndicatorView.layer.cornerRadius = 9
        filterIndicatorView.layer.shadowColor = AppTheme.primaryColor.cgColor
        filterIndicatorView.layer.shadowOpacity = 0.10
        filterIndicatorView.layer.shadowRadius = 4
        filterIndicatorView.layer.shadowOffset = CGSize(width: 0, height: 1)
        filterIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        filterBarContainer.addSubview(filterIndicatorView)

        let btnStack = UIStackView()
        btnStack.axis = .horizontal
        btnStack.distribution = .fillEqually
        btnStack.translatesAutoresizingMaskIntoConstraints = false
        filterButtons = filterTitles.enumerated().map { idx, title in
            let btn = UIButton(type: .system)
            btn.tag = idx
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            btn.addTarget(self, action: #selector(filterTabTapped(_:)), for: .touchUpInside)
            return btn
        }
        filterButtons.forEach { btnStack.addArrangedSubview($0) }
        filterBarContainer.addSubview(btnStack)

        let leading = filterIndicatorView.leadingAnchor.constraint(equalTo: filterBarContainer.leadingAnchor, constant: 3)
        filterIndicatorLeading = leading
        NSLayoutConstraint.activate([
            filterIndicatorView.topAnchor.constraint(equalTo: filterBarContainer.topAnchor, constant: 3),
            filterIndicatorView.bottomAnchor.constraint(equalTo: filterBarContainer.bottomAnchor, constant: -3),
            leading,
            filterIndicatorView.widthAnchor.constraint(equalTo: filterBarContainer.widthAnchor, multiplier: 1.0 / 3.0, constant: -2),

            btnStack.topAnchor.constraint(equalTo: filterBarContainer.topAnchor),
            btnStack.bottomAnchor.constraint(equalTo: filterBarContainer.bottomAnchor),
            btnStack.leadingAnchor.constraint(equalTo: filterBarContainer.leadingAnchor, constant: 3),
            btnStack.trailingAnchor.constraint(equalTo: filterBarContainer.trailingAnchor, constant: -3),
        ])

        headerStackView.addArrangedSubview(filterBarContainer)
    }

    private func updateFilterTabSelection(index: Int, animated: Bool) {
        for (i, btn) in filterButtons.enumerated() {
            let active = (i == index)
            btn.setTitleColor(active ? AppTheme.primaryColor : .secondaryLabel, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: active ? .semibold : .medium)
        }
        let apply = {
            let totalW = self.filterBarContainer.bounds.width
            if totalW > 0 {
                let segW = (totalW - 6) / 3.0
                self.filterIndicatorLeading?.constant = 3 + segW * CGFloat(index)
                self.filterBarContainer.layoutIfNeeded()
            }
        }
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut], animations: apply)
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }

    private func setupEmptyStateView() {
        emptyStateView.isHidden = true
        emptyStateView.backgroundColor = .clear

        let card = UIView()
        card.backgroundColor = SettingsStyle.cardBackgroundColor
        card.layer.cornerRadius = SettingsStyle.cardCornerRadius
        card.translatesAutoresizingMaskIntoConstraints = false

        emptyMessageLabel.text = "暂无待办"
        emptyMessageLabel.font = .systemFont(ofSize: 14)
        emptyMessageLabel.textColor = .secondaryLabel
        emptyMessageLabel.textAlignment = .center
        emptyMessageLabel.numberOfLines = 0

        emptyAddButton.setTitle("+ 新建一条待办", for: .normal)
        emptyAddButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        emptyAddButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        emptyAddButton.addTarget(self, action: #selector(addTodoTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [emptyMessageLabel, emptyAddButton])
        stack.axis = .vertical
        stack.spacing = 10
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(stack)
        emptyStateView.addSubview(card)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: emptyStateView.topAnchor, constant: 8),
            card.leadingAnchor.constraint(equalTo: emptyStateView.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: emptyStateView.trailingAnchor, constant: -16),
            card.bottomAnchor.constraint(equalTo: emptyStateView.bottomAnchor, constant: -16),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
        ])
    }

    private func setupObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleExternalDataChange),
            name: HomeTodoDataStore.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleExternalDataChange),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleExternalDataChange),
            name: .NSCalendarDayChanged,
            object: nil
        )
    }

    // MARK: - 数据刷新

    private func reloadAllData() {
        let store = HomeTodoDataStore.shared
        let today = Date()
        let todayItems = store.loadTodayItems(on: today)
        let todayCompleted = todayItems.filter { $0.isCompleted(on: today) }.count

        pendingStatValueLabel.text = "\(store.pendingCount(on: today))"
        todayStatValueLabel.text = "\(todayCompleted)/\(todayItems.count)"
        overdueStatValueLabel.text = "\(store.overdueCount(before: today))"

        dayGroups = store.loadGroupedItems(on: selectedDate, filter: currentFilter, today: today)

        rebuildCalendarGrid()
        updateEmptyState()
        tableView.reloadData()
        updateTableHeaderLayout()
    }

    private func updateEmptyState() {
        if dayGroups.isEmpty {
            let statusText: String
            switch currentFilter {
            case .all:
                statusText = "暂无待办"
                emptyAddButton.isHidden = false
            case .pending:
                statusText = "暂无未完成待办"
                emptyAddButton.isHidden = false
            case .completed:
                statusText = "暂无已完成待办"
                emptyAddButton.isHidden = true
            }

            if let selectedDate {
                emptyMessageLabel.text = "\(formatDayHeader(selectedDate)) \(statusText)"
            } else {
                emptyMessageLabel.text = statusText
            }

            emptyStateView.isHidden = false
            let width = max(tableView.bounds.width, view.bounds.width)
            let targetSize = CGSize(width: width, height: UIView.layoutFittingCompressedSize.height)
            let height = emptyStateView.systemLayoutSizeFitting(
                targetSize,
                withHorizontalFittingPriority: .required,
                verticalFittingPriority: .fittingSizeLevel
            ).height
            emptyStateView.frame = CGRect(x: 0, y: 0, width: width, height: max(height, 100))
            tableView.tableFooterView = emptyStateView
        } else {
            emptyStateView.isHidden = true
            tableView.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 24))
        }
    }

    private func updateTableHeaderLayout() {
        let width = tableView.bounds.width
        guard width > 0 else { return }

        headerContainer.frame.size.width = width
        let targetSize = CGSize(width: width, height: UIView.layoutFittingCompressedSize.height)
        let height = headerContainer.systemLayoutSizeFitting(
            targetSize,
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height

        if abs(headerContainer.frame.height - height) > 0.5 {
            headerContainer.frame = CGRect(x: 0, y: 0, width: width, height: height)
            tableView.tableHeaderView = headerContainer
        }
    }

    // MARK: - 日历构建（周/两周精简视图 & 完整月视图）

    private func rebuildCalendarGrid() {
        let calendar = Calendar.current
        let monthFormatter = DateFormatter()
        monthFormatter.locale = Locale(identifier: "zh_CN")
        monthFormatter.dateFormat = "yyyy年M月"
        monthTitleButton.setTitle("\(monthFormatter.string(from: displayAnchorDate)) ▾", for: .normal)

        clearDateButton.isHidden = selectedDate == nil
        expandToggleButton.setTitle(isCalendarExpanded ? "收起月历 ▴" : "展开月历 ▾", for: .normal)

        calendarDates = buildCalendarDates(for: displayAnchorDate, expanded: isCalendarExpanded, calendar: calendar)
        dayStatusMap = HomeTodoDataStore.shared.dayStatusMap(
            for: calendarDates.compactMap { $0 },
            calendar: calendar
        )

        for subview in calendarGridStackView.arrangedSubviews {
            calendarGridStackView.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }

        let todayStart = calendar.startOfDay(for: Date())
        let selectedStart = selectedDate.map { calendar.startOfDay(for: $0) }

        var index = 0
        while index < calendarDates.count {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 2

            for col in 0 ..< 7 {
                let cellIndex = index + col
                if cellIndex < calendarDates.count, let date = calendarDates[cellIndex] {
                    let dayStart = calendar.startOfDay(for: date)
                    let isToday = dayStart == todayStart
                    let isSelected = dayStart == selectedStart
                    let status = dayStatusMap[dayStart] ?? .none
                    let dayNumber = calendar.component(.day, from: date)
                    let chineseInfo = ChineseCalendarHelper.dayInfo(for: date)
                    let cell = makeCalendarDayButton(
                        dayNumber: dayNumber,
                        chineseInfo: chineseInfo,
                        tag: cellIndex,
                        isToday: isToday,
                        isSelected: isSelected,
                        status: status
                    )
                    rowStack.addArrangedSubview(cell)
                } else {
                    rowStack.addArrangedSubview(UIView())
                }
            }

            calendarGridStackView.addArrangedSubview(rowStack)
            index += 7
        }
    }

    private func buildCalendarDates(
        for anchor: Date,
        expanded: Bool,
        calendar: Calendar
    ) -> [Date?] {
        if expanded {
            guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: anchor)),
                  let range = calendar.range(of: .day, in: .month, for: monthStart)
            else {
                return []
            }

            let firstWeekday = calendar.component(.weekday, from: monthStart) // 1 = 周日
            let leadingBlanks = max(0, firstWeekday - 1)
            var result: [Date?] = Array(repeating: nil, count: leadingBlanks)

            for day in range {
                if let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) {
                    result.append(date)
                }
            }
            while result.count % 7 != 0 {
                result.append(nil)
            }
            return result
        } else {
            // 精简视图展示「上一周 + 本周」共 14 天，确保昨天与今天始终同屏可见
            let anchorStart = calendar.startOfDay(for: anchor)
            let weekday = calendar.component(.weekday, from: anchorStart) // 1 = 周日
            let currentWeekStart = calendar.date(byAdding: .day, value: -(weekday - 1), to: anchorStart) ?? anchorStart
            let twoWeeksStart = calendar.date(byAdding: .day, value: -7, to: currentWeekStart) ?? currentWeekStart
            return (0 ..< 14).compactMap { offset in
                calendar.date(byAdding: .day, value: offset, to: twoWeeksStart)
            }
        }
    }

    private func makeCalendarDayButton(
        dayNumber: Int,
        chineseInfo: ChineseDayInfo,
        tag: Int,
        isToday: Bool,
        isSelected: Bool,
        status: HomeTodoDayStatus
    ) -> UIControl {
        let control = UIControl()
        control.tag = tag
        control.addTarget(self, action: #selector(calendarDayTapped(_:)), for: .touchUpInside)
        control.translatesAutoresizingMaskIntoConstraints = false

        let circle = UIView()
        circle.layer.cornerRadius = 14
        circle.isUserInteractionEnabled = false
        circle.translatesAutoresizingMaskIntoConstraints = false

        let dayLabel = UILabel()
        dayLabel.text = "\(dayNumber)"
        dayLabel.font = .systemFont(
            ofSize: 13,
            weight: (isSelected || isToday || chineseInfo.isHighlighted) ? .semibold : .regular
        )
        dayLabel.textAlignment = .center
        dayLabel.translatesAutoresizingMaskIntoConstraints = false

        if isSelected {
            circle.backgroundColor = AppTheme.primaryColor
            dayLabel.textColor = .white
        } else if isToday {
            circle.backgroundColor = TodoSemanticColors.primarySoftBackground
            circle.layer.borderWidth = 1
            circle.layer.borderColor = AppTheme.primaryColor.withAlphaComponent(0.6).cgColor
            dayLabel.textColor = AppTheme.primaryColor
        } else if chineseInfo.kind == .festival {
            circle.backgroundColor = TodoSemanticColors.festivalCircleBackground
            circle.layer.borderWidth = 1
            circle.layer.borderColor = TodoSemanticColors.festivalCircleBorder.cgColor
            dayLabel.textColor = TodoSemanticColors.festivalText
        } else if chineseInfo.kind == .solarTerm {
            circle.backgroundColor = TodoSemanticColors.overdueBadgeBackground
            circle.layer.borderWidth = 1
            circle.layer.borderColor = TodoSemanticColors.solarTermCircleBorder.cgColor
            dayLabel.textColor = TodoSemanticColors.overdueBadgeText
        } else {
            circle.backgroundColor = .clear
            dayLabel.textColor = .label
        }

        let lunarLabel = UILabel()
        lunarLabel.text = chineseInfo.text
        lunarLabel.font = .systemFont(
            ofSize: 9.5,
            weight: (chineseInfo.kind == .lunarDay) ? .regular : .medium
        )
        lunarLabel.textAlignment = .center
        lunarLabel.lineBreakMode = .byClipping
        lunarLabel.adjustsFontSizeToFitWidth = true
        lunarLabel.minimumScaleFactor = 0.8
        lunarLabel.isUserInteractionEnabled = false
        lunarLabel.translatesAutoresizingMaskIntoConstraints = false

        switch chineseInfo.kind {
        case .festival:
            lunarLabel.textColor = TodoSemanticColors.festivalText
        case .solarTerm:
            lunarLabel.textColor = TodoSemanticColors.overdueBadgeText
        case .lunarMonth:
            lunarLabel.textColor = .secondaryLabel
        case .lunarDay:
            lunarLabel.textColor = .tertiaryLabel
        }

        let dot = UIView()
        dot.layer.cornerRadius = 2
        dot.isUserInteractionEnabled = false
        dot.translatesAutoresizingMaskIntoConstraints = false

        switch status {
        case .hasPending:
            dot.backgroundColor = AppTheme.primaryColor
        case .allCompleted:
            dot.backgroundColor = .systemGreen
        case .none:
            dot.backgroundColor = .clear
        }

        circle.addSubview(dayLabel)
        control.addSubview(circle)
        control.addSubview(lunarLabel)
        control.addSubview(dot)

        NSLayoutConstraint.activate([
            control.heightAnchor.constraint(equalToConstant: 52),

            circle.topAnchor.constraint(equalTo: control.topAnchor, constant: 2),
            circle.centerXAnchor.constraint(equalTo: control.centerXAnchor),
            circle.widthAnchor.constraint(equalToConstant: 28),
            circle.heightAnchor.constraint(equalToConstant: 28),

            dayLabel.centerXAnchor.constraint(equalTo: circle.centerXAnchor),
            dayLabel.centerYAnchor.constraint(equalTo: circle.centerYAnchor),

            lunarLabel.topAnchor.constraint(equalTo: circle.bottomAnchor, constant: 2),
            lunarLabel.leadingAnchor.constraint(equalTo: control.leadingAnchor, constant: 1),
            lunarLabel.trailingAnchor.constraint(equalTo: control.trailingAnchor, constant: -1),
            lunarLabel.heightAnchor.constraint(equalToConstant: 12),

            dot.topAnchor.constraint(equalTo: lunarLabel.bottomAnchor, constant: 2),
            dot.centerXAnchor.constraint(equalTo: control.centerXAnchor),
            dot.widthAnchor.constraint(equalToConstant: 4),
            dot.heightAnchor.constraint(equalToConstant: 4),
        ])

        return control
    }

    // MARK: - 格式化辅助

    private func formatDayHeader(_ date: Date) -> String {
        let calendar = Calendar.current
        let mdFormatter = DateFormatter()
        mdFormatter.locale = Locale(identifier: "zh_CN")
        mdFormatter.dateFormat = "M月d日"
        let md = mdFormatter.string(from: date)

        if calendar.isDateInToday(date) {
            return "今天 · \(md)"
        }
        if calendar.isDateInYesterday(date) {
            return "昨天 · \(md)"
        }
        if calendar.isDateInTomorrow(date) {
            return "明天 · \(md)"
        }

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "zh_CN")
        weekdayFormatter.dateFormat = "EEE"
        return "\(md) · \(weekdayFormatter.string(from: date))"
    }

    // MARK: - 交互事件

    @objc private func handleExternalDataChange() {
        DispatchQueue.main.async { [weak self] in
            self?.reloadAllData()
        }
    }

    @objc private func addTodoTapped() {
        presentEditor(editingItem: nil, defaultDate: selectedDate ?? Date())
    }

    @objc private func moreMenuTapped() {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(
            UIAlertAction(title: "回到今天", style: .default) { [weak self] _ in
                self?.displayAnchorDate = Date()
                self?.selectedDate = Date()
                self?.reloadAllData()
            }
        )
        sheet.addAction(
            UIAlertAction(title: "清理全部已完成", style: .destructive) { [weak self] _ in
                HomeTodoDataStore.shared.clearCompleted()
                self?.reloadAllData()
            }
        )
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))

        if let popover = sheet.popoverPresentationController, let source = moreNavButton {
            popover.sourceView = source
            popover.sourceRect = source.bounds
        }
        present(sheet, animated: true)
    }

    @objc private func pendingStatTapped() {
        selectedDate = nil
        currentFilter = .pending
        updateFilterTabSelection(index: HomeTodoFilter.pending.rawValue, animated: true)
        reloadAllData()
    }

    @objc private func todayStatTapped() {
        displayAnchorDate = Date()
        selectedDate = Date()
        currentFilter = .all
        updateFilterTabSelection(index: HomeTodoFilter.all.rawValue, animated: true)
        reloadAllData()
    }

    @objc private func overdueStatTapped() {
        selectedDate = nil
        currentFilter = .pending
        updateFilterTabSelection(index: HomeTodoFilter.pending.rawValue, animated: true)
        reloadAllData()
    }

    @objc private func monthTitleTapped() {
        let pickerVC = YearMonthPickerViewController(initialDate: displayAnchorDate)
        pickerVC.onConfirm = { [weak self] year, month in
            guard let self else { return }
            let calendar = Calendar.current
            let now = Date()
            let nowComps = calendar.dateComponents([.year, .month], from: now)
            if nowComps.year == year, nowComps.month == month {
                self.displayAnchorDate = now
            } else {
                var comps = DateComponents()
                comps.year = year
                comps.month = month
                comps.day = 1
                self.displayAnchorDate = calendar.date(from: comps) ?? self.displayAnchorDate
            }
            self.isCalendarExpanded = true
            self.rebuildCalendarGrid()
            self.updateTableHeaderLayout()
        }

        let nav = UINavigationController(rootViewController: pickerVC)
        if #available(iOS 15.0, *), let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium()]
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func prevPeriodTapped() {
        let calendar = Calendar.current
        if isCalendarExpanded {
            displayAnchorDate = calendar.date(byAdding: .month, value: -1, to: displayAnchorDate) ?? displayAnchorDate
        } else {
            displayAnchorDate = calendar.date(byAdding: .day, value: -7, to: displayAnchorDate) ?? displayAnchorDate
        }
        rebuildCalendarGrid()
        updateTableHeaderLayout()
    }

    @objc private func nextPeriodTapped() {
        let calendar = Calendar.current
        if isCalendarExpanded {
            displayAnchorDate = calendar.date(byAdding: .month, value: 1, to: displayAnchorDate) ?? displayAnchorDate
        } else {
            displayAnchorDate = calendar.date(byAdding: .day, value: 7, to: displayAnchorDate) ?? displayAnchorDate
        }
        rebuildCalendarGrid()
        updateTableHeaderLayout()
    }

    @objc private func clearDateFilterTapped() {
        selectedDate = nil
        reloadAllData()
    }

    @objc private func toggleCalendarExpanded() {
        isCalendarExpanded.toggle()
        rebuildCalendarGrid()
        updateTableHeaderLayout()
    }

    @objc private func calendarDayTapped(_ sender: UIControl) {
        guard calendarDates.indices.contains(sender.tag),
              let tappedDate = calendarDates[sender.tag]
        else {
            return
        }

        let calendar = Calendar.current
        if let selectedDate, calendar.isDate(selectedDate, inSameDayAs: tappedDate) {
            self.selectedDate = nil
        } else {
            selectedDate = tappedDate
            displayAnchorDate = tappedDate
        }
        reloadAllData()
    }

    @objc private func filterTabTapped(_ sender: UIButton) {
        let idx = sender.tag
        currentFilter = HomeTodoFilter(rawValue: idx) ?? .all
        updateFilterTabSelection(index: idx, animated: true)
        reloadAllData()
    }

    private func presentEditor(editingItem: HomeTodoItem?, defaultDate: Date) {
        let editor = TodoEditorViewController(editingItem: editingItem, initialDate: defaultDate)
        editor.onSaved = { [weak self] in
            self?.reloadAllData()
        }
        editor.onDeleted = { [weak self] in
            self?.reloadAllData()
        }

        let nav = UINavigationController(rootViewController: editor)
        if #available(iOS 15.0, *), let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.selectedDetentIdentifier = .large
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }
}

// MARK: - UITableViewDataSource & UITableViewDelegate

extension MyTodosViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in _: UITableView) -> Int {
        dayGroups.count
    }

    func tableView(_: UITableView, numberOfRowsInSection section: Int) -> Int {
        dayGroups[section].items.count
    }

    func tableView(_: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let group = dayGroups[section]
        let header = UIView()

        let titleLabel = UILabel()
        titleLabel.text = formatDayHeader(group.day)
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = Calendar.current.isDateInToday(group.day) ? AppTheme.primaryColor : .secondaryLabel
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let doneCount = group.items.filter { $0.isCompleted(on: group.day) }.count
        let countLabel = UILabel()
        countLabel.text = "\(doneCount)/\(group.items.count)"
        countLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        countLabel.textColor = .tertiaryLabel
        countLabel.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(titleLabel)
        header.addSubview(countLabel)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 4),
            titleLabel.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -6),
            titleLabel.topAnchor.constraint(equalTo: header.topAnchor, constant: 8),

            countLabel.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -4),
            countLabel.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
        ])

        return header
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: MyTodoTableViewCell.reuseIdentifier,
            for: indexPath
        ) as? MyTodoTableViewCell else {
            return UITableViewCell()
        }

        let group = dayGroups[indexPath.section]
        let item = group.items[indexPath.row]
        let isCompletedOnDay = item.isCompleted(on: group.day)
        let isOverdue = item.repeatRule == .none
            && !isCompletedOnDay
            && group.day < Calendar.current.startOfDay(for: Date())
        cell.configure(with: item, isCompleted: isCompletedOnDay, isOverdue: isOverdue)
        cell.onToggle = { [weak self] in
            HomeTodoDataStore.shared.toggleItem(id: item.id, on: group.day)
            self?.reloadAllData()
        }
        cell.onMoveToToday = { [weak self] in
            HomeTodoDataStore.shared.moveToToday(id: item.id)
            self?.reloadAllData()
        }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = dayGroups[indexPath.section].items[indexPath.row]
        presentEditor(editingItem: item, defaultDate: item.scheduledDate)
    }

    func tableView(
        _: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        let group = dayGroups[indexPath.section]
        let item = group.items[indexPath.row]
        let isOverdue = item.repeatRule == .none
            && !item.isCompleted(on: group.day)
            && group.day < Calendar.current.startOfDay(for: Date())

        let deleteAction = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            HomeTodoDataStore.shared.deleteItem(id: item.id)
            self?.reloadAllData()
            done(true)
        }

        let editAction = UIContextualAction(style: .normal, title: "修改") { [weak self] _, _, done in
            self?.presentEditor(editingItem: item, defaultDate: item.scheduledDate)
            done(true)
        }
        editAction.backgroundColor = .systemIndigo

        var actions = [deleteAction, editAction]

        if isOverdue {
            let moveAction = UIContextualAction(style: .normal, title: "移到今天") { [weak self] _, _, done in
                HomeTodoDataStore.shared.moveToToday(id: item.id)
                self?.reloadAllData()
                done(true)
            }
            moveAction.backgroundColor = AppTheme.primaryColor
            actions.append(moveAction)
        }

        let config = UISwipeActionsConfiguration(actions: actions)
        config.performsFirstActionWithFullSwipe = false
        return config
    }
}

// MARK: - 待办行 Cell

private final class MyTodoTableViewCell: UITableViewCell {
    static let reuseIdentifier = "MyTodoTableViewCell"

    var onToggle: (() -> Void)?
    var onMoveToToday: (() -> Void)?

    private let toggleButton = UIButton(type: .system)
    private let titleLabel = UILabel()
    private let timeLabel = UILabel()
    private let repeatBadgeLabel = UILabel()
    private let overdueBadgeLabel = UILabel()
    private let moveTodayButton = UIButton(type: .system)

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = SettingsStyle.cardBackgroundColor

        toggleButton.addTarget(self, action: #selector(toggleTapped), for: .touchUpInside)
        toggleButton.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.numberOfLines = 0
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        timeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        timeLabel.textColor = .tertiaryLabel
        timeLabel.translatesAutoresizingMaskIntoConstraints = false

        repeatBadgeLabel.font = .systemFont(ofSize: 10, weight: .medium)
        repeatBadgeLabel.textColor = AppTheme.primaryColor
        repeatBadgeLabel.backgroundColor = TodoSemanticColors.primarySoftBackground
        repeatBadgeLabel.layer.cornerRadius = 4
        repeatBadgeLabel.clipsToBounds = true
        repeatBadgeLabel.translatesAutoresizingMaskIntoConstraints = false

        overdueBadgeLabel.text = " 遗留 "
        overdueBadgeLabel.font = .systemFont(ofSize: 10, weight: .medium)
        overdueBadgeLabel.textColor = TodoSemanticColors.overdueBadgeText
        overdueBadgeLabel.backgroundColor = TodoSemanticColors.overdueBadgeBackground
        overdueBadgeLabel.layer.cornerRadius = 4
        overdueBadgeLabel.clipsToBounds = true
        overdueBadgeLabel.translatesAutoresizingMaskIntoConstraints = false

        moveTodayButton.setTitle("移到今天", for: .normal)
        moveTodayButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        moveTodayButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .medium)
        moveTodayButton.backgroundColor = TodoSemanticColors.primarySoftBackground
        moveTodayButton.layer.cornerRadius = 7
        moveTodayButton.applyContentInsets(UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8))
        moveTodayButton.addTarget(self, action: #selector(moveTodayTapped), for: .touchUpInside)
        moveTodayButton.translatesAutoresizingMaskIntoConstraints = false

        let metaStack = UIStackView(arrangedSubviews: [timeLabel, repeatBadgeLabel, overdueBadgeLabel])
        metaStack.axis = .horizontal
        metaStack.spacing = 6
        metaStack.alignment = .center
        metaStack.translatesAutoresizingMaskIntoConstraints = false

        let textStack = UIStackView(arrangedSubviews: [titleLabel, metaStack])
        textStack.axis = .vertical
        textStack.spacing = 4
        textStack.alignment = .leading
        textStack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(toggleButton)
        contentView.addSubview(textStack)
        contentView.addSubview(moveTodayButton)

        NSLayoutConstraint.activate([
            toggleButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            toggleButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            toggleButton.widthAnchor.constraint(equalToConstant: 26),
            toggleButton.heightAnchor.constraint(equalToConstant: 26),

            textStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            textStack.leadingAnchor.constraint(equalTo: toggleButton.trailingAnchor, constant: 10),
            textStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: moveTodayButton.leadingAnchor, constant: -8),

            moveTodayButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            moveTodayButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])

        moveTodayButton.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    func configure(with item: HomeTodoItem, isCompleted: Bool, isOverdue: Bool) {
        let symbolName = isCompleted ? "checkmark.circle.fill" : "circle"
        toggleButton.setImage(UIImage(systemName: symbolName), for: .normal)
        toggleButton.tintColor = isCompleted ? AppTheme.primaryColor : .tertiaryLabel

        let attributes: [NSAttributedString.Key: Any] = isCompleted
            ? [
                .font: UIFont.systemFont(ofSize: 15),
                .foregroundColor: UIColor.secondaryLabel,
                .strikethroughStyle: NSUnderlineStyle.single.rawValue,
            ]
            : [
                .font: UIFont.systemFont(ofSize: 15),
                .foregroundColor: UIColor.label,
            ]
        titleLabel.attributedText = NSAttributedString(string: item.title, attributes: attributes)

        timeLabel.text = item.timeDisplayText
        timeLabel.textColor = item.isAllDay ? .tertiaryLabel : AppTheme.primaryColor

        if let repeatText = item.repeatRule.shortDisplayText {
            repeatBadgeLabel.text = " ↻ \(repeatText) "
            repeatBadgeLabel.isHidden = false
        } else {
            repeatBadgeLabel.isHidden = true
        }

        overdueBadgeLabel.isHidden = !isOverdue
        moveTodayButton.isHidden = !isOverdue
    }

    @objc private func toggleTapped() {
        onToggle?()
    }

    @objc private func moveTodayTapped() {
        onMoveToToday?()
    }
}

// MARK: - 深色/浅色模式动态语义色

enum TodoSemanticColors {
    static let primarySoftBackground = UIColor { trait in
        if trait.userInterfaceStyle == .dark {
            return AppTheme.primaryColor.withAlphaComponent(0.28)
        } else {
            return AppTheme.primaryColor.withAlphaComponent(0.12)
        }
    }

    static let overdueBadgeBackground = UIColor { trait in
        if trait.userInterfaceStyle == .dark {
            return UIColor.systemOrange.withAlphaComponent(0.22)
        } else {
            return UIColor.systemOrange.withAlphaComponent(0.14)
        }
    }

    static let overdueBadgeText = UIColor { trait in
        if trait.userInterfaceStyle == .dark {
            return UIColor.systemOrange
        } else {
            return UIColor(red: 0.72, green: 0.42, blue: 0.04, alpha: 1)
        }
    }

    static let festivalCircleBackground = UIColor { trait in
        if trait.userInterfaceStyle == .dark {
            return UIColor.systemRed.withAlphaComponent(0.22)
        } else {
            return UIColor.systemRed.withAlphaComponent(0.11)
        }
    }

    static let festivalCircleBorder = UIColor { trait in
        if trait.userInterfaceStyle == .dark {
            return UIColor.systemRed.withAlphaComponent(0.65)
        } else {
            return UIColor.systemRed.withAlphaComponent(0.45)
        }
    }

    static let festivalText = UIColor { trait in
        if trait.userInterfaceStyle == .dark {
            return UIColor(red: 1.0, green: 0.45, blue: 0.42, alpha: 1)
        } else {
            return UIColor(red: 0.80, green: 0.22, blue: 0.20, alpha: 1)
        }
    }

    static let solarTermCircleBorder = UIColor { trait in
        if trait.userInterfaceStyle == .dark {
            return UIColor.systemOrange.withAlphaComponent(0.65)
        } else {
            return UIColor.systemOrange.withAlphaComponent(0.45)
        }
    }
}

// MARK: - 年月滚轮选择弹窗

private final class YearMonthPickerViewController: UIViewController, UIPickerViewDataSource, UIPickerViewDelegate {
    private let years: [Int] = Array(2000 ... 2099)
    private let months: [Int] = Array(1 ... 12)
    private var selectedYear: Int
    private var selectedMonth: Int

    var onConfirm: ((Int, Int) -> Void)?

    private let pickerView = UIPickerView()
    private let todayButton = UIButton(type: .system)

    init(initialDate: Date) {
        let comps = Calendar.current.dateComponents([.year, .month], from: initialDate)
        selectedYear = min(max(comps.year ?? 2026, 2000), 2099)
        selectedMonth = min(max(comps.month ?? 1, 1), 12)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        title = "选择年月"

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "取消",
            style: .plain,
            target: self,
            action: #selector(cancelTapped)
        )
        navigationItem.leftBarButtonItem?.tintColor = .secondaryLabel

        let confirmItem = UIBarButtonItem(
            title: "确定",
            style: .done,
            target: self,
            action: #selector(confirmTapped)
        )
        confirmItem.tintColor = AppTheme.primaryColor
        navigationItem.rightBarButtonItem = confirmItem

        let card = UIView()
        card.backgroundColor = SettingsStyle.cardBackgroundColor
        card.layer.cornerRadius = SettingsStyle.cardCornerRadius
        card.translatesAutoresizingMaskIntoConstraints = false

        pickerView.dataSource = self
        pickerView.delegate = self
        pickerView.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(pickerView)

        todayButton.setTitle("回到今天", for: .normal)
        todayButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        todayButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
        todayButton.backgroundColor = SettingsStyle.cardBackgroundColor
        todayButton.layer.cornerRadius = SettingsStyle.cardCornerRadius
        todayButton.addTarget(self, action: #selector(todayTapped), for: .touchUpInside)
        todayButton.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(card)
        view.addSubview(todayButton)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            card.heightAnchor.constraint(equalToConstant: 216),

            pickerView.topAnchor.constraint(equalTo: card.topAnchor),
            pickerView.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            pickerView.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            pickerView.bottomAnchor.constraint(equalTo: card.bottomAnchor),

            todayButton.topAnchor.constraint(equalTo: card.bottomAnchor, constant: 12),
            todayButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            todayButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            todayButton.heightAnchor.constraint(equalToConstant: 46),
        ])

        selectCurrentRows(animated: false)
    }

    private func selectCurrentRows(animated: Bool) {
        if let yearIndex = years.firstIndex(of: selectedYear) {
            pickerView.selectRow(yearIndex, inComponent: 0, animated: animated)
        }
        if let monthIndex = months.firstIndex(of: selectedMonth) {
            pickerView.selectRow(monthIndex, inComponent: 1, animated: animated)
        }
    }

    @objc private func todayTapped() {
        let comps = Calendar.current.dateComponents([.year, .month], from: Date())
        selectedYear = min(max(comps.year ?? 2026, 2000), 2099)
        selectedMonth = min(max(comps.month ?? 1, 1), 12)
        selectCurrentRows(animated: true)
    }

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    @objc private func confirmTapped() {
        let year = selectedYear
        let month = selectedMonth
        dismiss(animated: true) { [weak self] in
            self?.onConfirm?(year, month)
        }
    }

    // MARK: - UIPickerViewDataSource & UIPickerViewDelegate

    func numberOfComponents(in _: UIPickerView) -> Int {
        2
    }

    func pickerView(_: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
        component == 0 ? years.count : months.count
    }

    func pickerView(_: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
        component == 0 ? "\(years[row])年" : "\(months[row])月"
    }

    func pickerView(_: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
        if component == 0 {
            selectedYear = years[row]
        } else {
            selectedMonth = months[row]
        }
    }
}
