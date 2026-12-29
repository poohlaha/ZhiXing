//
//  SettingsRowView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 设置页面通用设置行
final class SettingsRowView: UIView {
    // MARK: - 控件

    /// 左侧图标
    private let iconView = UIImageView()

    /// 中间标题
    private let titleLabel = UILabel()

    /// 右侧箭头
    private let arrowView = UIImageView()

    /// 右侧开关
    private let switchView = UISwitch()

    /// 右侧状态文字
    private let rightTextLabel: UILabel = {
        let label = UILabel()
        label.font = .systemFont(ofSize: 13)
        label.textColor = .secondaryLabel
        label.textAlignment = .right
        label.isHidden = true
        return label
    }()

    /// 设置行点击回调
    var onTap: (() -> Void)?

    /// 开关状态变化回调
    var onSwitchChanged: ((Bool) -> Void)?

    // MARK: - 初始化

    /// 普通设置行，右侧显示箭头
    init(title: String, icon: String) {
        super.init(frame: .zero)
        setupView(title: title, icon: icon, showsArrow: true, showsSwitch: false)
    }

    /// 开关设置行，右侧显示 Switch
    init(title: String, icon: String, isOn: Bool) {
        super.init(frame: .zero)
        setupView(title: title, icon: icon, showsArrow: false, showsSwitch: true)
        switchView.isOn = isOn
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView(title: "", icon: "", showsArrow: true, showsSwitch: false)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 页面布局

    /// 初始化设置行
    private func setupView(
        title: String,
        icon: String,
        showsArrow: Bool,
        showsSwitch: Bool
    ) {
        backgroundColor = .clear

        // 设置图标
        iconView.image = UIImage(systemName: icon)
        iconView.tintColor = SettingsStyle.iconColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        // 设置标题
        titleLabel.text = title
        titleLabel.textColor = .label
        titleLabel.font = SettingsStyle.titleFont
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)

        // 添加右侧状态文字
        rightTextLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rightTextLabel)

        // 设置行高度和基础布局
        var constraints: [NSLayoutConstraint] = [
            heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight),

            iconView.leadingAnchor.constraint(
                equalTo: leadingAnchor,
                constant: SettingsStyle.iconLeadingSpacing
            ),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: SettingsStyle.iconSize),
            iconView.heightAnchor.constraint(equalToConstant: SettingsStyle.iconSize),

            titleLabel.leadingAnchor.constraint(
                equalTo: iconView.trailingAnchor,
                constant: SettingsStyle.iconTitleSpacing
            ),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.trailingAnchor.constraint(
                lessThanOrEqualTo: rightTextLabel.leadingAnchor,
                constant: -12
            ),
        ]

        // 右侧箭头模式
        if showsArrow {
            arrowView.image = UIImage(systemName: "chevron.right")
            arrowView.tintColor = SettingsStyle.arrowColor
            arrowView.contentMode = .scaleAspectFit
            arrowView.translatesAutoresizingMaskIntoConstraints = false

            addSubview(arrowView)

            // 右侧状态文字位于箭头左侧
            constraints.append(contentsOf: [
                rightTextLabel.trailingAnchor.constraint(
                    equalTo: arrowView.leadingAnchor,
                    constant: -8
                ),
                rightTextLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])

            constraints.append(contentsOf: [
                arrowView.trailingAnchor.constraint(
                    equalTo: trailingAnchor,
                    constant: -SettingsStyle.arrowTrailingSpacing
                ),
                arrowView.centerYAnchor.constraint(equalTo: centerYAnchor),
                arrowView.widthAnchor.constraint(equalToConstant: 8),
                arrowView.heightAnchor.constraint(equalToConstant: 14),
            ])

            // 普通入口添加点击手势
            let tapGesture = UITapGestureRecognizer(
                target: self,
                action: #selector(handleTap)
            )
            addGestureRecognizer(tapGesture)
            isUserInteractionEnabled = true
        }

        // 右侧开关模式
        if showsSwitch {
            // 开启状态颜色与底部 TabBar 选中颜色保持一致
            switchView.onTintColor = AppTheme.primaryColor
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(handleThemeChanged),
                name: AppTheme.didChangeNotification,
                object: nil
            )

            switchView.translatesAutoresizingMaskIntoConstraints = false
            switchView.addTarget(
                self,
                action: #selector(handleSwitchChanged),
                for: .valueChanged
            )

            addSubview(switchView)

            constraints.append(contentsOf: [
                switchView.trailingAnchor.constraint(
                    equalTo: trailingAnchor,
                    constant: -SettingsStyle.arrowTrailingSpacing
                ),
                switchView.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
        }

        NSLayoutConstraint.activate(constraints)
    }

    // MARK: - 事件处理

    /// 处理普通设置行点击
    @objc private func handleTap() {
        onTap?()
    }

    /// 处理开关状态变化
    @objc private func handleSwitchChanged() {
        onSwitchChanged?(switchView.isOn)
    }

    @objc private func handleThemeChanged() {
        switchView.onTintColor = AppTheme.primaryColor
    }

    // MARK: - 外部设置接口

    /// 设置开关状态
    func setSwitchOn(_ isOn: Bool, animated: Bool = false) {
        switchView.setOn(isOn, animated: animated)
    }

    /// 设置左侧图标颜色
    func setIconTintColor(_ color: UIColor) {
        iconView.tintColor = color
    }

    /// 设置右侧状态文字
    func setRightText(_ text: String) {
        rightTextLabel.text = text
        rightTextLabel.isHidden = text.isEmpty
    }

    /// 获取当前开关状态
    var isSwitchOn: Bool {
        return switchView.isOn
    }
}
