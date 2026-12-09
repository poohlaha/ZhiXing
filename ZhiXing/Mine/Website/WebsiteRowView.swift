//
//  WebsiteRowView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 支持文字内边距的标签
private final class InsetLabel: UILabel {
    var textInsets = UIEdgeInsets(
        top: 3,
        left: 10,
        bottom: 3,
        right: 10
    )

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize

        return CGSize(
            width: size.width + textInsets.left + textInsets.right,
            height: size.height + textInsets.top + textInsets.bottom
        )
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: textInsets))
    }
}

/// 单条网址列表项
/// 负责展示网址信息、收藏状态，并使用公共组件处理左滑操作
final class WebsiteRowView: UIView {
    // MARK: - 页面组件

    /// 网址图标
    private let iconImageView = UIImageView()

    /// 网址名称
    private let nameLabel = UILabel()

    /// 网址链接
    private let urlLabel = UILabel()

    /// 标签容器
    private let tagStackView = UIStackView()

    /// 收藏按钮
    private let favoriteButton = UIButton(type: .system)

    /// 网址内容容器
    private let contentView = UIView()

    /// 公共左滑操作组件
    private let actionsView = ManagementSwipeActionsView()

    /// 公共列表行组件
    private lazy var managementRowView = ManagementRowView(
        contentView: contentView,
        actionsView: actionsView
    )

    /// 网址内容点击手势
    private lazy var contentTapGesture = UITapGestureRecognizer(
        target: self,
        action: #selector(contentViewTapped)
    )

    // MARK: - 数据

    /// 当前网址的唯一标识
    private var websiteID: UUID?

    /// 当前是否已经展开操作按钮
    var isActionsVisible: Bool {
        managementRowView.isActionsVisible
    }

    // MARK: - 回调

    /// 点击网址内容回调
    var onWebsiteTapped: (() -> Void)?

    /// 收藏状态变化回调
    var onFavoriteTapped: ((UUID) -> Void)?

    /// 修改网址回调
    var onEditTapped: ((UUID) -> Void)?

    /// 删除网址回调
    var onDeleteTapped: ((UUID) -> Void)?

    // MARK: - 初始化

    /// 初始化网址列表项
    init(website: WebsiteItem) {
        super.init(frame: .zero)

        setupView()
        setupContentView()
        setupActions()
        configure(with: website)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    // MARK: - 页面布局

    /// 设置列表项整体外观
    private func setupView() {
        backgroundColor = .clear
        clipsToBounds = true
        layer.cornerRadius = 14

        managementRowView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(managementRowView)

        NSLayoutConstraint.activate([
            managementRowView.topAnchor.constraint(equalTo: topAnchor),
            managementRowView.leadingAnchor.constraint(equalTo: leadingAnchor),
            managementRowView.trailingAnchor.constraint(equalTo: trailingAnchor),
            managementRowView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    /// 设置网址内容卡片
    private func setupContentView() {
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.backgroundColor = .secondarySystemGroupedBackground
        contentView.layer.cornerRadius = 14
        contentView.clipsToBounds = true

        // 设置网址内容点击手势
        contentTapGesture.delegate = self
        contentTapGesture.cancelsTouchesInView = false
        contentView.addGestureRecognizer(contentTapGesture)

        // 创建网址图标
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.image = UIImage(systemName: "globe")
        iconImageView.tintColor = .systemBlue
        iconImageView.contentMode = .scaleAspectFit
        iconImageView.backgroundColor = .clear
        iconImageView.layer.cornerRadius = 10
        iconImageView.clipsToBounds = true

        // 设置网址名称
        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        nameLabel.textColor = .label
        nameLabel.numberOfLines = 1

        // 设置网址链接
        urlLabel.translatesAutoresizingMaskIntoConstraints = false
        urlLabel.font = .systemFont(ofSize: 12)
        urlLabel.textColor = .secondaryLabel
        urlLabel.numberOfLines = 1
        urlLabel.lineBreakMode = .byTruncatingMiddle

        // 设置标签容器
        tagStackView.translatesAutoresizingMaskIntoConstraints = false
        tagStackView.axis = .horizontal
        tagStackView.spacing = 6
        tagStackView.alignment = .center

        // 设置收藏按钮
        favoriteButton.translatesAutoresizingMaskIntoConstraints = false
        favoriteButton.tintColor = .secondaryLabel

        favoriteButton.addTarget(
            self,
            action: #selector(favoriteButtonTapped),
            for: .touchUpInside
        )

        // 创建网址信息区域
        let infoStackView = UIStackView(
            arrangedSubviews: [
                nameLabel,
                urlLabel,
                tagStackView
            ]
        )

        infoStackView.translatesAutoresizingMaskIntoConstraints = false
        infoStackView.axis = .vertical
        infoStackView.spacing = 5
        infoStackView.alignment = .leading

        // 创建整行布局
        let rowStackView = UIStackView(
            arrangedSubviews: [
                iconImageView,
                infoStackView,
                favoriteButton
            ]
        )

        rowStackView.translatesAutoresizingMaskIntoConstraints = false
        rowStackView.axis = .horizontal
        rowStackView.spacing = 12
        rowStackView.alignment = .center

        contentView.addSubview(rowStackView)

        NSLayoutConstraint.activate([
            rowStackView.topAnchor.constraint(
                equalTo: contentView.topAnchor,
                constant: 12
            ),
            rowStackView.leadingAnchor.constraint(
                equalTo: contentView.leadingAnchor,
                constant: 12
            ),
            rowStackView.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -12
            ),
            rowStackView.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -12
            ),
            iconImageView.widthAnchor.constraint(equalToConstant: 42),
            iconImageView.heightAnchor.constraint(equalToConstant: 42),
            favoriteButton.widthAnchor.constraint(equalToConstant: 36),
            favoriteButton.heightAnchor.constraint(equalToConstant: 36),
            infoStackView.widthAnchor.constraint(
                greaterThanOrEqualToConstant: 0
            )
        ])
    }

    // MARK: - 左滑操作

    /// 设置公共操作组件回调
    private func setupActions() {
        actionsView.onEditTapped = { [weak self] in
            guard let self, let websiteID = self.websiteID else {
                return
            }

            self.onEditTapped?(websiteID)
        }

        actionsView.onDeleteTapped = { [weak self] in
            guard let self, let websiteID = self.websiteID else {
                return
            }

            self.onDeleteTapped?(websiteID)
        }
    }

    /// 显示左滑操作按钮
    func showActions() {
        managementRowView.showActions()
    }

    /// 收起左滑操作按钮
    func hideActions() {
        managementRowView.hideActions()
    }

    // MARK: - 更新数据

    /// 根据网址数据更新界面内容
    func configure(with website: WebsiteItem) {
        nameLabel.text = website.name
        urlLabel.text = website.url
        websiteID = website.id

        // 更新收藏状态
        favoriteButton.setImage(
            UIImage(
                systemName: website.isFavorite
                    ? "star.fill"
                    : "star"
            ),
            for: .normal
        )

        favoriteButton.tintColor = website.isFavorite
            ? .systemOrange
            : .secondaryLabel

        // 清除旧标签
        for tagView in tagStackView.arrangedSubviews {
            tagStackView.removeArrangedSubview(tagView)
            tagView.removeFromSuperview()
        }

        // 根据网址标签创建标签视图
        for tag in website.tags {
            tagStackView.addArrangedSubview(
                makeTagLabel(title: tag)
            )
        }
    }

    // MARK: - 按钮事件

    /// 点击网址内容
    @objc private func contentViewTapped() {
        onWebsiteTapped?()
    }

    /// 点击收藏按钮
    @objc private func favoriteButtonTapped() {
        guard let websiteID else {
            return
        }

        onFavoriteTapped?(websiteID)
    }

    // MARK: - 标签视图

    /// 创建标签
    private func makeTagLabel(title: String) -> UILabel {
        let label = InsetLabel()

        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = title
        label.font = .systemFont(ofSize: 11)
        label.textColor = .secondaryLabel
        label.backgroundColor = .tertiarySystemGroupedBackground
        label.textAlignment = .center
        label.layer.cornerRadius = 5
        label.clipsToBounds = true

        // 设置标签内边距
        label.textInsets = UIEdgeInsets(
            top: 3,
            left: 10,
            bottom: 3,
            right: 10
        )

        label.setContentHuggingPriority(
            .required,
            for: .horizontal
        )

        label.setContentCompressionResistancePriority(
            .required,
            for: .horizontal
        )

        return label
    }
}

// MARK: - 点击手势代理

extension WebsiteRowView: UIGestureRecognizerDelegate {
    /// 排除收藏按钮，避免点击收藏时打开网页
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        guard let touchedView = touch.view else {
            return true
        }

        return !touchedView.isDescendant(of: favoriteButton)
    }
}
