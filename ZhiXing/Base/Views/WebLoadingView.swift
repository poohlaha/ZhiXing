//
//  WebLoadingView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 网页加载中的居中加载过渡视图（支持知行扫光 + 6 款真实 0%→100% 进度驱动动效，满格完成演出后平滑展现页面）
final class WebLoadingView: UIView {
    // MARK: - 控件与图层

    private let baseLabel = UILabel()
    private let shimmerLabel = UILabel()
    private let shimmerMaskLayer = CAGradientLayer()
    private let customLoadingView = LoadingStyleAnimationView()

    private var isAnimating = false

    /// 预览卡片内嵌使用时背景保持透明，便于展示玻璃卡片材质
    var usesTransparentBackground: Bool = false {
        didSet {
            updateColors()
        }
    }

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
            baseLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -14),

            shimmerLabel.centerXAnchor.constraint(equalTo: baseLabel.centerXAnchor),
            shimmerLabel.centerYAnchor.constraint(equalTo: baseLabel.centerYAnchor),

            customLoadingView.centerXAnchor.constraint(equalTo: centerXAnchor),
            customLoadingView.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -4),
            customLoadingView.widthAnchor.constraint(equalToConstant: 184),
            customLoadingView.heightAnchor.constraint(equalToConstant: 156),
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
        backgroundColor = usesTransparentBackground
            ? .clear
            : (AppGlassTheme.isEnabled ? AppGlassTheme.pageBackgroundColor : .systemBackground)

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

    /// 预览模式：完整播放一次 0% → 100% 真实加载过程及满格完成演出（不循环重复），结束后回调
    func startPreviewSimulation(style: LoadingStyle, onComplete: @escaping () -> Void) {
        updateBrandText(AppConfig.appName)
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
            isAnimating = true
            customLoadingView.startPreview(onComplete: onComplete)
            return
        }

        customLoadingView.stop()
        layoutIfNeeded()
        shimmerMaskLayer.frame = shimmerLabel.bounds
        isAnimating = true

        let animation = CABasicAnimation(keyPath: "locations")
        animation.fromValue = [-0.6, -0.3, 0.0]
        animation.toValue = [1.0, 1.3, 1.6]
        animation.duration = 1.25
        animation.repeatCount = 2
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        shimmerMaskLayer.add(animation, forKey: "shimmerSweep")

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard let self, self.isAnimating else { return }
            onComplete()
        }
    }

    /// 更新真实页面加载百分比（0.0 ~ 1.0）
    func setProgress(_ progress: CGFloat) {
        guard isAnimating, !customLoadingView.isHidden else { return }
        customLoadingView.setProgress(progress)
    }

    /// 页面加载完成：让进度平滑冲刺至 100% 并执行满格完成演出（如火箭满条发射），随后平滑淡出展现页面
    func completeAndDismiss(animated: Bool = true) {
        guard !isHidden || isAnimating else { return }
        if customLoadingView.isHidden {
            stopAnimating(animated: animated)
            return
        }
        customLoadingView.finish { [weak self] in
            self?.stopAnimating(animated: animated)
        }
    }

    /// 立即停止动画并平滑淡出（用于失败/取消/手动关闭）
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
            UIView.animate(withDuration: 0.22) {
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
