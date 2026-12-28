//
//  WebLoadingView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 网页加载中的居中品牌文字扫光过渡视图（参考今日头条从左向右扫光效果）
final class WebLoadingView: UIView {
    // MARK: - 控件与图层

    private let baseLabel = UILabel()
    private let shimmerLabel = UILabel()
    private let shimmerMaskLayer = CAGradientLayer()
    private let customLoadingView = LoadingStyleAnimationView()

    private var isAnimating = false

    // MARK: - 初始化

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) 尚未实现")
    }

    // MARK: - 界面搭建

    private func setupUI() {
        backgroundColor = .systemBackground
        isUserInteractionEnabled = false
        isHidden = true
        alpha = 0

        configureBrandLabel(baseLabel)
        configureBrandLabel(shimmerLabel)

        addSubview(baseLabel)
        addSubview(shimmerLabel)

        customLoadingView.translatesAutoresizingMaskIntoConstraints = false
        customLoadingView.isHidden = true
        addSubview(customLoadingView)

        NSLayoutConstraint.activate([
            baseLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            baseLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -24),

            shimmerLabel.centerXAnchor.constraint(equalTo: baseLabel.centerXAnchor),
            shimmerLabel.centerYAnchor.constraint(equalTo: baseLabel.centerYAnchor),

            customLoadingView.centerXAnchor.constraint(equalTo: centerXAnchor),
            customLoadingView.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -20),
            customLoadingView.widthAnchor.constraint(equalToConstant: 180),
            customLoadingView.heightAnchor.constraint(equalToConstant: 140),
        ])

        // 从左向右扫光遮罩
        shimmerMaskLayer.colors = [
            UIColor.clear.cgColor,
            UIColor.black.cgColor,
            UIColor.clear.cgColor,
        ]
        shimmerMaskLayer.startPoint = CGPoint(x: 0, y: 0.5)
        shimmerMaskLayer.endPoint = CGPoint(x: 1, y: 0.5)
        shimmerMaskLayer.locations = [-0.6, -0.3, 0.0]

        shimmerLabel.layer.mask = shimmerMaskLayer

        updateBrandText(AppConfig.appName)
        updateColors()
    }

    private func configureBrandLabel(_ label: UILabel) {
        label.textAlignment = .center
        label.numberOfLines = 1
        label.ignoresAppFontScaling = true
        label.translatesAutoresizingMaskIntoConstraints = false
    }

    private func updateBrandText(_ text: String) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 36, weight: .heavy),
            .kern: 6,
        ]

        baseLabel.attributedText = NSAttributedString(
            string: text,
            attributes: attributes
        )
        shimmerLabel.attributedText = NSAttributedString(
            string: text,
            attributes: attributes
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        shimmerMaskLayer.frame = shimmerLabel.bounds
    }

    override func traitCollectionDidChange(
        _ previousTraitCollection: UITraitCollection?
    ) {
        super.traitCollectionDidChange(previousTraitCollection)

        if traitCollection.hasDifferentColorAppearance(
            comparedTo: previousTraitCollection
        ) {
            updateColors()
        }
    }

    private func updateColors() {
        let isDark = traitCollection.userInterfaceStyle == .dark

        baseLabel.textColor = UIColor.label.withAlphaComponent(isDark ? 0.14 : 0.10)
        shimmerLabel.textColor = UIColor.label.withAlphaComponent(isDark ? 0.38 : 0.30)
    }

    // MARK: - 动画控制

    /// 显示居中加载动效（根据「设置 → 动效与交互 → 页面加载效果」实时切换）
    func startAnimating(text: String = AppConfig.appName) {
        let style = AppInteractionStyleManager.shared.loadingStyle
        updateBrandText(text)
        updateColors()

        isHidden = false
        alpha = 1

        let useBrand = (style == .brandShimmer)
        baseLabel.isHidden = !useBrand
        shimmerLabel.isHidden = !useBrand
        customLoadingView.isHidden = useBrand

        if !useBrand {
            shimmerMaskLayer.removeAllAnimations()
            customLoadingView.configure(style: style)
            customLoadingView.start()
            isAnimating = true
            return
        }

        customLoadingView.stop()
        layoutIfNeeded()
        shimmerMaskLayer.frame = shimmerLabel.bounds

        guard !isAnimating else {
            return
        }

        isAnimating = true

        let animation = CABasicAnimation(keyPath: "locations")
        animation.fromValue = [-0.6, -0.3, 0.0]
        animation.toValue = [1.0, 1.3, 1.6]
        animation.duration = 1.4
        animation.repeatCount = .infinity
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.isRemovedOnCompletion = false

        shimmerMaskLayer.add(animation, forKey: "shimmerSweep")
    }

    /// 停止动画并平滑淡出
    func stopAnimating(animated: Bool = true) {
        guard !isHidden || isAnimating else {
            return
        }

        isAnimating = false
        customLoadingView.stop()

        let cleanup = {
            self.shimmerMaskLayer.removeAllAnimations()
            self.customLoadingView.stop()
            self.isHidden = true
            self.alpha = 0
        }

        if animated {
            UIView.animate(withDuration: 0.2) {
                self.alpha = 0
            } completion: { _ in
                if !self.isAnimating {
                    cleanup()
                }
            }
        } else {
            cleanup()
        }
    }
}
