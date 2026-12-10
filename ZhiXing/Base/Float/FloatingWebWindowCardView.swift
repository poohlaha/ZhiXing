//
//  FloatingWebWindowCardView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//
import UIKit

/// 网页阅读窗口卡片
final class FloatingWebWindowCardView: UIView, UIGestureRecognizerDelegate {
    /// 网页预览图阴影容器
    private let previewShadowView = UIView()

    /// 网页预览图
    private let previewImageView = UIImageView()

    /// 网页标题
    private let titleLabel = UILabel()

    /// 关闭窗口按钮
    private let closeButton = UIButton(type: .system)

    /// 恢复网页回调
    var onRestoreTapped: (() -> Void)?

    /// 关闭网页回调
    var onCloseTapped: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        setupGestures()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
        setupGestures()
    }

    /// 设置界面
    private func setupUI() {
        backgroundColor = .clear

        // MARK: - 网页预览图阴影

        previewShadowView.backgroundColor = .clear
        previewShadowView.layer.cornerRadius = 14
        previewShadowView.layer.shadowColor = UIColor.black.cgColor
        previewShadowView.layer.shadowOpacity = 0.12
        previewShadowView.layer.shadowRadius = 6
        previewShadowView.layer.shadowOffset = CGSize(width: 0, height: 2)
        previewShadowView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(previewShadowView)

        // MARK: - 网页预览图

        previewImageView.backgroundColor = .secondarySystemBackground
        previewImageView.contentMode = .scaleAspectFill
        previewImageView.clipsToBounds = true
        previewImageView.layer.cornerRadius = 14
        previewImageView.translatesAutoresizingMaskIntoConstraints = false

        previewShadowView.addSubview(previewImageView)

        // MARK: - 网页标题

        titleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.adjustsFontSizeToFitWidth = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(titleLabel)

        // MARK: - 关闭按钮

        closeButton.setImage(
            UIImage(
                systemName: "xmark",
                withConfiguration: UIImage.SymbolConfiguration(
                    pointSize: 14,
                    weight: .semibold
                )
            ),
            for: .normal
        )

        closeButton.tintColor = .white
        closeButton.backgroundColor = .clear
        closeButton.layer.backgroundColor = UIColor.clear.cgColor
        closeButton.layer.shadowColor = UIColor.black.cgColor
        closeButton.layer.shadowOpacity = 1
        closeButton.layer.shadowRadius = 3
        closeButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        closeButton.clipsToBounds = false
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        closeButton.addTarget(
            self,
            action: #selector(closeButtonTapped),
            for: .touchUpInside
        )

        previewShadowView.addSubview(closeButton)

        // MARK: - 布局约束

        NSLayoutConstraint.activate([
            // 预览图容器
            previewShadowView.topAnchor.constraint(
                equalTo: topAnchor,
                constant: 4
            ),

            previewShadowView.leadingAnchor.constraint(
                equalTo: leadingAnchor,
                constant: 4
            ),

            previewShadowView.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -4
            ),

            previewShadowView.bottomAnchor.constraint(
                equalTo: titleLabel.topAnchor,
                constant: -8
            ),

            // 图片填满预览容器
            previewImageView.topAnchor.constraint(
                equalTo: previewShadowView.topAnchor
            ),

            previewImageView.leadingAnchor.constraint(
                equalTo: previewShadowView.leadingAnchor
            ),

            previewImageView.trailingAnchor.constraint(
                equalTo: previewShadowView.trailingAnchor
            ),

            previewImageView.bottomAnchor.constraint(
                equalTo: previewShadowView.bottomAnchor
            ),

            // 标题区域
            titleLabel.leadingAnchor.constraint(
                equalTo: leadingAnchor,
                constant: 6
            ),

            titleLabel.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -6
            ),

            titleLabel.bottomAnchor.constraint(
                equalTo: bottomAnchor,
                constant: -4
            ),

            titleLabel.heightAnchor.constraint(
                equalToConstant: 40
            ),

            // 关闭按钮位于预览图左上角
            closeButton.topAnchor.constraint(
                equalTo: previewShadowView.topAnchor,
                constant: 8
            ),

            closeButton.leadingAnchor.constraint(
                equalTo: previewShadowView.leadingAnchor,
                constant: 8
            ),

            closeButton.widthAnchor.constraint(
                equalToConstant: 28
            ),

            closeButton.heightAnchor.constraint(
                equalToConstant: 28
            )
        ])
    }

    /// 设置点击手势
    private func setupGestures() {
        let tapGesture = UITapGestureRecognizer(
            target: self,
            action: #selector(cardTapped)
        )

        tapGesture.delegate = self
        tapGesture.cancelsTouchesInView = false

        addGestureRecognizer(tapGesture)
    }

    /// 配置网页信息
    func configure(title: String, previewImage: UIImage?) {
        titleLabel.text = title.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        previewImageView.image = previewImage
    }

    /// 排除关闭按钮的触摸事件
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        if let touchedView = touch.view,
           touchedView === closeButton ||
           touchedView.isDescendant(of: closeButton)
        {
            return false
        }

        return true
    }

    /// 点击卡片恢复网页
    @objc private func cardTapped() {
        onRestoreTapped?()
    }

    /// 点击关闭按钮
    @objc private func closeButtonTapped() {
        onCloseTapped?()
    }
}
