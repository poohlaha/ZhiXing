//
//  SettingsPageView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 设置页面通用布局容器
final class SettingsPageView: UIView {
    // MARK: - 页面组件

    /// L0 液态玻璃弥散氛围背景（关闭液态玻璃时自动隐藏）
    private let meshBackdropView = AppMeshBackdropView()

    /// 页面滚动视图
    private let scrollView = UIScrollView()

    /// 滚动内容容器
    private let contentView = UIView()

    /// 页面卡片纵向排列容器
    private let stackView = UIStackView()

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

    // MARK: - 页面布局

    /// 初始化页面背景和滚动布局
    private func setupView() {
        backgroundColor = AppGlassTheme.isEnabled
            ? AppGlassTheme.pageBackgroundColor
            : SettingsStyle.pageBackgroundColor

        meshBackdropView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(meshBackdropView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.backgroundColor = .clear

        contentView.translatesAutoresizingMaskIntoConstraints = false

        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .vertical
        stackView.spacing = SettingsStyle.cardSpacing
        stackView.alignment = .fill
        stackView.distribution = .fill

        addSubview(scrollView)
        scrollView.addSubview(contentView)
        contentView.addSubview(stackView)

        NSLayoutConstraint.activate([
            meshBackdropView.topAnchor.constraint(equalTo: topAnchor),
            meshBackdropView.leadingAnchor.constraint(equalTo: leadingAnchor),
            meshBackdropView.trailingAnchor.constraint(equalTo: trailingAnchor),
            meshBackdropView.bottomAnchor.constraint(equalTo: bottomAnchor),

            // 滚动区域占满页面
            scrollView.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            // 内容容器与滚动区域关联
            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            // 卡片排列区域
            stackView.topAnchor.constraint(
                equalTo: contentView.topAnchor,
                constant: SettingsStyle.pageTopSpacing
            ),
            stackView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: SettingsStyle.cardHorizontalMargin
            ),
            stackView.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -SettingsStyle.cardHorizontalMargin
            ),
            stackView.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -SettingsStyle.pageBottomSpacing
            ),
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(refreshGlassAppearance),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        refreshGlassAppearance()
    }

    @objc private func refreshGlassAppearance() {
        backgroundColor = AppGlassTheme.isEnabled
            ? AppGlassTheme.pageBackgroundColor
            : SettingsStyle.pageBackgroundColor
        meshBackdropView.refreshAppearance()
    }

    // MARK: - 添加卡片

    /// 向页面添加一张卡片
    func addCard(_ card: SettingsCardView) {
        stackView.addArrangedSubview(card)
    }

    /// 清空页面中的所有卡片
    func removeAllCards() {
        for view in stackView.arrangedSubviews {
            stackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
    }
}
