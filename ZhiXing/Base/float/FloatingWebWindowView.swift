//
//  FloatingWebWindowView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/10.
//

import UIKit

/// 网页阅读悬浮小窗
final class FloatingWebWindowView: UIView, UIGestureRecognizerDelegate {
    /// 网页预览图片
    private let previewImageView = UIImageView()

    /// 网页标题
    private let titleLabel = UILabel()

    /// 恢复阅读提示
    private let subtitleLabel = UILabel()

    /// 关闭按钮
    private let closeButton = UIButton(type: .system)

    /// 点击恢复阅读回调
    var onRestoreTapped: (() -> Void)?

    /// 点击关闭回调
    var onCloseTapped: (() -> Void)?

    /// 小窗宽度
    private let windowWidth: CGFloat = 160

    /// 小窗高度
    private let windowHeight: CGFloat = 240

    /// 上一次拖动的位置
    private var lastDragTranslation: CGPoint = .zero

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

    /// 配置小窗界面
    private func setupUI() {
        backgroundColor = .secondarySystemBackground
        layer.cornerRadius = 16
        layer.masksToBounds = false

        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.2
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: 4)

        // 网页预览区域
        previewImageView.backgroundColor = .tertiarySystemBackground
        previewImageView.contentMode = .scaleAspectFill
        previewImageView.clipsToBounds = true
        previewImageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(previewImageView)

        // 网页标题
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.numberOfLines = 1
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        // 恢复阅读提示
        subtitleLabel.text = "点击恢复阅读"
        subtitleLabel.font = .systemFont(ofSize: 11)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(subtitleLabel)

        // 关闭按钮
        closeButton.setImage(
            UIImage(systemName: "xmark"),
            for: .normal
        )
        closeButton.tintColor = .white
        closeButton.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        closeButton.layer.cornerRadius = 14
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(
            self,
            action: #selector(closeButtonTapped),
            for: .touchUpInside
        )
        addSubview(closeButton)

        NSLayoutConstraint.activate([
            // 预览图片
            previewImageView.topAnchor.constraint(equalTo: topAnchor),
            previewImageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            previewImageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            previewImageView.heightAnchor.constraint(equalToConstant: 184),

            // 网页标题
            titleLabel.topAnchor.constraint(
                equalTo: previewImageView.bottomAnchor,
                constant: 10
            ),
            titleLabel.leadingAnchor.constraint(
                equalTo: leadingAnchor,
                constant: 10
            ),
            titleLabel.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -10
            ),

            // 恢复阅读提示
            subtitleLabel.topAnchor.constraint(
                equalTo: titleLabel.bottomAnchor,
                constant: 5
            ),
            subtitleLabel.leadingAnchor.constraint(
                equalTo: titleLabel.leadingAnchor
            ),
            subtitleLabel.trailingAnchor.constraint(
                equalTo: titleLabel.trailingAnchor
            ),

            // 关闭按钮
            closeButton.topAnchor.constraint(
                equalTo: topAnchor,
                constant: 9
            ),
            closeButton.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -9
            ),
            closeButton.widthAnchor.constraint(equalToConstant: 28),
            closeButton.heightAnchor.constraint(equalToConstant: 28)
        ])
    }

    /// 配置手势
    private func setupGestures() {
        let tapGesture = UITapGestureRecognizer(
            target: self,
            action: #selector(windowTapped)
        )
        tapGesture.delegate = self
        tapGesture.cancelsTouchesInView = false
        addGestureRecognizer(tapGesture)

        let panGesture = UIPanGestureRecognizer(
            target: self,
            action: #selector(windowDragged(_:))
        )
        panGesture.delegate = self
        panGesture.cancelsTouchesInView = true
        addGestureRecognizer(panGesture)

        tapGesture.require(toFail: panGesture)
    }

    /// 配置网页信息
    func configure(title: String, previewImage: UIImage?) {
        titleLabel.text = title
        previewImageView.image = previewImage
    }

    /// 设置小窗尺寸
    override var intrinsicContentSize: CGSize {
        CGSize(
            width: windowWidth,
            height: windowHeight
        )
    }

    /// 排除关闭按钮的手势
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

    /// 点击小窗恢复阅读
    @objc private func windowTapped() {
        onRestoreTapped?()
    }

    /// 点击关闭按钮
    @objc private func closeButtonTapped() {
        onCloseTapped?()
    }

    /// 拖动小窗
    @objc private func windowDragged(
        _ gesture: UIPanGestureRecognizer
    ) {
        guard let superview = superview else {
            return
        }

        switch gesture.state {
        case .began:
            lastDragTranslation = .zero

        case .changed:
            // 获取相对于父视图的累计移动距离
            let translation = gesture.translation(in: superview)

            // 计算本次移动距离
            let offsetX = translation.x - lastDragTranslation.x
            let offsetY = translation.y - lastDragTranslation.y

            // 更新上一次拖动位置
            lastDragTranslation = translation

            // 获取当前小窗中心点
            var newCenter = center

            newCenter.x += offsetX
            newCenter.y += offsetY

            // 获取小窗尺寸
            let halfWidth = bounds.width / 2
            let halfHeight = bounds.height / 2

            // 左右边界
            let minX = halfWidth
            let maxX = superview.bounds.width - halfWidth

            // 上下边界
            // 小窗顶部最多到屏幕安全区域顶部
            let minY = halfHeight + superview.safeAreaInsets.top
            let maxY = superview.bounds.height - halfHeight

            // 限制拖动范围
            newCenter.x = min(max(newCenter.x, minX), maxX)
            newCenter.y = min(max(newCenter.y, minY), maxY)

            // 更新小窗位置
            center = newCenter

        case .ended, .cancelled, .failed:
            lastDragTranslation = .zero

        default:
            break
        }
    }
}
