//
//  StockDetailStickyTabsView.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/14.
//

import UIKit

enum StockDetailMainTab: Int, CaseIterable {
    case capital = 0
    case dynamic = 1
    case oneChart = 2
    case profile = 3
    case holdings = 4
    case relatedFunds = 5
    case news = 6
}

/// 吸顶双行 Tab 栏：
/// - 顶行：浅白底色 (#F7F8FA) + 选中项纯白大圆角凸起与底部左右凹圆弧衔接 + 黑色短胶囊指示线 + 粉红斜体「1图看懂」
/// - 底行：随主 Tab 一起吸顶的子 Tab 胶囊条（动态：新闻/公告/研报；简况：基本信息/财务分析/股本股东/题材概念）
final class StockDetailStickyTabsView: UIView {
    var onSelectMainTab: ((StockDetailMainTab) -> Void)?
    var onSelectDynamicSub: ((Int) -> Void)?
    var onSelectProfileSub: ((Int) -> Void)?

    private(set) var isETFMode = false
    private(set) var isOverseasIndexMode = false
    private(set) var selectedMainTab: StockDetailMainTab = .capital
    private(set) var selectedDynamicSub = 2 // 默认研报（ETF 默认新闻 0）
    private(set) var selectedProfileSub = 0 // 默认基本信息

    private var visibleTabs: [StockDetailMainTab] = [.capital, .dynamic, .oneChart, .profile]
    private let pinnedSkyClipView = UIView()
    private let pinnedSkyBackdrop = MarketSkyHeaderBackdropView()
    private let mainRowContainer = UIView()
    private let mainRowStack = UIStackView()
    private let activeFolderShape = CAShapeLayer()
    private let underlineBar = UIView()
    private var mainButtons: [UIButton] = []

    private let subRowContainer = UIView()
    private let subScrollView = UIScrollView()
    private let subStack = UIStackView()
    private var subHeightConstraint: NSLayoutConstraint!
    private let bottomSeparator = UIView()

    private static var stripBgColor: UIColor { .clear }

    private static var activeFolderFillColor: UIColor { .clear }

    func setSkyMood(_ mood: MarketSkyMood) {
        pinnedSkyBackdrop.setMood(mood)
    }

    func setPinned(_ pinned: Bool) {
        let targetAlpha: CGFloat = pinned ? 1.0 : 0.0
        guard abs(pinnedSkyClipView.alpha - targetAlpha) > 0.01 else { return }
        UIView.animate(withDuration: 0.16) {
            self.pinnedSkyClipView.alpha = targetAlpha
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        selectMainTab(.capital, notify: false)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    var preferredHeight: CGFloat {
        if isOverseasIndexMode { return 52 }
        let hasSub = selectedMainTab == .dynamic || (!isETFMode && selectedMainTab == .profile)
        return 52 + (hasSub ? 44 : 0)
    }

    private func setupUI() {
        backgroundColor = .clear

        // 吸顶时用同步的真实天气天空遮罩（与顶部导航栏无缝衔接，展现云/太阳/雨丝且不透字）
        pinnedSkyClipView.alpha = 0
        pinnedSkyClipView.clipsToBounds = true
        pinnedSkyClipView.isUserInteractionEnabled = false
        pinnedSkyClipView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pinnedSkyClipView)

        pinnedSkyBackdrop.isFullPageMode = true
        pinnedSkyBackdrop.translatesAutoresizingMaskIntoConstraints = false
        pinnedSkyClipView.addSubview(pinnedSkyBackdrop)

        NSLayoutConstraint.activate([
            pinnedSkyClipView.topAnchor.constraint(equalTo: topAnchor, constant: -160),
            pinnedSkyClipView.leadingAnchor.constraint(equalTo: leadingAnchor),
            pinnedSkyClipView.trailingAnchor.constraint(equalTo: trailingAnchor),
            pinnedSkyClipView.bottomAnchor.constraint(equalTo: bottomAnchor),

            pinnedSkyBackdrop.topAnchor.constraint(equalTo: pinnedSkyClipView.topAnchor, constant: 60),
            pinnedSkyBackdrop.leadingAnchor.constraint(equalTo: pinnedSkyClipView.leadingAnchor),
            pinnedSkyBackdrop.trailingAnchor.constraint(equalTo: pinnedSkyClipView.trailingAnchor),
            pinnedSkyBackdrop.heightAnchor.constraint(equalToConstant: 420),
        ])

        mainRowContainer.translatesAutoresizingMaskIntoConstraints = false
        mainRowContainer.backgroundColor = .clear
        addSubview(mainRowContainer)

        activeFolderShape.isHidden = true
        mainRowContainer.layer.addSublayer(activeFolderShape)

        mainRowStack.axis = .horizontal
        mainRowStack.distribution = .fillEqually
        mainRowStack.translatesAutoresizingMaskIntoConstraints = false
        mainRowContainer.addSubview(mainRowStack)

        rebuildMainButtons()

        underlineBar.backgroundColor = MarketTheme.primaryColor
        underlineBar.layer.cornerRadius = 1.75
        mainRowContainer.addSubview(underlineBar)

        // 子 Tab 容器（完全透明融入背景，无白底框）
        subRowContainer.translatesAutoresizingMaskIntoConstraints = false
        subRowContainer.backgroundColor = .clear
        subRowContainer.clipsToBounds = true
        addSubview(subRowContainer)

        subScrollView.showsHorizontalScrollIndicator = false
        subScrollView.translatesAutoresizingMaskIntoConstraints = false
        subRowContainer.addSubview(subScrollView)

        subStack.axis = .horizontal
        subStack.spacing = 8
        subStack.alignment = .center
        subStack.translatesAutoresizingMaskIntoConstraints = false
        subScrollView.addSubview(subStack)

        bottomSeparator.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.08)
                : UIColor.black.withAlphaComponent(0.06)
        }
        bottomSeparator.isHidden = true
        bottomSeparator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bottomSeparator)

        subHeightConstraint = subRowContainer.heightAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            mainRowContainer.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            mainRowContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            mainRowContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            mainRowContainer.heightAnchor.constraint(equalToConstant: 46),

            mainRowStack.topAnchor.constraint(equalTo: mainRowContainer.topAnchor),
            mainRowStack.leadingAnchor.constraint(equalTo: mainRowContainer.leadingAnchor),
            mainRowStack.trailingAnchor.constraint(equalTo: mainRowContainer.trailingAnchor),
            mainRowStack.bottomAnchor.constraint(equalTo: mainRowContainer.bottomAnchor),

            subRowContainer.topAnchor.constraint(equalTo: mainRowContainer.bottomAnchor),
            subRowContainer.leadingAnchor.constraint(equalTo: leadingAnchor),
            subRowContainer.trailingAnchor.constraint(equalTo: trailingAnchor),
            subHeightConstraint,
            subRowContainer.bottomAnchor.constraint(equalTo: bottomAnchor),

            subScrollView.topAnchor.constraint(equalTo: subRowContainer.topAnchor),
            subScrollView.leadingAnchor.constraint(equalTo: subRowContainer.leadingAnchor),
            subScrollView.trailingAnchor.constraint(equalTo: subRowContainer.trailingAnchor),
            subScrollView.bottomAnchor.constraint(equalTo: subRowContainer.bottomAnchor),

            subStack.topAnchor.constraint(equalTo: subScrollView.contentLayoutGuide.topAnchor),
            subStack.bottomAnchor.constraint(equalTo: subScrollView.contentLayoutGuide.bottomAnchor),
            subStack.leadingAnchor.constraint(equalTo: subScrollView.contentLayoutGuide.leadingAnchor, constant: 12),
            subStack.trailingAnchor.constraint(equalTo: subScrollView.contentLayoutGuide.trailingAnchor, constant: -12),
            subStack.heightAnchor.constraint(equalTo: subScrollView.frameLayoutGuide.heightAnchor),

            bottomSeparator.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomSeparator.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomSeparator.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomSeparator.heightAnchor.constraint(equalToConstant: 0.5),
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateActiveFolderShape()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        activeFolderShape.fillColor = MarketTheme.cardBackground.cgColor
        updateMainButtonTitles()
    }

    func configureForETF(_ isETF: Bool) {
        isETFMode = isETF
        isOverseasIndexMode = false
        bottomSeparator.isHidden = isETF
        visibleTabs = isETF ? [.dynamic, .holdings, .profile] : [.capital, .dynamic, .oneChart, .profile]
        if isETF {
            selectedDynamicSub = 0 // ETF 动态仅保留新闻/公告，默认选中新闻
        }
        rebuildMainButtons()
        selectMainTab(isETF ? .dynamic : .capital, notify: false)
    }

    func configureForOverseasIndex(_ enabled: Bool) {
        isOverseasIndexMode = enabled
        guard enabled else { return }
        isETFMode = false
        bottomSeparator.isHidden = true
        visibleTabs = [.relatedFunds, .news]
        rebuildMainButtons()
        selectMainTab(.relatedFunds, notify: false)
    }

    private func rebuildMainButtons() {
        mainRowStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        mainButtons.removeAll()
        for tab in visibleTabs {
            let btn = UIButton(type: .custom)
            btn.tag = tab.rawValue
            btn.addTarget(self, action: #selector(handleMainTap(_:)), for: .touchUpInside)
            mainRowStack.addArrangedSubview(btn)
            mainButtons.append(btn)
        }
    }

    func selectMainTab(_ tab: StockDetailMainTab, notify: Bool = true) {
        let resolvedTab = visibleTabs.contains(tab) ? tab : (visibleTabs.first ?? .dynamic)
        let changed = (selectedMainTab != resolvedTab)
        selectedMainTab = resolvedTab
        updateMainButtonTitles()
        rebuildSubPills()
        if changed, notify, mainRowContainer.bounds.width > 0 {
            UIView.animate(
                withDuration: 0.34,
                delay: 0,
                usingSpringWithDamping: 0.78,
                initialSpringVelocity: 0.6,
                options: [.curveEaseInOut, .allowUserInteraction]
            ) {
                self.updateActiveFolderShape()
            }
        } else {
            setNeedsLayout()
        }
        if notify {
            onSelectMainTab?(resolvedTab)
        }
    }

    @objc private func handleMainTap(_ sender: UIButton) {
        guard let tab = StockDetailMainTab(rawValue: sender.tag) else { return }
        selectMainTab(tab, notify: true)
    }

    private func updateMainButtonTitles() {
        let inactiveColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(white: 0.68, alpha: 1)
                : UIColor(red: 0.227, green: 0.227, blue: 0.235, alpha: 1) // #3A3A3C
        }

        for (tab, btn) in zip(visibleTabs, mainButtons) {
            let isActive = tab == selectedMainTab
            let font = UIFont.systemFont(ofSize: 15, weight: isActive ? .bold : .regular)
            let textColor = isActive ? UIColor.label : inactiveColor

            switch tab {
            case .capital:
                btn.setAttributedTitle(NSAttributedString(string: "资金", attributes: [.font: font, .foregroundColor: textColor]), for: .normal)
            case .dynamic:
                btn.setAttributedTitle(NSAttributedString(string: "动态", attributes: [.font: font, .foregroundColor: textColor]), for: .normal)
            case .holdings:
                btn.setAttributedTitle(NSAttributedString(string: "持仓", attributes: [.font: font, .foregroundColor: textColor]), for: .normal)
            case .oneChart:
                let attr = NSMutableAttributedString()
                let italicDesc = UIFont.systemFont(ofSize: 17.5, weight: .black).fontDescriptor.withSymbolicTraits(.traitItalic)
                let oneFont = italicDesc.map { UIFont(descriptor: $0, size: 17.5) } ?? UIFont.italicSystemFont(ofSize: 17.5)
                attr.append(NSAttributedString(string: "1", attributes: [
                    .font: oneFont,
                    .foregroundColor: UIColor(red: 0.90, green: 0.27, blue: 0.36, alpha: 1),
                ]))
                attr.append(NSAttributedString(string: "图看懂", attributes: [.font: font, .foregroundColor: textColor]))
                btn.setAttributedTitle(attr, for: .normal)
            case .profile:
                btn.setAttributedTitle(NSAttributedString(string: "简况", attributes: [.font: font, .foregroundColor: textColor]), for: .normal)
            case .relatedFunds:
                btn.setAttributedTitle(NSAttributedString(string: "关联基金", attributes: [.font: font, .foregroundColor: textColor]), for: .normal)
            case .news:
                btn.setAttributedTitle(NSAttributedString(string: "资讯", attributes: [.font: font, .foregroundColor: textColor]), for: .normal)
            }
        }
    }

    /// 绘制选中 Tab 的纯白圆角文件夹凸起路径（含底部左右平滑外延凹圆弧）
    private func updateActiveFolderShape() {
        let w = mainRowContainer.bounds.width
        let h = mainRowContainer.bounds.height
        guard w > 0, h > 0, !visibleTabs.isEmpty,
              let activeIdx = visibleTabs.firstIndex(of: selectedMainTab)
        else { return }

        let count = CGFloat(visibleTabs.count)
        let tabW = w / count
        let idx = CGFloat(activeIdx)
        let x0 = idx * tabW
        let x1 = x0 + tabW
        let r: CGFloat = 15
        let ear: CGFloat = 12
        let hasLeftEar = activeIdx > 0
        let hasRightEar = activeIdx < visibleTabs.count - 1

        let path = UIBezierPath()
        if hasLeftEar {
            path.move(to: CGPoint(x: x0 - ear, y: h))
            path.addQuadCurve(to: CGPoint(x: x0, y: h - ear), controlPoint: CGPoint(x: x0, y: h))
        } else {
            path.move(to: CGPoint(x: x0, y: h))
        }
        path.addLine(to: CGPoint(x: x0, y: r))
        path.addQuadCurve(to: CGPoint(x: x0 + r, y: 0), controlPoint: CGPoint(x: x0, y: 0))
        path.addLine(to: CGPoint(x: x1 - r, y: 0))
        path.addQuadCurve(to: CGPoint(x: x1, y: r), controlPoint: CGPoint(x: x1, y: 0))
        if hasRightEar {
            path.addLine(to: CGPoint(x: x1, y: h - ear))
            path.addQuadCurve(to: CGPoint(x: x1 + ear, y: h), controlPoint: CGPoint(x: x1, y: h))
        } else {
            path.addLine(to: CGPoint(x: x1, y: h))
        }
        path.close()

        backgroundColor = .clear
        activeFolderShape.isHidden = true
        activeFolderShape.path = nil
        underlineBar.backgroundColor = MarketTheme.primaryColor

        let barW: CGFloat = 24
        underlineBar.frame = CGRect(x: x0 + (tabW - barW) / 2, y: h - 8.5, width: barW, height: 3.5)
    }

    private func rebuildSubPills() {
        subStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let titles: [String]
        let selectedIdx: Int
        switch selectedMainTab {
        case .dynamic:
            titles = isETFMode ? ["新闻", "公告"] : ["新闻", "公告", "研报"]
            if selectedDynamicSub >= titles.count {
                selectedDynamicSub = 0
            }
            selectedIdx = selectedDynamicSub
            subHeightConstraint.constant = 44
        case .profile:
            if isETFMode {
                titles = []
                selectedIdx = 0
                subHeightConstraint.constant = 0
            } else {
                titles = ["基本信息", "财务分析", "股本股东", "题材概念"]
                selectedIdx = selectedProfileSub
                subHeightConstraint.constant = 44
            }
        case .capital, .oneChart, .holdings, .relatedFunds, .news:
            titles = []
            selectedIdx = 0
            subHeightConstraint.constant = 0
        }

        for (i, title) in titles.enumerated() {
            let btn = UIButton(type: .custom)
            btn.tag = i
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 12.5, weight: i == selectedIdx ? .semibold : .regular)
            btn.layer.cornerRadius = 14
            btn.applyContentInsets(UIEdgeInsets(top: 5, left: 13, bottom: 5, right: 13))
            applySubPillStyle(btn, active: i == selectedIdx)
            btn.addTarget(self, action: #selector(handleSubTap(_:)), for: .touchUpInside)
            subStack.addArrangedSubview(btn)
        }
    }

    private func applySubPillStyle(_ btn: UIButton, active: Bool) {
        let font = UIFont.systemFont(ofSize: 12.5, weight: active ? .semibold : .regular)
        let fg: UIColor = active ? .white : .secondaryLabel
        btn.backgroundColor = active
            ? UIColor { trait in
                trait.userInterfaceStyle == .dark ? MarketTheme.primaryColor : UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)
            }
            : MarketTheme.softFill
        btn.setTitleColor(fg, for: .normal)
        btn.titleLabel?.font = font
        if var cfg = btn.configuration {
            cfg.baseForegroundColor = fg
            cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
                var out = incoming
                out.font = font
                out.foregroundColor = fg
                return out
            }
            btn.configuration = cfg
        }
    }

    @objc private func handleSubTap(_ sender: UIButton) {
        let idx = sender.tag
        if selectedMainTab == .dynamic {
            selectedDynamicSub = idx
            onSelectDynamicSub?(idx)
        } else if selectedMainTab == .profile {
            selectedProfileSub = idx
            onSelectProfileSub?(idx)
        }
        for case let b as UIButton in subStack.arrangedSubviews {
            applySubPillStyle(b, active: b.tag == idx)
        }
    }
}
