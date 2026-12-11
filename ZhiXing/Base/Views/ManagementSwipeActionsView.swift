//
//  ManagementSwipeActionsView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 通用列表左滑操作按钮
/// 统一管理修改和删除按钮的布局与点击事件
final class ManagementSwipeActionsView: UIView {
    // MARK: - 回调

    var onEditTapped: (() -> Void)?
    var onDeleteTapped: (() -> Void)?

    // MARK: - 页面组件

    private let stackView = UIStackView()
    private let editButton = UIButton(type: .custom)
    private let deleteButton = UIButton(type: .custom)

    // MARK: - 尺寸

    private let buttonWidth: CGFloat = 68

    var totalWidth: CGFloat {
        buttonWidth * 2
    }

    // MARK: - 初始化

    override init(frame: CGRect) {
        super.init(frame: frame)

        setupView()
        setupButtons()
        setupLayout()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    // MARK: - 页面设置

    private func setupView() {
        backgroundColor = .clear
        clipsToBounds = true
    }

    /// 设置操作按钮
    private func setupButtons() {
        configureButton(
            editButton,
            title: "修改",
            backgroundColor: AppTheme.primaryColor,
            action: #selector(editButtonTapped)
        )

        configureButton(
            deleteButton,
            title: "删除",
            backgroundColor: .systemRed,
            action: #selector(deleteButtonTapped)
        )
    }

    /// 统一设置按钮样式
    private func configureButton(
        _ button: UIButton,
        title: String,
        backgroundColor: UIColor,
        action: Selector
    ) {
        button.translatesAutoresizingMaskIntoConstraints = false

        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 15, weight: .medium),
            .foregroundColor: UIColor.white,
            .baselineOffset: 0,
        ]

        button.setAttributedTitle(
            NSAttributedString(
                string: title,
                attributes: attributes
            ),
            for: .normal
        )

        button.backgroundColor = backgroundColor
        button.contentVerticalAlignment = .center
        button.contentHorizontalAlignment = .center
        button.titleLabel?.textAlignment = .center

        button.addTarget(
            self,
            action: action,
            for: .touchUpInside
        )
    }

    /// 设置按钮布局
    private func setupLayout() {
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.spacing = 0
        stackView.alignment = .fill
        stackView.distribution = .fillEqually

        stackView.addArrangedSubview(editButton)
        stackView.addArrangedSubview(deleteButton)

        addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: topAnchor),
            stackView.leadingAnchor.constraint(equalTo: leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: bottomAnchor),

            widthAnchor.constraint(equalToConstant: totalWidth),
        ])
    }

    // MARK: - 按钮事件

    @objc private func editButtonTapped() {
        onEditTapped?()
    }

    @objc private func deleteButtonTapped() {
        onDeleteTapped?()
    }
}
