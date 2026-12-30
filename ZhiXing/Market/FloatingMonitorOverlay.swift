//
//  FloatingMonitorOverlay.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/21.
//

import UIKit

/// 四大主 Tab 悬浮盯盘球（水波纹扩散）+ 与按钮无缝衔接、自下向上/自上向下生长展开的竖向可滚动盯盘胶囊
final class FloatingMonitorOverlayController: NSObject {
    private weak var hostTabController: UITabBarController?

    private let floatingButton = FloatingMonitorButton()
    private var popoverBackdrop: UIControl?
    private var popoverCard: FloatingMonitorPopoverCard?
    private var isPopoverVisible = false
    private var lastOpenedUpward = true
    private var lastIsRootOfFirstFourTabs = false

    private var savedNormalizedCenter: CGPoint?
    private var panStartCenter: CGPoint = .zero

    init(tabBarController: UITabBarController) {
        hostTabController = tabBarController
        super.init()
        savedNormalizedCenter = FloatingMonitorStore.shared.loadSavedCenter()
        setupFloatingButton()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleThemeChanged),
            name: AppTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleThemeChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMonitorItemsChanged),
            name: FloatingMonitorStore.didChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupFloatingButton() {
        guard let hostView = hostTabController?.view else { return }
        floatingButton.frame = CGRect(x: 0, y: 0, width: 54, height: 54)
        floatingButton.addTarget(self, action: #selector(floatingButtonTapped), for: .touchUpInside)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        floatingButton.addGestureRecognizer(pan)

        hostView.addSubview(floatingButton)
        positionFloatingButtonIfNeeded()
    }

    /// 限制悬浮球活动范围：导航栏下方 ~ TabBar 上方、安全左右边距内
    private func allowedBounds() -> CGRect {
        guard let tabVC = hostTabController else { return .zero }
        let view = tabVC.view!
        let safe = view.safeAreaInsets
        let topLimit: CGFloat = {
            if let nav = tabVC.selectedViewController as? UINavigationController, !nav.isNavigationBarHidden {
                let navRect = nav.navigationBar.convert(nav.navigationBar.bounds, to: view)
                return max(safe.top + 8, navRect.maxY + 8)
            }
            return safe.top + 52
        }()
        let tabTop = tabVC.tabBar.isHidden ? (view.bounds.height - safe.bottom) : tabVC.tabBar.frame.minY
        let bottomLimit = max(topLimit + 60, tabTop - 10)
        let leftLimit = safe.left + 12
        let rightLimit = max(leftLimit + 60, view.bounds.width - safe.right - 12)
        return CGRect(x: leftLimit, y: topLimit, width: rightLimit - leftLimit, height: bottomLimit - topLimit)
    }

    func layoutInHost() {
        guard let hostView = hostTabController?.view else { return }
        hostView.bringSubviewToFront(floatingButton)
        positionFloatingButtonIfNeeded()
        if isPopoverVisible, let card = popoverCard {
            let (targetFrame, openUpward) = computePopoverFrame(for: card)
            lastOpenedUpward = openUpward
            card.configureEdgeInset(openUpward: openUpward, buttonSize: floatingButton.bounds.height)
            card.frame = targetFrame
        }
    }

    /// 仅在四个主 Tab（首页/AI助手/股票/基金）的根页面且开关开启时显示
    func updateVisibility(isRootOfFirstFourTabs: Bool) {
        lastIsRootOfFirstFourTabs = isRootOfFirstFourTabs
        let shouldShow = isRootOfFirstFourTabs && FloatingMonitorStore.shared.isEnabled
        if !shouldShow, isPopoverVisible {
            dismissPopover(animated: false)
        }
        floatingButton.isHidden = !shouldShow
        if shouldShow {
            floatingButton.applyRippleStyle(FloatingMonitorStore.shared.rippleStyle)
            layoutInHost()
        }
    }

    private func positionFloatingButtonIfNeeded() {
        let bounds = allowedBounds()
        guard bounds.width > 52, bounds.height > 52 else { return }
        let halfW = floatingButton.bounds.width / 2
        let halfH = floatingButton.bounds.height / 2
        let minX = bounds.minX + halfW
        let maxX = bounds.maxX - halfW
        let minY = bounds.minY + halfH
        let maxY = bounds.maxY - halfH

        let target: CGPoint
        if let norm = savedNormalizedCenter {
            target = CGPoint(
                x: minX + norm.x * max(0, maxX - minX),
                y: minY + norm.y * max(0, maxY - minY)
            )
        } else {
            // 默认停靠右下角
            target = CGPoint(x: maxX, y: maxY)
        }
        floatingButton.center = CGPoint(
            x: min(maxX, max(minX, target.x)),
            y: min(maxY, max(minY, target.y))
        )
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let hostView = hostTabController?.view else { return }
        if isPopoverVisible {
            dismissPopover(animated: true)
        }
        let bounds = allowedBounds()
        let halfW = floatingButton.bounds.width / 2
        let halfH = floatingButton.bounds.height / 2
        let minX = bounds.minX + halfW
        let maxX = bounds.maxX - halfW
        let minY = bounds.minY + halfH
        let maxY = bounds.maxY - halfH

        switch gesture.state {
        case .began:
            panStartCenter = floatingButton.center
            UIView.animate(withDuration: 0.12) {
                self.floatingButton.transform = CGAffineTransform(scaleX: 1.08, y: 1.08)
            }
        case .changed:
            let trans = gesture.translation(in: hostView)
            floatingButton.center = CGPoint(
                x: min(maxX, max(minX, panStartCenter.x + trans.x)),
                y: min(maxY, max(minY, panStartCenter.y + trans.y))
            )
        case .ended, .cancelled:
            UIView.animate(withDuration: 0.18) {
                self.floatingButton.transform = .identity
            }
            let spanX = max(1, maxX - minX)
            let spanY = max(1, maxY - minY)
            let norm = CGPoint(
                x: (floatingButton.center.x - minX) / spanX,
                y: (floatingButton.center.y - minY) / spanY
            )
            savedNormalizedCenter = norm
            FloatingMonitorStore.shared.saveCenter(norm)
        default:
            break
        }
    }

    @objc private func floatingButtonTapped() {
        floatingButton.playTapBounce()
        if isPopoverVisible {
            dismissPopover(animated: true)
        } else {
            presentPopover()
        }
    }

    private func computePopoverFrame(for card: FloatingMonitorPopoverCard) -> (frame: CGRect, openUpward: Bool) {
        let bounds = allowedBounds()
        let btnFrame = floatingButton.frame
        let cardW = min(232, bounds.width - 8)
        let gap: CGFloat = 10

        let spaceAbove = max(0, btnFrame.minY - gap - bounds.minY)
        let spaceBelow = max(0, bounds.maxY - (btnFrame.maxY + gap))
        let openUpward = spaceAbove >= spaceBelow || spaceAbove >= 220
        let maxAvailH = max(120, openUpward ? spaceAbove : spaceBelow)
        let desiredH = card.preferredHeight(maxHeight: min(340, maxAvailH), buttonOverlap: 0)

        let rawX = btnFrame.maxX - cardW
        let cardX = min(bounds.maxX - cardW, max(bounds.minX, rawX))
        let cardY = openUpward
            ? max(bounds.minY, btnFrame.minY - gap - desiredH)
            : min(bounds.maxY - desiredH, btnFrame.maxY + gap)

        return (CGRect(x: cardX, y: cardY, width: cardW, height: desiredH), openUpward)
    }

    private func presentPopover() {
        guard let hostView = hostTabController?.view else { return }
        isPopoverVisible = true

        let backdrop = UIControl(frame: hostView.bounds)
        backdrop.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        backdrop.backgroundColor = UIColor.black.withAlphaComponent(0.10)
        backdrop.alpha = 0
        backdrop.addTarget(self, action: #selector(backdropTapped), for: .touchUpInside)
        hostView.insertSubview(backdrop, belowSubview: floatingButton)
        popoverBackdrop = backdrop

        let card = FloatingMonitorPopoverCard()
        card.onSelectQuote = { [weak self] quote in
            self?.dismissPopover(animated: true)
            self?.openStockDetail(for: quote)
        }
        card.onTapManage = { [weak self] in
            self?.dismissPopover(animated: true)
            self?.openManagePage()
        }
        card.onTapWatchlist = { [weak self] in
            self?.dismissPopover(animated: true)
            self?.openStockWatchlistPage()
        }
        hostView.insertSubview(card, belowSubview: floatingButton)
        popoverCard = card

        let (targetFrame, openUpward) = computePopoverFrame(for: card)
        lastOpenedUpward = openUpward
        card.configureEdgeInset(openUpward: openUpward, buttonSize: floatingButton.bounds.height)

        // 从圆球附近自下向上（或自上向下）平滑展开
        let anchorFrame = CGRect(
            x: targetFrame.minX,
            y: openUpward ? targetFrame.maxY - 24 : targetFrame.minY,
            width: targetFrame.width,
            height: 24
        )
        card.frame = anchorFrame
        card.alpha = 0
        card.layoutIfNeeded()
        card.refreshLiveData()

        UIView.animate(
            withDuration: 0.30,
            delay: 0,
            usingSpringWithDamping: 0.80,
            initialSpringVelocity: 0.6,
            options: [.curveEaseOut]
        ) {
            backdrop.alpha = 1
            card.alpha = 1
            card.frame = targetFrame
            card.layoutIfNeeded()
        }
    }

    @objc private func backdropTapped() {
        dismissPopover(animated: true)
    }

    func dismissPopover(animated: Bool) {
        guard isPopoverVisible else { return }
        isPopoverVisible = false

        let card = popoverCard
        let backdrop = popoverBackdrop
        let wasUpward = lastOpenedUpward
        popoverCard = nil
        popoverBackdrop = nil

        if animated, let card {
            let btnFrame = floatingButton.frame
            UIView.animate(withDuration: 0.20, delay: 0, options: [.curveEaseIn], animations: {
                backdrop?.alpha = 0
                card.alpha = 0
                card.frame = btnFrame
                card.layoutIfNeeded()
            }, completion: { _ in
                backdrop?.removeFromSuperview()
                card.removeFromSuperview()
            })
        } else {
            backdrop?.removeFromSuperview()
            card?.removeFromSuperview()
        }
    }

    private func openStockDetail(for quote: MarketQuote) {
        guard let nav = hostTabController?.selectedViewController as? UINavigationController else { return }
        let vc = MarketStockDetailViewController(quote: quote)
        vc.hidesBottomBarWhenPushed = true
        nav.pushViewController(vc, animated: true)
    }

    private func openManagePage() {
        guard let nav = hostTabController?.selectedViewController as? UINavigationController else { return }
        let vc = FloatingMonitorManageViewController()
        vc.hidesBottomBarWhenPushed = true
        nav.pushViewController(vc, animated: true)
    }

    private func openStockWatchlistPage() {
        guard let nav = hostTabController?.selectedViewController as? UINavigationController else { return }
        let vc = MarketStockWatchlistViewController()
        vc.hidesBottomBarWhenPushed = true
        nav.pushViewController(vc, animated: true)
    }

    @objc private func handleThemeChanged() {
        floatingButton.refreshTheme()
        popoverCard?.refreshTheme()
    }

    @objc private func handleMonitorItemsChanged() {
        floatingButton.applyRippleStyle(FloatingMonitorStore.shared.rippleStyle)
        updateVisibility(isRootOfFirstFourTabs: lastIsRootOfFirstFourTabs)
        popoverCard?.reloadAndResize()
        if isPopoverVisible, let card = popoverCard {
            let (targetFrame, openUpward) = computePopoverFrame(for: card)
            lastOpenedUpward = openUpward
            card.configureEdgeInset(openUpward: openUpward, buttonSize: floatingButton.bounds.height)
            UIView.animate(withDuration: 0.2) {
                card.frame = targetFrame
                card.layoutIfNeeded()
            }
        }
    }

    @objc private func handleAppDidBecomeActive() {
        floatingButton.ensureRippleRunning()
    }
}

/// 炫酷水波纹扩散悬浮盯盘球（3 层错峰涟漪向外扩散，点击保持原图标不变）
private final class FloatingMonitorButton: UIControl {
    private var rippleLayers: [CAShapeLayer] = []
    private let gradientLayer = CAGradientLayer()
    private let iconView = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        layer.shadowOffset = CGSize(width: 0, height: 4)
        layer.shadowRadius = 10
        layer.shadowOpacity = 0.34

        for _ in 0 ..< 3 {
            let ring = CAShapeLayer()
            ring.fillColor = UIColor.clear.cgColor
            ring.lineWidth = 1.6
            ring.opacity = 0
            layer.addSublayer(ring)
            rippleLayers.append(ring)
        }

        gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        gradientLayer.borderWidth = 1.0
        gradientLayer.borderColor = UIColor.white.withAlphaComponent(0.42).cgColor
        layer.addSublayer(gradientLayer)

        iconView.image = UIImage(
            systemName: "waveform.path.ecg",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        )
        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit
        iconView.isUserInteractionEnabled = false
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),
        ])

        refreshTheme()
        startRippleAnimations()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        gradientLayer.cornerRadius = bounds.width / 2
        let circlePath = UIBezierPath(ovalIn: bounds).cgPath
        for ring in rippleLayers {
            ring.frame = bounds
            ring.path = circlePath
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshTheme()
        }
    }

    func refreshTheme() {
        let base = AppTheme.primaryColor
        var r: CGFloat = 0.43, g: CGFloat = 0.38, b: CGFloat = 0.58, a: CGFloat = 1
        base.resolvedColor(with: traitCollection).getRed(&r, green: &g, blue: &b, alpha: &a)
        let lighter = UIColor(red: min(1, r + 0.16), green: min(1, g + 0.14), blue: min(1, b + 0.18), alpha: 1)
        let deeper = UIColor(red: max(0, r - 0.12), green: max(0, g - 0.12), blue: max(0, b - 0.08), alpha: 1)
        gradientLayer.colors = [lighter.cgColor, deeper.cgColor]
        layer.shadowColor = base.cgColor
        for ring in rippleLayers {
            ring.strokeColor = base.withAlphaComponent(0.65).cgColor
        }
    }

    func playTapBounce() {
        UIView.animate(withDuration: 0.1, animations: {
            self.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        }, completion: { _ in
            UIView.animate(withDuration: 0.18, delay: 0, usingSpringWithDamping: 0.65, initialSpringVelocity: 0.5) {
                self.transform = .identity
            }
        })
    }

    private var currentRippleStyle: FloatingMonitorRippleStyle = FloatingMonitorStore.shared.rippleStyle

    func ensureRippleRunning() {
        applyRippleStyle(FloatingMonitorStore.shared.rippleStyle)
    }

    func applyRippleStyle(_ style: FloatingMonitorRippleStyle) {
        currentRippleStyle = style
        startRippleAnimations()
    }

    private func startRippleAnimations() {
        for ring in rippleLayers {
            ring.removeAnimation(forKey: "waterRipple")
            ring.opacity = 0
            ring.fillColor = UIColor.clear.cgColor
            ring.strokeColor = AppTheme.primaryColor.withAlphaComponent(0.65).cgColor
        }

        let now = CACurrentMediaTime()
        switch currentRippleStyle {
        case .none:
            return

        case .water:
            let duration: CFTimeInterval = 2.4
            let count = rippleLayers.count
            for (i, ring) in rippleLayers.enumerated() {
                let scale = CABasicAnimation(keyPath: "transform.scale")
                scale.fromValue = 1.0
                scale.toValue = 1.80

                let opacity = CABasicAnimation(keyPath: "opacity")
                opacity.fromValue = 0.62
                opacity.toValue = 0.0

                let lineWidth = CABasicAnimation(keyPath: "lineWidth")
                lineWidth.fromValue = 2.0
                lineWidth.toValue = 0.5

                let group = CAAnimationGroup()
                group.animations = [scale, opacity, lineWidth]
                group.duration = duration
                group.beginTime = now + (duration / Double(count)) * Double(i)
                group.repeatCount = .infinity
                group.isRemovedOnCompletion = false
                group.timingFunction = CAMediaTimingFunction(name: .easeOut)
                ring.add(group, forKey: "waterRipple")
            }

        case .breathe:
            guard let ring = rippleLayers.first else { return }
            ring.fillColor = AppTheme.primaryColor.withAlphaComponent(0.28).cgColor
            ring.strokeColor = UIColor.clear.cgColor

            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.04
            scale.toValue = 1.42
            scale.autoreverses = true

            let opacity = CABasicAnimation(keyPath: "opacity")
            opacity.fromValue = 0.72
            opacity.toValue = 0.16
            opacity.autoreverses = true

            let group = CAAnimationGroup()
            group.animations = [scale, opacity]
            group.duration = 1.6
            group.repeatCount = .infinity
            group.isRemovedOnCompletion = false
            group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            ring.add(group, forKey: "waterRipple")

        case .pulse:
            let duration: CFTimeInterval = 1.5
            for (i, ring) in rippleLayers.prefix(2).enumerated() {
                let scale = CABasicAnimation(keyPath: "transform.scale")
                scale.fromValue = 1.02
                scale.toValue = 1.62

                let opacity = CABasicAnimation(keyPath: "opacity")
                opacity.fromValue = 0.80
                opacity.toValue = 0.0

                let lineWidth = CABasicAnimation(keyPath: "lineWidth")
                lineWidth.fromValue = 2.6
                lineWidth.toValue = 0.8

                let group = CAAnimationGroup()
                group.animations = [scale, opacity, lineWidth]
                group.duration = duration
                group.beginTime = now + (duration / 2.0) * Double(i)
                group.repeatCount = .infinity
                group.isRemovedOnCompletion = false
                group.timingFunction = CAMediaTimingFunction(name: .easeOut)
                ring.add(group, forKey: "waterRipple")
            }
        }
    }
}

/// 适中宽度的实时盯盘弹出卡片（232pt，顶部实时盯盘+管理，列表每行左名称/现价涨跌、右分时曲线）
private final class FloatingMonitorPopoverCard: UIView, UITableViewDataSource, UITableViewDelegate {
    var onSelectQuote: ((MarketQuote) -> Void)?
    var onTapManage: (() -> Void)?
    var onTapWatchlist: (() -> Void)?

    private let headerBar = UIView()
    private let titleLbl = UILabel()
    private let watchlistBtn = UIButton(type: .system)
    private let manageBtn = UIButton(type: .system)
    private let headerSep = UIView()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let emptyBtn = UIButton(type: .system)

    static var cachedSparkPoints: [String: [Double]] = [:]
    private var items: [FloatingMonitorItem] = []
    private var sparkPoints: [String: [Double]] = FloatingMonitorPopoverCard.cachedSparkPoints

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        items = FloatingMonitorStore.shared.loadItems()
        updateEmptyState()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setupUI() {
        clipsToBounds = false
        layer.cornerRadius = 16
        layer.borderWidth = 0.6
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.14
        layer.shadowOffset = CGSize(width: 0, height: 6)
        layer.shadowRadius = 16
        refreshTheme()

        let innerClip = UIView()
        innerClip.layer.cornerRadius = 16
        innerClip.clipsToBounds = true
        innerClip.translatesAutoresizingMaskIntoConstraints = false
        addSubview(innerClip)

        headerBar.translatesAutoresizingMaskIntoConstraints = false
        innerClip.addSubview(headerBar)

        titleLbl.text = "实时盯盘"
        titleLbl.font = .systemFont(ofSize: 13.5, weight: .bold)
        titleLbl.textColor = .label
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        headerBar.addSubview(titleLbl)

        watchlistBtn.setTitle("自选", for: .normal)
        watchlistBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        watchlistBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        watchlistBtn.translatesAutoresizingMaskIntoConstraints = false
        watchlistBtn.addTarget(self, action: #selector(watchlistTapped), for: .touchUpInside)
        headerBar.addSubview(watchlistBtn)

        manageBtn.setTitle("管理 ›", for: .normal)
        manageBtn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .medium)
        manageBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        manageBtn.translatesAutoresizingMaskIntoConstraints = false
        manageBtn.addTarget(self, action: #selector(manageTapped), for: .touchUpInside)
        headerBar.addSubview(manageBtn)

        headerSep.backgroundColor = SettingsStyle.separatorColor
        headerSep.translatesAutoresizingMaskIntoConstraints = false
        innerClip.addSubview(headerSep)

        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = 58
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        tableView.showsVerticalScrollIndicator = false
        tableView.translatesAutoresizingMaskIntoConstraints = false
        innerClip.addSubview(tableView)

        emptyBtn.setTitle("＋ 添加盯盘标的", for: .normal)
        emptyBtn.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        emptyBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        emptyBtn.translatesAutoresizingMaskIntoConstraints = false
        emptyBtn.addTarget(self, action: #selector(manageTapped), for: .touchUpInside)
        innerClip.addSubview(emptyBtn)

        NSLayoutConstraint.activate([
            innerClip.topAnchor.constraint(equalTo: topAnchor),
            innerClip.leadingAnchor.constraint(equalTo: leadingAnchor),
            innerClip.trailingAnchor.constraint(equalTo: trailingAnchor),
            innerClip.bottomAnchor.constraint(equalTo: bottomAnchor),

            headerBar.topAnchor.constraint(equalTo: innerClip.topAnchor),
            headerBar.leadingAnchor.constraint(equalTo: innerClip.leadingAnchor),
            headerBar.trailingAnchor.constraint(equalTo: innerClip.trailingAnchor),
            headerBar.heightAnchor.constraint(equalToConstant: 38),

            titleLbl.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor, constant: 12),
            titleLbl.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            watchlistBtn.trailingAnchor.constraint(equalTo: manageBtn.leadingAnchor, constant: -10),
            watchlistBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            manageBtn.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor, constant: -10),
            manageBtn.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            headerSep.topAnchor.constraint(equalTo: headerBar.bottomAnchor),
            headerSep.leadingAnchor.constraint(equalTo: innerClip.leadingAnchor),
            headerSep.trailingAnchor.constraint(equalTo: innerClip.trailingAnchor),
            headerSep.heightAnchor.constraint(equalToConstant: 0.5),

            tableView.topAnchor.constraint(equalTo: headerSep.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: innerClip.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: innerClip.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: innerClip.bottomAnchor),

            emptyBtn.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyBtn.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
        ])
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            refreshTheme()
        }
    }

    func configureEdgeInset(openUpward _: Bool, buttonSize _: CGFloat) {}

    func preferredHeight(maxHeight: CGFloat, buttonOverlap _: CGFloat) -> CGFloat {
        let rowsH = items.isEmpty ? 76 : CGFloat(items.count) * 58
        return min(maxHeight, 40 + rowsH)
    }

    func refreshTheme() {
        zx_configureGlassSurface(
            cornerRadius: 16,
            level: .elevated,
            solidBackground: MarketTheme.cardBackground,
            solidBorderColor: UIColor.separator.withAlphaComponent(0.35),
            solidBorderWidth: 0.6,
            showsShadow: true
        )
        watchlistBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
        manageBtn.setTitleColor(MarketTheme.primaryColor, for: .normal)
    }

    @objc private func watchlistTapped() {
        onTapWatchlist?()
    }

    func reloadAndResize() {
        items = FloatingMonitorStore.shared.loadItems()
        updateEmptyState()
        tableView.reloadData()
        refreshLiveData()
    }

    private func updateEmptyState() {
        emptyBtn.isHidden = !items.isEmpty
    }

    func refreshLiveData() {
        let quotes = items.map(\.quote)
        guard !quotes.isEmpty else { return }
        MarketService.shared.fetchLiveQuotes(for: quotes) { [weak self] latest in
            guard let self else { return }
            FloatingMonitorStore.shared.updateQuotes(latest)
            self.items = FloatingMonitorStore.shared.loadItems()
            self.tableView.reloadData()
        }
        for q in quotes {
            // 美股股指期货（NQ00Y/ES00Y/YM00Y）及支持扩展盘段的美股：直接走详情页同款 fetchIntradaySeries(.auto)
            // 拉取当前活跃扩展盘段（夜盘/盘前/盘中/盘后），避免 fetchMinutePoints 返回全天 24 小时上百个点被压缩到左侧 5% 宽度里
            if q.isUSFuture || q.supportsUSExtendedSessions {
                StockDetailService.shared.fetchIntradaySeries(for: q, isFiveDay: false, usSession: .auto) { [weak self] result in
                    guard let self else { return }
                    let detailVals = result.candles.map(\.close).filter { $0 > 0 }
                    if detailVals.count >= 2 {
                        self.sparkPoints[q.id] = detailVals
                        Self.cachedSparkPoints[q.id] = detailVals
                        self.tableView.reloadData()
                    }
                }
                continue
            }
            MarketService.shared.fetchMinutePoints(for: q) { [weak self] candles in
                guard let self else { return }
                let vals = candles.map(\.close).filter { $0 > 0 }
                if vals.count >= 2 {
                    self.sparkPoints[q.id] = vals
                    Self.cachedSparkPoints[q.id] = vals
                    self.tableView.reloadData()
                } else {
                    // 外盘期货/指数（如英国富时100）兜底走详情页多源分时接口
                    StockDetailService.shared.fetchChartCandles(for: q, period: .min) { [weak self] detailCandles in
                        guard let self else { return }
                        let detailVals = detailCandles.map(\.close).filter { $0 > 0 }
                        guard detailVals.count >= 2 else { return }
                        self.sparkPoints[q.id] = detailVals
                        Self.cachedSparkPoints[q.id] = detailVals
                        self.tableView.reloadData()
                    }
                }
            }
        }
    }

    @objc private func manageTapped() {
        onTapManage?()
    }

    func tableView(_: UITableView, numberOfRowsInSection _: Int) -> Int {
        items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cellId = "FloatingMonitorCompactCell"
        let cell = (tableView.dequeueReusableCell(withIdentifier: cellId) as? FloatingMonitorCompactCell)
            ?? FloatingMonitorCompactCell(style: .default, reuseIdentifier: cellId)
        let item = items[indexPath.row]
        cell.configure(item: item, sparkValues: sparkPoints[item.id] ?? [])
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        onSelectQuote?(items[indexPath.row].quote)
    }
}

/// 横向双栏单元格：左侧名称（含停牌标签）+ 现价/涨跌幅，右侧真实盘中进度分时曲线
private final class FloatingMonitorCompactCell: UITableViewCell {
    private let nameLbl = UILabel()
    private let suspendedBadge = UILabel()
    private let subLbl = UILabel()
    private let sparkView = MarketMiniSparklineView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear

        nameLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
        nameLbl.textColor = .label
        nameLbl.numberOfLines = 1
        nameLbl.lineBreakMode = .byTruncatingTail

        suspendedBadge.text = " 停牌 "
        suspendedBadge.font = .systemFont(ofSize: 9.5, weight: .medium)
        suspendedBadge.textColor = .secondaryLabel
        suspendedBadge.backgroundColor = MarketTheme.softFill
        suspendedBadge.layer.cornerRadius = 3
        suspendedBadge.clipsToBounds = true
        suspendedBadge.isHidden = true
        suspendedBadge.setContentHuggingPriority(.required, for: .horizontal)
        suspendedBadge.setContentCompressionResistancePriority(.required, for: .horizontal)

        let titleRow = UIStackView(arrangedSubviews: [nameLbl, suspendedBadge, UIView()])
        titleRow.axis = .horizontal
        titleRow.alignment = .center
        titleRow.spacing = 4

        subLbl.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        subLbl.adjustsFontSizeToFitWidth = true
        subLbl.minimumScaleFactor = 0.8

        let leftStack = UIStackView(arrangedSubviews: [titleRow, subLbl])
        leftStack.axis = .vertical
        leftStack.spacing = 4
        leftStack.translatesAutoresizingMaskIntoConstraints = false

        sparkView.showAreaFill = true
        sparkView.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(leftStack)
        contentView.addSubview(sparkView)

        NSLayoutConstraint.activate([
            sparkView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            sparkView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            sparkView.widthAnchor.constraint(equalToConstant: 72),
            sparkView.heightAnchor.constraint(equalToConstant: 32),

            leftStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            leftStack.trailingAnchor.constraint(lessThanOrEqualTo: sparkView.leadingAnchor, constant: -8),
            leftStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(item: FloatingMonitorItem, sparkValues: [Double]) {
        let q = item.quote
        nameLbl.text = item.displayName

        // 仅依据实时行情明确停牌标记（statusFlag == "S"），避免分时未返回时把已复牌 ETF 误判为停牌
        let isSuspended = q.isSuspended ?? false
        suspendedBadge.isHidden = !isSuspended

        if isSuspended {
            subLbl.textColor = .secondaryLabel
            subLbl.text = "\(q.formattedPrice)  0.00%"
            sparkView.isDashedPlaceholder = true
            sparkView.values = []
        } else if sparkValues.count < 2 {
            // 未开盘/盘前集合竞价暂无分时曲线时展示水平虚线占位，避免出现空白
            subLbl.textColor = MarketTheme.changeColor(for: q.changePercent)
            subLbl.text = "\(q.formattedPrice)  \(MarketTheme.formatPercent(q.changePercent))"
            sparkView.isDashedPlaceholder = true
            sparkView.values = []
        } else {
            subLbl.textColor = MarketTheme.changeColor(for: q.changePercent)
            subLbl.text = "\(q.formattedPrice)  \(MarketTheme.formatPercent(q.changePercent))"
            sparkView.isDashedPlaceholder = false
            sparkView.isUp = q.changePercent >= 0
            sparkView.prevClose = q.prevClose > 0 ? q.prevClose : nil
            sparkView.progressRatio = Self.computeProgressRatio(for: q, pointCount: sparkValues.count)
            sparkView.values = sparkValues
        }
    }

    private static func computeProgressRatio(for q: MarketQuote, pointCount: Int) -> CGFloat {
        let now = Date()
        guard pointCount > 0, !q.isHolidayNow(now: now) else { return 1.0 }

        // 1. 海外大盘指数（如英国富时100、欧股等）：按交易所本地时钟实际已交易分钟数计算占比（含半日市自适应）
        if let sched = q.globalIndexSchedule, let tz = TimeZone(identifier: sched.tzIdentifier) {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = tz
            let comps = cal.dateComponents([.weekday, .hour, .minute], from: now)
            let wd = comps.weekday ?? 2
            guard wd >= 2, wd <= 6 else { return 1.0 }
            let p = sched.startHM.split(separator: ":").compactMap { Int($0) }
            let startMin = p.count == 2 ? (p[0] * 60 + p[1]) : 540
            let m = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            let defaultTotal = max(60, sched.slots)
            let totalMins: Int = {
                if let earlyClose = MarketRegion.exchangeEarlyCloseMinutes(tzIdentifier: sched.tzIdentifier, now: now) {
                    return max(60, earlyClose - startMin)
                }
                return defaultTotal
            }()
            guard m >= startMin, m < (startMin + totalMins) else { return 1.0 }
            let elapsed: Int = {
                if let lunch = q.globalIndexLunchBreak {
                    if m >= lunch.startMin && m < lunch.endMin { return max(1, lunch.startMin - startMin) }
                    if m >= lunch.endMin { return max(1, (m - startMin) - (lunch.endMin - lunch.startMin)) }
                }
                return max(1, m - startMin)
            }()
            let effectiveTotal: Int = {
                if let lunch = q.globalIndexLunchBreak {
                    return max(60, totalMins - (lunch.endMin - lunch.startMin))
                }
                return totalMins
            }()
            return max(0.05, min(1.0, CGFloat(elapsed) / CGFloat(effectiveTotal)))
        }

        // 2. 美股股指期货（如 NQ00Y / ES00Y / YM00Y）：分时数据与详情页一致按当前美东扩展时段（盘前/盘中/盘后/夜盘）自动切换，
        //    进度占比必须按当前活跃扩展时段计算，不能用 23 小时全天除以导致盘后曲线被压缩成极短一段
        if q.isUSFuture && q.supportsUSExtendedSessions {
            if MarketRegion.us.isMarketHoliday(now: now) { return 1.0 }
            var nyCal = Calendar(identifier: .gregorian)
            nyCal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
            let c = nyCal.dateComponents([.weekday, .hour, .minute], from: now)
            let wd = c.weekday ?? 2
            let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            // 周末休市直接铺满
            if wd == 7 || (wd == 1 && m < 18 * 60) { return 1.0 }
            let session = USMarketSession.currentLiveSession(now: now)
            switch session {
            case .preMarket:
                let elapsed = max(1, min(330, m - 4 * 60))
                return max(0.05, min(1.0, CGFloat(elapsed) / 330.0))
            case .regular:
                let elapsed = max(1, min(390, m - 570))
                return max(0.05, min(1.0, CGFloat(elapsed) / 390.0))
            case .postMarket:
                let elapsed = max(1, min(240, m - 16 * 60))
                return max(0.05, min(1.0, CGFloat(elapsed) / 240.0))
            case .overnight:
                let elapsed = m >= 20 * 60 ? max(1, m - 20 * 60) : max(1, min(480, m + 4 * 60))
                return max(0.05, min(1.0, CGFloat(elapsed) / 480.0))
            case .auto, .all:
                return 1.0
            }
        }

        // 2.5 其他外盘商品/外汇期货（23 小时交易制，06:00~次日 05:00 北京时间）：节假日/休盘返回 1.0 铺满
        if q.isUSFuture || q.kind == .commodity || q.region == .commodity {
            if MarketRegion.commodity.isMarketHoliday(now: now) || MarketRegion.us.isMarketHoliday(now: now) {
                return 1.0
            }
            var bjCal = Calendar(identifier: .gregorian)
            bjCal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let c = bjCal.dateComponents([.weekday, .hour, .minute], from: now)
            let wd = c.weekday ?? 2
            let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            if wd == 1 || (wd == 7 && m >= 5 * 60) || (wd == 2 && m < 6 * 60) || (m >= 5 * 60 && m < 6 * 60) {
                return 1.0
            }
            let elapsed = m >= 6 * 60 ? (m - 6 * 60) : (m + 18 * 60)
            return max(0.05, min(1.0, CGFloat(elapsed) / CGFloat(23 * 60)))
        }

        // 3. A股 / 港股 / 日股 / 韩股 / 美股：按实际已开盘时间占比计算（盘后/休市统一 1.0）
        guard q.region.isIntradaySessionInProgress(now: now) else { return 1.0 }
        var cal = Calendar(identifier: .gregorian)
        switch q.region {
        case .cnSH, .cnSZ, .fund:
            cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
            let c = cal.dateComponents([.hour, .minute], from: now)
            let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let elapsed = m < 690 ? max(1, m - 570) : (m < 780 ? 120 : min(240, 120 + (m - 780)))
            return max(0.05, min(1.0, CGFloat(elapsed) / 240.0))
        case .hk:
            cal.timeZone = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
            let c = cal.dateComponents([.hour, .minute], from: now)
            let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let elapsed = m < 720 ? max(1, m - 570) : (m < 780 ? 150 : min(330, 150 + (m - 780)))
            return max(0.05, min(1.0, CGFloat(elapsed) / 330.0))
        case .jp:
            cal.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current
            let c = cal.dateComponents([.hour, .minute], from: now)
            let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            let elapsed = m < 690 ? max(1, m - 540) : (m < 750 ? 150 : min(330, 150 + (m - 750)))
            return max(0.05, min(1.0, CGFloat(elapsed) / 330.0))
        case .kr:
            cal.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
            let c = cal.dateComponents([.hour, .minute], from: now)
            let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            return max(0.05, min(1.0, CGFloat(max(1, m - 540)) / 390.0))
        case .us:
            cal.timeZone = TimeZone(identifier: "America/New_York") ?? .current
            let c = cal.dateComponents([.hour, .minute], from: now)
            let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            guard m >= 570, m < 960 else { return 1.0 }
            return max(0.05, min(1.0, CGFloat(max(1, m - 570)) / 390.0))
        case .commodity:
            return 1.0
        }
    }
}
