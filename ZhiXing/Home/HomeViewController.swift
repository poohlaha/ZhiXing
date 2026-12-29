//
//  HomeViewController.swift
//  ZhiXing
//
//  Created by Smile on 2026/12/11.
//

import UIKit

/// 首页：个人助手工作台
/// 串联今日概览、一站式搜索、常用网址、今日待办、AI 快捷直达与继续阅读
final class HomeViewController: UIViewController {
    // MARK: - 搜索结果模型

    private enum SearchResultItem {
        case website(WebsiteItem)
        case model(AIModelItem)
        case directURL(String)
    }

    // MARK: - 数据状态

    private var favoriteWebsites: [WebsiteItem] = []
    private var todoItems: [HomeTodoItem] = []
    private var aiModels: [AIModelItem] = []
    private var searchResults: [SearchResultItem] = []

    // MARK: - 滚动与主容器

    private var quickAddNavButton: UIButton?
    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView()

    // MARK: - 模块 1：今日问候卡片

    private let heroCardView = HeroGradientCardView()
    private let heroWeatherAtmosphereView = WeatherAtmosphereView()
    private let heroDateLabel = UILabel()
    private let heroWeatherButton = UIButton(type: .system)
    private let heroGreetingLabel = UILabel()
    private let heroSubtitleLabel = UILabel()
    private let heroStatValueLabel = UILabel()

    // MARK: - 模块 2：快捷搜索

    private let searchContainerView = UIView()
    private let searchTextField = UITextField()
    private let searchResultsCardView = UIView()
    private let searchResultsStackView = UIStackView()

    private let flipClockCardView = HomeFlipClockCardView()

    // MARK: - 模块 3：常用网址

    private let favoritesCardView = UIView()
    private let favoritesGridStackView = UIStackView()

    // MARK: - 模块 4：今日待办

    private let todoCardView = UIView()
    private let todoClearButton = UIButton(type: .system)
    private let todoAllButton = UIButton(type: .system)
    private let todoBodyStackView = UIStackView()
    private let todoOverdueBanner = UIControl()
    private let todoOverdueLabel = UILabel()
    private let todoListStackView = UIStackView()
    private let todoInputField = UITextField()
    private let todoScheduleButton = UIButton(type: .system)
    private let todoAddButton = UIButton(type: .system)

    // MARK: - 模块 5：AI 快捷直达

    private let aiCardView = UIView()
    private let aiChipsScrollView = UIScrollView()
    private let aiChipsStackView = UIStackView()

    // MARK: - 模块 6：继续阅读

    private let readingCardView = UIView()
    private let readingRowButton = UIControl()
    private let readingThumbImageView = UIImageView()
    private let readingThumbFallbackLabel = UILabel()
    private let readingTitleLabel = UILabel()
    private let readingSubtitleLabel = UILabel()
    private var latestReadingItem: FloatingWebWindowItem?

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = SettingsStyle.pageBackgroundColor
        setupNavigationBar()
        setupLayout()
        setupHeroCard()
        setupSearchSection()
        setupFavoritesCard()
        setupTodoCard()
        setupAICard()
        setupReadingCard()
        setupHomeCardGesturesAndOrder()
        setupKeyboardAndObservers()
        reloadAllSections()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        reloadAllSections()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateHeroWeatherPill()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - 导航栏

    private func setupNavigationBar() {
        navigationItem.title = AppConfig.appName

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .medium)

        // 1. 扫一扫按钮（位于 + 号左侧）
        let scanButton = UIButton(type: .system)
        scanButton.setImage(UIImage(systemName: "qrcode.viewfinder", withConfiguration: symbolConfig), for: .normal)
        scanButton.tintColor = .label
        scanButton.accessibilityLabel = "扫一扫"
        scanButton.addTarget(self, action: #selector(openQRScannerTapped), for: .touchUpInside)
        scanButton.translatesAutoresizingMaskIntoConstraints = false

        // 0. 分屏工作台按钮（位于扫一扫左侧，与扫一扫、+ 保持一致大小与间距）
        let splitButton = UIButton(type: .system)
        splitButton.setImage(UIImage(systemName: "rectangle.split.2x1", withConfiguration: symbolConfig), for: .normal)
        splitButton.tintColor = .label
        splitButton.contentHorizontalAlignment = .center
        splitButton.accessibilityLabel = "分屏工作台"
        splitButton.addTarget(self, action: #selector(openSplitScreenTapped), for: .touchUpInside)
        splitButton.translatesAutoresizingMaskIntoConstraints = false

        // 2. 快捷新建按钮
        let addButton = UIButton(type: .system)
        addButton.setImage(UIImage(systemName: "plus", withConfiguration: symbolConfig), for: .normal)
        addButton.tintColor = .label
        addButton.contentHorizontalAlignment = .trailing
        addButton.accessibilityLabel = "快捷新建"
        addButton.addTarget(self, action: #selector(quickAddMenuTapped), for: .touchUpInside)
        addButton.translatesAutoresizingMaskIntoConstraints = false
        quickAddNavButton = addButton

        let rightStack = UIStackView(arrangedSubviews: [splitButton, scanButton, addButton])
        rightStack.axis = .horizontal
        rightStack.alignment = .center
        rightStack.spacing = 4
        rightStack.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            splitButton.widthAnchor.constraint(equalToConstant: 32),
            splitButton.heightAnchor.constraint(equalToConstant: 36),

            scanButton.widthAnchor.constraint(equalToConstant: 32),
            scanButton.heightAnchor.constraint(equalToConstant: 36),

            addButton.widthAnchor.constraint(equalToConstant: 30),
            addButton.heightAnchor.constraint(equalToConstant: 36),
        ])

        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: rightStack)
    }

    // MARK: - 主滚动骨架

    private func setupLayout() {
        AppGlassTheme.ensureBackdrop(in: view)
        refreshGlassAppearance()

        scrollView.alwaysBounceVertical = true
        scrollView.keyboardDismissMode = .onDrag
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tapGesture.cancelsTouchesInView = false
        scrollView.addGestureRecognizer(tapGesture)

        contentStackView.axis = .vertical
        contentStackView.spacing = 14
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentStackView.topAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.topAnchor,
                constant: 12
            ),
            contentStackView.leadingAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.leadingAnchor,
                constant: 16
            ),
            contentStackView.trailingAnchor.constraint(
                equalTo: scrollView.frameLayoutGuide.trailingAnchor,
                constant: -16
            ),
            contentStackView.bottomAnchor.constraint(
                equalTo: scrollView.contentLayoutGuide.bottomAnchor,
                constant: -24
            ),
        ])
    }

    // MARK: - 模块 1：今日问候卡片

    private func setupHeroCard() {
        heroCardView.backgroundColor = AppTheme.primaryColor
        heroCardView.layer.cornerRadius = 16
        heroCardView.clipsToBounds = true
        heroCardView.translatesAutoresizingMaskIntoConstraints = false
        heroCardView.applyGradient(
            colors: [
                AppTheme.primaryColor,
                UIColor(red: 0.34, green: 0.30, blue: 0.48, alpha: 1),
            ]
        )

        // 天气动态效果层（有天气数据时随晴/雨/雪/夜展示对应动画）
        heroWeatherAtmosphereView.isCompactCard = true
        heroWeatherAtmosphereView.isHidden = true
        heroWeatherAtmosphereView.translatesAutoresizingMaskIntoConstraints = false
        heroCardView.addSubview(heroWeatherAtmosphereView)

        NSLayoutConstraint.activate([
            heroWeatherAtmosphereView.topAnchor.constraint(equalTo: heroCardView.topAnchor),
            heroWeatherAtmosphereView.leadingAnchor.constraint(equalTo: heroCardView.leadingAnchor),
            heroWeatherAtmosphereView.trailingAnchor.constraint(equalTo: heroCardView.trailingAnchor),
            heroWeatherAtmosphereView.bottomAnchor.constraint(equalTo: heroCardView.bottomAnchor),
        ])

        // 右上角柔和装饰圆
        let decorCircle = UIView()
        decorCircle.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        decorCircle.layer.cornerRadius = 64
        decorCircle.isUserInteractionEnabled = false
        decorCircle.translatesAutoresizingMaskIntoConstraints = false
        heroCardView.addSubview(decorCircle)

        heroDateLabel.font = .systemFont(ofSize: 12, weight: .medium)
        heroDateLabel.textColor = UIColor.white.withAlphaComponent(0.84)
        heroDateLabel.translatesAutoresizingMaskIntoConstraints = false

        heroWeatherButton.setTitle("⛅ 查看天气 ›", for: .normal)
        heroWeatherButton.setTitleColor(.white, for: .normal)
        heroWeatherButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .medium)
        heroWeatherButton.backgroundColor = UIColor.white.withAlphaComponent(0.18)
        heroWeatherButton.layer.cornerRadius = 11
        heroWeatherButton.applyContentInsets(UIEdgeInsets(top: 3, left: 9, bottom: 3, right: 9))
        heroWeatherButton.addTarget(self, action: #selector(openWeatherTapped), for: .touchUpInside)
        heroWeatherButton.translatesAutoresizingMaskIntoConstraints = false

        heroGreetingLabel.font = .systemFont(ofSize: 20, weight: .bold)
        heroGreetingLabel.textColor = .white
        heroGreetingLabel.numberOfLines = 1
        heroGreetingLabel.translatesAutoresizingMaskIntoConstraints = false

        heroSubtitleLabel.text = "知行合一，让信息触手可及"
        heroSubtitleLabel.font = .systemFont(ofSize: 12)
        heroSubtitleLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        heroSubtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let statBox = UIView()
        statBox.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        statBox.layer.cornerRadius = 12
        statBox.translatesAutoresizingMaskIntoConstraints = false

        heroStatValueLabel.text = "0/0"
        heroStatValueLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .bold)
        heroStatValueLabel.textColor = .white
        heroStatValueLabel.textAlignment = .center
        heroStatValueLabel.translatesAutoresizingMaskIntoConstraints = false

        let statCaptionLabel = UILabel()
        statCaptionLabel.text = "今日待办"
        statCaptionLabel.font = .systemFont(ofSize: 11)
        statCaptionLabel.textColor = UIColor.white.withAlphaComponent(0.88)
        statCaptionLabel.textAlignment = .center
        statCaptionLabel.translatesAutoresizingMaskIntoConstraints = false

        statBox.addSubview(heroStatValueLabel)
        statBox.addSubview(statCaptionLabel)

        heroCardView.addSubview(heroDateLabel)
        heroCardView.addSubview(heroWeatherButton)
        heroCardView.addSubview(heroGreetingLabel)
        heroCardView.addSubview(heroSubtitleLabel)
        heroCardView.addSubview(statBox)

        NSLayoutConstraint.activate([
            decorCircle.widthAnchor.constraint(equalToConstant: 128),
            decorCircle.heightAnchor.constraint(equalToConstant: 128),
            decorCircle.trailingAnchor.constraint(equalTo: heroCardView.trailingAnchor, constant: 28),
            decorCircle.topAnchor.constraint(equalTo: heroCardView.topAnchor, constant: -42),

            heroDateLabel.topAnchor.constraint(equalTo: heroCardView.topAnchor, constant: 15),
            heroDateLabel.leadingAnchor.constraint(equalTo: heroCardView.leadingAnchor, constant: 18),
            heroDateLabel.trailingAnchor.constraint(lessThanOrEqualTo: heroWeatherButton.leadingAnchor, constant: -8),

            heroWeatherButton.trailingAnchor.constraint(equalTo: heroCardView.trailingAnchor, constant: -16),
            heroWeatherButton.centerYAnchor.constraint(equalTo: heroDateLabel.centerYAnchor),
            heroWeatherButton.heightAnchor.constraint(equalToConstant: 22),

            heroGreetingLabel.topAnchor.constraint(equalTo: heroDateLabel.bottomAnchor, constant: 10),
            heroGreetingLabel.leadingAnchor.constraint(equalTo: heroDateLabel.leadingAnchor),
            heroGreetingLabel.trailingAnchor.constraint(lessThanOrEqualTo: statBox.leadingAnchor, constant: -12),

            heroSubtitleLabel.topAnchor.constraint(equalTo: heroGreetingLabel.bottomAnchor, constant: 6),
            heroSubtitleLabel.leadingAnchor.constraint(equalTo: heroDateLabel.leadingAnchor),
            heroSubtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: statBox.leadingAnchor, constant: -12),
            heroSubtitleLabel.bottomAnchor.constraint(equalTo: heroCardView.bottomAnchor, constant: -16),

            statBox.topAnchor.constraint(equalTo: heroWeatherButton.bottomAnchor, constant: 8),
            statBox.trailingAnchor.constraint(equalTo: heroCardView.trailingAnchor, constant: -16),
            statBox.bottomAnchor.constraint(lessThanOrEqualTo: heroCardView.bottomAnchor, constant: -14),
            statBox.widthAnchor.constraint(greaterThanOrEqualToConstant: 74),

            heroStatValueLabel.topAnchor.constraint(equalTo: statBox.topAnchor, constant: 10),
            heroStatValueLabel.leadingAnchor.constraint(equalTo: statBox.leadingAnchor, constant: 10),
            heroStatValueLabel.trailingAnchor.constraint(equalTo: statBox.trailingAnchor, constant: -10),

            statCaptionLabel.topAnchor.constraint(equalTo: heroStatValueLabel.bottomAnchor, constant: 2),
            statCaptionLabel.leadingAnchor.constraint(equalTo: statBox.leadingAnchor, constant: 10),
            statCaptionLabel.trailingAnchor.constraint(equalTo: statBox.trailingAnchor, constant: -10),
            statCaptionLabel.bottomAnchor.constraint(equalTo: statBox.bottomAnchor, constant: -10),
        ])

        contentStackView.addArrangedSubview(heroCardView)
        contentStackView.addArrangedSubview(flipClockCardView)
    }

    private func setupHomeCardGesturesAndOrder() {
        let managedViews: [UIView] = [
            heroCardView,
            flipClockCardView,
            favoritesCardView,
            todoCardView,
            aiCardView,
            readingCardView,
        ]
        for v in managedViews {
            let lp = UILongPressGestureRecognizer(target: self, action: #selector(handleHomeCardLongPress(_:)))
            lp.minimumPressDuration = 0.55
            lp.cancelsTouchesInView = true
            v.addGestureRecognizer(lp)
        }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applyHomeCardOrder),
            name: .homeCardsDidChange,
            object: nil
        )
        applyHomeCardOrder()
    }

    @objc private func handleHomeCardLongPress(_ gr: UILongPressGestureRecognizer) {
        guard gr.state == .began else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        navigationController?.pushViewController(HomeCardManageViewController(), animated: true)
    }

    @objc private func applyHomeCardOrder() {
        let allCardViews: [HomeCardID: UIView] = [
            .hero: heroCardView,
            .flipClock: flipClockCardView,
            .search: searchContainerView,
            .favorites: favoritesCardView,
            .todo: todoCardView,
            .ai: aiCardView,
            .reading: readingCardView,
        ]
        let visible = HomeCardStore.shared.visibleCards()
        for v in contentStackView.arrangedSubviews {
            contentStackView.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        for id in visible {
            guard let v = allCardViews[id] else { continue }
            contentStackView.addArrangedSubview(v)
            if id == .search {
                contentStackView.addArrangedSubview(searchResultsCardView)
            }
        }
        if !visible.contains(.search) {
            searchResultsCardView.isHidden = true
        }
    }

    // MARK: - 模块 2：快捷搜索

    private func setupSearchSection() {
        searchContainerView.backgroundColor = SettingsStyle.cardBackgroundColor
        searchContainerView.layer.cornerRadius = 14
        searchContainerView.clipsToBounds = true
        searchContainerView.zx_configureGlassSurface(
            cornerRadius: 14,
            level: .pill,
            solidBackground: SettingsStyle.cardBackgroundColor,
            showsShadow: false
        )
        searchContainerView.translatesAutoresizingMaskIntoConstraints = false

        let searchIcon = UIImageView(image: UIImage(systemName: "magnifyingglass"))
        searchIcon.tintColor = .secondaryLabel
        searchIcon.contentMode = .scaleAspectFit
        searchIcon.translatesAutoresizingMaskIntoConstraints = false

        searchTextField.placeholder = "搜索常用网址、AI 模型或输入网址直达"
        searchTextField.font = .systemFont(ofSize: 14)
        searchTextField.textColor = .label
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .go
        searchTextField.autocapitalizationType = .none
        searchTextField.autocorrectionType = .no
        searchTextField.delegate = self
        searchTextField.addTarget(self, action: #selector(searchTextChanged), for: .editingChanged)
        searchTextField.translatesAutoresizingMaskIntoConstraints = false

        searchContainerView.addSubview(searchIcon)
        searchContainerView.addSubview(searchTextField)

        NSLayoutConstraint.activate([
            searchContainerView.heightAnchor.constraint(equalToConstant: 42),

            searchIcon.leadingAnchor.constraint(equalTo: searchContainerView.leadingAnchor, constant: 14),
            searchIcon.centerYAnchor.constraint(equalTo: searchContainerView.centerYAnchor),
            searchIcon.widthAnchor.constraint(equalToConstant: 16),
            searchIcon.heightAnchor.constraint(equalToConstant: 16),

            searchTextField.leadingAnchor.constraint(equalTo: searchIcon.trailingAnchor, constant: 8),
            searchTextField.trailingAnchor.constraint(equalTo: searchContainerView.trailingAnchor, constant: -12),
            searchTextField.topAnchor.constraint(equalTo: searchContainerView.topAnchor),
            searchTextField.bottomAnchor.constraint(equalTo: searchContainerView.bottomAnchor),
        ])

        searchResultsCardView.backgroundColor = SettingsStyle.cardBackgroundColor
        searchResultsCardView.layer.cornerRadius = SettingsStyle.cardCornerRadius
        searchResultsCardView.clipsToBounds = true
        searchResultsCardView.zx_configureGlassSurface(
            cornerRadius: SettingsStyle.cardCornerRadius,
            level: .elevated,
            solidBackground: SettingsStyle.cardBackgroundColor,
            showsShadow: false
        )
        searchResultsCardView.isHidden = true
        searchResultsCardView.translatesAutoresizingMaskIntoConstraints = false

        searchResultsStackView.axis = .vertical
        searchResultsStackView.spacing = 0
        searchResultsStackView.translatesAutoresizingMaskIntoConstraints = false
        searchResultsCardView.addSubview(searchResultsStackView)

        NSLayoutConstraint.activate([
            searchResultsStackView.topAnchor.constraint(equalTo: searchResultsCardView.topAnchor, constant: 4),
            searchResultsStackView.leadingAnchor.constraint(equalTo: searchResultsCardView.leadingAnchor),
            searchResultsStackView.trailingAnchor.constraint(equalTo: searchResultsCardView.trailingAnchor),
            searchResultsStackView.bottomAnchor.constraint(equalTo: searchResultsCardView.bottomAnchor, constant: -4),
        ])

        contentStackView.addArrangedSubview(searchContainerView)
        contentStackView.addArrangedSubview(searchResultsCardView)
    }

    // MARK: - 模块 3：常用网址

    private func setupFavoritesCard() {
        configureCardAppearance(favoritesCardView)

        let header = makeCardHeader(
            icon: "star.fill",
            iconColor: .systemOrange,
            title: "常用网址",
            actionTitle: "全部 ›",
            action: #selector(openAllWebsitesTapped)
        )

        favoritesGridStackView.axis = .vertical
        favoritesGridStackView.spacing = 12
        favoritesGridStackView.translatesAutoresizingMaskIntoConstraints = false

        favoritesCardView.addSubview(header)
        favoritesCardView.addSubview(favoritesGridStackView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: favoritesCardView.topAnchor, constant: 14),
            header.leadingAnchor.constraint(equalTo: favoritesCardView.leadingAnchor, constant: 14),
            header.trailingAnchor.constraint(equalTo: favoritesCardView.trailingAnchor, constant: -14),

            favoritesGridStackView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            favoritesGridStackView.leadingAnchor.constraint(equalTo: favoritesCardView.leadingAnchor, constant: 10),
            favoritesGridStackView.trailingAnchor.constraint(equalTo: favoritesCardView.trailingAnchor, constant: -10),
            favoritesGridStackView.bottomAnchor.constraint(equalTo: favoritesCardView.bottomAnchor, constant: -14),
        ])

        contentStackView.addArrangedSubview(favoritesCardView)
    }

    // MARK: - 模块 4：今日待办

    private func setupTodoCard() {
        configureCardAppearance(todoCardView)

        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
        iconView.tintColor = AppTheme.primaryColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = "今日待办"
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        todoClearButton.setTitle("清理已完成", for: .normal)
        todoClearButton.setTitleColor(.secondaryLabel, for: .normal)
        todoClearButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        todoClearButton.addTarget(self, action: #selector(clearCompletedTodosTapped), for: .touchUpInside)
        todoClearButton.translatesAutoresizingMaskIntoConstraints = false

        todoAllButton.setTitle("全部 ›", for: .normal)
        todoAllButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        todoAllButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        todoAllButton.addTarget(self, action: #selector(openAllTodosTapped), for: .touchUpInside)
        todoAllButton.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(iconView)
        header.addSubview(titleLabel)
        header.addSubview(todoClearButton)
        header.addSubview(todoAllButton)

        // 历史未完成提醒条（深浅色自适应）
        todoOverdueBanner.backgroundColor = TodoSemanticColors.overdueBadgeBackground
        todoOverdueBanner.layer.cornerRadius = 8
        todoOverdueBanner.isHidden = true
        todoOverdueBanner.addTarget(self, action: #selector(openOverdueTodosTapped), for: .touchUpInside)
        todoOverdueBanner.translatesAutoresizingMaskIntoConstraints = false

        todoOverdueLabel.font = .systemFont(ofSize: 12, weight: .medium)
        todoOverdueLabel.textColor = TodoSemanticColors.overdueBadgeText
        todoOverdueLabel.isUserInteractionEnabled = false
        todoOverdueLabel.translatesAutoresizingMaskIntoConstraints = false

        let overdueActionLabel = UILabel()
        overdueActionLabel.text = "去处理 ›"
        overdueActionLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        overdueActionLabel.textColor = TodoSemanticColors.overdueBadgeText
        overdueActionLabel.isUserInteractionEnabled = false
        overdueActionLabel.translatesAutoresizingMaskIntoConstraints = false

        todoOverdueBanner.addSubview(todoOverdueLabel)
        todoOverdueBanner.addSubview(overdueActionLabel)

        NSLayoutConstraint.activate([
            todoOverdueBanner.heightAnchor.constraint(equalToConstant: 32),

            todoOverdueLabel.leadingAnchor.constraint(equalTo: todoOverdueBanner.leadingAnchor, constant: 10),
            todoOverdueLabel.centerYAnchor.constraint(equalTo: todoOverdueBanner.centerYAnchor),
            todoOverdueLabel.trailingAnchor.constraint(lessThanOrEqualTo: overdueActionLabel.leadingAnchor, constant: -8),

            overdueActionLabel.trailingAnchor.constraint(equalTo: todoOverdueBanner.trailingAnchor, constant: -10),
            overdueActionLabel.centerYAnchor.constraint(equalTo: todoOverdueBanner.centerYAnchor),
        ])

        todoListStackView.axis = .vertical
        todoListStackView.spacing = 0
        todoListStackView.translatesAutoresizingMaskIntoConstraints = false

        todoBodyStackView.axis = .vertical
        todoBodyStackView.spacing = 6
        todoBodyStackView.translatesAutoresizingMaskIntoConstraints = false
        todoBodyStackView.addArrangedSubview(todoOverdueBanner)
        todoBodyStackView.addArrangedSubview(todoListStackView)

        let addDivider = UIView()
        addDivider.backgroundColor = SettingsStyle.separatorColor
        addDivider.translatesAutoresizingMaskIntoConstraints = false

        let inputBackground = UIView()
        inputBackground.backgroundColor = .tertiarySystemGroupedBackground
        inputBackground.layer.cornerRadius = 8
        inputBackground.translatesAutoresizingMaskIntoConstraints = false

        todoInputField.placeholder = "记一条待办或灵感..."
        todoInputField.font = .systemFont(ofSize: 14)
        todoInputField.textColor = .label
        todoInputField.returnKeyType = .done
        todoInputField.delegate = self
        todoInputField.translatesAutoresizingMaskIntoConstraints = false
        inputBackground.addSubview(todoInputField)

        todoScheduleButton.setImage(
            UIImage(
                systemName: "clock",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 15, weight: .medium)
            ),
            for: .normal
        )
        todoScheduleButton.tintColor = AppTheme.primaryColor
        todoScheduleButton.backgroundColor = .tertiarySystemGroupedBackground
        todoScheduleButton.layer.cornerRadius = 8
        todoScheduleButton.accessibilityLabel = "设置时间与重复"
        todoScheduleButton.addTarget(self, action: #selector(openTodoEditorFromHomeTapped), for: .touchUpInside)
        todoScheduleButton.translatesAutoresizingMaskIntoConstraints = false

        todoAddButton.setTitle("添加", for: .normal)
        todoAddButton.setTitleColor(.white, for: .normal)
        todoAddButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        todoAddButton.backgroundColor = AppTheme.primaryColor
        todoAddButton.layer.cornerRadius = 8
        todoAddButton.applyContentInsets(UIEdgeInsets(top: 0, left: 14, bottom: 0, right: 14))
        todoAddButton.addTarget(self, action: #selector(addTodoTapped), for: .touchUpInside)
        todoAddButton.translatesAutoresizingMaskIntoConstraints = false

        todoCardView.addSubview(header)
        todoCardView.addSubview(todoBodyStackView)
        todoCardView.addSubview(addDivider)
        todoCardView.addSubview(inputBackground)
        todoCardView.addSubview(todoScheduleButton)
        todoCardView.addSubview(todoAddButton)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: todoCardView.topAnchor, constant: 14),
            header.leadingAnchor.constraint(equalTo: todoCardView.leadingAnchor, constant: 14),
            header.trailingAnchor.constraint(equalTo: todoCardView.trailingAnchor, constant: -14),
            header.heightAnchor.constraint(equalToConstant: 22),

            iconView.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            iconView.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            titleLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            todoAllButton.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            todoAllButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            todoClearButton.trailingAnchor.constraint(equalTo: todoAllButton.leadingAnchor, constant: -10),
            todoClearButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            todoBodyStackView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            todoBodyStackView.leadingAnchor.constraint(equalTo: todoCardView.leadingAnchor, constant: 14),
            todoBodyStackView.trailingAnchor.constraint(equalTo: todoCardView.trailingAnchor, constant: -14),

            addDivider.topAnchor.constraint(equalTo: todoBodyStackView.bottomAnchor, constant: 8),
            addDivider.leadingAnchor.constraint(equalTo: todoCardView.leadingAnchor, constant: 14),
            addDivider.trailingAnchor.constraint(equalTo: todoCardView.trailingAnchor, constant: -14),
            addDivider.heightAnchor.constraint(equalToConstant: 0.5),

            inputBackground.topAnchor.constraint(equalTo: addDivider.bottomAnchor, constant: 10),
            inputBackground.leadingAnchor.constraint(equalTo: todoCardView.leadingAnchor, constant: 14),
            inputBackground.heightAnchor.constraint(equalToConstant: 36),
            inputBackground.bottomAnchor.constraint(equalTo: todoCardView.bottomAnchor, constant: -14),

            todoInputField.leadingAnchor.constraint(equalTo: inputBackground.leadingAnchor, constant: 10),
            todoInputField.trailingAnchor.constraint(equalTo: inputBackground.trailingAnchor, constant: -10),
            todoInputField.topAnchor.constraint(equalTo: inputBackground.topAnchor),
            todoInputField.bottomAnchor.constraint(equalTo: inputBackground.bottomAnchor),

            todoScheduleButton.leadingAnchor.constraint(equalTo: inputBackground.trailingAnchor, constant: 6),
            todoScheduleButton.centerYAnchor.constraint(equalTo: inputBackground.centerYAnchor),
            todoScheduleButton.widthAnchor.constraint(equalToConstant: 36),
            todoScheduleButton.heightAnchor.constraint(equalToConstant: 36),

            todoAddButton.leadingAnchor.constraint(equalTo: todoScheduleButton.trailingAnchor, constant: 6),
            todoAddButton.trailingAnchor.constraint(equalTo: todoCardView.trailingAnchor, constant: -14),
            todoAddButton.centerYAnchor.constraint(equalTo: inputBackground.centerYAnchor),
            todoAddButton.heightAnchor.constraint(equalToConstant: 36),
        ])

        contentStackView.addArrangedSubview(todoCardView)
    }

    // MARK: - 模块 5：AI 快捷直达

    private func setupAICard() {
        configureCardAppearance(aiCardView)

        let header = makeCardHeader(
            icon: "sparkles",
            iconColor: AppTheme.primaryColor,
            title: "AI 快捷直达",
            actionTitle: "管理 ›",
            action: #selector(openModelManagementTapped)
        )

        aiChipsScrollView.showsHorizontalScrollIndicator = false
        aiChipsScrollView.translatesAutoresizingMaskIntoConstraints = false

        aiChipsStackView.axis = .horizontal
        aiChipsStackView.spacing = 8
        aiChipsStackView.alignment = .center
        aiChipsStackView.translatesAutoresizingMaskIntoConstraints = false
        aiChipsScrollView.addSubview(aiChipsStackView)

        aiCardView.addSubview(header)
        aiCardView.addSubview(aiChipsScrollView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: aiCardView.topAnchor, constant: 14),
            header.leadingAnchor.constraint(equalTo: aiCardView.leadingAnchor, constant: 14),
            header.trailingAnchor.constraint(equalTo: aiCardView.trailingAnchor, constant: -14),

            aiChipsScrollView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            aiChipsScrollView.leadingAnchor.constraint(equalTo: aiCardView.leadingAnchor, constant: 14),
            aiChipsScrollView.trailingAnchor.constraint(equalTo: aiCardView.trailingAnchor, constant: -14),
            aiChipsScrollView.heightAnchor.constraint(equalToConstant: 36),
            aiChipsScrollView.bottomAnchor.constraint(equalTo: aiCardView.bottomAnchor, constant: -14),

            aiChipsStackView.topAnchor.constraint(equalTo: aiChipsScrollView.contentLayoutGuide.topAnchor),
            aiChipsStackView.leadingAnchor.constraint(equalTo: aiChipsScrollView.contentLayoutGuide.leadingAnchor),
            aiChipsStackView.trailingAnchor.constraint(equalTo: aiChipsScrollView.contentLayoutGuide.trailingAnchor),
            aiChipsStackView.bottomAnchor.constraint(equalTo: aiChipsScrollView.contentLayoutGuide.bottomAnchor),
            aiChipsStackView.heightAnchor.constraint(equalTo: aiChipsScrollView.frameLayoutGuide.heightAnchor),
        ])

        contentStackView.addArrangedSubview(aiCardView)
    }

    // MARK: - 模块 6：继续阅读

    private func setupReadingCard() {
        configureCardAppearance(readingCardView)

        let header = makeCardHeader(
            icon: "book.fill",
            iconColor: AppTheme.primaryColor,
            title: "继续阅读",
            actionTitle: "阅读窗口 ›",
            action: #selector(openReadingPanelTapped)
        )

        readingRowButton.backgroundColor = .tertiarySystemGroupedBackground
        readingRowButton.layer.cornerRadius = 10
        readingRowButton.addTarget(self, action: #selector(resumeReadingTapped), for: .touchUpInside)
        readingRowButton.translatesAutoresizingMaskIntoConstraints = false

        readingThumbImageView.contentMode = .scaleAspectFill
        readingThumbImageView.layer.cornerRadius = 8
        readingThumbImageView.clipsToBounds = true
        readingThumbImageView.backgroundColor = AppTheme.primaryColor
        readingThumbImageView.translatesAutoresizingMaskIntoConstraints = false

        readingThumbFallbackLabel.font = .systemFont(ofSize: 15, weight: .bold)
        readingThumbFallbackLabel.textColor = .white
        readingThumbFallbackLabel.textAlignment = .center
        readingThumbFallbackLabel.translatesAutoresizingMaskIntoConstraints = false
        readingThumbImageView.addSubview(readingThumbFallbackLabel)

        readingTitleLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        readingTitleLabel.textColor = .label
        readingTitleLabel.numberOfLines = 1
        readingTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        readingSubtitleLabel.text = "上次阅读 · 点击直接恢复"
        readingSubtitleLabel.font = .systemFont(ofSize: 12)
        readingSubtitleLabel.textColor = .secondaryLabel
        readingSubtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let arrowView = UIImageView(image: UIImage(systemName: "chevron.right"))
        arrowView.tintColor = .tertiaryLabel
        arrowView.contentMode = .scaleAspectFit
        arrowView.translatesAutoresizingMaskIntoConstraints = false

        readingRowButton.addSubview(readingThumbImageView)
        readingRowButton.addSubview(readingTitleLabel)
        readingRowButton.addSubview(readingSubtitleLabel)
        readingRowButton.addSubview(arrowView)

        readingCardView.addSubview(header)
        readingCardView.addSubview(readingRowButton)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: readingCardView.topAnchor, constant: 14),
            header.leadingAnchor.constraint(equalTo: readingCardView.leadingAnchor, constant: 14),
            header.trailingAnchor.constraint(equalTo: readingCardView.trailingAnchor, constant: -14),

            readingRowButton.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            readingRowButton.leadingAnchor.constraint(equalTo: readingCardView.leadingAnchor, constant: 14),
            readingRowButton.trailingAnchor.constraint(equalTo: readingCardView.trailingAnchor, constant: -14),
            readingRowButton.bottomAnchor.constraint(equalTo: readingCardView.bottomAnchor, constant: -14),
            readingRowButton.heightAnchor.constraint(equalToConstant: 56),

            readingThumbImageView.leadingAnchor.constraint(equalTo: readingRowButton.leadingAnchor, constant: 10),
            readingThumbImageView.centerYAnchor.constraint(equalTo: readingRowButton.centerYAnchor),
            readingThumbImageView.widthAnchor.constraint(equalToConstant: 36),
            readingThumbImageView.heightAnchor.constraint(equalToConstant: 36),

            readingThumbFallbackLabel.centerXAnchor.constraint(equalTo: readingThumbImageView.centerXAnchor),
            readingThumbFallbackLabel.centerYAnchor.constraint(equalTo: readingThumbImageView.centerYAnchor),

            readingTitleLabel.topAnchor.constraint(equalTo: readingRowButton.topAnchor, constant: 10),
            readingTitleLabel.leadingAnchor.constraint(equalTo: readingThumbImageView.trailingAnchor, constant: 10),
            readingTitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: arrowView.leadingAnchor, constant: -8),

            readingSubtitleLabel.topAnchor.constraint(equalTo: readingTitleLabel.bottomAnchor, constant: 2),
            readingSubtitleLabel.leadingAnchor.constraint(equalTo: readingTitleLabel.leadingAnchor),
            readingSubtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: arrowView.leadingAnchor, constant: -8),

            arrowView.trailingAnchor.constraint(equalTo: readingRowButton.trailingAnchor, constant: -12),
            arrowView.centerYAnchor.constraint(equalTo: readingRowButton.centerYAnchor),
            arrowView.widthAnchor.constraint(equalToConstant: 10),
            arrowView.heightAnchor.constraint(equalToConstant: 14),
        ])

        contentStackView.addArrangedSubview(readingCardView)
    }

    // MARK: - 键盘与通知监听

    private func setupKeyboardAndObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(keyboardWillChangeFrame(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDataDidChange),
            name: AIModelDataStore.didChangeNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDayOrForegroundChange),
            name: HomeTodoDataStore.didChangeNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleGlassThemeChanged),
            name: AppGlassTheme.didChangeNotification,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDayOrForegroundChange),
            name: .NSCalendarDayChanged,
            object: nil
        )

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateHeroWeatherPill),
            name: WeatherDataStore.didChangeNotification,
            object: nil
        )
    }

    @objc private func keyboardWillChangeFrame(_ notification: Notification) {
        guard let frameValue = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return
        }
        let converted = view.convert(frameValue, from: nil)
        let overlap = max(0, view.bounds.maxY - converted.minY)
        scrollView.contentInset.bottom = overlap
        scrollView.verticalScrollIndicatorInsets.bottom = overlap
    }

    @objc private func handleDataDidChange() {
        reloadAllSections()
    }

    @objc private func handleDayOrForegroundChange() {
        TodoNotificationManager.shared.syncDeliveredNotifications()
        DispatchQueue.main.async { [weak self] in
            self?.reloadAllSections()
        }
    }

    // MARK: - 数据刷新

    private func reloadAllSections() {
        TodoNotificationManager.shared.syncDeliveredNotifications()
        updateHeroSection()
        reloadFavoritesSection()
        reloadTodoSection()
        reloadAISection()
        reloadReadingSection()
    }

    private func updateHeroSection() {
        let now = Date()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 · EEEE"
        heroDateLabel.text = formatter.string(from: now)

        let hour = Calendar.current.component(.hour, from: now)
        let greetingPrefix: String
        switch hour {
        case 5 ..< 11:
            greetingPrefix = "早上好"
        case 11 ..< 14:
            greetingPrefix = "中午好"
        case 14 ..< 19:
            greetingPrefix = "下午好"
        default:
            greetingPrefix = "晚上好"
        }

        let nickname = AuthSessionManager.shared.nickname
        heroGreetingLabel.text = nickname.isEmpty ? greetingPrefix : "\(greetingPrefix)，\(nickname)"
        updateHeroWeatherPill()
        refreshHeroWeatherIfStale()
    }

    @objc private func updateHeroWeatherPill() {
        if let city = WeatherDataStore.shared.activeCity() {
            if let snapshot = WeatherDataStore.shared.cachedSnapshot(for: city.id) {
                let locPrefix = snapshot.city.isCurrentLocation ? "📍 " : ""
                heroWeatherButton.setTitle("\(locPrefix)\(snapshot.city.name) · \(snapshot.conditionText) ›", for: .normal)

                let subtitle = NSMutableAttributedString(
                    string: "\(snapshot.temperature)°",
                    attributes: [
                        .font: UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .bold),
                        .foregroundColor: UIColor.white,
                    ]
                )
                subtitle.append(
                    NSAttributedString(
                        string: "  最高 \(snapshot.highTemp)° / 最低 \(snapshot.lowTemp)° · 体感 \(snapshot.apparentTemperature)°",
                        attributes: [
                            .font: UIFont.systemFont(ofSize: 12, weight: .regular),
                            .foregroundColor: UIColor.white.withAlphaComponent(0.88),
                        ]
                    )
                )
                heroSubtitleLabel.attributedText = subtitle

                heroWeatherAtmosphereView.isHidden = false
                heroWeatherAtmosphereView.update(
                    weatherCode: snapshot.weatherCode,
                    isDay: snapshot.isDay,
                    isDark: traitCollection.userInterfaceStyle == .dark
                )
            } else {
                heroWeatherButton.setTitle("\(city.name) · 天气 ›", for: .normal)
                heroSubtitleLabel.attributedText = nil
                heroSubtitleLabel.text = "知行合一，让信息触手可及"
                heroWeatherAtmosphereView.isHidden = true
            }
        } else {
            heroWeatherButton.setTitle("⛅ 查看天气 ›", for: .normal)
            heroSubtitleLabel.attributedText = nil
            heroSubtitleLabel.text = "知行合一，让信息触手可及"
            heroWeatherAtmosphereView.isHidden = true
        }
    }

    private func refreshHeroWeatherIfStale() {
        guard let city = WeatherDataStore.shared.activeCity() else { return }
        if let cached = WeatherDataStore.shared.cachedSnapshot(for: city.id),
           Date().timeIntervalSince(cached.updatedAt) < 1800
        {
            return
        }
        WeatherAPIService.shared.fetchWeather(for: city) { _ in }
    }

    private func reloadFavoritesSection() {
        favoriteWebsites = Array(
            WebsiteDataStore.shared.websiteItems
                .filter { $0.isFavorite }
                .prefix(8)
        )

        clearArrangedSubviews(favoritesGridStackView)

        if favoriteWebsites.isEmpty {
            let emptyButton = UIButton(type: .system)
            emptyButton.setTitle("暂无常用网址，前往网址管理点亮星标 ›", for: .normal)
            emptyButton.setTitleColor(.secondaryLabel, for: .normal)
            emptyButton.titleLabel?.font = .systemFont(ofSize: 13)
            emptyButton.contentHorizontalAlignment = .center
            emptyButton.heightAnchor.constraint(equalToConstant: 44).isActive = true
            emptyButton.addTarget(self, action: #selector(openAllWebsitesTapped), for: .touchUpInside)
            favoritesGridStackView.addArrangedSubview(emptyButton)
            return
        }

        let columns = 4
        var index = 0
        while index < favoriteWebsites.count {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 6

            for offset in 0 ..< columns {
                let itemIndex = index + offset
                if itemIndex < favoriteWebsites.count {
                    let website = favoriteWebsites[itemIndex]
                    rowStack.addArrangedSubview(makeFavoriteTile(website: website, tag: itemIndex))
                } else {
                    rowStack.addArrangedSubview(UIView())
                }
            }

            favoritesGridStackView.addArrangedSubview(rowStack)
            index += columns
        }
    }

    private func reloadTodoSection() {
        let today = Date()
        todoItems = HomeTodoDataStore.shared.loadTodayItems(on: today)
        let completedCount = todoItems.filter { $0.isCompleted(on: today) }.count
        let clearableCompletedCount = todoItems.filter { $0.repeatRule == .none && $0.isCompleted }.count
        heroStatValueLabel.text = "\(completedCount)/\(todoItems.count)"
        todoClearButton.isHidden = clearableCompletedCount == 0

        let overdueCount = HomeTodoDataStore.shared.overdueCount(before: today)
        todoOverdueBanner.isHidden = overdueCount == 0
        if overdueCount > 0 {
            todoOverdueLabel.text = "有 \(overdueCount) 条昨日及更早未完成"
        }

        clearArrangedSubviews(todoListStackView)

        if todoItems.isEmpty {
            let emptyLabel = UILabel()
            emptyLabel.text = "今天还没有待办，在下方随手记一条吧"
            emptyLabel.font = .systemFont(ofSize: 13)
            emptyLabel.textColor = .tertiaryLabel
            emptyLabel.textAlignment = .center
            emptyLabel.heightAnchor.constraint(equalToConstant: 40).isActive = true
            todoListStackView.addArrangedSubview(emptyLabel)
            return
        }

        for (index, item) in todoItems.enumerated() {
            let row = makeTodoRowView(item: item, index: index, today: today)
            todoListStackView.addArrangedSubview(row)

            if index < todoItems.count - 1 {
                let sep = UIView()
                sep.backgroundColor = SettingsStyle.separatorColor
                sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                todoListStackView.addArrangedSubview(sep)
            }
        }
    }

    private func reloadAISection() {
        aiModels = AIModelDataStore.shared.models
        let defaultID = AIModelDataStore.shared.defaultModel?.id

        clearArrangedSubviews(aiChipsStackView)

        if aiModels.isEmpty {
            let emptyButton = UIButton(type: .system)
            emptyButton.setTitle("暂无 AI 模型，点击前往添加 ›", for: .normal)
            emptyButton.setTitleColor(.secondaryLabel, for: .normal)
            emptyButton.titleLabel?.font = .systemFont(ofSize: 13)
            emptyButton.addTarget(self, action: #selector(openModelManagementTapped), for: .touchUpInside)
            aiChipsStackView.addArrangedSubview(emptyButton)
            return
        }

        for (index, model) in aiModels.enumerated() {
            let chip = UIButton(type: .system)
            chip.tag = index
            chip.setTitle("  \(model.name)  ", for: .normal)
            chip.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
            chip.layer.cornerRadius = 10
            chip.heightAnchor.constraint(equalToConstant: 34).isActive = true

            if model.id == defaultID {
                chip.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
                chip.setTitleColor(AppTheme.primaryColor, for: .normal)
                chip.layer.borderWidth = 1
                chip.layer.borderColor = AppTheme.primaryColor.cgColor
            } else {
                chip.backgroundColor = .tertiarySystemGroupedBackground
                chip.setTitleColor(.label, for: .normal)
                chip.layer.borderWidth = 0
            }

            chip.addTarget(self, action: #selector(aiChipTapped(_:)), for: .touchUpInside)
            aiChipsStackView.addArrangedSubview(chip)
        }
    }

    private func reloadReadingSection() {
        guard let tabBar = tabBarController as? MainTabBarController,
              let latest = tabBar.latestReadingWindowItem
        else {
            latestReadingItem = nil
            readingCardView.isHidden = true
            return
        }

        latestReadingItem = latest
        readingCardView.isHidden = false
        readingTitleLabel.text = latest.title

        if let preview = latest.previewImage, preview.size.width > 0 {
            readingThumbImageView.image = preview
            readingThumbFallbackLabel.isHidden = true
        } else {
            readingThumbImageView.image = nil
            readingThumbFallbackLabel.text = latest.title.first.map { String($0) } ?? "网"
            readingThumbFallbackLabel.isHidden = false
        }
    }

    // MARK: - 搜索逻辑

    @objc private func searchTextChanged() {
        let keyword = searchTextField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !keyword.isEmpty else {
            searchResults = []
            searchResultsCardView.isHidden = true
            clearArrangedSubviews(searchResultsStackView)
            return
        }

        let lowered = keyword.lowercased()
        var results: [SearchResultItem] = []

        if looksLikeURL(keyword) {
            results.append(.directURL(keyword))
        }

        let matchedWebsites = WebsiteDataStore.shared.websiteItems.filter {
            $0.name.lowercased().contains(lowered) || $0.url.lowercased().contains(lowered)
        }
        results.append(contentsOf: matchedWebsites.prefix(4).map { .website($0) })

        let matchedModels = AIModelDataStore.shared.models.filter {
            $0.name.lowercased().contains(lowered) || $0.url.lowercased().contains(lowered)
        }
        results.append(contentsOf: matchedModels.prefix(3).map { .model($0) })

        searchResults = results
        rebuildSearchResultsUI()
    }

    private func rebuildSearchResultsUI() {
        clearArrangedSubviews(searchResultsStackView)

        if searchResults.isEmpty {
            let emptyLabel = UILabel()
            emptyLabel.text = "未找到匹配的网址或 AI 模型"
            emptyLabel.font = .systemFont(ofSize: 13)
            emptyLabel.textColor = .secondaryLabel
            emptyLabel.textAlignment = .center
            emptyLabel.heightAnchor.constraint(equalToConstant: 44).isActive = true
            searchResultsStackView.addArrangedSubview(emptyLabel)
            searchResultsCardView.isHidden = false
            return
        }

        for (index, item) in searchResults.enumerated() {
            let row = makeSearchResultRow(item: item, index: index)
            searchResultsStackView.addArrangedSubview(row)

            if index < searchResults.count - 1 {
                let sep = UIView()
                sep.backgroundColor = SettingsStyle.separatorColor
                sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                searchResultsStackView.addArrangedSubview(sep)
            }
        }

        searchResultsCardView.isHidden = false
    }

    private func makeSearchResultRow(item: SearchResultItem, index: Int) -> UIControl {
        let row = UIControl()
        row.tag = index
        row.addTarget(self, action: #selector(searchResultTapped(_:)), for: .touchUpInside)
        row.translatesAutoresizingMaskIntoConstraints = false

        let iconName: String
        let titleText: String
        let badgeText: String

        switch item {
        case let .website(site):
            iconName = "globe"
            titleText = site.name
            badgeText = "网址"
        case let .model(model):
            iconName = "sparkles"
            titleText = model.name
            badgeText = "AI"
        case let .directURL(raw):
            iconName = "arrow.up.right.square"
            titleText = "访问 \(raw)"
            badgeText = "直达"
        }

        let iconView = UIImageView(image: UIImage(systemName: iconName))
        iconView.tintColor = AppTheme.primaryColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = titleText
        titleLabel.font = .systemFont(ofSize: 14, weight: .medium)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let badgeLabel = UILabel()
        badgeLabel.text = " \(badgeText) "
        badgeLabel.font = .systemFont(ofSize: 11, weight: .medium)
        badgeLabel.textColor = AppTheme.primaryColor
        badgeLabel.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        badgeLabel.layer.cornerRadius = 5
        badgeLabel.clipsToBounds = true
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(iconView)
        row.addSubview(titleLabel)
        row.addSubview(badgeLabel)

        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 44),

            iconView.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            iconView.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: badgeLabel.leadingAnchor, constant: -8),

            badgeLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            badgeLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            badgeLabel.heightAnchor.constraint(equalToConstant: 20),
        ])

        return row
    }

    private func looksLikeURL(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains(" ") { return false }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") { return true }
        return trimmed.contains(".") || trimmed.lowercased().hasPrefix("localhost")
    }

    // MARK: - 子组件构造

    private func configureCardAppearance(_ card: UIView) {
        card.backgroundColor = SettingsStyle.cardBackgroundColor
        card.layer.cornerRadius = 16
        card.clipsToBounds = true
        card.zx_configureGlassSurface(
            cornerRadius: 16,
            level: .regular,
            solidBackground: SettingsStyle.cardBackgroundColor,
            showsShadow: false
        )
        card.translatesAutoresizingMaskIntoConstraints = false
    }

    @objc private func handleGlassThemeChanged() {
        refreshGlassAppearance()
    }

    private func refreshGlassAppearance() {
        let glassOn = AppGlassTheme.isEnabled
        view.backgroundColor = glassOn
            ? AppGlassTheme.pageBackgroundColor
            : SettingsStyle.pageBackgroundColor
        AppGlassTheme.ensureBackdrop(in: view).refreshAppearance()
        heroCardView.layer.borderWidth = glassOn ? 1.0 : 0
        heroCardView.layer.borderColor = glassOn
            ? AppGlassTheme.cardBorderColor(level: .elevated).resolvedColor(with: traitCollection).cgColor
            : nil
        for card in [searchContainerView, searchResultsCardView, favoritesCardView, todoCardView, aiCardView, readingCardView] {
            card.zx_refreshGlassSurfaceIfNeeded()
        }
    }

    private func makeCardHeader(
        icon: String,
        iconColor: UIColor,
        title: String,
        actionTitle: String,
        action: Selector
    ) -> UIView {
        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = iconColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let actionButton = UIButton(type: .system)
        actionButton.setTitle(actionTitle, for: .normal)
        actionButton.setTitleColor(AppTheme.primaryColor, for: .normal)
        actionButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
        actionButton.addTarget(self, action: action, for: .touchUpInside)
        actionButton.translatesAutoresizingMaskIntoConstraints = false

        header.addSubview(iconView)
        header.addSubview(titleLabel)
        header.addSubview(actionButton)

        NSLayoutConstraint.activate([
            header.heightAnchor.constraint(equalToConstant: 22),

            iconView.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            iconView.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 16),
            iconView.heightAnchor.constraint(equalToConstant: 16),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            titleLabel.centerYAnchor.constraint(equalTo: header.centerYAnchor),

            actionButton.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            actionButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
        ])

        return header
    }

    private func makeFavoriteTile(website: WebsiteItem, tag: Int) -> UIControl {
        let tile = UIControl()
        tile.tag = tag
        tile.addTarget(self, action: #selector(favoriteTileTapped(_:)), for: .touchUpInside)
        tile.translatesAutoresizingMaskIntoConstraints = false

        let iconBox = UIView()
        iconBox.backgroundColor = AppTheme.primaryColor.withAlphaComponent(0.12)
        iconBox.layer.cornerRadius = 12
        iconBox.isUserInteractionEnabled = false
        iconBox.translatesAutoresizingMaskIntoConstraints = false

        let charLabel = UILabel()
        charLabel.text = website.name.trimmingCharacters(in: .whitespacesAndNewlines).first.map {
            String($0).uppercased()
        } ?? "网"
        charLabel.font = .systemFont(ofSize: 17, weight: .bold)
        charLabel.textColor = AppTheme.primaryColor
        charLabel.textAlignment = .center
        charLabel.translatesAutoresizingMaskIntoConstraints = false
        iconBox.addSubview(charLabel)

        let nameLabel = UILabel()
        nameLabel.text = website.name
        nameLabel.font = .systemFont(ofSize: 12)
        nameLabel.textColor = .label
        nameLabel.textAlignment = .center
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.isUserInteractionEnabled = false
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        tile.addSubview(iconBox)
        tile.addSubview(nameLabel)

        NSLayoutConstraint.activate([
            iconBox.topAnchor.constraint(equalTo: tile.topAnchor),
            iconBox.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            iconBox.widthAnchor.constraint(equalToConstant: 46),
            iconBox.heightAnchor.constraint(equalToConstant: 46),

            charLabel.centerXAnchor.constraint(equalTo: iconBox.centerXAnchor),
            charLabel.centerYAnchor.constraint(equalTo: iconBox.centerYAnchor),

            nameLabel.topAnchor.constraint(equalTo: iconBox.bottomAnchor, constant: 6),
            nameLabel.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 2),
            nameLabel.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -2),
            nameLabel.bottomAnchor.constraint(equalTo: tile.bottomAnchor),
        ])

        return tile
    }

    private func makeTodoRowView(item: HomeTodoItem, index: Int, today: Date) -> UIView {
        let isCompleted = item.isCompleted(on: today)
        let row = UIView()
        row.translatesAutoresizingMaskIntoConstraints = false

        let toggleButton = UIButton(type: .system)
        toggleButton.tag = index
        let symbolName = isCompleted ? "checkmark.circle.fill" : "circle"
        toggleButton.setImage(UIImage(systemName: symbolName), for: .normal)
        toggleButton.tintColor = isCompleted ? AppTheme.primaryColor : .tertiaryLabel
        toggleButton.addTarget(self, action: #selector(toggleTodoTapped(_:)), for: .touchUpInside)
        toggleButton.translatesAutoresizingMaskIntoConstraints = false

        let titleButton = UIButton(type: .custom)
        titleButton.tag = index
        titleButton.contentHorizontalAlignment = .left
        titleButton.titleLabel?.numberOfLines = 0
        titleButton.addTarget(self, action: #selector(toggleTodoTapped(_:)), for: .touchUpInside)
        titleButton.translatesAutoresizingMaskIntoConstraints = false

        let attributes: [NSAttributedString.Key: Any] = isCompleted
            ? [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.secondaryLabel,
                .strikethroughStyle: NSUnderlineStyle.single.rawValue,
            ]
            : [
                .font: UIFont.systemFont(ofSize: 14),
                .foregroundColor: UIColor.label,
            ]

        let combinedTitle = NSMutableAttributedString(string: item.title, attributes: attributes)
        var metaParts: [String] = []
        if !item.isAllDay {
            metaParts.append(item.timeDisplayText)
        }
        if let repeatText = item.repeatRule.shortDisplayText {
            metaParts.append("↻ \(repeatText)")
        }
        if !metaParts.isEmpty {
            let metaText = "  " + metaParts.joined(separator: " · ")
            let metaAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
                .foregroundColor: isCompleted ? UIColor.tertiaryLabel : AppTheme.primaryColor,
            ]
            combinedTitle.append(NSAttributedString(string: metaText, attributes: metaAttrs))
        }
        titleButton.setAttributedTitle(combinedTitle, for: .normal)

        let deleteButton = UIButton(type: .system)
        deleteButton.tag = index
        let xConfig = UIImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        deleteButton.setImage(UIImage(systemName: "xmark", withConfiguration: xConfig), for: .normal)
        deleteButton.tintColor = .tertiaryLabel
        deleteButton.addTarget(self, action: #selector(deleteTodoTapped(_:)), for: .touchUpInside)
        deleteButton.translatesAutoresizingMaskIntoConstraints = false

        row.addSubview(toggleButton)
        row.addSubview(titleButton)
        row.addSubview(deleteButton)

        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),

            toggleButton.leadingAnchor.constraint(equalTo: row.leadingAnchor),
            toggleButton.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            toggleButton.widthAnchor.constraint(equalToConstant: 24),
            toggleButton.heightAnchor.constraint(equalToConstant: 24),

            titleButton.topAnchor.constraint(equalTo: row.topAnchor, constant: 8),
            titleButton.leadingAnchor.constraint(equalTo: toggleButton.trailingAnchor, constant: 8),
            titleButton.trailingAnchor.constraint(equalTo: deleteButton.leadingAnchor, constant: -8),
            titleButton.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -8),

            deleteButton.trailingAnchor.constraint(equalTo: row.trailingAnchor),
            deleteButton.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            deleteButton.widthAnchor.constraint(equalToConstant: 28),
            deleteButton.heightAnchor.constraint(equalToConstant: 28),
        ])

        return row
    }

    private func clearArrangedSubviews(_ stack: UIStackView) {
        for subview in stack.arrangedSubviews {
            stack.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }
    }

    // MARK: - 交互事件

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    @objc private func openWeatherTapped() {
        let vc = WeatherViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openQRScannerTapped() {
        openQRScannerFromHome()
    }

    @objc private func openSplitScreenTapped() {
        openSplitScreenWorkspace()
    }

    private func openSplitScreenWorkspace() {
        SplitScreenViewController.present(from: self)
    }

    @objc private func quickAddMenuTapped() {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.view.tintColor = .label
        sheet.addAction(
            UIAlertAction(title: "快速记一条待办", style: .default) { [weak self] _ in
                self?.todoInputField.becomeFirstResponder()
            }
        )
        sheet.addAction(
            UIAlertAction(title: "管理网址收藏", style: .default) { [weak self] _ in
                self?.openAllWebsitesTapped()
            }
        )
        sheet.addAction(
            UIAlertAction(title: "管理 AI 模型", style: .default) { [weak self] _ in
                self?.openModelManagementTapped()
            }
        )
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))

        if let popover = sheet.popoverPresentationController {
            if let source = quickAddNavButton {
                popover.sourceView = source
                popover.sourceRect = source.bounds
            } else {
                popover.barButtonItem = navigationItem.rightBarButtonItem
            }
        }
        present(sheet, animated: true)
    }

    private func openQRScannerFromHome() {
        let scannerVC = QRScannerViewController()
        scannerVC.modalPresentationStyle = .fullScreen

        scannerVC.onOpenWebsite = { [weak self] urlString in
            let hostTitle = URL(string: urlString)?.host ?? urlString
            self?.openWebsiteInApp(name: hostTitle, url: urlString)
        }

        scannerVC.onAddWebsite = { [weak self] urlString in
            let addVC = AddWebsiteViewController()
            addVC.prefilledURL = urlString
            addVC.hidesBottomBarWhenPushed = true
            self?.navigationController?.pushViewController(addVC, animated: true)
        }

        present(scannerVC, animated: true)
    }

    @objc private func openAllWebsitesTapped() {
        let vc = WebsiteManagementViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openModelManagementTapped() {
        let vc = ModelManagementViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openReadingPanelTapped() {
        (tabBarController as? MainTabBarController)?.showFloatingWebWindowPanel()
    }

    @objc private func resumeReadingTapped() {
        guard let item = latestReadingItem else { return }
        (tabBarController as? MainTabBarController)?.openReadingWindowFromHome(item)
    }

    @objc private func favoriteTileTapped(_ sender: UIControl) {
        guard favoriteWebsites.indices.contains(sender.tag) else { return }
        let website = favoriteWebsites[sender.tag]
        openWebsiteInApp(name: website.name, url: website.url)
    }

    @objc private func aiChipTapped(_ sender: UIButton) {
        guard aiModels.indices.contains(sender.tag) else { return }
        let model = aiModels[sender.tag]
        (tabBarController as? MainTabBarController)?.switchToAssistant(selecting: model)
    }

    @objc private func searchResultTapped(_ sender: UIControl) {
        guard searchResults.indices.contains(sender.tag) else { return }
        let result = searchResults[sender.tag]
        dismissKeyboard()

        switch result {
        case let .website(site):
            openWebsiteInApp(name: site.name, url: site.url)
        case let .model(model):
            (tabBarController as? MainTabBarController)?.switchToAssistant(selecting: model)
        case let .directURL(raw):
            openWebsiteInApp(name: raw, url: normalizedDirectURL(raw))
        }
    }

    @objc private func addTodoTapped() {
        guard let text = todoInputField.text,
              HomeTodoDataStore.shared.addItem(title: text) != nil
        else {
            return
        }
        todoInputField.text = ""
        reloadTodoSection()
    }

    @objc private func openTodoEditorFromHomeTapped() {
        let prefill = todoInputField.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        dismissKeyboard()

        let editor = TodoEditorViewController(
            editingItem: nil,
            initialTitle: (prefill?.isEmpty == false) ? prefill : nil,
            initialDate: Date(),
            initialIsAllDay: false
        )
        editor.onSaved = { [weak self] in
            self?.todoInputField.text = ""
            self?.reloadTodoSection()
        }

        let nav = UINavigationController(rootViewController: editor)
        if #available(iOS 15.0, *), let sheet = nav.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.selectedDetentIdentifier = .large
            sheet.prefersGrabberVisible = true
        }
        present(nav, animated: true)
    }

    @objc private func toggleTodoTapped(_ sender: UIButton) {
        guard todoItems.indices.contains(sender.tag) else { return }
        HomeTodoDataStore.shared.toggleItem(id: todoItems[sender.tag].id, on: Date())
        reloadTodoSection()
    }

    @objc private func deleteTodoTapped(_ sender: UIButton) {
        guard todoItems.indices.contains(sender.tag) else { return }
        HomeTodoDataStore.shared.deleteItem(id: todoItems[sender.tag].id)
        reloadTodoSection()
    }

    @objc private func clearCompletedTodosTapped() {
        HomeTodoDataStore.shared.clearCompletedToday()
        reloadTodoSection()
    }

    @objc private func openAllTodosTapped() {
        let vc = MyTodosViewController()
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    @objc private func openOverdueTodosTapped() {
        let vc = MyTodosViewController()
        vc.initialFilter = .pending
        vc.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(vc, animated: true)
    }

    private func openWebsiteInApp(name: String, url: String) {
        let webVC = WebViewController()
        webVC.website = Website(name: name, url: url)
        webVC.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(webVC, animated: true)
    }

    private func normalizedDirectURL(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return trimmed
        }
        return "https://\(trimmed)"
    }
}

// MARK: - UITextFieldDelegate

extension HomeViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField === todoInputField {
            addTodoTapped()
            return true
        }

        if textField === searchTextField {
            let keyword = textField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if looksLikeURL(keyword) {
                dismissKeyboard()
                openWebsiteInApp(name: keyword, url: normalizedDirectURL(keyword))
            } else {
                dismissKeyboard()
            }
            return true
        }

        return true
    }
}

// MARK: - 自适应渐变卡片视图（避免 CAGradientLayer 首帧尺寸为 0）

private final class HeroGradientCardView: UIView {
    override class var layerClass: AnyClass {
        CAGradientLayer.self
    }

    func applyGradient(colors: [UIColor]) {
        guard let gradientLayer = layer as? CAGradientLayer else {
            return
        }
        gradientLayer.colors = colors.map(\.cgColor)
        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 1)
    }
}
