//
//  ManagementRowView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/9.
//

import UIKit

/// 通用管理列表行
/// 负责组合列表内容和左滑操作区域
final class ManagementRowView: UIView {
    // MARK: - 页面组件

    /// 列表内容区域
    private let rowContentView: UIView

    /// 左滑操作区域
    private let actionsView: ManagementSwipeActionsView

    // MARK: - 状态

    /// 当前是否显示操作按钮
    private(set) var isActionsVisible = false

    // MARK: - 初始化

    /// 初始化管理列表行
    init(
        contentView: UIView,
        actionsView: ManagementSwipeActionsView
    ) {
        rowContentView = contentView
        self.actionsView = actionsView

        super.init(frame: .zero)

        setupView()
        setupLayout()
        setupGesture()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    // MARK: - 页面设置

    /// 设置整体外观
    private func setupView() {
        backgroundColor = .clear
        layer.cornerRadius = SettingsStyle.cardCornerRadius
        clipsToBounds = true

        // 内容区保持直角，由外层容器统一裁切圆角，避免左滑时与操作按钮间出现圆角缝隙
        rowContentView.layer.cornerRadius = 0
        rowContentView.translatesAutoresizingMaskIntoConstraints = false
        actionsView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(actionsView)
        addSubview(rowContentView)
    }

    /// 设置列表行布局
    private func setupLayout() {
        NSLayoutConstraint.activate([
            // 操作区域固定在右侧
            actionsView.topAnchor.constraint(equalTo: topAnchor),
            actionsView.trailingAnchor.constraint(equalTo: trailingAnchor),
            actionsView.bottomAnchor.constraint(equalTo: bottomAnchor),
            actionsView.widthAnchor.constraint(
                equalToConstant: actionsView.totalWidth
            ),

            // 内容区域覆盖整行
            rowContentView.topAnchor.constraint(equalTo: topAnchor),
            rowContentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            rowContentView.bottomAnchor.constraint(equalTo: bottomAnchor),
            rowContentView.widthAnchor.constraint(equalTo: widthAnchor),
        ])
    }

    // MARK: - 滑动手势

    /// 添加左右滑动手势
    private func setupGesture() {
        let panGesture = UIPanGestureRecognizer(
            target: self,
            action: #selector(handlePanGesture(_:))
        )

        panGesture.delegate = self
        panGesture.cancelsTouchesInView = false

        rowContentView.addGestureRecognizer(panGesture)
    }

    /// 处理左右滑动
    @objc private func handlePanGesture(
        _ gesture: UIPanGestureRecognizer
    ) {
        let translation = gesture.translation(in: self)

        switch gesture.state {
        case .ended, .cancelled, .failed:
            if translation.x < -40 {
                showActions()
            } else if translation.x > 40 {
                hideActions()
            }

        default:
            break
        }
    }

    // MARK: - 操作区域显示

    /// 显示左滑操作按钮
    func showActions() {
        guard !isActionsVisible else {
            return
        }

        isActionsVisible = true

        UIView.animate(withDuration: 0.25) {
            self.rowContentView.transform = CGAffineTransform(
                translationX: -self.actionsView.totalWidth,
                y: 0
            )
        }
    }

    /// 收起左滑操作按钮
    func hideActions() {
        guard isActionsVisible else {
            return
        }

        isActionsVisible = false

        UIView.animate(withDuration: 0.25) {
            self.rowContentView.transform = .identity
        }
    }

    /// 切换操作按钮显示状态
    func toggleActions() {
        if isActionsVisible {
            hideActions()
        } else {
            showActions()
        }
    }
}

// MARK: - UIGestureRecognizerDelegate

extension ManagementRowView: UIGestureRecognizerDelegate {
    /// 只响应以水平方向为主的滑动
    override func gestureRecognizerShouldBegin(
        _ gestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        guard let panGesture = gestureRecognizer as? UIPanGestureRecognizer else {
            return true
        }

        let velocity = panGesture.velocity(in: self)

        return abs(velocity.x) > abs(velocity.y)
    }
}
