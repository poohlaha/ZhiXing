//
//  ZXCapsuleTabBar.swift
//  ZhiXing
//
//  全局统一的独立圆角胶囊 Tab 切换栏（对齐股票首页 & 消息中心风格，替代系统灰底 UISegmentedControl）
//

import UIKit

final class ZXCapsuleTabBar: UIControl {
    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private var buttons: [UIButton] = []

    private(set) var items: [String] = []
    var selectedSegmentIndex: Int = 0 {
        didSet {
            let clamped = items.isEmpty ? 0 : max(0, min(items.count - 1, selectedSegmentIndex))
            if clamped != selectedSegmentIndex {
                selectedSegmentIndex = clamped
                return
            }
            updateButtonStyles(animated: false)
        }
    }

    var onSelectionChanged: ((Int) -> Void)?

    init(items: [String] = []) {
        self.items = items
        super.init(frame: .zero)
        setupView()
        rebuildButtons()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setItems(_ newItems: [String], selectedIndex: Int = 0) {
        items = newItems
        selectedSegmentIndex = newItems.isEmpty ? 0 : max(0, min(newItems.count - 1, selectedIndex))
        rebuildButtons()
    }

    func setTitle(_ title: String, forSegmentAt index: Int) {
        guard items.indices.contains(index) else { return }
        items[index] = title
        if buttons.indices.contains(index) {
            buttons[index].setTitle(title, for: .normal)
        }
    }

    func insertSegment(withTitle title: String, at index: Int, animated _: Bool) {
        let idx = max(0, min(items.count, index))
        items.insert(title, at: idx)
        rebuildButtons()
    }

    func select(index: Int, animated: Bool = true, notify: Bool = false) {
        guard items.indices.contains(index) else { return }
        let changed = selectedSegmentIndex != index
        selectedSegmentIndex = index
        updateButtonStyles(animated: animated)
        scrollSelectedIntoView(animated: animated)
        if notify && changed {
            sendActions(for: .valueChanged)
            onSelectionChanged?(index)
        }
    }

    private func setupView() {
        backgroundColor = .clear

        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = false
        scrollView.backgroundColor = .clear
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)

        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.spacing = 8
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 36),

            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppearanceChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateButtonStyles(animated: false)
        }
    }

    @objc private func handleAppearanceChanged() {
        updateButtonStyles(animated: false)
    }

    private func rebuildButtons() {
        stackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        buttons.removeAll()

        for (i, title) in items.enumerated() {
            let btn = UIButton(type: .system)
            btn.tag = i
            btn.setTitle(title, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            btn.layer.cornerRadius = 16
            btn.layer.cornerCurve = .continuous
            btn.applyContentInsets(UIEdgeInsets(top: 6, left: 15, bottom: 6, right: 15))
            btn.addTarget(self, action: #selector(handleTap(_:)), for: .touchUpInside)
            buttons.append(btn)
            stackView.addArrangedSubview(btn)
        }
        updateButtonStyles(animated: false)
    }

    @objc private func handleTap(_ sender: UIButton) {
        let idx = sender.tag
        guard idx != selectedSegmentIndex else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        select(index: idx, animated: true, notify: true)
    }

    private func updateButtonStyles(animated: Bool) {
        let isDark = traitCollection.userInterfaceStyle == .dark
        let glassOn = AppGlassTheme.isEnabled
        let inactiveBg: UIColor = glassOn
            ? AppGlassTheme.cardTintColor(level: .regular)
            : (isDark
                ? UIColor.white.withAlphaComponent(0.10)
                : UIColor.white.withAlphaComponent(0.72))
        let inactiveBorder = (glassOn
            ? AppGlassTheme.cardBorderColor(level: .regular).resolvedColor(with: traitCollection)
            : UIColor.label.withAlphaComponent(isDark ? 0.10 : 0.06)).cgColor

        let apply = {
            for (i, btn) in self.buttons.enumerated() {
                let active = (i == self.selectedSegmentIndex)
                btn.backgroundColor = active ? .label : inactiveBg
                btn.applyForegroundColor(active ? .systemBackground : .secondaryLabel)
                btn.layer.borderWidth = active ? 0 : 0.5
                btn.layer.borderColor = active ? UIColor.clear.cgColor : inactiveBorder
            }
        }
        if animated {
            UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut], animations: apply)
        } else {
            apply()
        }
    }

    private func scrollSelectedIntoView(animated: Bool) {
        guard buttons.indices.contains(selectedSegmentIndex) else { return }
        layoutIfNeeded()
        let frame = buttons[selectedSegmentIndex].frame.insetBy(dx: -12, dy: 0)
        scrollView.scrollRectToVisible(frame, animated: animated)
    }
}
