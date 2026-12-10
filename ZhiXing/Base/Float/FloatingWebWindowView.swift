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

    /// 关闭按钮
    private let closeButton = UIButton(type: .system)

    /// 点击恢复阅读回调
    var onRestoreTapped: (() -> Void)?

    /// 点击关闭回调
    var onCloseTapped: (() -> Void)?

    /// 小窗宽度
    private let windowWidth: CGFloat = 160

    /// 小窗高度
    private let windowHeight: CGFloat = 184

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
        backgroundColor = .clear
        layer.cornerRadius = 16
        layer.masksToBounds = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.2
        layer.shadowRadius = 12
        layer.shadowOffset = CGSize(width: 0, height: 4)

        // 网页预览图片
        previewImageView.backgroundColor = .tertiarySystemBackground
        previewImageView.contentMode = .scaleAspectFill
        previewImageView.clipsToBounds = true
        previewImageView.layer.cornerRadius = 16
        previewImageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(previewImageView)

        // 关闭按钮：透明背景、白色图标、阴影
        closeButton.setImage(
            UIImage(systemName: "xmark"),
            for: .normal
        )
        closeButton.tintColor = .white
        closeButton.backgroundColor = .clear
        closeButton.layer.shadowColor = UIColor.black.cgColor
        closeButton.layer.shadowOpacity = 1
        closeButton.layer.shadowRadius = 3
        closeButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.addTarget(
            self,
            action: #selector(closeButtonTapped),
            for: .touchUpInside
        )
        addSubview(closeButton)

        NSLayoutConstraint.activate([
            // 预览图占满整个小窗
            previewImageView.topAnchor.constraint(equalTo: topAnchor),
            previewImageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            previewImageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            previewImageView.bottomAnchor.constraint(equalTo: bottomAnchor),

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
           touchedView.isDescendant(of: closeButton) {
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
            let translation = gesture.translation(in: superview)

            let offsetX = translation.x - lastDragTranslation.x
            let offsetY = translation.y - lastDragTranslation.y

            lastDragTranslation = translation

            var newCenter = center
            newCenter.x += offsetX
            newCenter.y += offsetY

            let halfWidth = bounds.width / 2
            let halfHeight = bounds.height / 2

            let minX = halfWidth
            let maxX = superview.bounds.width - halfWidth

            let minY = halfHeight + superview.safeAreaInsets.top
            let maxY = superview.bounds.height - halfHeight

            newCenter.x = min(max(newCenter.x, minX), maxX)
            newCenter.y = min(max(newCenter.y, minY), maxY)

            center = newCenter

        case .ended, .cancelled, .failed:
            lastDragTranslation = .zero

        default:
            break
        }
    }
}
