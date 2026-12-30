//
//  SkinCenterViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/13.
//

import PhotosUI
import UIKit

/// 皮肤中心页面控制器（设置 → 皮肤中心）
/// 支持为「我的」页面顶部区域更换：
/// - 纯色（7 款低饱和精选色 + 系统调色盘任意取色）
/// - 治愈渐变（6 款双色/三色渐变）
/// - 精选壁纸（6 款内置程序化高清氛围壁纸）
/// - 自定义相册图片（支持顶部暗度遮罩调节与轻度毛玻璃虚化）
/// 全面适配浅色与深色模式
final class SkinCenterViewController: UIViewController {
    // MARK: - 状态

    private var draftSkin: MineHeaderSkin = MineHeaderSkinManager.shared.currentSkin()
    private var draftCustomPhoto: UIImage? = MineHeaderSkinManager.shared.loadCustomPhoto()

    // MARK: - 主容器

    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    // MARK: - 顶部实时预览区

    private let previewCardView = UIView()
    private let previewBackdropView = MineHeaderSkinBackdropView()
    private let previewSheetCapView = UIView()
    private let previewSkinNameLabel = UILabel()

    // MARK: - 分段切换与三块面板

    private let segmentedControl = ZXCapsuleTabBar(items: ["纯色 / 渐变", "精选壁纸", "自定义图片"])
    private let colorTabContainer = UIView()
    private let wallpaperTabContainer = UIView()
    private let photoTabContainer = UIView()

    private var swatchItems: [(id: String, view: SkinSwatchItemView)] = []
    private var customColorSwatchView: SkinSwatchItemView?
    private var wallpaperCards: [(id: String, view: SkinWallpaperCardView)] = []

    // MARK: - 自定义图片控件

    private let photoPanelCard = UIView()
    private let pickPhotoButton = UIButton(type: .system)
    private let photoStatusLabel = UILabel()
    private let scrimValueLabel = UILabel()
    private let scrimSlider = UISlider()
    private let blurSwitch = UISwitch()

    // MARK: - 底部应用栏

    private let bottomBarView = UIView()
    private let bottomBarSeparator = UIView()
    private let applyButton = UIButton(type: .system)

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupBottomBar()
        setupScrollLayout()
        setupPreviewCard()
        setupSegmentedControl()
        setupColorTab()
        setupWallpaperTab()
        setupPhotoTab()

        syncInitialSegment()
        refreshAllUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            previewCardView.layer.borderColor = UIColor.separator.withAlphaComponent(0.35).cgColor
            pickPhotoButton.layer.borderColor = AppTheme.primaryColor.withAlphaComponent(0.55).cgColor
        }
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        let resetButton = UIButton(type: .system)
        resetButton.setTitle("恢复默认", for: .normal)
        resetButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        resetButton.tintColor = AppTheme.primaryColor
        resetButton.addTarget(self, action: #selector(resetToDefaultTapped), for: .touchUpInside)

        setupCustomNavigationBar(
            title: "皮肤中心",
            rightCustomView: resetButton
        )
    }

    // MARK: - 底部操作栏

    private func setupBottomBar() {
        bottomBarView.backgroundColor = SettingsStyle.pageBackgroundColor
        bottomBarView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bottomBarView)

        bottomBarSeparator.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        bottomBarSeparator.translatesAutoresizingMaskIntoConstraints = false
        bottomBarView.addSubview(bottomBarSeparator)

        applyButton.setTitle("应用到「我的」", for: .normal)
        applyButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        applyButton.setTitleColor(.white, for: .normal)
        applyButton.backgroundColor = AppTheme.primaryColor
        applyButton.layer.cornerRadius = 13
        applyButton.translatesAutoresizingMaskIntoConstraints = false
        applyButton.addTarget(self, action: #selector(applyButtonTapped), for: .touchUpInside)
        bottomBarView.addSubview(applyButton)

        NSLayoutConstraint.activate([
            bottomBarView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBarView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBarView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            bottomBarSeparator.topAnchor.constraint(equalTo: bottomBarView.topAnchor),
            bottomBarSeparator.leadingAnchor.constraint(equalTo: bottomBarView.leadingAnchor),
            bottomBarSeparator.trailingAnchor.constraint(equalTo: bottomBarView.trailingAnchor),
            bottomBarSeparator.heightAnchor.constraint(equalToConstant: 0.5),

            applyButton.topAnchor.constraint(equalTo: bottomBarView.topAnchor, constant: 12),
            applyButton.leadingAnchor.constraint(equalTo: bottomBarView.leadingAnchor, constant: 16),
            applyButton.trailingAnchor.constraint(equalTo: bottomBarView.trailingAnchor, constant: -16),
            applyButton.heightAnchor.constraint(equalToConstant: 46),
            applyButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
    }

    // MARK: - 主滚动容器

    private func setupScrollLayout() {
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStackView.axis = .vertical
        contentStackView.spacing = 16
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomBarView.topAnchor),

            contentStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 14),
            contentStackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            contentStackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
            contentStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -24),
        ])
    }

    // MARK: - 1. 顶部实时预览卡片（缩略版「我的」头部）

    private func setupPreviewCard() {
        previewCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        previewCardView.layer.cornerRadius = 20
        previewCardView.layer.borderWidth = 0.5
        previewCardView.layer.borderColor = UIColor.separator.withAlphaComponent(0.35).cgColor
        previewCardView.clipsToBounds = true
        previewCardView.translatesAutoresizingMaskIntoConstraints = false

        let headerArea = UIView()
        headerArea.clipsToBounds = true
        headerArea.translatesAutoresizingMaskIntoConstraints = false
        previewCardView.addSubview(headerArea)

        previewBackdropView.translatesAutoresizingMaskIntoConstraints = false
        headerArea.addSubview(previewBackdropView)

        // 右上角铃铛 + 设置预览图标
        let bellIcon = UIImageView(
            image: UIImage(systemName: "bell", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium))
        )
        bellIcon.tintColor = .white
        bellIcon.translatesAutoresizingMaskIntoConstraints = false

        let bellDot = UIView()
        bellDot.backgroundColor = .systemRed
        bellDot.layer.cornerRadius = 3
        bellDot.translatesAutoresizingMaskIntoConstraints = false
        bellIcon.addSubview(bellDot)

        let gearIcon = UIImageView(
            image: UIImage(systemName: "gearshape", withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium))
        )
        gearIcon.tintColor = .white
        gearIcon.translatesAutoresizingMaskIntoConstraints = false

        // 新版「我的」悬浮磨砂个人资料卡片预览（头像 + 昵称/手机号 + 「资料 >」胶囊）
        let profileCard = UIView()
        profileCard.layer.cornerRadius = 16
        profileCard.layer.cornerCurve = .continuous
        profileCard.clipsToBounds = true
        profileCard.layer.borderWidth = 0.8
        profileCard.layer.borderColor = UIColor.white.withAlphaComponent(0.45).cgColor
        profileCard.translatesAutoresizingMaskIntoConstraints = false

        let profileBlur = UIVisualEffectView(effect: UIBlurEffect(style: .systemChromeMaterial))
        profileBlur.contentView.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: 0.11, green: 0.12, blue: 0.16, alpha: 0.62)
                : UIColor.white.withAlphaComponent(0.74)
        }
        profileBlur.translatesAutoresizingMaskIntoConstraints = false
        profileCard.addSubview(profileBlur)
        NSLayoutConstraint.activate([
            profileBlur.topAnchor.constraint(equalTo: profileCard.topAnchor),
            profileBlur.leadingAnchor.constraint(equalTo: profileCard.leadingAnchor),
            profileBlur.trailingAnchor.constraint(equalTo: profileCard.trailingAnchor),
            profileBlur.bottomAnchor.constraint(equalTo: profileCard.bottomAnchor),
        ])

        let session = AuthSessionManager.shared
        let avatarView = UIImageView(image: session.avatarImage ?? AuthSessionManager.defaultAvatarImage)
        avatarView.contentMode = .scaleAspectFill
        avatarView.layer.cornerRadius = 21
        avatarView.clipsToBounds = true
        avatarView.translatesAutoresizingMaskIntoConstraints = false

        let nameLabel = UILabel()
        nameLabel.text = session.displayNickname
        nameLabel.font = .systemFont(ofSize: 15.5, weight: .bold)
        nameLabel.textColor = .label

        let phoneLabel = UILabel()
        let masked = session.maskedPhoneNumber
        phoneLabel.text = masked.isEmpty ? "知行 · 个人工作台" : masked
        phoneLabel.font = .systemFont(ofSize: 11.5)
        phoneLabel.textColor = .secondaryLabel

        let textStack = UIStackView(arrangedSubviews: [nameLabel, phoneLabel])
        textStack.axis = .vertical
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        let pillView = UIView()
        pillView.backgroundColor = UIColor.label.withAlphaComponent(0.06)
        pillView.layer.cornerRadius = 11
        pillView.translatesAutoresizingMaskIntoConstraints = false

        let pillLbl = UILabel()
        pillLbl.text = "资料"
        pillLbl.font = .systemFont(ofSize: 11, weight: .medium)
        pillLbl.textColor = .secondaryLabel
        pillLbl.translatesAutoresizingMaskIntoConstraints = false

        let arrowIcon = UIImageView(
            image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 10.5, weight: .semibold))
        )
        arrowIcon.tintColor = .tertiaryLabel
        arrowIcon.translatesAutoresizingMaskIntoConstraints = false

        pillView.addSubview(pillLbl)
        pillView.addSubview(arrowIcon)
        NSLayoutConstraint.activate([
            pillView.heightAnchor.constraint(equalToConstant: 22),
            pillLbl.leadingAnchor.constraint(equalTo: pillView.leadingAnchor, constant: 8),
            pillLbl.centerYAnchor.constraint(equalTo: pillView.centerYAnchor),
            arrowIcon.leadingAnchor.constraint(equalTo: pillLbl.trailingAnchor, constant: 3),
            arrowIcon.trailingAnchor.constraint(equalTo: pillView.trailingAnchor, constant: -7),
            arrowIcon.centerYAnchor.constraint(equalTo: pillView.centerYAnchor),
        ])

        profileCard.addSubview(avatarView)
        profileCard.addSubview(textStack)
        profileCard.addSubview(pillView)
        NSLayoutConstraint.activate([
            avatarView.leadingAnchor.constraint(equalTo: profileCard.leadingAnchor, constant: 12),
            avatarView.topAnchor.constraint(equalTo: profileCard.topAnchor, constant: 10),
            avatarView.bottomAnchor.constraint(equalTo: profileCard.bottomAnchor, constant: -10),
            avatarView.widthAnchor.constraint(equalToConstant: 42),
            avatarView.heightAnchor.constraint(equalToConstant: 42),

            textStack.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 10),
            textStack.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),
            textStack.trailingAnchor.constraint(lessThanOrEqualTo: pillView.leadingAnchor, constant: -8),

            pillView.trailingAnchor.constraint(equalTo: profileCard.trailingAnchor, constant: -12),
            pillView.centerYAnchor.constraint(equalTo: avatarView.centerYAnchor),
        ])

        headerArea.addSubview(bellIcon)
        headerArea.addSubview(gearIcon)
        headerArea.addSubview(profileCard)

        // 下方圆角衔接边 + 预览说明行
        previewSheetCapView.backgroundColor = SettingsStyle.cardBackgroundColor
        previewSheetCapView.layer.cornerRadius = 18
        previewSheetCapView.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        previewSheetCapView.translatesAutoresizingMaskIntoConstraints = false
        previewCardView.addSubview(previewSheetCapView)

        let previewTagLabel = UILabel()
        previewTagLabel.text = "实时预览"
        previewTagLabel.font = .systemFont(ofSize: 12, weight: .medium)
        previewTagLabel.textColor = .secondaryLabel
        previewTagLabel.translatesAutoresizingMaskIntoConstraints = false

        previewSkinNameLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        previewSkinNameLabel.textColor = .label
        previewSkinNameLabel.textAlignment = .right
        previewSkinNameLabel.translatesAutoresizingMaskIntoConstraints = false

        previewSheetCapView.addSubview(previewTagLabel)
        previewSheetCapView.addSubview(previewSkinNameLabel)

        NSLayoutConstraint.activate([
            headerArea.topAnchor.constraint(equalTo: previewCardView.topAnchor),
            headerArea.leadingAnchor.constraint(equalTo: previewCardView.leadingAnchor),
            headerArea.trailingAnchor.constraint(equalTo: previewCardView.trailingAnchor),

            previewBackdropView.topAnchor.constraint(equalTo: headerArea.topAnchor),
            previewBackdropView.leadingAnchor.constraint(equalTo: headerArea.leadingAnchor),
            previewBackdropView.trailingAnchor.constraint(equalTo: headerArea.trailingAnchor),
            previewBackdropView.bottomAnchor.constraint(equalTo: headerArea.bottomAnchor),

            gearIcon.topAnchor.constraint(equalTo: headerArea.topAnchor, constant: 14),
            gearIcon.trailingAnchor.constraint(equalTo: headerArea.trailingAnchor, constant: -16),
            gearIcon.widthAnchor.constraint(equalToConstant: 20),
            gearIcon.heightAnchor.constraint(equalToConstant: 20),

            bellIcon.centerYAnchor.constraint(equalTo: gearIcon.centerYAnchor),
            bellIcon.trailingAnchor.constraint(equalTo: gearIcon.leadingAnchor, constant: -14),
            bellIcon.widthAnchor.constraint(equalToConstant: 20),
            bellIcon.heightAnchor.constraint(equalToConstant: 20),

            bellDot.topAnchor.constraint(equalTo: bellIcon.topAnchor, constant: 0),
            bellDot.trailingAnchor.constraint(equalTo: bellIcon.trailingAnchor, constant: 1),
            bellDot.widthAnchor.constraint(equalToConstant: 6),
            bellDot.heightAnchor.constraint(equalToConstant: 6),

            profileCard.topAnchor.constraint(equalTo: gearIcon.bottomAnchor, constant: 10),
            profileCard.leadingAnchor.constraint(equalTo: headerArea.leadingAnchor, constant: 14),
            profileCard.trailingAnchor.constraint(equalTo: headerArea.trailingAnchor, constant: -14),
            profileCard.bottomAnchor.constraint(equalTo: headerArea.bottomAnchor, constant: -26),

            previewSheetCapView.topAnchor.constraint(equalTo: headerArea.bottomAnchor, constant: -16),
            previewSheetCapView.leadingAnchor.constraint(equalTo: previewCardView.leadingAnchor),
            previewSheetCapView.trailingAnchor.constraint(equalTo: previewCardView.trailingAnchor),
            previewSheetCapView.bottomAnchor.constraint(equalTo: previewCardView.bottomAnchor),

            previewTagLabel.topAnchor.constraint(equalTo: previewSheetCapView.topAnchor, constant: 10),
            previewTagLabel.leadingAnchor.constraint(equalTo: previewSheetCapView.leadingAnchor, constant: 16),
            previewTagLabel.bottomAnchor.constraint(equalTo: previewSheetCapView.bottomAnchor, constant: -10),

            previewSkinNameLabel.centerYAnchor.constraint(equalTo: previewTagLabel.centerYAnchor),
            previewSkinNameLabel.trailingAnchor.constraint(equalTo: previewSheetCapView.trailingAnchor, constant: -16),
            previewSkinNameLabel.leadingAnchor.constraint(greaterThanOrEqualTo: previewTagLabel.trailingAnchor, constant: 12),
        ])

        contentStackView.addArrangedSubview(previewCardView)
    }

    // MARK: - 2. 分段选择器

    private func setupSegmentedControl() {
        segmentedControl.selectedSegmentIndex = 0
        segmentedControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        contentStackView.addArrangedSubview(segmentedControl)
    }

    // MARK: - 3. 纯色 / 渐变面板

    private func setupColorTab() {
        colorTabContainer.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        colorTabContainer.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: colorTabContainer.topAnchor),
            stack.leadingAnchor.constraint(equalTo: colorTabContainer.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: colorTabContainer.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: colorTabContainer.bottomAnchor),
        ])

        // 卡片 1：经典纯色（7 精选 + 1 自定义取色器）
        var solidViews: [UIView] = []
        for skin in MineHeaderSkinCatalog.solidSkins {
            let itemView = SkinSwatchItemView(
                title: skin.name,
                colors: skin.hexColors.map { MineHeaderSkinManager.color(fromHex: $0) }
            )
            itemView.onTap = { [weak self] in
                self?.selectSkin(skin)
            }
            swatchItems.append((skin.id, itemView))
            solidViews.append(itemView)
        }

        let pickerView = SkinSwatchItemView(
            title: "自定义色",
            colors: [.systemPink, .systemOrange, .systemGreen, .systemBlue, .systemPurple],
            isColorPicker: true
        )
        pickerView.onTap = { [weak self] in
            self?.presentSystemColorPicker()
        }
        customColorSwatchView = pickerView
        swatchItems.append(("solid_custom", pickerView))
        solidViews.append(pickerView)

        stack.addArrangedSubview(makeGridCard(title: "经典纯色", subtitle: "支持自定义调色盘", itemViews: solidViews, columns: 4))

        // 卡片 2：治愈渐变
        var gradViews: [UIView] = []
        for skin in MineHeaderSkinCatalog.gradientSkins {
            let itemView = SkinSwatchItemView(
                title: skin.name,
                colors: skin.hexColors.map { MineHeaderSkinManager.color(fromHex: $0) }
            )
            itemView.onTap = { [weak self] in
                self?.selectSkin(skin)
            }
            swatchItems.append((skin.id, itemView))
            gradViews.append(itemView)
        }
        stack.addArrangedSubview(makeGridCard(title: "治愈渐变", subtitle: nil, itemViews: gradViews, columns: 4))

        contentStackView.addArrangedSubview(colorTabContainer)
    }

    // MARK: - 4. 精选壁纸面板

    private func setupWallpaperTab() {
        wallpaperTabContainer.translatesAutoresizingMaskIntoConstraints = false

        let card = UIView()
        card.backgroundColor = SettingsStyle.cardBackgroundColor
        card.layer.cornerRadius = 18
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false
        wallpaperTabContainer.addSubview(card)

        let titleLabel = UILabel()
        titleLabel.text = "精选氛围壁纸"
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(titleLabel)

        let gridStack = UIStackView()
        gridStack.axis = .vertical
        gridStack.spacing = 12
        gridStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(gridStack)

        let skins = MineHeaderSkinCatalog.wallpaperSkins
        var idx = 0
        while idx < skins.count {
            let row = UIStackView()
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 12
            row.heightAnchor.constraint(equalToConstant: 96).isActive = true

            for offset in 0 ..< 2 {
                if idx + offset < skins.count {
                    let skin = skins[idx + offset]
                    let wallCard = SkinWallpaperCardView(
                        title: skin.name,
                        image: MineHeaderSkinCatalog.renderWallpaper(id: skin.wallpaperId ?? "mountain", size: CGSize(width: 300, height: 170))
                    )
                    wallCard.onTap = { [weak self] in
                        self?.selectSkin(skin)
                    }
                    wallpaperCards.append((skin.id, wallCard))
                    row.addArrangedSubview(wallCard)
                } else {
                    row.addArrangedSubview(UIView())
                }
            }
            gridStack.addArrangedSubview(row)
            idx += 2
        }

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: wallpaperTabContainer.topAnchor),
            card.leadingAnchor.constraint(equalTo: wallpaperTabContainer.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: wallpaperTabContainer.trailingAnchor),
            card.bottomAnchor.constraint(equalTo: wallpaperTabContainer.bottomAnchor),

            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),

            gridStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 14),
            gridStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            gridStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            gridStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])

        contentStackView.addArrangedSubview(wallpaperTabContainer)
    }

    // MARK: - 5. 自定义相册图片面板

    private func setupPhotoTab() {
        photoTabContainer.translatesAutoresizingMaskIntoConstraints = false

        photoPanelCard.backgroundColor = SettingsStyle.cardBackgroundColor
        photoPanelCard.layer.cornerRadius = 18
        photoPanelCard.clipsToBounds = true
        photoPanelCard.translatesAutoresizingMaskIntoConstraints = false
        photoTabContainer.addSubview(photoPanelCard)

        pickPhotoButton.setTitle("  从手机相册选择图片", for: .normal)
        pickPhotoButton.setImage(
            UIImage(systemName: "photo.on.rectangle.angled", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)),
            for: .normal
        )
        pickPhotoButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        pickPhotoButton.tintColor = AppTheme.primaryColor
        pickPhotoButton.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.10)
        pickPhotoButton.layer.cornerRadius = 13
        pickPhotoButton.layer.borderWidth = 1
        pickPhotoButton.layer.borderColor = AppTheme.primaryColor.withAlphaComponent(0.55).cgColor
        pickPhotoButton.translatesAutoresizingMaskIntoConstraints = false
        pickPhotoButton.addTarget(self, action: #selector(pickPhotoTapped), for: .touchUpInside)
        photoPanelCard.addSubview(pickPhotoButton)

        photoStatusLabel.font = .systemFont(ofSize: 12)
        photoStatusLabel.textColor = .secondaryLabel
        photoStatusLabel.numberOfLines = 0
        photoStatusLabel.translatesAutoresizingMaskIntoConstraints = false
        photoPanelCard.addSubview(photoStatusLabel)

        let sep1 = makeSeparator()
        photoPanelCard.addSubview(sep1)

        // 暗度遮罩调节
        let scrimTitle = UILabel()
        scrimTitle.text = "顶部暗度遮罩"
        scrimTitle.font = .systemFont(ofSize: 14, weight: .medium)
        scrimTitle.textColor = .label
        scrimTitle.translatesAutoresizingMaskIntoConstraints = false

        scrimValueLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        scrimValueLabel.textColor = .secondaryLabel
        scrimValueLabel.translatesAutoresizingMaskIntoConstraints = false

        scrimSlider.minimumValue = 0
        scrimSlider.maximumValue = 0.60
        scrimSlider.minimumTrackTintColor = AppTheme.primaryColor
        scrimSlider.translatesAutoresizingMaskIntoConstraints = false
        scrimSlider.addTarget(self, action: #selector(scrimSliderChanged), for: .valueChanged)

        photoPanelCard.addSubview(scrimTitle)
        photoPanelCard.addSubview(scrimValueLabel)
        photoPanelCard.addSubview(scrimSlider)

        let sep2 = makeSeparator()
        photoPanelCard.addSubview(sep2)

        // 轻度毛玻璃虚化
        let blurTitle = UILabel()
        blurTitle.text = "轻度毛玻璃虚化"
        blurTitle.font = .systemFont(ofSize: 14, weight: .medium)
        blurTitle.textColor = .label
        blurTitle.translatesAutoresizingMaskIntoConstraints = false

        let blurSub = UILabel()
        blurSub.text = "柔和背景细节，让头像与昵称更突出"
        blurSub.font = .systemFont(ofSize: 11.5)
        blurSub.textColor = .secondaryLabel
        blurSub.translatesAutoresizingMaskIntoConstraints = false

        blurSwitch.onTintColor = AppTheme.primaryColor
        blurSwitch.translatesAutoresizingMaskIntoConstraints = false
        blurSwitch.addTarget(self, action: #selector(blurSwitchChanged), for: .valueChanged)

        photoPanelCard.addSubview(blurTitle)
        photoPanelCard.addSubview(blurSub)
        photoPanelCard.addSubview(blurSwitch)

        NSLayoutConstraint.activate([
            photoPanelCard.topAnchor.constraint(equalTo: photoTabContainer.topAnchor),
            photoPanelCard.leadingAnchor.constraint(equalTo: photoTabContainer.leadingAnchor),
            photoPanelCard.trailingAnchor.constraint(equalTo: photoTabContainer.trailingAnchor),
            photoPanelCard.bottomAnchor.constraint(equalTo: photoTabContainer.bottomAnchor),

            pickPhotoButton.topAnchor.constraint(equalTo: photoPanelCard.topAnchor, constant: 16),
            pickPhotoButton.leadingAnchor.constraint(equalTo: photoPanelCard.leadingAnchor, constant: 16),
            pickPhotoButton.trailingAnchor.constraint(equalTo: photoPanelCard.trailingAnchor, constant: -16),
            pickPhotoButton.heightAnchor.constraint(equalToConstant: 50),

            photoStatusLabel.topAnchor.constraint(equalTo: pickPhotoButton.bottomAnchor, constant: 10),
            photoStatusLabel.leadingAnchor.constraint(equalTo: photoPanelCard.leadingAnchor, constant: 16),
            photoStatusLabel.trailingAnchor.constraint(equalTo: photoPanelCard.trailingAnchor, constant: -16),

            sep1.topAnchor.constraint(equalTo: photoStatusLabel.bottomAnchor, constant: 14),
            sep1.leadingAnchor.constraint(equalTo: photoPanelCard.leadingAnchor, constant: 16),
            sep1.trailingAnchor.constraint(equalTo: photoPanelCard.trailingAnchor, constant: -16),
            sep1.heightAnchor.constraint(equalToConstant: 0.5),

            scrimTitle.topAnchor.constraint(equalTo: sep1.bottomAnchor, constant: 14),
            scrimTitle.leadingAnchor.constraint(equalTo: photoPanelCard.leadingAnchor, constant: 16),

            scrimValueLabel.centerYAnchor.constraint(equalTo: scrimTitle.centerYAnchor),
            scrimValueLabel.trailingAnchor.constraint(equalTo: photoPanelCard.trailingAnchor, constant: -16),

            scrimSlider.topAnchor.constraint(equalTo: scrimTitle.bottomAnchor, constant: 8),
            scrimSlider.leadingAnchor.constraint(equalTo: photoPanelCard.leadingAnchor, constant: 16),
            scrimSlider.trailingAnchor.constraint(equalTo: photoPanelCard.trailingAnchor, constant: -16),

            sep2.topAnchor.constraint(equalTo: scrimSlider.bottomAnchor, constant: 14),
            sep2.leadingAnchor.constraint(equalTo: photoPanelCard.leadingAnchor, constant: 16),
            sep2.trailingAnchor.constraint(equalTo: photoPanelCard.trailingAnchor, constant: -16),
            sep2.heightAnchor.constraint(equalToConstant: 0.5),

            blurTitle.topAnchor.constraint(equalTo: sep2.bottomAnchor, constant: 14),
            blurTitle.leadingAnchor.constraint(equalTo: photoPanelCard.leadingAnchor, constant: 16),
            blurTitle.trailingAnchor.constraint(lessThanOrEqualTo: blurSwitch.leadingAnchor, constant: -12),

            blurSub.topAnchor.constraint(equalTo: blurTitle.bottomAnchor, constant: 3),
            blurSub.leadingAnchor.constraint(equalTo: blurTitle.leadingAnchor),
            blurSub.trailingAnchor.constraint(lessThanOrEqualTo: blurSwitch.leadingAnchor, constant: -12),
            blurSub.bottomAnchor.constraint(equalTo: photoPanelCard.bottomAnchor, constant: -16),

            blurSwitch.centerYAnchor.constraint(equalTo: blurTitle.bottomAnchor),
            blurSwitch.trailingAnchor.constraint(equalTo: photoPanelCard.trailingAnchor, constant: -16),
        ])

        contentStackView.addArrangedSubview(photoTabContainer)
    }

    // MARK: - 辅助组件构建

    private func makeGridCard(title: String, subtitle: String?, itemViews: [UIView], columns: Int) -> UIView {
        let card = UIView()
        card.backgroundColor = SettingsStyle.cardBackgroundColor
        card.layer.cornerRadius = 18
        card.clipsToBounds = true
        card.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(titleLabel)

        if let subtitle {
            let subLabel = UILabel()
            subLabel.text = subtitle
            subLabel.font = .systemFont(ofSize: 12)
            subLabel.textColor = .secondaryLabel
            subLabel.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(subLabel)
            NSLayoutConstraint.activate([
                subLabel.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
                subLabel.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            ])
        }

        let gridStack = UIStackView()
        gridStack.axis = .vertical
        gridStack.spacing = 14
        gridStack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(gridStack)

        var index = 0
        while index < itemViews.count {
            let end = min(index + columns, itemViews.count)
            var rowItems = Array(itemViews[index ..< end])
            while rowItems.count < columns {
                rowItems.append(UIView())
            }
            let rowStack = UIStackView(arrangedSubviews: rowItems)
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 8
            gridStack.addArrangedSubview(rowStack)
            index = end
        }

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            titleLabel.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),

            gridStack.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 14),
            gridStack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            gridStack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            gridStack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
        ])

        return card
    }

    private func makeSeparator() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }

    // MARK: - 状态刷新

    private func syncInitialSegment() {
        switch draftSkin.kind {
        case .solid, .gradient:
            segmentedControl.selectedSegmentIndex = 0
        case .wallpaper:
            segmentedControl.selectedSegmentIndex = 1
        case .customPhoto:
            segmentedControl.selectedSegmentIndex = 2
        }
        updateVisibleTab()
    }

    private func updateVisibleTab() {
        let idx = segmentedControl.selectedSegmentIndex
        colorTabContainer.isHidden = idx != 0
        wallpaperTabContainer.isHidden = idx != 1
        photoTabContainer.isHidden = idx != 2
    }

    private func refreshAllUI() {
        previewBackdropView.apply(skin: draftSkin, overridePhoto: draftCustomPhoto)

        let prefix: String
        switch draftSkin.kind {
        case .solid: prefix = draftSkin.id == MineHeaderSkin.default.id ? "默认 · " : "纯色 · "
        case .gradient: prefix = "渐变 · "
        case .wallpaper: prefix = "壁纸 · "
        case .customPhoto: prefix = "自定义 · "
        }
        previewSkinNameLabel.text = "\(prefix)\(draftSkin.name)"

        for item in swatchItems {
            item.view.setSelected(item.id == draftSkin.id)
        }
        for item in wallpaperCards {
            item.view.setSelected(item.id == draftSkin.id)
        }

        if draftSkin.id == "solid_custom", let hex = draftSkin.hexColors.first {
            customColorSwatchView?.updateSolidPreviewColor(MineHeaderSkinManager.color(fromHex: hex))
        }

        let scrimPercent = Int(round(draftSkin.scrimAlpha * 100))
        scrimSlider.value = Float(draftSkin.scrimAlpha)
        scrimValueLabel.text = "\(scrimPercent)%"
        blurSwitch.isOn = draftSkin.isBlurred

        if draftCustomPhoto != nil {
            photoStatusLabel.text = "已选择自定义图片，可在上方实时预览，调节遮罩与虚化后点击底部应用。"
        } else {
            photoStatusLabel.text = "支持从手机相册任意挑选照片作为「我的」顶部背景，建议配合暗度遮罩保证白色文字清晰。"
        }
    }

    // MARK: - 交互事件

    @objc private func segmentChanged() {
        updateVisibleTab()
        if segmentedControl.selectedSegmentIndex == 2, draftCustomPhoto != nil, draftSkin.kind != .customPhoto {
            draftSkin = MineHeaderSkin(
                id: "custom_photo",
                name: "相册图片",
                kind: .customPhoto,
                hexColors: [],
                wallpaperId: nil,
                scrimAlpha: Double(max(scrimSlider.value, 0.22)),
                isBlurred: blurSwitch.isOn
            )
            refreshAllUI()
        }
    }

    private func selectSkin(_ skin: MineHeaderSkin) {
        draftSkin = skin
        UISelectionFeedbackGenerator().selectionChanged()
        refreshAllUI()
    }

    private func presentSystemColorPicker() {
        let picker = UIColorPickerViewController()
        picker.title = "自定义顶部颜色"
        picker.supportsAlpha = false
        if let hex = draftSkin.hexColors.first {
            picker.selectedColor = MineHeaderSkinManager.color(fromHex: hex)
        } else {
            picker.selectedColor = AppTheme.primaryColor
        }
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func pickPhotoTapped() {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func scrimSliderChanged() {
        draftSkin.scrimAlpha = Double(scrimSlider.value)
        refreshAllUI()
    }

    @objc private func blurSwitchChanged() {
        draftSkin.isBlurred = blurSwitch.isOn
        refreshAllUI()
    }

    @objc private func resetToDefaultTapped() {
        draftSkin = .default
        MineHeaderSkinManager.shared.resetToDefault()
        segmentedControl.selectedSegmentIndex = 0
        updateVisibleTab()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        refreshAllUI()
        showAppliedFeedback(text: "已恢复默认皮肤")
    }

    @objc private func applyButtonTapped() {
        if draftSkin.kind == .customPhoto {
            guard let photo = draftCustomPhoto else {
                let alert = UIAlertController(title: "请先选择图片", message: "请先从手机相册选择一张图片后再应用。", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "去选择", style: .default) { [weak self] _ in
                    self?.pickPhotoTapped()
                })
                alert.addAction(UIAlertAction(title: "取消", style: .cancel))
                present(alert, animated: true)
                return
            }
            MineHeaderSkinManager.shared.saveCustomPhoto(photo)
        }

        MineHeaderSkinManager.shared.applySkin(draftSkin)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        showAppliedFeedback(text: "✓ 已应用到「我的」")
    }

    private func showAppliedFeedback(text: String) {
        applyButton.setTitle(text, for: .normal)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { [weak self] in
            self?.applyButton.setTitle("应用到「我的」", for: .normal)
        }
    }
}

// MARK: - UIColorPickerViewControllerDelegate

extension SkinCenterViewController: UIColorPickerViewControllerDelegate {
    func colorPickerViewControllerDidSelectColor(_ viewController: UIColorPickerViewController) {
        applyPickedColor(viewController.selectedColor)
    }

    func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
        applyPickedColor(viewController.selectedColor)
    }

    private func applyPickedColor(_ color: UIColor) {
        let hex = MineHeaderSkinManager.hexString(from: color)
        draftSkin = MineHeaderSkin(
            id: "solid_custom",
            name: "自定义纯色",
            kind: .solid,
            hexColors: [hex],
            wallpaperId: nil,
            scrimAlpha: 0,
            isBlurred: false
        )
        refreshAllUI()
    }
}

// MARK: - PHPickerViewControllerDelegate

extension SkinCenterViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let provider = results.first?.itemProvider,
              provider.canLoadObject(ofClass: UIImage.self)
        else {
            return
        }

        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            guard let self, let image = object as? UIImage else { return }
            DispatchQueue.main.async {
                self.draftCustomPhoto = image
                self.draftSkin = MineHeaderSkin(
                    id: "custom_photo",
                    name: "相册图片",
                    kind: .customPhoto,
                    hexColors: [],
                    wallpaperId: nil,
                    scrimAlpha: max(Double(self.scrimSlider.value), 0.22),
                    isBlurred: self.blurSwitch.isOn
                )
                self.refreshAllUI()
            }
        }
    }
}

// MARK: - 色块单元格视图

private final class SkinSwatchItemView: UIControl {
    var onTap: (() -> Void)?

    private let swatchContainer = UIView()
    private let gradientLayer = CAGradientLayer()
    private let checkIcon = UIImageView()
    private let pickerIcon = UIImageView()
    private let titleLabel = UILabel()
    private let isColorPicker: Bool

    init(title: String, colors: [UIColor], isColorPicker: Bool = false) {
        self.isColorPicker = isColorPicker
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        addTarget(self, action: #selector(handleTap), for: .touchUpInside)

        swatchContainer.layer.cornerRadius = 15
        swatchContainer.clipsToBounds = true
        swatchContainer.isUserInteractionEnabled = false
        swatchContainer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(swatchContainer)

        if colors.count >= 2 {
            gradientLayer.colors = colors.map(\.cgColor)
            gradientLayer.startPoint = CGPoint(x: 0, y: 0)
            gradientLayer.endPoint = CGPoint(x: 1, y: 1)
            swatchContainer.layer.addSublayer(gradientLayer)
        } else {
            swatchContainer.backgroundColor = colors.first ?? AppTheme.defaultColor
        }

        if isColorPicker {
            pickerIcon.image = UIImage(
                systemName: "eyedropper.halffull",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
            )
            pickerIcon.tintColor = .white
            pickerIcon.translatesAutoresizingMaskIntoConstraints = false
            swatchContainer.addSubview(pickerIcon)
        }

        checkIcon.image = UIImage(
            systemName: "checkmark",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .bold)
        )
        checkIcon.tintColor = .white
        checkIcon.isHidden = true
        checkIcon.translatesAutoresizingMaskIntoConstraints = false
        swatchContainer.addSubview(checkIcon)

        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 11.5)
        titleLabel.textColor = .secondaryLabel
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            swatchContainer.topAnchor.constraint(equalTo: topAnchor),
            swatchContainer.centerXAnchor.constraint(equalTo: centerXAnchor),
            swatchContainer.widthAnchor.constraint(equalToConstant: 52),
            swatchContainer.heightAnchor.constraint(equalToConstant: 52),

            checkIcon.centerXAnchor.constraint(equalTo: swatchContainer.centerXAnchor),
            checkIcon.centerYAnchor.constraint(equalTo: swatchContainer.centerYAnchor),

            titleLabel.topAnchor.constraint(equalTo: swatchContainer.bottomAnchor, constant: 6),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        if isColorPicker {
            NSLayoutConstraint.activate([
                pickerIcon.centerXAnchor.constraint(equalTo: swatchContainer.centerXAnchor),
                pickerIcon.centerYAnchor.constraint(equalTo: swatchContainer.centerYAnchor),
            ])
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradientLayer.frame = swatchContainer.bounds
        CATransaction.commit()
    }

    func updateSolidPreviewColor(_ color: UIColor) {
        gradientLayer.isHidden = true
        swatchContainer.backgroundColor = color
    }

    func setSelected(_ selected: Bool) {
        swatchContainer.layer.borderWidth = selected ? 2.5 : 0
        swatchContainer.layer.borderColor = selected ? AppTheme.primaryColor.cgColor : nil
        checkIcon.isHidden = !selected || isColorPicker
        pickerIcon.isHidden = !isColorPicker
        titleLabel.textColor = selected ? .label : .secondaryLabel
        titleLabel.font = .systemFont(ofSize: 11.5, weight: selected ? .semibold : .regular)
    }

    @objc private func handleTap() {
        onTap?()
    }
}

// MARK: - 精选壁纸卡片视图

private final class SkinWallpaperCardView: UIControl {
    var onTap: (() -> Void)?

    private let imageView = UIImageView()
    private let scrimLayer = CAGradientLayer()
    private let titleLabel = UILabel()
    private let checkBadge = UIImageView()

    init(title: String, image: UIImage) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 14
        clipsToBounds = true
        addTarget(self, action: #selector(handleTap), for: .touchUpInside)

        imageView.image = image
        imageView.contentMode = .scaleAspectFill
        imageView.isUserInteractionEnabled = false
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        scrimLayer.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.45).cgColor]
        scrimLayer.startPoint = CGPoint(x: 0.5, y: 0.4)
        scrimLayer.endPoint = CGPoint(x: 0.5, y: 1.0)
        imageView.layer.addSublayer(scrimLayer)

        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 12.5, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        checkBadge.image = UIImage(
            systemName: "checkmark.circle.fill",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        )
        checkBadge.tintColor = .white
        checkBadge.isHidden = true
        checkBadge.translatesAutoresizingMaskIntoConstraints = false
        addSubview(checkBadge)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),

            checkBadge.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            checkBadge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
        ])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        scrimLayer.frame = bounds
        CATransaction.commit()
    }

    func setSelected(_ selected: Bool) {
        layer.borderWidth = selected ? 2.5 : 0
        layer.borderColor = selected ? AppTheme.primaryColor.cgColor : nil
        checkBadge.isHidden = !selected
    }

    @objc private func handleTap() {
        onTap?()
    }
}
