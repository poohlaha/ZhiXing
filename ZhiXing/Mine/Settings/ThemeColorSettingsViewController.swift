//
//  ThemeColorSettingsViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/16.
//

import UIKit

/// 主题色设置页面
/// 支持实时预览、8 套精选主题色、系统取色器自定义与一键恢复默认
final class ThemeColorSettingsViewController: UIViewController {
    // MARK: - 状态

    private var selectedPresetId: String = AppTheme.currentPresetId
    private var previewColor: UIColor = AppTheme.primaryColor
    private var previewHex: String = AppTheme.currentHex

    // MARK: - 页面组件

    private let settingsPageView = SettingsPageView()

    // 1. 实时预览卡片
    private let previewCard = SettingsCardView()
    private let previewBanner = UIView()
    private let previewColorDot = UIView()
    private let previewNameLabel = UILabel()
    private let previewHexLabel = UILabel()
    private let previewButton = UIButton(type: .system)
    private let previewSwitch = UISwitch()
    private let previewTagLabel = UILabel()
    private let previewCurveView = ThemePreviewSparklineView()

    // 2. 精选色卡网格
    private let presetsCard = SettingsCardView()
    private var presetButtons: [String: ThemeSwatchItemView] = [:]

    // 3. 自定义颜色
    private let customCard = SettingsCardView()
    private let customDotView = UIView()
    private let customValueLabel = UILabel()

    // 4. 底部操作按钮
    private let applyButton = UIButton(type: .system)
    private let resetButton = UIButton(type: .system)

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        setupCustomNavigationBar(title: "主题色")
        setupUI()
        refreshSelectionUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    // MARK: - 页面搭建

    private func setupUI() {
        settingsPageView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(settingsPageView)
        NSLayoutConstraint.activate([
            settingsPageView.topAnchor.constraint(equalTo: view.topAnchor),
            settingsPageView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            settingsPageView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            settingsPageView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        setupPreviewCard()
        setupPresetsCard()
        setupCustomColorCard()
        setupActionButtons()
    }

    private func setupPreviewCard() {
        let wrap = UIView()

        // 顶部柔和主题预览条
        previewBanner.layer.cornerRadius = 12
        previewBanner.translatesAutoresizingMaskIntoConstraints = false

        previewColorDot.layer.cornerRadius = 10
        previewColorDot.translatesAutoresizingMaskIntoConstraints = false

        previewNameLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        previewNameLabel.textColor = .label
        previewNameLabel.translatesAutoresizingMaskIntoConstraints = false

        previewHexLabel.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        previewHexLabel.textColor = .secondaryLabel
        previewHexLabel.translatesAutoresizingMaskIntoConstraints = false

        previewBanner.addSubview(previewColorDot)
        previewBanner.addSubview(previewNameLabel)
        previewBanner.addSubview(previewHexLabel)

        // 中部控件联动预览（按钮 + 开关 + 胶囊标签）
        previewButton.setTitle("主按钮", for: .normal)
        previewButton.setTitleColor(.white, for: .normal)
        previewButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        previewButton.layer.cornerRadius = 8
        previewButton.isUserInteractionEnabled = false
        previewButton.applyContentInsets(UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14))

        previewTagLabel.text = "主题标签"
        previewTagLabel.font = .systemFont(ofSize: 12.5, weight: .medium)
        previewTagLabel.textAlignment = .center
        previewTagLabel.layer.cornerRadius = 11
        previewTagLabel.clipsToBounds = true
        previewTagLabel.translatesAutoresizingMaskIntoConstraints = false
        previewTagLabel.widthAnchor.constraint(equalToConstant: 76).isActive = true
        previewTagLabel.heightAnchor.constraint(equalToConstant: 26).isActive = true

        previewSwitch.isOn = true
        previewSwitch.isUserInteractionEnabled = false

        let controlsRow = UIStackView(arrangedSubviews: [previewButton, previewTagLabel, UIView(), previewSwitch])
        controlsRow.axis = .horizontal
        controlsRow.alignment = .center
        controlsRow.spacing = 10
        controlsRow.translatesAutoresizingMaskIntoConstraints = false

        // 底部迷你分时曲线预览
        previewCurveView.translatesAutoresizingMaskIntoConstraints = false

        wrap.addSubview(previewBanner)
        wrap.addSubview(controlsRow)
        wrap.addSubview(previewCurveView)

        NSLayoutConstraint.activate([
            previewBanner.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 14),
            previewBanner.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 14),
            previewBanner.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -14),
            previewBanner.heightAnchor.constraint(equalToConstant: 44),

            previewColorDot.leadingAnchor.constraint(equalTo: previewBanner.leadingAnchor, constant: 12),
            previewColorDot.centerYAnchor.constraint(equalTo: previewBanner.centerYAnchor),
            previewColorDot.widthAnchor.constraint(equalToConstant: 20),
            previewColorDot.heightAnchor.constraint(equalToConstant: 20),

            previewNameLabel.leadingAnchor.constraint(equalTo: previewColorDot.trailingAnchor, constant: 10),
            previewNameLabel.centerYAnchor.constraint(equalTo: previewBanner.centerYAnchor),

            previewHexLabel.trailingAnchor.constraint(equalTo: previewBanner.trailingAnchor, constant: -12),
            previewHexLabel.centerYAnchor.constraint(equalTo: previewBanner.centerYAnchor),

            controlsRow.topAnchor.constraint(equalTo: previewBanner.bottomAnchor, constant: 14),
            controlsRow.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 14),
            controlsRow.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -14),

            previewCurveView.topAnchor.constraint(equalTo: controlsRow.bottomAnchor, constant: 12),
            previewCurveView.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 14),
            previewCurveView.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -14),
            previewCurveView.heightAnchor.constraint(equalToConstant: 46),
            previewCurveView.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -14),
        ])

        previewCard.addRow(wrap)
        settingsPageView.addCard(previewCard)
    }

    private func setupPresetsCard() {
        let wrap = UIView()

        let headerLbl = UILabel()
        headerLbl.text = "精选主题色"
        headerLbl.font = .systemFont(ofSize: 13.5, weight: .semibold)
        headerLbl.textColor = .secondaryLabel
        headerLbl.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(headerLbl)

        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 14
        grid.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(grid)

        let presets = AppTheme.presets
        let cols = 4
        var idx = 0
        while idx < presets.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
            for c in 0 ..< cols {
                if idx + c < presets.count {
                    let preset = presets[idx + c]
                    let item = ThemeSwatchItemView(preset: preset)
                    item.onTap = { [weak self] in
                        self?.selectPreset(preset)
                    }
                    presetButtons[preset.id] = item
                    row.addArrangedSubview(item)
                } else {
                    row.addArrangedSubview(UIView())
                }
            }
            grid.addArrangedSubview(row)
            idx += cols
        }

        NSLayoutConstraint.activate([
            headerLbl.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 14),
            headerLbl.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 16),

            grid.topAnchor.constraint(equalTo: headerLbl.bottomAnchor, constant: 14),
            grid.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 12),
            grid.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -12),
            grid.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -16),
        ])

        presetsCard.addRow(wrap)
        settingsPageView.addCard(presetsCard)
    }

    private func setupCustomColorCard() {
        let row = UIControl()
        row.heightAnchor.constraint(equalToConstant: SettingsStyle.rowHeight).isActive = true
        row.addTarget(self, action: #selector(openCustomColorPicker), for: .touchUpInside)

        let icon = UIImageView(image: UIImage(systemName: "eyedropper.halffull"))
        icon.tintColor = SettingsStyle.iconColor
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false

        let titleLbl = UILabel()
        titleLbl.text = "自定义颜色"
        titleLbl.font = SettingsStyle.titleFont
        titleLbl.textColor = .label
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        customDotView.layer.cornerRadius = 9
        customDotView.layer.borderWidth = 1
        customDotView.layer.borderColor = UIColor.separator.cgColor
        customDotView.translatesAutoresizingMaskIntoConstraints = false

        customValueLabel.font = .monospacedSystemFont(ofSize: 12.5, weight: .regular)
        customValueLabel.textColor = .secondaryLabel
        customValueLabel.translatesAutoresizingMaskIntoConstraints = false

        let arrow = UIImageView(image: UIImage(systemName: "chevron.right"))
        arrow.tintColor = SettingsStyle.arrowColor
        arrow.contentMode = .scaleAspectFit
        arrow.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(icon)
        row.addSubview(titleLbl)
        row.addSubview(customDotView)
        row.addSubview(customValueLabel)
        row.addSubview(arrow)

        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: SettingsStyle.iconLeadingSpacing),
            icon.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: SettingsStyle.iconSize),
            icon.heightAnchor.constraint(equalToConstant: SettingsStyle.iconSize),

            titleLbl.leadingAnchor.constraint(equalTo: icon.trailingAnchor, constant: SettingsStyle.iconTitleSpacing),
            titleLbl.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            arrow.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -SettingsStyle.arrowTrailingSpacing),
            arrow.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            arrow.widthAnchor.constraint(equalToConstant: 8),
            arrow.heightAnchor.constraint(equalToConstant: 14),

            customValueLabel.trailingAnchor.constraint(equalTo: arrow.leadingAnchor, constant: -8),
            customValueLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),

            customDotView.trailingAnchor.constraint(equalTo: customValueLabel.leadingAnchor, constant: -8),
            customDotView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            customDotView.widthAnchor.constraint(equalToConstant: 18),
            customDotView.heightAnchor.constraint(equalToConstant: 18),
        ])

        customCard.addRow(row)
        settingsPageView.addCard(customCard)
    }

    private func setupActionButtons() {
        let actionCard = SettingsCardView()
        actionCard.backgroundColor = .clear
        let wrap = UIStackView()
        wrap.axis = .vertical
        wrap.spacing = 10

        applyButton.setTitle("应用主题色", for: .normal)
        applyButton.setTitleColor(.white, for: .normal)
        applyButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        applyButton.layer.cornerRadius = 14
        applyButton.heightAnchor.constraint(equalToConstant: 50).isActive = true
        applyButton.addTarget(self, action: #selector(applyButtonTapped), for: .touchUpInside)

        resetButton.setTitle("恢复默认（薰衣草紫）", for: .normal)
        resetButton.setTitleColor(.secondaryLabel, for: .normal)
        resetButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        resetButton.heightAnchor.constraint(equalToConstant: 36).isActive = true
        resetButton.addTarget(self, action: #selector(resetButtonTapped), for: .touchUpInside)

        wrap.addArrangedSubview(applyButton)
        wrap.addArrangedSubview(resetButton)
        actionCard.addRow(wrap)
        settingsPageView.addCard(actionCard)
    }

    // MARK: - 交互与刷新

    private func selectPreset(_ preset: AppThemeColorPreset) {
        selectedPresetId = preset.id
        previewColor = preset.color
        previewHex = preset.hex
        refreshSelectionUI()
    }

    private func refreshSelectionUI() {
        let displayName: String
        if selectedPresetId == AppTheme.customPresetId {
            displayName = "自定义颜色"
        } else {
            displayName = AppTheme.presets.first(where: { $0.id == selectedPresetId })?.name ?? "薰衣草紫"
        }

        previewBanner.backgroundColor = previewColor.withAlphaComponent(0.12)
        previewColorDot.backgroundColor = previewColor
        previewNameLabel.text = displayName
        previewHexLabel.text = previewHex
        previewButton.backgroundColor = previewColor
        previewTagLabel.textColor = previewColor
        previewTagLabel.backgroundColor = previewColor.withAlphaComponent(0.14)
        previewSwitch.onTintColor = previewColor
        previewCurveView.lineColor = previewColor

        for (id, item) in presetButtons {
            item.setSelected(id == selectedPresetId)
        }

        let isCustom = (selectedPresetId == AppTheme.customPresetId)
        customDotView.backgroundColor = isCustom ? previewColor : .clear
        customDotView.isHidden = !isCustom
        customValueLabel.text = isCustom ? previewHex : "调色盘"

        let hasChanged = (selectedPresetId != AppTheme.currentPresetId)
            || (previewHex.caseInsensitiveCompare(AppTheme.currentHex) != .orderedSame)
        applyButton.backgroundColor = previewColor
        applyButton.alpha = hasChanged ? 1.0 : 0.45
        applyButton.isEnabled = hasChanged
        applyButton.setTitle(hasChanged ? "应用主题色" : "当前已使用该主题色", for: .normal)

        let isDefault = (selectedPresetId == AppTheme.defaultPresetId && AppTheme.currentPresetId == AppTheme.defaultPresetId)
        resetButton.isHidden = isDefault
    }

    @objc private func openCustomColorPicker() {
        let picker = UIColorPickerViewController()
        picker.title = "自定义主题色"
        picker.supportsAlpha = false
        picker.selectedColor = previewColor
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func applyButtonTapped() {
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
        if selectedPresetId == AppTheme.customPresetId {
            AppTheme.applyCustomColor(previewColor)
        } else {
            AppTheme.applyPreset(id: selectedPresetId)
        }
    }

    @objc private func resetButtonTapped() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
        selectedPresetId = AppTheme.defaultPresetId
        previewColor = AppTheme.defaultColor
        previewHex = AppTheme.defaultHex
        AppTheme.resetToDefault()
    }
}

extension ThemeColorSettingsViewController: UIColorPickerViewControllerDelegate {
    func colorPickerViewControllerDidSelectColor(_ viewController: UIColorPickerViewController) {
        selectedPresetId = AppTheme.customPresetId
        previewColor = viewController.selectedColor
        previewHex = AppTheme.hexString(from: viewController.selectedColor)
        refreshSelectionUI()
    }

    func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
        selectedPresetId = AppTheme.customPresetId
        previewColor = viewController.selectedColor
        previewHex = AppTheme.hexString(from: viewController.selectedColor)
        refreshSelectionUI()
    }
}

// MARK: - 单个色卡项视图

private final class ThemeSwatchItemView: UIControl {
    var onTap: (() -> Void)?

    private let ringView = UIView()
    private let dotView = UIView()
    private let checkView = UIImageView()
    private let nameLabel = UILabel()
    private let preset: AppThemeColorPreset

    init(preset: AppThemeColorPreset) {
        self.preset = preset
        super.init(frame: .zero)

        ringView.layer.cornerRadius = 24
        ringView.layer.borderWidth = 2
        ringView.layer.borderColor = UIColor.clear.cgColor
        ringView.isUserInteractionEnabled = false
        ringView.translatesAutoresizingMaskIntoConstraints = false

        dotView.backgroundColor = preset.color
        dotView.layer.cornerRadius = 19
        dotView.isUserInteractionEnabled = false
        dotView.translatesAutoresizingMaskIntoConstraints = false

        checkView.image = UIImage(
            systemName: "checkmark",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
        )
        checkView.tintColor = .white
        checkView.isHidden = true
        checkView.translatesAutoresizingMaskIntoConstraints = false

        nameLabel.text = preset.name
        nameLabel.font = .systemFont(ofSize: 12, weight: .regular)
        nameLabel.textColor = .secondaryLabel
        nameLabel.textAlignment = .center
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(ringView)
        ringView.addSubview(dotView)
        dotView.addSubview(checkView)
        addSubview(nameLabel)

        NSLayoutConstraint.activate([
            ringView.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            ringView.centerXAnchor.constraint(equalTo: centerXAnchor),
            ringView.widthAnchor.constraint(equalToConstant: 48),
            ringView.heightAnchor.constraint(equalToConstant: 48),

            dotView.centerXAnchor.constraint(equalTo: ringView.centerXAnchor),
            dotView.centerYAnchor.constraint(equalTo: ringView.centerYAnchor),
            dotView.widthAnchor.constraint(equalToConstant: 38),
            dotView.heightAnchor.constraint(equalToConstant: 38),

            checkView.centerXAnchor.constraint(equalTo: dotView.centerXAnchor),
            checkView.centerYAnchor.constraint(equalTo: dotView.centerYAnchor),

            nameLabel.topAnchor.constraint(equalTo: ringView.bottomAnchor, constant: 6),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            nameLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2),
        ])

        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setSelected(_ selected: Bool) {
        ringView.layer.borderColor = selected ? preset.color.cgColor : UIColor.clear.cgColor
        checkView.isHidden = !selected
        nameLabel.textColor = selected ? .label : .secondaryLabel
        nameLabel.font = .systemFont(ofSize: 12, weight: selected ? .semibold : .regular)
    }

    @objc private func handleTap() {
        onTap?()
    }
}

// MARK: - 预览卡片迷你分时曲线

private final class ThemePreviewSparklineView: UIView {
    var lineColor: UIColor = AppTheme.primaryColor {
        didSet { setNeedsDisplay() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let samples: [CGFloat] = [0.42, 0.36, 0.48, 0.55, 0.50, 0.62, 0.58, 0.72, 0.68, 0.80, 0.76, 0.88]
        guard samples.count > 1, rect.width > 4, rect.height > 4 else { return }

        let linePath = UIBezierPath()
        let fillPath = UIBezierPath()
        let padY: CGFloat = 5
        let usableH = rect.height - padY * 2

        for (i, val) in samples.enumerated() {
            let x = CGFloat(i) / CGFloat(samples.count - 1) * rect.width
            let y = rect.height - padY - val * usableH
            if i == 0 {
                linePath.move(to: CGPoint(x: x, y: y))
                fillPath.move(to: CGPoint(x: x, y: rect.height))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            } else {
                linePath.addLine(to: CGPoint(x: x, y: y))
                fillPath.addLine(to: CGPoint(x: x, y: y))
            }
        }
        fillPath.addLine(to: CGPoint(x: rect.width, y: rect.height))
        fillPath.close()

        lineColor.withAlphaComponent(0.14).setFill()
        fillPath.fill()

        lineColor.setStroke()
        linePath.lineWidth = 2.0
        linePath.lineJoinStyle = .round
        linePath.lineCapStyle = .round
        linePath.stroke()
    }
}
