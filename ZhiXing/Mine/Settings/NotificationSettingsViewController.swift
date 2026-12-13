//
//  NotificationSettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import UIKit
import UserNotifications

/// 新消息通知设置页面
/// 支持查看系统通知权限、开关「待办事项」通知提醒以及自定义全天待办默认提醒时间
/// 全面适配浅色与深色模式
final class NotificationSettingsViewController: UIViewController {
    // MARK: - 视图组件

    private let settingsPageView = SettingsPageView()

    private let systemCardView = SettingsCardView()
    private let systemStatusLabel = UILabel()
    private let systemArrowView = UIImageView()

    private let todoCardView = SettingsCardView()
    private let todoReminderSwitch = UISwitch()
    private let allDayTimeRowContainer = UIView()
    private let allDayTimeSeparator = UIView()
    private let allDayTimePicker = UIDatePicker()

    private let footerHintLabel = UILabel()

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupUI()
        syncInitialValues()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshSystemAuthorizationStatus),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        refreshSystemAuthorizationStatus()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        navigationItem.largeTitleDisplayMode = .never
        setupCustomNavigationBar(title: "新消息通知")
    }

    // MARK: - 页面布局

    private func setupUI() {
        settingsPageView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(settingsPageView)

        NSLayoutConstraint.activate([
            settingsPageView.topAnchor.constraint(equalTo: view.topAnchor),
            settingsPageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            settingsPageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            settingsPageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        setupSystemPermissionCard()
        setupTodoNotificationCard()
        setupFooterHint()
    }

    private func setupSystemPermissionCard() {
        let row = UIControl()
        row.addTarget(self, action: #selector(systemPermissionRowTapped), for: .touchUpInside)
        row.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: "bell.badge"))
        iconView.tintColor = SettingsStyle.iconColor
        iconView.contentMode = .scaleAspectFit
        iconView.isUserInteractionEnabled = false
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "接收系统通知"
        titleLabel.font = SettingsStyle.titleFont
        titleLabel.textColor = .label
        titleLabel.isUserInteractionEnabled = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        systemStatusLabel.text = "检查中..."
        systemStatusLabel.font = .systemFont(ofSize: 14)
        systemStatusLabel.textColor = .secondaryLabel
        systemStatusLabel.textAlignment = .right
        systemStatusLabel.isUserInteractionEnabled = false
        systemStatusLabel.translatesAutoresizingMaskIntoConstraints = false

        systemArrowView.image = UIImage(systemName: "chevron.right")
        systemArrowView.tintColor = SettingsStyle.arrowColor
        systemArrowView.contentMode = .scaleAspectFit
        systemArrowView.isUserInteractionEnabled = false
        systemArrowView.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(iconView)
        row.addSubview(titleLabel)
        row.addSubview(systemStatusLabel)
        row.addSubview(systemArrowView)

        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight),

            iconView.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: SettingsStyle.iconLeadingSpacing),
            iconView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: SettingsStyle.iconSize),
            iconView.heightAnchor.constraint(equalToConstant: SettingsStyle.iconSize),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: SettingsStyle.iconTitleSpacing),
            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            systemArrowView.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -SettingsStyle.arrowTrailingSpacing),
            systemArrowView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            systemArrowView.widthAnchor.constraint(equalToConstant: 12),
            systemArrowView.heightAnchor.constraint(equalToConstant: 16),

            systemStatusLabel.trailingAnchor.constraint(equalTo: systemArrowView.leadingAnchor, constant: -8),
            systemStatusLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            systemStatusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 12),
        ])

        systemCardView.addRow(row)
        settingsPageView.addCard(systemCardView)
    }

    private func setupTodoNotificationCard() {
        // 1. 待办事项提醒开关行
        let switchRow = UIView()
        switchRow.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: "checklist"))
        iconView.tintColor = SettingsStyle.iconColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "待办事项"
        titleLabel.font = SettingsStyle.titleFont
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        todoReminderSwitch.onTintColor = AppTheme.primaryColor
        todoReminderSwitch.addTarget(self, action: #selector(todoReminderSwitchChanged), for: .valueChanged)
        todoReminderSwitch.translatesAutoresizingMaskIntoConstraints = false

        switchRow.addSubview(iconView)
        switchRow.addSubview(titleLabel)
        switchRow.addSubview(todoReminderSwitch)

        NSLayoutConstraint.activate([
            switchRow.heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight),

            iconView.leadingAnchor.constraint(equalTo: switchRow.leadingAnchor, constant: SettingsStyle.iconLeadingSpacing),
            iconView.centerYAnchor.constraint(equalTo: switchRow.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: SettingsStyle.iconSize),
            iconView.heightAnchor.constraint(equalToConstant: SettingsStyle.iconSize),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: SettingsStyle.iconTitleSpacing),
            titleLabel.centerYAnchor.constraint(equalTo: switchRow.centerYAnchor),

            todoReminderSwitch.trailingAnchor.constraint(equalTo: switchRow.trailingAnchor, constant: -16),
            todoReminderSwitch.centerYAnchor.constraint(equalTo: switchRow.centerYAnchor),
        ])

        todoCardView.addRow(switchRow)

        // 2. 全天待办提醒时间行（开关开启时显示）
        allDayTimeSeparator.backgroundColor = SettingsStyle.separatorColor
        allDayTimeSeparator.translatesAutoresizingMaskIntoConstraints = false
        allDayTimeSeparator.heightAnchor.constraint(equalToConstant: SettingsStyle.separatorHeight).isActive = true

        allDayTimeRowContainer.translatesAutoresizingMaskIntoConstraints = false

        let timeIconView = UIImageView(image: UIImage(systemName: "clock"))
        timeIconView.tintColor = SettingsStyle.iconColor
        timeIconView.contentMode = .scaleAspectFit
        timeIconView.translatesAutoresizingMaskIntoConstraints = false

        let timeTitleLabel = UILabel()
        timeTitleLabel.text = "全天待办提醒时间"
        timeTitleLabel.font = SettingsStyle.titleFont
        timeTitleLabel.textColor = .label
        timeTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        allDayTimePicker.datePickerMode = .time
        allDayTimePicker.preferredDatePickerStyle = .compact
        allDayTimePicker.locale = Locale(identifier: "zh_CN")
        allDayTimePicker.tintColor = AppTheme.primaryColor
        allDayTimePicker.addTarget(self, action: #selector(allDayTimeChanged), for: .valueChanged)
        allDayTimePicker.translatesAutoresizingMaskIntoConstraints = false

        allDayTimeRowContainer.addSubview(timeIconView)
        allDayTimeRowContainer.addSubview(timeTitleLabel)
        allDayTimeRowContainer.addSubview(allDayTimePicker)

        NSLayoutConstraint.activate([
            allDayTimeRowContainer.heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight),

            timeIconView.leadingAnchor.constraint(equalTo: allDayTimeRowContainer.leadingAnchor, constant: SettingsStyle.iconLeadingSpacing),
            timeIconView.centerYAnchor.constraint(equalTo: allDayTimeRowContainer.centerYAnchor),
            timeIconView.widthAnchor.constraint(equalToConstant: SettingsStyle.iconSize),
            timeIconView.heightAnchor.constraint(equalToConstant: SettingsStyle.iconSize),

            timeTitleLabel.leadingAnchor.constraint(equalTo: timeIconView.trailingAnchor, constant: SettingsStyle.iconTitleSpacing),
            timeTitleLabel.centerYAnchor.constraint(equalTo: allDayTimeRowContainer.centerYAnchor),

            allDayTimePicker.trailingAnchor.constraint(equalTo: allDayTimeRowContainer.trailingAnchor, constant: -16),
            allDayTimePicker.centerYAnchor.constraint(equalTo: allDayTimeRowContainer.centerYAnchor),
        ])

        todoCardView.addRow(allDayTimeSeparator)
        todoCardView.addRow(allDayTimeRowContainer)
        settingsPageView.addCard(todoCardView)
    }

    private func setupFooterHint() {
        let hintCard = SettingsCardView()
        hintCard.backgroundColor = .clear

        let wrapper = UIView()
        wrapper.translatesAutoresizingMaskIntoConstraints = false

        footerHintLabel.text = "开启「待办事项」后，具体时间待办将准点推送通知栏提醒，全天待办将在上方设定的时间推送，并同步记录到首页消息中心。"
        footerHintLabel.font = .systemFont(ofSize: 13)
        footerHintLabel.textColor = .secondaryLabel
        footerHintLabel.numberOfLines = 0
        footerHintLabel.translatesAutoresizingMaskIntoConstraints = false

        wrapper.addSubview(footerHintLabel)
        NSLayoutConstraint.activate([
            footerHintLabel.topAnchor.constraint(equalTo: wrapper.topAnchor),
            footerHintLabel.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 4),
            footerHintLabel.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -4),
            footerHintLabel.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
        ])

        hintCard.addRow(wrapper)
        settingsPageView.addCard(hintCard)
    }

    // MARK: - 状态同步

    private func syncInitialValues() {
        let manager = TodoNotificationManager.shared
        todoReminderSwitch.isOn = manager.isTodoReminderEnabled
        updateAllDayRowVisibility(animated: false)

        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = manager.allDayReminderHour
        comps.minute = manager.allDayReminderMinute
        allDayTimePicker.date = Calendar.current.date(from: comps) ?? Date()
    }

    private func updateAllDayRowVisibility(animated: Bool) {
        let shouldHide = !todoReminderSwitch.isOn
        let apply = {
            self.allDayTimeSeparator.isHidden = shouldHide
            self.allDayTimeRowContainer.isHidden = shouldHide
            self.view.layoutIfNeeded()
        }
        if animated {
            UIView.animate(withDuration: 0.2, animations: apply)
        } else {
            apply()
        }
    }

    @objc private func refreshSystemAuthorizationStatus() {
        TodoNotificationManager.shared.checkAuthorizationStatus { [weak self] status in
            guard let self else { return }
            switch status {
            case .authorized, .provisional, .ephemeral:
                self.systemStatusLabel.text = "已开启"
                self.systemStatusLabel.textColor = .secondaryLabel
            case .denied:
                self.systemStatusLabel.text = "已关闭，去开启"
                self.systemStatusLabel.textColor = .systemOrange
            case .notDetermined:
                self.systemStatusLabel.text = "未授权"
                self.systemStatusLabel.textColor = AppTheme.primaryColor
            @unknown default:
                self.systemStatusLabel.text = "未知"
                self.systemStatusLabel.textColor = .secondaryLabel
            }
        }
    }

    // MARK: - 交互事件

    @objc private func systemPermissionRowTapped() {
        TodoNotificationManager.shared.checkAuthorizationStatus { [weak self] status in
            guard let self else { return }
            if status == .notDetermined {
                TodoNotificationManager.shared.requestAuthorizationIfNeeded { _ in
                    self.refreshSystemAuthorizationStatus()
                }
            } else if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        }
    }

    @objc private func todoReminderSwitchChanged() {
        let isOn = todoReminderSwitch.isOn
        guard isOn else {
            TodoNotificationManager.shared.isTodoReminderEnabled = false
            updateAllDayRowVisibility(animated: true)
            return
        }

        TodoNotificationManager.shared.checkAuthorizationStatus { [weak self] status in
            guard let self else { return }
            switch status {
            case .authorized, .provisional, .ephemeral:
                TodoNotificationManager.shared.isTodoReminderEnabled = true
                self.updateAllDayRowVisibility(animated: true)
            case .notDetermined:
                TodoNotificationManager.shared.requestAuthorizationIfNeeded { granted in
                    self.refreshSystemAuthorizationStatus()
                    if granted {
                        TodoNotificationManager.shared.isTodoReminderEnabled = true
                    } else {
                        self.todoReminderSwitch.setOn(false, animated: true)
                    }
                    self.updateAllDayRowVisibility(animated: true)
                }
            case .denied:
                let alert = UIAlertController(
                    title: "未开启系统通知权限",
                    message: "请在系统设置中允许「知行」发送通知，才能收到待办事项提醒。",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
                    self.todoReminderSwitch.setOn(false, animated: true)
                    self.updateAllDayRowVisibility(animated: true)
                })
                alert.addAction(UIAlertAction(title: "去设置", style: .default) { _ in
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                })
                self.present(alert, animated: true)
            @unknown default:
                break
            }
        }
    }

    @objc private func allDayTimeChanged() {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: allDayTimePicker.date)
        TodoNotificationManager.shared.updateAllDayReminderTime(
            hour: comps.hour ?? TodoNotificationManager.defaultAllDayHour,
            minute: comps.minute ?? TodoNotificationManager.defaultAllDayMinute
        )
    }
}
