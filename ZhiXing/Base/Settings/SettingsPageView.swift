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

    // MARK: - 页面布局

    /// 初始化页面背景和滚动布局
    private func setupView() {
        backgroundColor = SettingsStyle.pageBackgroundColor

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
