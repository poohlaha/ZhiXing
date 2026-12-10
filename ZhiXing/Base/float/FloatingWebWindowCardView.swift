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

    /// 关闭窗口按钮
    private let closeButton = UIButton(type: .system)

    /// 网页名称
    private let titleLabel = UILabel()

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

        // 网页预览图阴影
        previewShadowView.backgroundColor = .clear
        previewShadowView.layer.cornerRadius = 14
        previewShadowView.layer.shadowColor = UIColor.black.cgColor
        previewShadowView.layer.shadowOpacity = 0.12
        previewShadowView.layer.shadowRadius = 6
        previewShadowView.layer.shadowOffset = CGSize(width: 0, height: 2)
        previewShadowView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(previewShadowView)

        // 网页预览图
        previewImageView.backgroundColor = .secondarySystemBackground
        previewImageView.contentMode = .scaleAspectFill
        previewImageView.clipsToBounds = true
        previewImageView.layer.cornerRadius = 14
        previewImageView.translatesAutoresizingMaskIntoConstraints = false
        previewShadowView.addSubview(previewImageView)

        // 关闭按钮
        closeButton.setImage(
            UIImage(
                systemName: "xmark",
                withConfiguration: UIImage.SymbolConfiguration(
                    pointSize: 13,
                    weight: .medium
                )
            ),
            for: .normal
        )

        closeButton.tintColor = .white
        closeButton.backgroundColor = .clear
        closeButton.layer.cornerRadius = 0
        closeButton.clipsToBounds = false
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        closeButton.addTarget(
            self,
            action: #selector(closeButtonTapped),
            for: .touchUpInside
        )

        previewShadowView.addSubview(closeButton)

        // 网页名称
        titleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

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

            // 预览图保持竖向比例
            previewShadowView.heightAnchor.constraint(
                equalTo: previewShadowView.widthAnchor,
                multiplier: 4.0 / 3.0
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

            // 关闭按钮位于预览图左上角
            closeButton.topAnchor.constraint(
                equalTo: previewShadowView.topAnchor,
                constant: 8
            ),
            closeButton.leadingAnchor.constraint(
                equalTo: previewShadowView.leadingAnchor,
                constant: 8
            ),
            closeButton.widthAnchor.constraint(equalToConstant: 28),
            closeButton.heightAnchor.constraint(equalToConstant: 28),

            // 名称位于预览图下方并居中
            titleLabel.topAnchor.constraint(
                equalTo: previewShadowView.bottomAnchor,
                constant: 12
            ),
            titleLabel.leadingAnchor.constraint(
                equalTo: leadingAnchor,
                constant: 4
            ),
            titleLabel.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -4
            ),
            titleLabel.bottomAnchor.constraint(
                equalTo: bottomAnchor,
                constant: -4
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
        titleLabel.text = title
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
