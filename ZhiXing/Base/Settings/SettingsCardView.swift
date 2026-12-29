//
//  SettingsCardView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//
import UIKit

/// 设置页面通用白色卡片
final class SettingsCardView: UIView {
    // MARK: - 页面组件

    /// 卡片内部纵向排列容器
    private let stackView = UIStackView()

    /// 当前卡片已添加的设置行数量
    private var rowCount = 0

    // MARK: - 初始化

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            zx_refreshGlassSurfaceIfNeeded()
        }
    }

    // MARK: - 页面布局

    /// 初始化卡片外观和内部布局
    private func setupView() {
        backgroundColor = SettingsStyle.cardBackgroundColor
        layer.cornerRadius = SettingsStyle.cardCornerRadius
        layer.cornerCurve = .continuous
        clipsToBounds = true

        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .vertical
        stackView.spacing = 0
        stackView.alignment = .fill
        stackView.distribution = .fill

        addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: SettingsStyle.cardBackgroundColor,
            showsShadow: false
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    @objc private func handleGlassChanged() {
        zx_refreshGlassSurfaceIfNeeded()
    }

    // MARK: - 添加内容

    /// 向卡片中添加一个设置行
    func addRow(_ row: UIView) {
        // 只有非第一行才添加分割线
        if rowCount > 0 {
            addSeparator()
        }

        // 添加当前设置行
        stackView.addArrangedSubview(row)

        // 更新设置行数量
        rowCount += 1
    }

    /// 添加卡片内部的分割线
    func addSeparator() {
        // 创建分割线容器
        let separatorContainer = UIView()
        separatorContainer.translatesAutoresizingMaskIntoConstraints = false

        // 创建实际分割线
        let separator = UIView()
        separator.backgroundColor = SettingsStyle.separatorColor
        separator.translatesAutoresizingMaskIntoConstraints = false

        separatorContainer.addSubview(separator)

        // 设置分割线缩进
        // 设置分割线左右缩进
        NSLayoutConstraint.activate([
            separator.topAnchor.constraint(equalTo: separatorContainer.topAnchor),
            separator.bottomAnchor.constraint(equalTo: separatorContainer.bottomAnchor),

            // 左侧缩进 16pt
            separator.leadingAnchor.constraint(
                equalTo: separatorContainer.leadingAnchor,
                constant: 16
            ),

            // 右侧也缩进 16pt
            separator.trailingAnchor.constraint(
                equalTo: separatorContainer.trailingAnchor,
                constant: -16
            ),
        ])

        // 设置分割线容器高度
        separatorContainer.heightAnchor.constraint(
            equalToConstant: SettingsStyle.separatorHeight
        ).isActive = true

        stackView.addArrangedSubview(separatorContainer)
    }

    /// 清空卡片内部所有内容
    func removeAllRows() {
        for view in stackView.arrangedSubviews {
            stackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        rowCount = 0
    }
}
