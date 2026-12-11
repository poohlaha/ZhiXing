//
//  ModelRowView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 模型列表行
/// 复用 ManagementRowView 实现卡片展示与左滑修改、删除交互
final class ModelRowView: UIView, UIGestureRecognizerDelegate {
    // MARK: - 回调

    var onEditTapped: ((UUID) -> Void)?
    var onDeleteTapped: ((UUID) -> Void)?

    // MARK: - 数据

    private let model: AIModelItem
    private let isDefault: Bool

    // MARK: - 页面组件

    private var managementRowView: ManagementRowView!
    private let cardContentView = UIView()
    private let badgeContainerView = UIView()
    private let badgeLabel = UILabel()
    private let nameLabel = UILabel()
    private let defaultTagLabel = UILabel()
    private let urlLabel = UILabel()
    private let swipeActionsView = ManagementSwipeActionsView()

    // MARK: - 初始化

    init(model: AIModelItem, isDefault: Bool) {
        self.model = model
        self.isDefault = isDefault

        super.init(frame: .zero)

        setupView()
        setupContent()
        setupRow()
        setupTapGesture()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    // MARK: - 页面构建

    private func setupView() {
        backgroundColor = .clear
        layer.cornerRadius = SettingsStyle.cardCornerRadius
        clipsToBounds = true
    }

    private func setupContent() {
        cardContentView.backgroundColor = SettingsStyle.cardBackgroundColor
        cardContentView.translatesAutoresizingMaskIntoConstraints = false

        // 左侧首字母图标徽章
        badgeContainerView.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        badgeContainerView.layer.cornerRadius = 10
        badgeContainerView.translatesAutoresizingMaskIntoConstraints = false

        let firstChar = model.name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .first
            .map { String($0).uppercased() } ?? "M"

        badgeLabel.text = firstChar
        badgeLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        badgeLabel.textColor = AppTheme.primaryColor
        badgeLabel.textAlignment = .center
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeContainerView.addSubview(badgeLabel)

        // 第一行：模型名称（左）+ 默认标签（最右，与名称水平对齐）
        nameLabel.text = model.name
        nameLabel.font = .systemFont(ofSize: 16, weight: .medium)
        nameLabel.textColor = .label
        nameLabel.numberOfLines = 1
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        defaultTagLabel.text = "默认"
        defaultTagLabel.font = .systemFont(ofSize: 11, weight: .medium)
        defaultTagLabel.textColor = AppTheme.primaryColor
        defaultTagLabel.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        defaultTagLabel.textAlignment = .center
        defaultTagLabel.layer.cornerRadius = 6
        defaultTagLabel.clipsToBounds = true
        defaultTagLabel.isHidden = !isDefault
        defaultTagLabel.translatesAutoresizingMaskIntoConstraints = false
        defaultTagLabel.setContentHuggingPriority(.required, for: .horizontal)
        defaultTagLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        // 第二行：访问地址
        urlLabel.text = model.url
        urlLabel.font = .systemFont(ofSize: 13)
        urlLabel.textColor = .secondaryLabel
        urlLabel.numberOfLines = 1
        urlLabel.lineBreakMode = .byTruncatingMiddle
        urlLabel.translatesAutoresizingMaskIntoConstraints = false

        cardContentView.addSubview(badgeContainerView)
        cardContentView.addSubview(nameLabel)
        cardContentView.addSubview(defaultTagLabel)
        cardContentView.addSubview(urlLabel)

        NSLayoutConstraint.activate([
            badgeContainerView.leadingAnchor.constraint(
                equalTo: cardContentView.leadingAnchor,
                constant: 14
            ),
            badgeContainerView.centerYAnchor.constraint(
                equalTo: cardContentView.centerYAnchor
            ),
            badgeContainerView.widthAnchor.constraint(equalToConstant: 38),
            badgeContainerView.heightAnchor.constraint(equalToConstant: 38),

            badgeLabel.centerXAnchor.constraint(equalTo: badgeContainerView.centerXAnchor),
            badgeLabel.centerYAnchor.constraint(equalTo: badgeContainerView.centerYAnchor),

            // 模型名称与默认标签在同一行，默认标签居右
            nameLabel.topAnchor.constraint(
                equalTo: cardContentView.topAnchor,
                constant: 14
            ),
            nameLabel.leadingAnchor.constraint(
                equalTo: badgeContainerView.trailingAnchor,
                constant: 12
            ),
            nameLabel.trailingAnchor.constraint(
                lessThanOrEqualTo: isDefault
                    ? defaultTagLabel.leadingAnchor
                    : cardContentView.trailingAnchor,
                constant: isDefault ? -8 : -14
            ),

            defaultTagLabel.centerYAnchor.constraint(equalTo: nameLabel.centerYAnchor),
            defaultTagLabel.trailingAnchor.constraint(
                equalTo: cardContentView.trailingAnchor,
                constant: -14
            ),
            defaultTagLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 38),
            defaultTagLabel.heightAnchor.constraint(equalToConstant: 20),

            urlLabel.topAnchor.constraint(
                equalTo: nameLabel.bottomAnchor,
                constant: 4
            ),
            urlLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            urlLabel.trailingAnchor.constraint(
                equalTo: cardContentView.trailingAnchor,
                constant: -14
            ),
            urlLabel.bottomAnchor.constraint(
                equalTo: cardContentView.bottomAnchor,
                constant: -14
            ),
        ])
    }

    private func setupRow() {
        swipeActionsView.onEditTapped = { [weak self] in
            guard let self else { return }
            self.managementRowView.hideActions()
            self.onEditTapped?(self.model.id)
        }

        swipeActionsView.onDeleteTapped = { [weak self] in
            guard let self else { return }
            self.managementRowView.hideActions()
            self.onDeleteTapped?(self.model.id)
        }

        managementRowView = ManagementRowView(
            contentView: cardContentView,
            actionsView: swipeActionsView
        )
        managementRowView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(managementRowView)

        NSLayoutConstraint.activate([
            managementRowView.topAnchor.constraint(equalTo: topAnchor),
            managementRowView.leadingAnchor.constraint(equalTo: leadingAnchor),
            managementRowView.trailingAnchor.constraint(equalTo: trailingAnchor),
            managementRowView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    private func setupTapGesture() {
        let tapGesture = UITapGestureRecognizer(
            target: self,
            action: #selector(handleCardTapped)
        )
        tapGesture.delegate = self
        cardContentView.addGestureRecognizer(tapGesture)
    }

    @objc private func handleCardTapped() {
        if managementRowView.isActionsVisible {
            managementRowView.hideActions()
            return
        }

        onEditTapped?(model.id)
    }

    /// 收起左滑操作按钮
    func hideSwipeActions() {
        managementRowView.hideActions()
    }
}
