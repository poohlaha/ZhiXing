//
//  TodoEditorViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit

/// 新建 / 修改待办弹窗页面（支持全天/具体时间、重复规则，全面适配浅色与深色模式）
final class TodoEditorViewController: UIViewController {
    private enum RepeatPreset: Int, CaseIterable {
        case none = 0
        case daily = 1
        case weekdays = 2
        case weekends = 3
        case legalHolidays = 4
        case custom = 5

        var title: String {
            switch self {
            case .none: return "不重复"
            case .daily: return "每天"
            case .weekdays: return "工作日"
            case .weekends: return "周末"
            case .legalHolidays: return "节假日"
            case .custom: return "自定义"
            }
        }
    }

    private let editingItem: HomeTodoItem?
    private let initialTitle: String?
    private let initialDate: Date
    private let initialIsAllDay: Bool

    var onSaved: (() -> Void)?
    var onDeleted: (() -> Void)?

    /// 星期顺序：周一(2) ~ 周六(7)、周日(1)
    private let orderedWeekdays: [(weekday: Int, title: String)] = [
        (2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日"),
    ]
    private var selectedWeekdays: Set<Int> = []
    private var currentPreset: RepeatPreset = .none

    // MARK: - 视图组件

    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    private let titleCardView = UIView()
    private let titleTextView = UITextView()
    private let titlePlaceholderLabel = UILabel()

    private let dateTimeCardView = UIView()
    private let dateTimeStackView = UIStackView()
    private let datePicker = UIDatePicker()
    private let allDaySwitch = UISwitch()
    private let timeRowContainer = UIView()
    private let timePicker = UIDatePicker()
    private let reminderSwitch = UISwitch()
    private let reminderHintLabel = UILabel()

    private let repeatCardView = UIView()
    private let repeatSummaryLabel = UILabel()
    private var presetButtons: [UIButton] = []
    private var weekdayButtons: [UIButton] = []

    private let deleteButton = UIButton(type: .system)

    init(
        editingItem: HomeTodoItem? = nil,
        initialTitle: String? = nil,
        initialDate: Date = Date(),
        initialIsAllDay: Bool = true
    ) {
        self.editingItem = editingItem
        self.initialTitle = initialTitle
        self.initialDate = editingItem?.scheduledDate ?? initialDate
        self.initialIsAllDay = editingItem?.isAllDay ?? initialIsAllDay
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupLayout()
        configureInitialValues()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if editingItem == nil {
            titleTextView.becomeFirstResponder()
        }
    }

    private func setupNavigationBar() {
        title = editingItem == nil ? "新建待办" : "修改待办"

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "取消",
            style: .plain,
            target: self,
            action: #selector(cancelTapped)
        )
        navigationItem.leftBarButtonItem?.tintColor = .secondaryLabel

        let saveItem = UIBarButtonItem(
            title: "保存",
            style: .done,
            target: self,
            action: #selector(saveTapped)
        )
        saveItem.tintColor = AppTheme.primaryColor
        navigationItem.rightBarButtonItem = saveItem
    }

    private func setupLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStackView.axis = .vertical
        contentStackView.spacing = 14
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            contentStackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            contentStackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            contentStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])

        setupTitleCard()
        setupDateTimeCard()
        setupRepeatCard()

        if editingItem != nil {
            deleteButton.setTitle("删除这条待办", for: .normal)
            deleteButton.setTitleColor(.systemRed, for: .normal)
            deleteButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            deleteButton.backgroundColor = SettingsStyle.cardBackgroundColor
            deleteButton.layer.cornerRadius = SettingsStyle.cardCornerRadius
            deleteButton.heightAnchor.constraint(equalToConstant: 48).isActive = true
            deleteButton.addTarget(self, action: #selector(deleteTapped), for: .touchUpInside)
            contentStackView.addArrangedSubview(deleteButton)
        }
    }

    // MARK: - 1. 待办内容卡片（多行输入）

    private func setupTitleCard() {
        titleCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        titleCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        titleCardView.translatesAutoresizingMaskIntoConstraints = false

        titleTextView.font = .systemFont(ofSize: 16)
        titleTextView.textColor = .label
        titleTextView.backgroundColor = .clear
        titleTextView.tintColor = AppTheme.primaryColor
        titleTextView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        titleTextView.delegate = self
        titleTextView.translatesAutoresizingMaskIntoConstraints = false

        titlePlaceholderLabel.text = "输入待办内容..."
        titlePlaceholderLabel.font = .systemFont(ofSize: 16)
        titlePlaceholderLabel.textColor = .placeholderText
        titlePlaceholderLabel.isUserInteractionEnabled = false
        titlePlaceholderLabel.translatesAutoresizingMaskIntoConstraints = false

        titleCardView.addSubview(titleTextView)
        titleCardView.addSubview(titlePlaceholderLabel)

        NSLayoutConstraint.activate([
            titleCardView.heightAnchor.constraint(equalToConstant: 100),

            titleTextView.topAnchor.constraint(equalTo: titleCardView.topAnchor),
            titleTextView.leadingAnchor.constraint(equalTo: titleCardView.leadingAnchor),
            titleTextView.trailingAnchor.constraint(equalTo: titleCardView.trailingAnchor),
            titleTextView.bottomAnchor.constraint(equalTo: titleCardView.bottomAnchor),

            titlePlaceholderLabel.topAnchor.constraint(equalTo: titleCardView.topAnchor, constant: 12),
            titlePlaceholderLabel.leadingAnchor.constraint(equalTo: titleCardView.leadingAnchor, constant: 15),
            titlePlaceholderLabel.trailingAnchor.constraint(equalTo: titleCardView.trailingAnchor, constant: -15),
        ])
        contentStackView.addArrangedSubview(titleCardView)
    }

    // MARK: - 2. 日期与时间卡片

    private func setupDateTimeCard() {
        dateTimeCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        dateTimeCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        dateTimeCardView.translatesAutoresizingMaskIntoConstraints = false

        dateTimeStackView.axis = .vertical
        dateTimeStackView.spacing = 0
        dateTimeStackView.translatesAutoresizingMaskIntoConstraints = false
        dateTimeCardView.addSubview(dateTimeStackView)

        NSLayoutConstraint.activate([
            dateTimeStackView.topAnchor.constraint(equalTo: dateTimeCardView.topAnchor, constant: 4),
            dateTimeStackView.leadingAnchor.constraint(equalTo: dateTimeCardView.leadingAnchor, constant: 14),
            dateTimeStackView.trailingAnchor.constraint(equalTo: dateTimeCardView.trailingAnchor, constant: -14),
            dateTimeStackView.bottomAnchor.constraint(equalTo: dateTimeCardView.bottomAnchor, constant: -12),
        ])

        // 归属日期行
        let dateRow = makePickerRow(icon: "calendar", title: "日期", rightView: datePicker)
        datePicker.datePickerMode = .date
        datePicker.preferredDatePickerStyle = .compact
        datePicker.locale = Locale(identifier: "zh_CN")
        datePicker.tintColor = AppTheme.primaryColor
        dateTimeStackView.addArrangedSubview(dateRow)

        // 快捷日期按钮（今天 / 明天 / 后天）
        let quickDateWrapper = UIView()
        quickDateWrapper.translatesAutoresizingMaskIntoConstraints = false
        let quickDateStack = UIStackView()
        quickDateStack.axis = .horizontal
        quickDateStack.spacing = 8
        quickDateStack.distribution = .fillEqually
        quickDateStack.translatesAutoresizingMaskIntoConstraints = false

        for (label, offset) in [("今天", 0), ("明天", 1), ("后天", 2)] {
            let btn = UIButton(type: .system)
            btn.tag = offset
            btn.setTitle(label, for: .normal)
            btn.setTitleColor(AppTheme.primaryColor, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
            btn.backgroundColor = TodoSemanticColors.primarySoftBackground
            btn.layer.cornerRadius = 8
            btn.heightAnchor.constraint(equalToConstant: 30).isActive = true
            btn.addTarget(self, action: #selector(quickDateTapped(_:)), for: .touchUpInside)
            quickDateStack.addArrangedSubview(btn)
        }
        quickDateWrapper.addSubview(quickDateStack)
        NSLayoutConstraint.activate([
            quickDateStack.topAnchor.constraint(equalTo: quickDateWrapper.topAnchor, constant: 2),
            quickDateStack.leadingAnchor.constraint(equalTo: quickDateWrapper.leadingAnchor),
            quickDateStack.trailingAnchor.constraint(equalTo: quickDateWrapper.trailingAnchor),
            quickDateStack.bottomAnchor.constraint(equalTo: quickDateWrapper.bottomAnchor, constant: -12),
        ])
        dateTimeStackView.addArrangedSubview(quickDateWrapper)

        dateTimeStackView.addArrangedSubview(makeSeparator())

        // 全天开关行
        allDaySwitch.onTintColor = AppTheme.primaryColor
        allDaySwitch.addTarget(self, action: #selector(allDaySwitchChanged), for: .valueChanged)
        let allDayRow = makePickerRow(icon: "sun.max", title: "全天", rightView: allDaySwitch)
        dateTimeStackView.addArrangedSubview(allDayRow)

        // 具体时间行（关闭全天时显示）
        timePicker.datePickerMode = .time
        timePicker.preferredDatePickerStyle = .compact
        timePicker.locale = Locale(identifier: "zh_CN")
        timePicker.tintColor = AppTheme.primaryColor

        timeRowContainer.translatesAutoresizingMaskIntoConstraints = false
        let timeSep = makeSeparator()
        let timeRow = makePickerRow(icon: "clock", title: "具体时间", rightView: timePicker)
        timeRowContainer.addSubview(timeSep)
        timeRowContainer.addSubview(timeRow)
        NSLayoutConstraint.activate([
            timeSep.topAnchor.constraint(equalTo: timeRowContainer.topAnchor),
            timeSep.leadingAnchor.constraint(equalTo: timeRowContainer.leadingAnchor),
            timeSep.trailingAnchor.constraint(equalTo: timeRowContainer.trailingAnchor),

            timeRow.topAnchor.constraint(equalTo: timeSep.bottomAnchor),
            timeRow.leadingAnchor.constraint(equalTo: timeRowContainer.leadingAnchor),
            timeRow.trailingAnchor.constraint(equalTo: timeRowContainer.trailingAnchor),
            timeRow.bottomAnchor.constraint(equalTo: timeRowContainer.bottomAnchor),
        ])
        dateTimeStackView.addArrangedSubview(timeRowContainer)

        dateTimeStackView.addArrangedSubview(makeSeparator())

        // 通知栏提醒开关行
        reminderSwitch.onTintColor = AppTheme.primaryColor
        reminderSwitch.addTarget(self, action: #selector(reminderSwitchChanged), for: .valueChanged)
        let reminderRow = makePickerRow(icon: "bell", title: "通知栏提醒", rightView: reminderSwitch)
        dateTimeStackView.addArrangedSubview(reminderRow)

        reminderHintLabel.font = .systemFont(ofSize: 11)
        reminderHintLabel.textColor = .tertiaryLabel
        reminderHintLabel.numberOfLines = 1
        dateTimeStackView.addArrangedSubview(reminderHintLabel)

        contentStackView.addArrangedSubview(dateTimeCardView)
    }

    // MARK: - 3. 重复规则卡片

    private func setupRepeatCard() {
        repeatCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        repeatCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        repeatCardView.translatesAutoresizingMaskIntoConstraints = false

        let icon = UIImageView(image: UIImage(systemName: "repeat"))
        icon.tintColor = AppTheme.primaryColor
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "重复"
        titleLabel.font = .systemFont(ofSize: 15, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        repeatSummaryLabel.text = "不重复"
        repeatSummaryLabel.font = .systemFont(ofSize: 13)
        repeatSummaryLabel.textColor = .secondaryLabel
        repeatSummaryLabel.textAlignment = .right
        repeatSummaryLabel.translatesAutoresizingMaskIntoConstraints = false

        // 预设规则（2 行 3 列：不重复/每天/工作日 + 周末/节假日/自定义）
        let presetsStack = UIStackView()
        presetsStack.axis = .vertical
        presetsStack.spacing = 8
        presetsStack.translatesAutoresizingMaskIntoConstraints = false

        let row1Presets: [RepeatPreset] = [.none, .daily, .weekdays]
        let row2Presets: [RepeatPreset] = [.weekends, .legalHolidays, .custom]
        presetButtons = []

        for rowPresets in [row1Presets, row2Presets] {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.spacing = 8
            rowStack.distribution = .fillEqually
            for preset in rowPresets {
                let btn = UIButton(type: .system)
                btn.tag = preset.rawValue
                btn.setTitle(preset.title, for: .normal)
                btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
                btn.layer.cornerRadius = 8
                btn.heightAnchor.constraint(equalToConstant: 32).isActive = true
                btn.addTarget(self, action: #selector(repeatPresetTapped(_:)), for: .touchUpInside)
                presetButtons.append(btn)
                rowStack.addArrangedSubview(btn)
            }
            presetsStack.addArrangedSubview(rowStack)
        }

        // 星期一到日多选行
        let weekdayHintLabel = UILabel()
        weekdayHintLabel.text = "按星期选择（工作日=一至五，周末=六日，节假日=法定节日）"
        weekdayHintLabel.font = .systemFont(ofSize: 11)
        weekdayHintLabel.textColor = .tertiaryLabel
        weekdayHintLabel.translatesAutoresizingMaskIntoConstraints = false

        let weekdaysStack = UIStackView()
        weekdaysStack.axis = .horizontal
        weekdaysStack.spacing = 6
        weekdaysStack.distribution = .fillEqually
        weekdaysStack.translatesAutoresizingMaskIntoConstraints = false

        weekdayButtons = orderedWeekdays.map { entry in
            let btn = UIButton(type: .system)
            btn.tag = entry.weekday
            btn.setTitle(entry.title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
            btn.layer.cornerRadius = 17
            btn.heightAnchor.constraint(equalToConstant: 34).isActive = true
            btn.addTarget(self, action: #selector(weekdayTapped(_:)), for: .touchUpInside)
            weekdaysStack.addArrangedSubview(btn)
            return btn
        }

        repeatCardView.addSubview(icon)
        repeatCardView.addSubview(titleLabel)
        repeatCardView.addSubview(repeatSummaryLabel)
        repeatCardView.addSubview(presetsStack)
        repeatCardView.addSubview(weekdayHintLabel)
        repeatCardView.addSubview(weekdaysStack)

        NSLayoutConstraint.activate([
            icon.topAnchor.constraint(equalTo: repeatCardView.topAnchor, constant: 15),
            icon.leadingAnchor.constraint(equalTo: repeatCardView.leadingAnchor, constant: 14),
            icon.widthAnchor.constraint(equalToConstant: 18),
            icon.heightAnchor.constraint(equalToConstant: 18),

            titleLabel.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: 8),
            titleLabel.centerYAnchor.constraint(equalTo: icon.centerYAnchor),

            repeatSummaryLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 8),
            repeatSummaryLabel.trailingAnchor.constraint(equalTo: repeatCardView.trailingAnchor, constant: -14),
            repeatSummaryLabel.centerYAnchor.constraint(equalTo: icon.centerYAnchor),

            presetsStack.topAnchor.constraint(equalTo: icon.bottomAnchor, constant: 14),
            presetsStack.leadingAnchor.constraint(equalTo: repeatCardView.leadingAnchor, constant: 14),
            presetsStack.trailingAnchor.constraint(equalTo: repeatCardView.trailingAnchor, constant: -14),

            weekdayHintLabel.topAnchor.constraint(equalTo: presetsStack.bottomAnchor, constant: 12),
            weekdayHintLabel.leadingAnchor.constraint(equalTo: repeatCardView.leadingAnchor, constant: 14),
            weekdayHintLabel.trailingAnchor.constraint(equalTo: repeatCardView.trailingAnchor, constant: -14),

            weekdaysStack.topAnchor.constraint(equalTo: weekdayHintLabel.bottomAnchor, constant: 8),
            weekdaysStack.leadingAnchor.constraint(equalTo: repeatCardView.leadingAnchor, constant: 14),
            weekdaysStack.trailingAnchor.constraint(equalTo: repeatCardView.trailingAnchor, constant: -14),
            weekdaysStack.bottomAnchor.constraint(equalTo: repeatCardView.bottomAnchor, constant: -14),
        ])

        contentStackView.addArrangedSubview(repeatCardView)
    }

    // MARK: - 通用行构造

    private func makePickerRow(icon: String, title: String, rightView: UIView) -> UIView {
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = AppTheme.primaryColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 15, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        rightView.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(iconView)
        row.addSubview(titleLabel)
        row.addSubview(rightView)

        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 48),

            iconView.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            iconView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            rightView.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            rightView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])

        return row
    }

    private func makeSeparator() -> UIView {
        let sep = UIView()
        sep.backgroundColor = SettingsStyle.separatorColor
        sep.translatesAutoresizingMaskIntoConstraints = false
        sep.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight).isActive = true
        return sep
    }

    // MARK: - 初始值与状态同步

    private func configureInitialValues() {
        let initialText = editingItem?.title ?? initialTitle ?? ""
        titleTextView.text = initialText
        titlePlaceholderLabel.isHidden = !initialText.isEmpty
        datePicker.date = initialDate

        let isAllDay = initialIsAllDay
        allDaySwitch.isOn = isAllDay
        timePicker.date = editingItem?.scheduledDate ?? defaultSpecificTime(basedOn: initialDate)
        timeRowContainer.isHidden = isAllDay

        reminderSwitch.isOn = editingItem?.reminderEnabled ?? true
        updateReminderHint()

        let rule = editingItem?.repeatRule ?? .none
        applyRepeatRule(rule)
    }

    private func updateReminderHint() {
        if !TodoNotificationManager.shared.isTodoReminderEnabled {
            reminderHintLabel.text = "已在「设置 - 新消息通知」中关闭待办事项总开关"
        } else if !reminderSwitch.isOn {
            reminderHintLabel.text = "已关闭通知栏提醒，仅在待办列表中展示"
        } else if allDaySwitch.isOn {
            let timeText = TodoNotificationManager.shared.allDayReminderTimeText
            reminderHintLabel.text = "全天待办默认在当天 \(timeText) 推送通知提醒"
        } else {
            reminderHintLabel.text = "将在设定的具体时间准点推送通知提醒"
        }
    }

    private func defaultSpecificTime(basedOn date: Date) -> Date {
        let calendar = Calendar.current
        var comps = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        comps.hour = min(23, (comps.hour ?? 9) + 1)
        comps.minute = 0
        return calendar.date(from: comps) ?? date
    }

    private func applyRepeatRule(_ rule: HomeTodoRepeatRule) {
        switch rule {
        case .none:
            currentPreset = .none
            selectedWeekdays = []
        case .daily:
            currentPreset = .daily
            selectedWeekdays = Set([1, 2, 3, 4, 5, 6, 7])
        case .weekdays:
            currentPreset = .weekdays
            selectedWeekdays = Set([2, 3, 4, 5, 6])
        case .holidays:
            currentPreset = .weekends
            selectedWeekdays = Set([1, 7])
        case .legalHolidays:
            currentPreset = .legalHolidays
            selectedWeekdays = []
        case let .customWeekdays(days):
            selectedWeekdays = Set(days)
            syncPresetFromSelectedWeekdays()
        }
        updateRepeatUI()
    }

    private func syncPresetFromSelectedWeekdays() {
        if selectedWeekdays.isEmpty {
            currentPreset = .none
        } else if selectedWeekdays == Set([1, 2, 3, 4, 5, 6, 7]) {
            currentPreset = .daily
        } else if selectedWeekdays == Set([2, 3, 4, 5, 6]) {
            currentPreset = .weekdays
        } else if selectedWeekdays == Set([1, 7]) {
            currentPreset = .weekends
        } else {
            currentPreset = .custom
        }
    }

    private func buildCurrentRepeatRule() -> HomeTodoRepeatRule {
        switch currentPreset {
        case .none:
            return .none
        case .daily:
            return .daily
        case .weekdays:
            return .weekdays
        case .weekends:
            return .holidays
        case .legalHolidays:
            return .legalHolidays
        case .custom:
            let sorted = Array(selectedWeekdays).sorted()
            return sorted.isEmpty ? .none : .customWeekdays(sorted)
        }
    }

    private func updateRepeatUI() {
        let rule = buildCurrentRepeatRule()
        repeatSummaryLabel.text = rule.shortDisplayText ?? "不重复"

        for btn in presetButtons {
            let isSelected = btn.tag == currentPreset.rawValue
            if isSelected {
                btn.backgroundColor = AppTheme.primaryColor
                btn.setTitleColor(.white, for: .normal)
            } else {
                btn.backgroundColor = .tertiarySystemGroupedBackground
                btn.setTitleColor(.secondaryLabel, for: .normal)
            }
        }

        for btn in weekdayButtons {
            let isSelected = selectedWeekdays.contains(btn.tag)
            if isSelected {
                btn.backgroundColor = AppTheme.primaryColor
                btn.setTitleColor(.white, for: .normal)
            } else {
                btn.backgroundColor = .tertiarySystemGroupedBackground
                btn.setTitleColor(.label, for: .normal)
            }
        }
    }

    // MARK: - 交互事件

    @objc private func quickDateTapped(_ sender: UIButton) {
        if let target = Calendar.current.date(byAdding: .day, value: sender.tag, to: Date()) {
            datePicker.setDate(target, animated: true)
        }
    }

    @objc private func allDaySwitchChanged() {
        updateReminderHint()
        UIView.animate(withDuration: 0.2) {
            self.timeRowContainer.isHidden = self.allDaySwitch.isOn
            self.view.layoutIfNeeded()
        }
    }

    @objc private func reminderSwitchChanged() {
        updateReminderHint()
        guard reminderSwitch.isOn else { return }

        TodoNotificationManager.shared.checkAuthorizationStatus { [weak self] status in
            guard let self else { return }
            switch status {
            case .notDetermined:
                TodoNotificationManager.shared.requestAuthorizationIfNeeded { granted in
                    if !granted {
                        self.reminderSwitch.setOn(false, animated: true)
                        self.updateReminderHint()
                    }
                }
            case .denied:
                let alert = UIAlertController(
                    title: "未开启通知权限",
                    message: "请在系统设置中允许「知行」发送通知，以便到点提醒待办。",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
                    self.reminderSwitch.setOn(false, animated: true)
                    self.updateReminderHint()
                })
                alert.addAction(UIAlertAction(title: "去设置", style: .default) { _ in
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                })
                self.present(alert, animated: true)
            default:
                break
            }
        }
    }

    @objc private func repeatPresetTapped(_ sender: UIButton) {
        guard let preset = RepeatPreset(rawValue: sender.tag) else { return }
        switch preset {
        case .none:
            applyRepeatRule(.none)
        case .daily:
            applyRepeatRule(.daily)
        case .weekdays:
            applyRepeatRule(.weekdays)
        case .weekends:
            applyRepeatRule(.holidays)
        case .legalHolidays:
            applyRepeatRule(.legalHolidays)
        case .custom:
            currentPreset = .custom
            if selectedWeekdays.isEmpty {
                let weekday = Calendar.current.component(.weekday, from: datePicker.date)
                selectedWeekdays = [weekday]
            }
            updateRepeatUI()
        }
    }

    @objc private func weekdayTapped(_ sender: UIButton) {
        let day = sender.tag
        if selectedWeekdays.contains(day) {
            selectedWeekdays.remove(day)
        } else {
            selectedWeekdays.insert(day)
        }
        syncPresetFromSelectedWeekdays()
        updateRepeatUI()
    }

    @objc private func cancelTapped() {
        dismiss(animated: true)
    }

    @objc private func saveTapped() {
        let text = titleTextView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            let alert = UIAlertController(title: "提示", message: "请输入待办内容", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "知道了", style: .default))
            present(alert, animated: true)
            return
        }

        let isAllDay = allDaySwitch.isOn
        let reminderEnabled = reminderSwitch.isOn
        let finalScheduledDate = combinedDate(date: datePicker.date, time: timePicker.date, isAllDay: isAllDay)
        let repeatRule = buildCurrentRepeatRule()

        if let editingItem {
            HomeTodoDataStore.shared.updateItem(
                id: editingItem.id,
                title: text,
                scheduledDate: finalScheduledDate,
                isAllDay: isAllDay,
                reminderEnabled: reminderEnabled,
                repeatRule: repeatRule
            )
        } else {
            HomeTodoDataStore.shared.addItem(
                title: text,
                scheduledDate: finalScheduledDate,
                isAllDay: isAllDay,
                reminderEnabled: reminderEnabled,
                repeatRule: repeatRule
            )
        }

        dismiss(animated: true) { [weak self] in
            self?.onSaved?()
        }
    }

    private func combinedDate(date: Date, time: Date, isAllDay: Bool) -> Date {
        let calendar = Calendar.current
        var dateComps = calendar.dateComponents([.year, .month, .day], from: date)
        if isAllDay {
            let nowComps = calendar.dateComponents([.hour, .minute, .second], from: Date())
            dateComps.hour = nowComps.hour
            dateComps.minute = nowComps.minute
            dateComps.second = nowComps.second
        } else {
            let timeComps = calendar.dateComponents([.hour, .minute], from: time)
            dateComps.hour = timeComps.hour
            dateComps.minute = timeComps.minute
            dateComps.second = 0
        }
        return calendar.date(from: dateComps) ?? date
    }

    @objc private func deleteTapped() {
        guard let editingItem else { return }
        HomeTodoDataStore.shared.deleteItem(id: editingItem.id)
        dismiss(animated: true) { [weak self] in
            self?.onDeleted?()
        }
    }
}

extension TodoEditorViewController: UITextViewDelegate {
    func textViewDidChange(_ textView: UITextView) {
        titlePlaceholderLabel.isHidden = !textView.text.isEmpty
    }
}
